import 'package:knit/app/app_graph.dart';
import 'package:knit/features/collection/domain/collection_failure.dart';
import 'package:knit/features/collection/domain/recent_files.dart';
import 'package:knit/features/collection/domain/recent_files_read_repository.dart';
import 'package:knit/sync/sync.dart';
import 'package:result_dart/result_dart.dart';

/// [RecentFilesReadRepository] over the graph's [SyncStore]: the live
/// `kind=file` attachment records (§6.4), which carry the file's name, each
/// with the title of the live collection a live card holding it sits in.
class SyncStoreRecentFilesReadRepository implements RecentFilesReadRepository {
  SyncStoreRecentFilesReadRepository({required AppGraph graph})
    : _graph = graph;

  final AppGraph _graph;

  /// The attachment kind of a picked file (§7.4.8).
  static const String _fileKind = 'file';

  @override
  Future<Result<List<RecentFile>, CollectionFailure>> storedFiles() async {
    try {
      final store = _graph.store;
      final attachments = await store.readAll(EntityType.attachment);
      final collectionOf = <String, String>{};
      for (final card in await store.readAll(EntityType.card)) {
        final collectionId = card.content[CardSchema.colCollectionId];
        if (card.deleted || collectionId is! String) continue;
        for (final id in CardSchema.attachmentIdsOf(card.content)) {
          collectionOf.putIfAbsent(id, () => collectionId);
        }
      }
      final titles = {
        for (final c in await store.getMany(
          EntityType.collection,
          collectionOf.values.toSet(),
        ))
          if (!c.deleted)
            c.id: (c.content[CollectionSchema.colTitle] as String?) ?? '',
      };
      return Ok([
        for (final a in attachments)
          if (!a.deleted &&
              a.content[AttachmentSchema.colKind] == _fileKind &&
              a.content[AttachmentSchema.colName] is String)
            RecentFile(
              attachmentId: a.id,
              name: a.content[AttachmentSchema.colName] as String,
              size: (a.content[AttachmentSchema.colSize] as int?) ?? 0,
              contentHash:
                  (a.content[AttachmentSchema.colContentHash] as String?) ??
                  a.id,
              storedAt: a.createdAt,
              collectionTitle: titles[collectionOf[a.id]],
            ),
      ]);
    } catch (e, st) {
      return Failure(CollectionLoadFailure(e, st));
    }
  }
}
