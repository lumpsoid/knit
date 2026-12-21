import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/attachments.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/features/share_capture/share_capture_controller.dart';
import 'package:knit/features/share_capture/share_capture_message.dart';
import 'package:knit/features/share_capture/share_capture_outcomes.dart';
import 'package:knit/features/share_capture/share_capture_repository.dart';
import 'package:knit/features/share_capture/share_capture_state.dart';
import 'package:knit/shared/collections/models/collection_title.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';
import 'package:knit/sync/sync.dart';

import '../../support/links.dart';

/// The capture controller over the real [ShareCaptureRepository] and an
/// in-memory [SyncStore]; a failing store is an unbound [AppGraph].
void main() {
  const items = <SharedItem>[
    SharedText('https://example.com'),
    SharedFile(path: '/c/p.jpg', mime: 'image/jpeg', name: 'p.jpg'),
  ];

  late SyncStore store;
  late AppGraph graph;
  late Map<String, Uint8List> files;

  ShareCaptureRepository repositoryOver(
    AppGraph graph, {
    Future<Uint8List> Function(String path)? readBytes,
  }) {
    const ids = UuidIdGenerator();
    return ShareCaptureRepository(
      graph: graph,
      ids: ids,
      attachments: SyncStoreAttachmentWriteRepository(graph: graph, ids: ids),
      readBytes:
          readBytes ??
          (path) async => files[path] ?? (throw StateError('no $path')),
    );
  }

  ShareCaptureController controllerOver(
    ShareCaptureRepository repository, {
    List<SharedItem> shared = items,
  }) {
    final controller = ShareCaptureController(
      items: shared,
      repository: repository,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  List<CollectionTitle> targetsOf(ShareCaptureController controller) =>
      switch (controller.state) {
        ShareCaptureReady(:final targets) => targets,
        final other => throw StateError('not ready: $other'),
      };

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    graph = AppGraph()
      ..bindStore(store)
      ..bindBlobStore(InMemoryAttachmentBlobStore());
    files = {
      '/c/p.jpg': Uint8List.fromList([1, 2, 3]),
    };
    await seedCollection(store, 'c1', 'Coffee');
    await seedCollection(store, 'c2', 'Travel plans');
  });

  test('load lists the targets, filter narrows them', () async {
    final controller = controllerOver(repositoryOver(graph));
    await controller.load();
    expect(targetsOf(controller), hasLength(2));

    controller.filter('TRAVEL');
    final state = controller.state;
    expect(state, isA<ShareCaptureReady>());
    expect((state as ShareCaptureReady).visible.map((t) => t.collectionId), [
      'c2',
    ]);
  });

  test('a failed load is the load-failed state', () async {
    final controller = controllerOver(repositoryOver(AppGraph()));
    await controller.load();
    expect(controller.state, isA<ShareCaptureLoadFailed>());
  });

  test('saveTo appends the planned cards after the tail', () async {
    await seedCard(store, 'k1', 'c1', 'old', 'a3');
    final controller = controllerOver(repositoryOver(graph));
    await controller.load();
    final coffee = targetsOf(
      controller,
    ).firstWhere((t) => t.collectionId == 'c1');

    final outcome = await controller.saveTo(coffee);

    expect(
      outcome,
      isA<SharedItemsSaved>()
          .having((o) => o.collectionId, 'collectionId', 'c1')
          .having((o) => o.title, 'title', 'Coffee')
          .having((o) => o.cardCount, 'cardCount', 2),
    );
    final feed = await store.feed('c1');
    expect(feed.map((c) => c.content['kind']), ['text', 'link', 'image']);
    expect(feed[1].position?.compareTo('a3'), greaterThan(0));
    expect((controller.state as ShareCaptureReady).saving, isFalse);
  });

  test('saveToNew trims the title and starts the feed at a0', () async {
    final controller = controllerOver(repositoryOver(graph));
    await controller.load();

    final outcome = await controller.saveToNew('  Inbox  ');

    expect(outcome, isA<SharedItemsSaved>());
    final saved = outcome as SharedItemsSaved;
    expect(saved.title, 'Inbox');
    final created = await store.get(EntityType.collection, saved.collectionId);
    expect(created?.content['title'], 'Inbox');
    final feed = await store.feed(saved.collectionId);
    expect(feed.first.position, 'a0');
  });

  test('a blank new title is refused and creates nothing', () async {
    final controller = controllerOver(repositoryOver(graph));
    await controller.load();

    expect(await controller.saveToNew('   '), isA<SaveRefused>());
    expect(await store.homeTimeline(), hasLength(2));
  });

  test('a failed write is SaveFailed and ends the save', () async {
    files.clear();
    final controller = controllerOver(repositoryOver(graph));
    await controller.load();

    final outcome = await controller.saveTo(targetsOf(controller).first);

    expect(
      outcome,
      isA<SaveFailed>().having(
        (o) => o.message,
        'message',
        ShareCaptureMessage.saveFailed,
      ),
    );
    expect((controller.state as ShareCaptureReady).saving, isFalse);
  });

  test('a second save while one runs is refused', () async {
    final release = Completer<Uint8List>();
    final controller = controllerOver(
      repositoryOver(graph, readBytes: (_) => release.future),
    );
    await controller.load();
    final targets = targetsOf(controller);

    final first = controller.saveTo(targets.first);
    final second = await controller.saveTo(targets.last);
    release.complete(Uint8List.fromList([1]));

    expect(second, isA<SaveRefused>());
    expect(await first, isA<SharedItemsSaved>());
    expect(await store.feed(targets.last.collectionId), isEmpty);
  });
}
