import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/domain/attachment_write_repository.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/collections/collections_failure.dart';
import 'package:knit/shared/collections/models/collection_details.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';
// The attachment port still returns result_dart's Result.
import 'package:result_dart/result_dart.dart' as rd;

/// Every live collection's header (title, description, cover — spec §3.1),
/// cached once for the app over the graph's [SyncStore], and every header
/// write. A write updates the cache, so every watcher sees it at once.
///
/// Collections are still created, deleted, imported and restored outside this
/// module; whoever does it calls [refresh] or [refreshCollection] after. That
/// moves in here with the rest of the collection writes (vc-arch timeline task).
///
/// Never throws: a store error is logged here and returned as
/// [CollectionsFailure.storage].
final class CollectionsRepository {
  CollectionsRepository({
    required AppGraph graph,
    required AttachmentWriteRepository attachments,
    Logger? logger,
  }) : _graph = graph,
       _attachments = attachments,
       _log = logger ?? Logger('knit.collections');

  /// Read lazily: the store is bound by App Launch, after this is built.
  final AppGraph _graph;
  final AttachmentWriteRepository _attachments;
  final Logger _log;

  final Map<String, CollectionDetails> _headers = {};
  bool _loaded = false;

  /// Fires after the cache changed; carries an error when the first read
  /// failed (nothing to show yet).
  final StreamController<void> _changes = StreamController<void>.broadcast();

  Future<void>? _reading;

  /// Set when the store changed while a full read ran: that read may have
  /// missed it, so it reads again.
  bool _readAgain = false;

  /// Every live collection's header by id: the cached set first (read from
  /// the store on the first watch), then the whole set after each change.
  /// Emits [CollectionsFailure.storage] as an error when nothing could be
  /// read yet.
  Stream<Map<String, CollectionDetails>> watchAll() => Stream.multi((out) {
    final changes = _changes.stream.listen(
      (_) => out.add(_snapshot()),
      onError: out.addError,
    );
    out.onCancel = changes.cancel;
    if (_loaded) {
      out.add(_snapshot());
    } else {
      unawaited(refresh());
    }
  });

  /// One collection's header: the cached one first, then each change to it.
  /// Null when there is no such live collection.
  Stream<CollectionDetails?> watch(String collectionId) =>
      watchAll().map((all) => all[collectionId]).distinct();

  /// Re-reads every header from the store; watchers see the new set if it
  /// changed. A call while a read runs makes that read run once more. Never
  /// throws.
  Future<void> refresh() {
    final running = _reading;
    if (running != null) {
      _readAgain = true;
      return running;
    }
    return _reading = _readLoop().whenComplete(() => _reading = null);
  }

  /// Re-reads [collectionId]'s header alone (it may be new or gone); watchers
  /// see it if it changed. Never throws.
  Future<void> refreshCollection(String collectionId) async {
    try {
      await _reread(collectionId);
    } catch (e, st) {
      _log.severe('Collection header read failed', e, st);
    }
  }

  /// Saves [collectionId]'s [title] and [description] as one signed edit
  /// (§6.8); on [Ok] watchers already see them. The caller passes a trimmed,
  /// non-blank title and null for no description.
  Future<Result<void, CollectionsFailure>> saveDetails(
    String collectionId, {
    required String title,
    String? description,
  }) => _write('Collection details save', collectionId, (store) async {
    await store.edit(EntityType.collection, collectionId, {
      CollectionSchema.colTitle: title,
      CollectionSchema.colDescription: description,
    });
  });

  /// Points [collectionId]'s cover at the already-stored [attachmentId], then
  /// deletes the cover it replaced (a failed delete is only logged).
  Future<Result<void, CollectionsFailure>> setCover(
    String collectionId,
    String attachmentId,
  ) => _write('Collection cover set', collectionId, (store) async {
    final previous = await _coverOf(store, collectionId);
    await store.edit(EntityType.collection, collectionId, {
      CollectionSchema.colCoverAttachmentId: attachmentId,
    });
    if (previous != attachmentId) await _deleteAttachment(previous);
  });

  /// Clears [collectionId]'s cover, then deletes the removed image (a failed
  /// delete is only logged).
  Future<Result<void, CollectionsFailure>> removeCover(String collectionId) =>
      _write('Collection cover removal', collectionId, (store) async {
        final previous = await _coverOf(store, collectionId);
        await store.edit(EntityType.collection, collectionId, {
          CollectionSchema.colCoverAttachmentId: null,
        });
        await _deleteAttachment(previous);
      });

  Future<Result<void, CollectionsFailure>> _write(
    String what,
    String collectionId,
    Future<void> Function(SyncStore store) write,
  ) async {
    try {
      await write(_graph.store);
    } catch (e, st) {
      _log.severe('$what failed', e, st);
      return const Err(CollectionsFailure.storage);
    }
    try {
      await _reread(collectionId);
    } catch (e, st) {
      // The write landed; the next refresh shows it.
      _log.warning('Collection header re-read failed', e, st);
    }
    return const Ok(null);
  }

  Future<void> _readLoop() async {
    do {
      _readAgain = false;
      await _readAll();
    } while (_readAgain);
  }

  Future<void> _readAll() async {
    try {
      final rows = await _graph.store.readAll(EntityType.collection);
      final next = {
        for (final row in rows)
          if (!row.deleted) row.id: _detailsOf(row),
      };
      final changed = !_loaded || !mapEquals(next, _headers);
      _headers
        ..clear()
        ..addAll(next);
      _loaded = true;
      if (changed) _changes.add(null);
    } catch (e, st) {
      _log.severe('Collection headers read failed', e, st);
      if (!_loaded) _changes.addError(CollectionsFailure.storage);
    }
  }

  /// Puts the stored [collectionId] header into the cache. Throws on a store
  /// error; callers catch.
  Future<void> _reread(String collectionId) async {
    if (_reading != null) _readAgain = true;
    final row = await _graph.store.get(EntityType.collection, collectionId);
    final next = row == null || row.deleted ? null : _detailsOf(row);
    if (_headers[collectionId] == next) return;
    if (next == null) {
      _headers.remove(collectionId);
    } else {
      _headers[collectionId] = next;
    }
    if (_loaded) _changes.add(null);
  }

  Future<String?> _coverOf(SyncStore store, String collectionId) async {
    final row = await store.get(EntityType.collection, collectionId);
    return row?.content[CollectionSchema.colCoverAttachmentId] as String?;
  }

  /// Drops a replaced cover's attachment record (the blob goes with its last
  /// reference). Non-fatal: the header already points away from it.
  Future<void> _deleteAttachment(String? attachmentId) async {
    if (attachmentId == null) return;
    final result = await _attachments.delete(attachmentId);
    if (result case rd.Failure(:final error)) {
      _log.warning('Cover attachment delete failed for $attachmentId', error);
    }
  }

  Map<String, CollectionDetails> _snapshot() => Map.unmodifiable(_headers);

  static CollectionDetails _detailsOf(Snapshot row) => CollectionDetails(
    collectionId: row.id,
    title: (row.content[CollectionSchema.colTitle] as String?) ?? '',
    description: row.content[CollectionSchema.colDescription] as String?,
    coverAttachmentId:
        row.content[CollectionSchema.colCoverAttachmentId] as String?,
  );
}
