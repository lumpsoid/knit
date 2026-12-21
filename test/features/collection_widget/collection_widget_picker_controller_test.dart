import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_write_repository.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/features/collection_widget/collection_widget_message.dart';
import 'package:knit/features/collection_widget/collection_widget_picker_controller.dart';
import 'package:knit/features/collection_widget/collection_widget_picker_outcomes.dart';
import 'package:knit/features/collection_widget/collection_widget_picker_state.dart';
import 'package:knit/features/collection_widget/collection_widget_targets_repository.dart';
import 'package:knit/shared/collection_widgets/collection_widget_failure.dart';
import 'package:knit/shared/collection_widgets/collection_widgets.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/shared/collections/models/collection_title.dart';
import 'package:knit/sync/sync.dart';

import '../../fakes/fake_collection_widget_host.dart';
import '../../support/links.dart';

/// The picker over the real targets repository and [CollectionWidgets], a
/// fake host and an in-memory [SyncStore]; a failing store is an unbound
/// [AppGraph].
void main() {
  late SyncStore store;
  late FakeCollectionWidgetHost host;

  CollectionWidgetPickerController pickerOver(AppGraph graph) {
    final widgets = CollectionWidgets(
      host: host,
      graph: graph,
      collections: CollectionsRepository(
        graph: graph,
        attachments: SyncStoreAttachmentWriteRepository(
          graph: graph,
          ids: const UuidIdGenerator(),
        ),
      ),
    );
    final picker = CollectionWidgetPickerController(
      widgetId: 9,
      targets: CollectionWidgetTargetsRepository(graph: graph),
      widgets: widgets,
    );
    addTearDown(() async {
      picker.dispose();
      await widgets.close();
    });
    return picker;
  }

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    await seedCollection(store, 'a', 'Coffee');
    await seedCollection(store, 'b', 'Books');
    await seedCollection(store, 'gone', 'Gone');
    await store.delete(EntityType.collection, 'gone');
    host = FakeCollectionWidgetHost();
  });

  test('load lists the live collections and filter narrows them', () async {
    final picker = pickerOver(AppGraph()..bindStore(store));
    await picker.load();

    final ready = picker.state;
    expect(ready, isA<PickerReady>());
    expect((ready as PickerReady).targets.map((t) => t.title).toSet(), {
      'Coffee',
      'Books',
    });
    picker.filter('boo');
    expect((picker.state as PickerReady).visible.single.title, 'Books');
  });

  test('a failed load is the load-failed state', () async {
    final picker = pickerOver(AppGraph());
    await picker.load();
    expect(picker.state, isA<PickerLoadFailed>());
  });

  test('choose binds the widget to the target', () async {
    final picker = pickerOver(AppGraph()..bindStore(store));
    await picker.load();

    final outcome = await picker.choose(
      const CollectionTitle(collectionId: 'a', title: 'Coffee'),
    );

    expect(outcome, isA<WidgetBound>());
    expect(host.bound.single, (9, 'a', 'Coffee'));
    expect((picker.state as PickerReady).binding, isFalse);
  });

  test('a failed bind is BindFailed', () async {
    host.bindFailure = CollectionWidgetFailure.host;
    final picker = pickerOver(AppGraph()..bindStore(store));
    await picker.load();

    final outcome = await picker.choose(
      const CollectionTitle(collectionId: 'a', title: 'Coffee'),
    );

    expect(
      outcome,
      isA<BindFailed>().having(
        (o) => o.message,
        'message',
        CollectionWidgetMessage.bindFailed,
      ),
    );
    expect((picker.state as PickerReady).binding, isFalse);
  });

  test('choose before the collections are loaded is refused', () async {
    final picker = pickerOver(AppGraph()..bindStore(store));
    expect(
      await picker.choose(
        const CollectionTitle(collectionId: 'a', title: 'Coffee'),
      ),
      isA<BindRefused>(),
    );
    expect(host.bound, isEmpty);
  });
}
