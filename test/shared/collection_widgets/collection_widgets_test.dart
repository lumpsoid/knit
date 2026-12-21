import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_write_repository.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/shared/collection_widgets/collection_widgets.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_binding.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_request.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_tap.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_tile.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/sync/sync.dart';

import '../../fakes/fake_collection_widget_host.dart';
import '../../support/links.dart';

/// [CollectionWidgets] over a fake host and a real in-memory [SyncStore].
void main() {
  late SyncStore store;
  late FakeCollectionWidgetHost host;
  late CollectionsRepository collections;
  late CollectionWidgets widgets;

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    await seedCollection(store, 'a', 'Coffee');
    await seedCollection(store, 'b', 'Books');
    final graph = AppGraph()..bindStore(store);
    collections = CollectionsRepository(
      graph: graph,
      attachments: SyncStoreAttachmentWriteRepository(
        graph: graph,
        ids: const UuidIdGenerator(),
      ),
    );
    host = FakeCollectionWidgetHost(
      placed: [
        const CollectionWidgetBinding(widgetId: 1, collectionId: 'a'),
        const CollectionWidgetBinding(widgetId: 2, collectionId: 'b'),
      ],
    );
    widgets = CollectionWidgets(
      host: host,
      graph: graph,
      collections: collections,
    );
  });

  tearDown(() => widgets.close());

  group('requests', () {
    test('the launch request is pending after start; take hands it out '
        'once', () async {
      host.launch = const OpenCollectionRequest('a');
      await widgets.start();

      expect(
        widgets.take(),
        isA<OpenCollectionRequest>().having(
          (r) => r.collectionId,
          'collectionId',
          'a',
        ),
      );
      expect(widgets.take(), isNull);
    });

    test('a warm request replaces one nobody took; watch shows each', () async {
      await widgets.start();
      final seen = <CollectionWidgetRequest?>[];
      final watching = widgets.watch().listen(seen.add);

      host.tap(const OpenCollectionRequest('a'));
      host.tap(const ConfigureWidgetRequest(7));
      await pumpEventQueue();

      expect(seen, hasLength(3));
      expect(seen.first, isNull);
      expect(
        widgets.take(),
        isA<ConfigureWidgetRequest>().having((r) => r.widgetId, 'id', 7),
      );
      await pumpEventQueue();
      expect(seen.last, isNull);
      await watching.cancel();
    });
  });

  group('tiles', () {
    test('nothing is drawn until someone keeps the tiles current', () async {
      await widgets.start();
      await pumpEventQueue();
      expect(host.published, isEmpty);
    });

    test('keepTilesCurrent draws the current tiles once', () async {
      final keeping = widgets.keepTilesCurrent();
      await pumpEventQueue();
      keeping.stop();

      expect(host.published.single, const [
        LiveCollectionWidgetTile(widgetId: 1, title: 'Coffee'),
        LiveCollectionWidgetTile(widgetId: 2, title: 'Books'),
      ]);
    });

    test('a rename redraws; an unchanged plan is not re-sent', () async {
      final keeping = widgets.keepTilesCurrent();
      await pumpEventQueue();

      await collections.saveDetails('a', title: 'Espresso');
      await pumpEventQueue();
      await keeping.refresh();
      keeping.stop();

      expect(host.published, hasLength(2));
      expect(
        host.published.last.first,
        const LiveCollectionWidgetTile(widgetId: 1, title: 'Espresso'),
      );
    });

    test('a deleted collection shows the removed state on refresh', () async {
      final keeping = widgets.keepTilesCurrent();
      await pumpEventQueue();

      await store.delete(EntityType.collection, 'b');
      await keeping.refresh();
      keeping.stop();

      expect(
        host.published.last.last,
        const RemovedCollectionWidgetTile(widgetId: 2),
      );
    });

    test(
      'refreshes asked for while one runs fold into one follow-up',
      () async {
        final keeping = widgets.keepTilesCurrent();
        await pumpEventQueue();
        host.bindingReads = 0;

        await Future.wait([
          keeping.refresh(),
          keeping.refresh(),
          keeping.refresh(),
        ]);
        keeping.stop();

        expect(host.bindingReads, 2);
      },
    );

    test('stop ends following header changes', () async {
      final keeping = widgets.keepTilesCurrent();
      await pumpEventQueue();
      keeping.stop();

      await collections.saveDetails('a', title: 'Espresso');
      await pumpEventQueue();

      expect(host.published, hasLength(1));
    });
  });

  group('resolve', () {
    test('configure picks a collection for the widget', () async {
      expect(
        await widgets.resolve(const ConfigureWidgetRequest(4)),
        isA<ChooseWidgetCollection>().having((t) => t.widgetId, 'id', 4),
      );
    });

    test('a live collection opens, with quick input for ✎', () async {
      expect(
        await widgets.resolve(const OpenCollectionRequest('a')),
        isA<OpenBoundCollection>()
            .having((t) => t.collectionId, 'collectionId', 'a')
            .having((t) => t.quickInput, 'quickInput', false),
      );
      expect(
        await widgets.resolve(const QuickInputRequest('a')),
        isA<OpenBoundCollection>().having(
          (t) => t.quickInput,
          'quickInput',
          true,
        ),
      );
    });

    test('a gone collection is removed and redraws the tiles', () async {
      await store.delete(EntityType.collection, 'b');

      expect(
        await widgets.resolve(const OpenCollectionRequest('b')),
        isA<BoundCollectionRemoved>(),
      );
      await pumpEventQueue();

      expect(
        host.published.single.last,
        const RemovedCollectionWidgetTile(widgetId: 2),
      );
    });
  });

  test('bind goes through the host', () async {
    await widgets.bind(9, collectionId: 'a', title: 'Coffee');
    expect(host.bound.single, (9, 'a', 'Coffee'));
  });
}
