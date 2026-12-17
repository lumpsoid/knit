import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/domain/picked_image.dart';
import 'package:knit/core/attachments/infra/in_memory_attachment_blob_store.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_write_repository.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/collections/collections_failure.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/shared/collections/models/collection_details.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// The repository over an in-memory [SyncStore]: it reads its own headers,
/// and every header write reaches its watchers.
void main() {
  late SyncStore store;
  late AppGraph graph;
  late SyncStoreAttachmentWriteRepository attachments;
  late CollectionsRepository collections;

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    graph = AppGraph()
      ..bindStore(store)
      ..bindBlobStore(InMemoryAttachmentBlobStore());
    attachments = SyncStoreAttachmentWriteRepository(
      graph: graph,
      ids: const UuidIdGenerator(),
    );
    collections = CollectionsRepository(
      graph: graph,
      attachments: attachments,
      logger: Logger('test'),
    );
    await store.create(EntityType.collection, 'coffee', {
      'title': 'Coffee',
      'description': 'Beans',
    });
  });

  Future<String> storeImage(int seed) async {
    final created = await attachments.createFromPicked(
      PickedImage(bytes: Uint8List.fromList([seed, 1, 2]), mime: 'image/png'),
    );
    return created.getOrThrow();
  }

  Future<bool> isDeleted(String attachmentId) async =>
      (await store.get(EntityType.attachment, attachmentId))?.deleted ?? true;

  /// The next set [watchAll] emits after [act].
  Future<Map<String, CollectionDetails>> nextAfter(
    Future<void> Function() act,
  ) async {
    final events = <Map<String, CollectionDetails>>[];
    final watching = collections.watchAll().listen(events.add);
    await pumpEventQueue();
    events.clear();
    await act();
    await pumpEventQueue();
    await watching.cancel();
    return events.single;
  }

  group('watch', () {
    test('reads every live collection on the first watch', () async {
      await store.create(EntityType.collection, 'gone', {'title': 'Gone'});
      await store.delete(EntityType.collection, 'gone');

      final all = await collections.watchAll().first;

      expect(all.keys, ['coffee']);
      expect(all['coffee']?.title, 'Coffee');
      expect(all['coffee']?.description, 'Beans');
    });

    test('watch of an unknown collection emits null', () async {
      expect(await collections.watch('nope').first, isNull);
    });

    test('an unbound store emits a storage error', () async {
      final unbound = CollectionsRepository(
        graph: AppGraph(),
        attachments: attachments,
        logger: Logger('test'),
      );
      await expectLater(
        unbound.watchAll().first,
        throwsA(CollectionsFailure.storage),
      );
    });

    test('refresh picks up a collection made elsewhere', () async {
      await collections.watchAll().first;

      final all = await nextAfter(() async {
        await store.create(EntityType.collection, 'tea', {'title': 'Tea'});
        await collections.refresh();
      });

      expect(all.keys, unorderedEquals(['coffee', 'tea']));
    });

    test('refreshCollection drops a deleted collection', () async {
      await collections.watchAll().first;

      final all = await nextAfter(() async {
        await store.delete(EntityType.collection, 'coffee');
        await collections.refreshCollection('coffee');
      });

      expect(all, isEmpty);
    });
  });

  group('saveDetails', () {
    test('watchers see the new title and description', () async {
      await collections.watchAll().first;

      late Result<void, CollectionsFailure> result;
      final all = await nextAfter(() async {
        result = await collections.saveDetails('coffee', title: 'Ristretto');
      });

      expect(result, isA<Ok<void, CollectionsFailure>>());
      expect(all['coffee']?.title, 'Ristretto');
      expect(all['coffee']?.description, isNull);
    });

    test('a failed write is a storage failure', () async {
      final result = await collections.saveDetails('nope', title: 'X');
      expect(result, isA<Err<void, CollectionsFailure>>());
    });
  });

  group('cover', () {
    test('setCover shows the new cover and deletes the replaced one', () async {
      final first = await storeImage(1);
      final second = await storeImage(2);
      await collections.setCover('coffee', first);

      await collections.setCover('coffee', second);

      final header = await collections.watch('coffee').first;
      expect(header?.coverAttachmentId, second);
      expect(await isDeleted(first), isTrue);
      expect(await isDeleted(second), isFalse);
    });

    test('setting the same cover again deletes nothing', () async {
      final image = await storeImage(1);
      await collections.setCover('coffee', image);

      await collections.setCover('coffee', image);

      expect(await isDeleted(image), isFalse);
    });

    test('removeCover clears the cover and deletes the image', () async {
      final image = await storeImage(1);
      await collections.setCover('coffee', image);

      final result = await collections.removeCover('coffee');

      expect(result, isA<Ok<void, CollectionsFailure>>());
      final header = await collections.watch('coffee').first;
      expect(header?.coverAttachmentId, isNull);
      expect(await isDeleted(image), isTrue);
    });
  });
}
