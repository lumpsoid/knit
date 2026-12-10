import 'package:knit/app/app_graph.dart';
import 'package:knit/features/collection/domain/collection_failure.dart';
import 'package:knit/features/collection/domain/recent_files.dart';
import 'package:knit/features/collection/domain/recent_files_read_repository.dart';
import 'package:knit/sync/sync.dart';
import 'package:result_dart/result_dart.dart';

/// [RecentFilesReadRepository] over the graph's [SyncStore]: the live
/// `kind=file` attachment records (§6.4), which carry the file's name.
class SyncStoreRecentFilesReadRepository implements RecentFilesReadRepository {
  SyncStoreRecentFilesReadRepository({required AppGraph graph})
    : _graph = graph;

  final AppGraph _graph;

  /// The attachment kind of a picked file (§7.4.8).
  static const String _fileKind = 'file';

  @override
  Future<Result<List<RecentFile>, CollectionFailure>> storedFiles() async {
    try {
      final attachments = await _graph.store.readAll(EntityType.attachment);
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
            ),
      ]);
    } catch (e, st) {
      return Failure(CollectionLoadFailure(e, st));
    }
  }
}
