import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:knit/app/app_graph.dart';
import 'package:knit/core/files/domain/domain.dart';
import 'package:knit/core/files/infra/infra.dart';
import 'package:knit/features/collection_share/domain/collection_share_export_repository.dart';
import 'package:knit/features/collection_share/domain/collection_share_failure.dart';
import 'package:knit/features/collection_share/domain/collection_share_models.dart';
import 'package:knit/features/collection_share/infra/collection_share_codec.dart';
import 'package:knit/sync/sync.dart';
import 'package:result_dart/result_dart.dart';

/// [CollectionShareExportRepository] over the graph's [SyncStore] share set
/// and blob store. Never re-signs: the ops ship as they sit in the log. A
/// missing blob is skipped, so its card shows "media not included" there.
/// With linked collections the manifest lists each one (format version 2).
/// The `.knitc` is written to the [ScratchSpace] on a background isolate,
/// blobs streamed from their files.
class SyncStoreCollectionShareExportRepository
    implements CollectionShareExportRepository {
  SyncStoreCollectionShareExportRepository({
    required AppGraph graph,
    CollectionShareCodec codec = const CollectionShareCodec(),
    DateTime Function() now = DateTime.now,
    ScratchSpace? scratch,
  }) : _graph = graph,
       _codec = codec,
       _now = now,
       _scratch = scratch ?? DirectoryScratchSpace.systemTemp();

  final AppGraph _graph;
  final CollectionShareCodec _codec;
  final DateTime Function() _now;
  final ScratchSpace _scratch;

  /// Characters no file system takes in a name.
  static final RegExp _unsafeName = RegExp(r'[\\/:*?"<>|\x00-\x1f]');

  /// The longest file-name stem, in code points: a long title is cut to this.
  /// The stem is a real file name, and file systems cap a name at 255 bytes.
  /// A code point is up to 4 UTF-8 bytes, so 60 code points (240 bytes) plus
  /// `.knitc` stays under the cap. 80 would let an emoji-heavy title (320
  /// bytes) fail the export.
  static const int _maxStemLength = 60;

  /// Trailing spaces and dots, which a cut-off stem must not keep.
  static final RegExp _trailingSpaceOrDot = RegExp(r'[ .]+$');

  @override
  Future<Result<CollectionShareEstimate, CollectionShareFailure>> estimate(
    String collectionId,
  ) async {
    try {
      final alone = await _graph.store.shareSet(collectionId);
      final aloneSize = await _sizeOf(alone);
      return Ok(
        CollectionShareEstimate(
          title: _titleOf(alone.collection),
          cardCount: alone.liveCardCount,
          alone: aloneSize,
          withLinked: alone.reach.linkedCollectionIds.isEmpty
              ? aloneSize
              : await _sizeOf(
                  await _graph.store.shareSet(
                    collectionId,
                    includeLinked: true,
                  ),
                ),
          reach: alone.reach,
        ),
      );
    } catch (e, st) {
      return Failure(CollectionShareExportFailure(e, st));
    }
  }

  Future<ShareSize> _sizeOf(ShareSet set) async {
    var mediaBytes = 0;
    for (final MapEntry(key: hash, value: media) in set.media.entries) {
      mediaBytes += media.size ?? await _graph.blobStore.sizeOf(hash) ?? 0;
    }
    return ShareSize(
      baseBytes: set.ops.fold(
        0,
        (sum, op) => sum + utf8.encode(jsonEncode(op.toDb())).length,
      ),
      mediaBytes: mediaBytes,
      mediaCount: set.media.length,
    );
  }

  @override
  Future<Result<OutgoingFile, CollectionShareFailure>> export(
    String collectionId, {
    required bool includeMedia,
    bool includeLinked = false,
  }) async {
    try {
      final set = await _graph.store.shareSet(
        collectionId,
        includeLinked: includeLinked,
      );
      final blobs = <LogArchiveBlob>[];
      if (includeMedia) {
        for (final MapEntry(key: hash, value: media) in set.media.entries) {
          final path = await _graph.blobStore.pathOf(hash);
          if (path == null) continue;
          blobs.add(
            LogArchiveBlob(
              hash: hash,
              path: path,
              stored: ArchiveCompression.stores(media.mime),
            ),
          );
        }
      }
      final title = _titleOf(set.collection);
      final manifest = CollectionShareManifest(
        createdAtMs: _now().millisecondsSinceEpoch,
        collectionId: collectionId,
        owner: set.collection.createdBy,
        title: title,
        cardCount: set.liveCardCount,
        opCount: set.ops.length,
        blobCount: blobs.length,
        mediaIncluded: includeMedia,
        included: [
          for (final linked in set.included)
            CollectionShareEntry(
              collectionId: linked.collection.id,
              owner: linked.collection.createdBy,
              title: _titleOf(linked.collection),
              cardCount: linked.liveCardCount,
            ),
        ],
      );
      final fileName = '${_fileStem(title)}.$kCollectionShareExtension';
      final dir = await _scratch.fresh('share-export');
      final zipPath = '$dir/$fileName';
      await _writeShare(_codec, zipPath, manifest, set.ops, blobs);
      return Ok(
        OutgoingFile(
          path: zipPath,
          fileName: fileName,
          mimeType: kCollectionShareMime,
          extension: kCollectionShareExtension,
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

  static String _titleOf(Snapshot collection) =>
      (collection.content[CollectionSchema.colTitle] as String?)?.trim() ?? '';

  /// The file-name stem for [title]: unsafe characters become spaces, the
  /// stem is cut to [_maxStemLength] code points (never mid-character), and
  /// trailing spaces and dots go. Empty, or only dots, falls back to
  /// `collection`.
  static String _fileStem(String title) {
    final cleaned = title.replaceAll(_unsafeName, ' ').trim();
    final cut = String.fromCharCodes(cleaned.runes.take(_maxStemLength));
    final stem = cut.replaceAll(_trailingSpaceOrDot, '');
    return stem.isEmpty ? 'collection' : stem;
  }
}

/// Writes the share on a background isolate. Top-level, so the closure
/// captures only these parameters, never the repository or graph.
Future<void> _writeShare(
  CollectionShareCodec codec,
  String zipPath,
  CollectionShareManifest manifest,
  List<PersistedOp> ops,
  List<LogArchiveBlob> blobs,
) => Isolate.run(
  () => codec.write(zipPath, manifest: manifest, ops: ops, blobs: blobs),
);
