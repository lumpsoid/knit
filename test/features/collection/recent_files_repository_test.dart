import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/features/collection/infra/sync_store_recent_files_read_repository.dart';
import 'package:knit/sync/sync.dart';

/// "Already in Knit" (§4.2) over a real in-memory [SyncStore]: the live file
/// attachments, each with the collection it was sent in.
void main() {
  late SyncStore store;
  late SyncStoreRecentFilesReadRepository repo;

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    repo = SyncStoreRecentFilesReadRepository(
      graph: AppGraph()..bindStore(store),
    );
  });

  Future<void> attachment(String id, {String kind = 'file'}) =>
      store.create(EntityType.attachment, id, {
        'kind': kind,
        'mime': 'application/pdf',
        'content_hash': 'h-$id',
        'size': 3,
        'name': '$id.pdf',
      });

  Future<void> card(String id, String collection, String attachmentId) =>
      store.create(EntityType.card, id, {
        'collection_id': collection,
        'kind': 'file',
        'attachment_id': attachmentId,
      }, position: 'a0');

  test('a stored file names the collection it was sent in', () async {
    await store.create(EntityType.collection, 'trips', {'title': 'Trips'});
    await store.create(EntityType.collection, 'gone', {'title': 'Gone'});
    await attachment('kept');
    await attachment('orphan');
    await attachment('loose');
    await attachment('photo', kind: 'image');
    await card('c1', 'trips', 'kept');
    await card('c2', 'gone', 'orphan');
    await store.delete(EntityType.collection, 'gone');

    final files = {
      for (final f in (await repo.storedFiles()).getOrThrow())
        f.attachmentId: f,
    };
    expect(files.keys.toSet(), {'kept', 'orphan', 'loose'});
    expect(files['kept']!.name, 'kept.pdf');
    expect(files['kept']!.collectionTitle, 'Trips');
    expect(files['orphan']!.collectionTitle, isNull);
    expect(files['loose']!.collectionTitle, isNull);
  });
}
