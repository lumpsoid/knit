import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/domain/picked_image.dart';
import 'package:knit/core/attachments/infra/in_memory_attachment_blob_store.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_read_repository.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_write_repository.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/features/collection_edit/collection_edit_controller.dart';
import 'package:knit/features/collection_edit/collection_edit_message.dart';
import 'package:knit/features/collection_edit/collection_edit_outcomes.dart';
import 'package:knit/features/collection_edit/collection_edit_state.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/shared/collections/models/collection_details.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

import '../../fakes/fake_image_picker.dart';

/// The controller over the real [CollectionsRepository] over an in-memory
/// [SyncStore]; only the image picker is faked.
void main() {
  late SyncStore store;
  late FakeImagePicker picker;
  late AttachmentImageCache images;
  late CollectionEditController controller;

  CollectionEditController editing(String collectionId) {
    final graph = AppGraph()
      ..bindStore(store)
      ..bindBlobStore(InMemoryAttachmentBlobStore());
    images = AttachmentImageCache(
      attachmentReadRepository: SyncStoreAttachmentReadRepository(graph: graph),
    );
    final attachments = SyncStoreAttachmentWriteRepository(
      graph: graph,
      ids: const UuidIdGenerator(),
    );
    return CollectionEditController(
      collectionId: collectionId,
      collections: CollectionsRepository(
        graph: graph,
        attachments: attachments,
        logger: Logger('test'),
      ),
      attachments: attachments,
      picker: picker,
      images: images,
      logger: Logger('test'),
    )..start();
  }

  CollectionEditReady ready() => switch (controller.state) {
    final CollectionEditReady state => state,
    final other => fail('expected CollectionEditReady, got $other'),
  };

  CollectionDetails shown() => ready().details;

  Future<Map<String, Object?>> stored() async =>
      (await store.get(EntityType.collection, 'coffee'))?.content ?? {};

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    await store.create(EntityType.collection, 'coffee', {
      'title': 'Coffee',
      'description': 'Beans',
    });
    picker = FakeImagePicker();
    controller = editing('coffee');
    await pumpEventQueue();
  });

  tearDown(() => controller.dispose());

  group('start', () {
    test('shows the stored details', () {
      expect(shown().title, 'Coffee');
      expect(shown().description, 'Beans');
    });

    test('a deleted collection is gone', () async {
      controller.dispose();
      await store.create(EntityType.collection, 'old', {'title': 'Old'});
      await store.delete(EntityType.collection, 'old');
      controller = editing('old');
      await pumpEventQueue();

      expect(
        controller.state,
        isA<CollectionEditFailed>().having(
          (s) => s.message,
          'message',
          CollectionEditMessage.collectionGone,
        ),
      );
    });
  });

  group('save', () {
    test('saves the trimmed title; a blank description clears it', () async {
      final outcome = await controller.save(
        title: '  Ristretto ',
        description: '  ',
      );
      await pumpEventQueue();

      expect(outcome, isA<Saved>());
      expect(await stored(), containsPair('title', 'Ristretto'));
      expect(await stored(), containsPair('description', null));
      expect(shown().title, 'Ristretto');
      expect(ready().work, isNull);
    });

    test('a blank title is refused and nothing is written', () async {
      final outcome = await controller.save(title: '  ', description: 'x');

      expect(outcome, isA<SaveRefused>());
      expect(await stored(), containsPair('title', 'Coffee'));
    });

    test('unchanged details are done without a write', () async {
      final ops = await store.pendingCount();

      final outcome = await controller.save(
        title: 'Coffee',
        description: 'Beans ',
      );

      expect(outcome, isA<Saved>());
      expect(await store.pendingCount(), ops);
    });

    test('a second save while one runs is refused', () async {
      final first = controller.save(title: 'One', description: '');
      final second = await controller.save(title: 'Two', description: '');

      expect(second, isA<SaveRefused>());
      expect(await first, isA<Saved>());
      expect(await stored(), containsPair('title', 'One'));
    });

    test('a failed write is reported and editing goes on', () async {
      await store.resetDevice();

      final outcome = await controller.save(title: 'X', description: '');

      expect(
        outcome,
        isA<SaveFailed>().having(
          (o) => o.message,
          'message',
          CollectionEditMessage.saveFailed,
        ),
      );
      expect(ready().work, isNull);
    });
  });

  group('cover', () {
    final photo = PickedImage(
      bytes: Uint8List.fromList([1, 2, 3]),
      mime: 'image/png',
    );

    test('a picked photo becomes the cover, its bytes cached', () async {
      picker.next = photo;

      final outcome = await controller.pickCover();
      await pumpEventQueue();

      expect(outcome, isA<CoverDone>());
      final coverId = shown().coverAttachmentId;
      expect(coverId, isNotNull);
      expect(await stored(), containsPair('cover_attachment_id', coverId));
      expect(images.state.of(coverId ?? ''), photo.bytes);
    });

    test('a cancelled pick changes nothing', () async {
      final outcome = await controller.pickCover();

      expect(outcome, isA<CoverDone>());
      expect(shown().coverAttachmentId, isNull);
      expect(ready().work, isNull);
    });

    test('nothing else starts while a pick runs', () async {
      final hold = Completer<PickedImage?>();
      picker.hold = hold;
      final pick = controller.pickCover();

      expect(await controller.pickCover(), isA<CoverRefused>());
      expect(await controller.removeCover(), isA<CoverRefused>());
      expect(
        await controller.save(title: 'X', description: ''),
        isA<SaveRefused>(),
      );
      expect(picker.pickCalls, 1);

      hold.complete(null);
      expect(await pick, isA<CoverDone>());
    });

    test('removeCover clears the cover', () async {
      picker.next = photo;
      await controller.pickCover();

      final outcome = await controller.removeCover();
      await pumpEventQueue();

      expect(outcome, isA<CoverDone>());
      expect(shown().coverAttachmentId, isNull);
      expect(await stored(), containsPair('cover_attachment_id', null));
    });
  });
}
