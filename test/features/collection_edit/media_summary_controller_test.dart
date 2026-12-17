import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_read_repository.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/features/collection_edit/media_summary_controller.dart';
import 'package:knit/features/collection_edit/media_summary_state.dart';
import 'package:knit/features/collection_media/infra/sync_store_collection_media_read_repository.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// The Media row over the real media read over an in-memory [SyncStore].
void main() {
  late SyncStore store;
  late MediaSummaryController controller;

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    await store.create(EntityType.collection, 'coffee', {'title': 'Coffee'});
    final graph = AppGraph()..bindStore(store);
    controller = MediaSummaryController(
      collectionId: 'coffee',
      media: SyncStoreCollectionMediaReadRepository(graph: graph),
      images: AttachmentImageCache(
        attachmentReadRepository: SyncStoreAttachmentReadRepository(
          graph: graph,
        ),
      ),
      logger: Logger('test'),
    );
  });

  tearDown(() => controller.dispose());

  Future<void> addCard(String kind, String text) => store.create(
    EntityType.card,
    'c1',
    {'collection_id': 'coffee', 'kind': kind, 'text': text},
    position: 'a0',
  );

  test('a collection without media cannot open the overview', () async {
    await addCard('text', 'just a note');

    await controller.load();

    final state = controller.state;
    expect(state, isA<MediaSummaryLoaded>());
    expect((state as MediaSummaryLoaded).counts.isEmpty, isTrue);
    expect(state.canOpen, isFalse);
  });

  test('a link card counts and the overview opens', () async {
    await addCard('link', 'https://knit.example');

    await controller.load();

    final state = controller.state;
    expect(state, isA<MediaSummaryLoaded>());
    expect((state as MediaSummaryLoaded).counts.links, 1);
    expect(state.canOpen, isTrue);
  });
}
