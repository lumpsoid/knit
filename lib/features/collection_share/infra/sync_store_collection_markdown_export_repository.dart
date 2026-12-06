import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/files/domain/domain.dart';
import 'package:knit/core/files/infra/infra.dart';
import 'package:knit/features/collection/domain/collection_models.dart';
import 'package:knit/features/collection/domain/link_tile.dart';
import 'package:knit/features/collection_share/domain/collection_markdown.dart';
import 'package:knit/features/collection_share/domain/collection_markdown_export_repository.dart';
import 'package:knit/features/collection_share/domain/collection_share_failure.dart';
import 'package:knit/features/collection_share/domain/collection_share_files.dart';
import 'package:knit/sync/sync.dart';
import 'package:result_dart/result_dart.dart';

/// [CollectionMarkdownExportRepository] over the graph's [SyncStore] and blob
/// store. The collection is read in batches: its live feed, the attachments,
/// the links out of its cards, and the targets, homes and file names those
/// links need. A broken link (§8.6.1) is left out; a missing blob shows as a
/// placeholder. The zip is written on a background isolate, its media streamed
/// from their files.
class SyncStoreCollectionMarkdownExportRepository
    implements CollectionMarkdownExportRepository {
  SyncStoreCollectionMarkdownExportRepository({
    required AppGraph graph,
    ScratchSpace? scratch,
  }) : _graph = graph,
       _scratch = scratch ?? DirectoryScratchSpace.systemTemp();

  final AppGraph _graph;
  final ScratchSpace _scratch;

  /// How much of a link's label is kept, as the present view cuts it.
  static const int _labelLength = 60;

  static final RegExp _whitespace = RegExp(r'\s+');

  @override
  Future<Result<OutgoingFile, CollectionShareFailure>> export(
    String collectionId, {
    required bool includeMedia,
    required MarkdownLabels labels,
  }) async {
    try {
      final store = _graph.store;
      final header = await store.get(EntityType.collection, collectionId);
      if (header == null || header.deleted) {
        throw StateError('no collection $collectionId');
      }
      final rows = await store.feed(collectionId);
      final attachments = await _liveById(store, EntityType.attachment, {
        for (final row in rows) ...CardSchema.attachmentIdsOf(row.content),
      });
      final paths = <String, String>{};
      if (includeMedia) {
        final hashes = {
          for (final att in attachments.values)
            if (att.content[AttachmentSchema.colContentHash]
                case final String hash)
              hash,
        };
        for (final hash in hashes) {
          final path = await _graph.blobStore.pathOf(hash);
          if (path != null) paths[hash] = path;
        }
      }
      final links = await _linksOf(store, [for (final row in rows) row.id]);
      final cards = [
        for (final row in rows)
          MarkdownCard(
            kind: CardKind.fromTag(row.content[CardSchema.colKind] as String?),
            text: row.content[CardSchema.colText] as String? ?? '',
            media: _mediaOf(
              row,
              attachments,
              paths,
              includeMedia: includeMedia,
            ),
            links: links[row.id] ?? const [],
            settled: row.content[CardSchema.colSettledAt] != null,
            emphasized: row.content[CardSchema.colEmphasizedAt] != null,
          ),
      ];
      final stem = CollectionShareFiles.stemOf(_titleOf(header));
      final rendered = CollectionMarkdown.render(
        MarkdownSource(
          title: _titleOf(header),
          description:
              header.content[CollectionSchema.colDescription] as String?,
          cards: cards,
        ),
        includeMedia: includeMedia,
        mediaFolder: '$stem-media',
        labels: labels,
      );

      final dir = await _scratch.fresh('share-markdown');
      final mdName = '$stem.$kMarkdownExtension';
      if (rendered.files.isEmpty) {
        final path = '$dir/$mdName';
        await File(path).writeAsString(rendered.markdown);
        return Ok(
          OutgoingFile(
            path: path,
            fileName: mdName,
            mimeType: kMarkdownMime,
            extension: kMarkdownExtension,
          ),
        );
      }
      final entries = [
        for (final file in rendered.files)
          if (paths[file.contentHash] case final String path)
            (file.path, path, ArchiveCompression.stores(file.mime)),
      ];
      final zipName = '$stem.$kMarkdownZipExtension';
      final zipPath = '$dir/$zipName';
      await Isolate.run(
        () => _writeZip(zipPath, mdName, rendered.markdown, entries),
      );
      return Ok(
        OutgoingFile(
          path: zipPath,
          fileName: zipName,
          mimeType: kMarkdownZipMime,
          extension: kMarkdownZipExtension,
        ),
      );
    } catch (e, st) {
      return Failure(CollectionShareExportFailure(e, st));
    }
  }

  @override
  Future<void> discard(OutgoingFile file) => _discard(file.path);

  /// Deletes an exported file. Best effort.
  static Future<void> _discard(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // Left in the scratch space; the next export clears it.
    }
  }

  /// The live rows of [type] for [ids], keyed by id.
  static Future<Map<String, Snapshot>> _liveById(
    SyncStore store,
    EntityType type,
    Set<String> ids,
  ) async => {
    for (final row in await store.getMany(type, ids))
      if (!row.deleted) row.id: row,
  };

  /// The live links out of each of [cardIds]' cards that are not broken, by
  /// source card id, in the order the store returns them. Targets, their homes
  /// and their file names are read once each, in batches.
  static Future<Map<String, List<MarkdownLink>>> _linksOf(
    SyncStore store,
    List<String> cardIds,
  ) async {
    final links = await store.linksOutOf(cardIds);
    final cards = await _liveById(store, EntityType.card, {
      for (final link in links)
        if (link.content[LinkSchema.colTargetType] == 'card')
          ?link.content[LinkSchema.colTargetId] as String?,
    });
    final collections = await _liveById(store, EntityType.collection, {
      for (final link in links)
        if (link.content[LinkSchema.colTargetType] == 'collection')
          ?link.content[LinkSchema.colTargetId] as String?,
      for (final card in cards.values)
        ?card.content[CardSchema.colCollectionId] as String?,
    });
    final files = await _liveById(store, EntityType.attachment, {
      for (final card in cards.values)
        ?card.content[CardSchema.colAttachmentId] as String?,
    });
    final byCard = <String, List<MarkdownLink>>{};
    for (final link in links) {
      final source = link.content[LinkSchema.colSourceId] as String?;
      final made = _linkTo(link, collections, cards, files);
      if (source == null || made == null) continue;
      (byCard[source] ??= []).add(made);
    }
    return byCard;
  }

  /// The link [link] makes out of its card, or null when its target is gone.
  static MarkdownLink? _linkTo(
    Snapshot link,
    Map<String, Snapshot> collections,
    Map<String, Snapshot> cards,
    Map<String, Snapshot> files,
  ) {
    final targetId = link.content[LinkSchema.colTargetId] as String?;
    return switch (link.content[LinkSchema.colTargetType]) {
      'collection' => _collectionLink(collections[targetId]),
      'card' => _cardLink(cards[targetId], collections, files),
      _ => null,
    };
  }

  static MarkdownLink? _collectionLink(Snapshot? collection) =>
      collection == null
      ? null
      : MarkdownLink.collection(label: _label(_titleOf(collection)));

  /// A card target's label is its preview (the one a Connection card shows),
  /// and its collection is the card's home. Null when either is gone.
  static MarkdownLink? _cardLink(
    Snapshot? card,
    Map<String, Snapshot> collections,
    Map<String, Snapshot> files,
  ) {
    if (card == null) return null;
    final home = collections[card.content[CardSchema.colCollectionId]];
    if (home == null) return null;
    final file = files[card.content[CardSchema.colAttachmentId]];
    return MarkdownLink.card(
      label: _label(
        CardLinkTile.previewOf(
          CardKind.fromTag(card.content[CardSchema.colKind] as String?),
          card.content[CardSchema.colText] as String?,
          file?.content[AttachmentSchema.colName] as String?,
        ),
      ),
      collectionTitle: _titleOf(home),
    );
  }

  /// The media of [row], in its attachment order. An attachment without a
  /// content hash is left out; with media on, one whose blob is missing is
  /// marked unavailable.
  static List<MarkdownMedia> _mediaOf(
    Snapshot row,
    Map<String, Snapshot> attachments,
    Map<String, String> paths, {
    required bool includeMedia,
  }) => [
    for (final id in CardSchema.attachmentIdsOf(row.content))
      if (attachments[id] case final att?)
        if (att.content[AttachmentSchema.colContentHash] case final String hash)
          MarkdownMedia(
            contentHash: hash,
            mime: att.content[AttachmentSchema.colMime] as String?,
            name: att.content[AttachmentSchema.colName] as String?,
            available: !includeMedia || paths.containsKey(hash),
          ),
  ];

  static String _titleOf(Snapshot collection) =>
      (collection.content[CollectionSchema.colTitle] as String?)?.trim() ?? '';

  static String _label(String? raw) {
    final text = (raw ?? '').trim().replaceAll(_whitespace, ' ');
    return text.length > _labelLength
        ? '${text.substring(0, _labelLength)}…'
        : text;
  }
}

/// Writes the Markdown and its media on a background isolate. Top-level, so
/// the closure captures only these parameters, never the repository or graph.
/// Each entry is (name in the zip, file holding its bytes, stored as-is).
void _writeZip(
  String zipPath,
  String mdName,
  String markdown,
  List<(String, String, bool)> entries,
) {
  final output = OutputFileStream(zipPath);
  try {
    final encoder = ZipEncoder()..startEncode(output);
    encoder.add(ArchiveFile.string(mdName, markdown));
    for (final (name, path, stored) in entries) {
      // `add` closes the media's stream after writing it.
      final file = ArchiveFile.stream(name, InputFileStream(path))
        ..compression = stored ? CompressionType.none : CompressionType.deflate;
      encoder.add(file);
    }
    encoder.endEncode();
  } finally {
    output.closeSync();
  }
}
