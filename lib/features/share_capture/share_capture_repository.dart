import 'dart:io';
import 'dart:typed_data';

import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/domain/domain.dart';
import 'package:knit/core/ids/id_generator.dart';
import 'package:knit/core/ownership/collection_ownership.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/share_capture/models/planned_card.dart';
import 'package:knit/features/share_capture/share_capture_failure.dart';
import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/shared/collections/models/collection_title.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';
// The attachment port still returns result_dart's Result.
import 'package:result_dart/result_dart.dart' as rd;

/// Reads a shared file's bytes from its local path.
typedef SharedFileBytesReader = Future<Uint8List> Function(String path);

/// What share capture reads and writes (§4.7), over the graph's [SyncStore]
/// §6.8 write path. File cards store their bytes through the shared
/// [AttachmentWriteRepository] (content-addressed blob + signed record,
/// §7.4.8) before the card is signed.
///
/// Never throws: an error is logged here and returned as
/// [ShareCaptureFailure.storage].
final class ShareCaptureRepository {
  ShareCaptureRepository({
    required AppGraph graph,
    required IdGenerator ids,
    required AttachmentWriteRepository attachments,
    SharedFileBytesReader? readBytes,
    Logger? logger,
  }) : _graph = graph,
       _ids = ids,
       _attachments = attachments,
       _readBytes = readBytes ?? ((path) => File(path).readAsBytes()),
       _log = logger ?? Logger('knit.share_capture');

  /// Read lazily: the store is bound by App Launch, after this is built.
  final AppGraph _graph;
  final IdGenerator _ids;
  final AttachmentWriteRepository _attachments;
  final SharedFileBytesReader _readBytes;
  final Logger _log;

  /// The collections a share can be saved into, most recently updated first
  /// (§8.6.3): every live one but the imported, read-only ones.
  Future<Result<List<CollectionTitle>, ShareCaptureFailure>> targets() async {
    try {
      final store = _graph.store;
      final summaries = await store.homeTimeline();
      final me = await store.authorPubkey();
      return Ok([
        for (final s in summaries)
          if (CollectionOwnership.of(s.createdBy, me).canEdit)
            CollectionTitle(collectionId: s.collectionId, title: s.title),
      ]);
    } catch (e, st) {
      _log.severe('Reading the collections failed', e, st);
      return const Err(ShareCaptureFailure.storage);
    }
  }

  /// The `position` of [collectionId]'s last live card, or null when it is
  /// empty: the shared cards are appended after it (§8.7).
  Future<Result<String?, ShareCaptureFailure>> lastCardPosition(
    String collectionId,
  ) async {
    try {
      final newest = await _graph.store.feedPage(collectionId, limit: 1);
      return Ok(newest.isEmpty ? null : newest.first.position);
    } catch (e, st) {
      _log.severe('Reading the collection tail failed', e, st);
      return const Err(ShareCaptureFailure.storage);
    }
  }

  /// Creates a collection titled [title] (§7.4.1); returns its id.
  Future<Result<String, ShareCaptureFailure>> createCollection(
    String title,
  ) async {
    try {
      final id = _ids.newId();
      await _graph.store.create(EntityType.collection, id, {
        'title': title,
        'cover_attachment_id': null,
      });
      return Ok(id);
    } catch (e, st) {
      _log.severe('Creating the collection failed', e, st);
      return const Err(ShareCaptureFailure.storage);
    }
  }

  /// Writes [cards] into [collectionId] in order: a file card first stores
  /// its bytes as an attachment (§7.4.8), then the signed card. Each card is
  /// its own write, so a failure part-way keeps the cards written before it.
  /// Returns how many cards were written.
  Future<Result<int, ShareCaptureFailure>> saveCards(
    String collectionId,
    List<PlannedCard> cards,
  ) async {
    var written = 0;
    try {
      for (final card in cards) {
        final file = card.file;
        final attachmentId = file == null
            ? null
            : await _storeAttachment(card.kind, file);
        await _graph.store.create(EntityType.card, _ids.newId(), {
          'collection_id': collectionId,
          'kind': card.kind.tag,
          'text': card.text,
          // Omit the key for text/link cards, as the Collection's write does,
          // so their signed payloads stay byte-identical.
          'attachment_id': ?attachmentId,
        }, position: card.position);
        written++;
      }
      return Ok(written);
    } catch (e, st) {
      _log.severe(
        'Saving the shared items failed after $written of ${cards.length}',
        e,
        st,
      );
      return const Err(ShareCaptureFailure.storage);
    }
  }

  Future<String> _storeAttachment(CardKind kind, SharedFile file) async {
    final bytes = await _readBytes(file.path);
    final result = await switch (kind) {
      CardKind.image => _attachments.createFromPicked(
        PickedImage(bytes: bytes, mime: file.mime),
      ),
      CardKind.audio => _attachments.createFromAudio(
        PickedAudio(bytes: bytes, mime: file.mime, name: file.name),
      ),
      _ => _attachments.createFromFile(
        PickedFile(bytes: bytes, mime: file.mime, name: file.name),
      ),
    };
    return switch (result) {
      rd.Ok(:final value) => value,
      rd.Failure(:final error) => throw StateError(
        'storing ${file.name} failed: '
        '${error is AttachmentWriteFailure ? error.cause : error}',
      ),
    };
  }
}
