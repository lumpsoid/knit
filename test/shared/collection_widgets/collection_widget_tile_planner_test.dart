import 'package:flutter_test/flutter_test.dart';
import 'package:knit/shared/collection_widgets/collection_widget_tile_planner.dart';
import 'package:knit/shared/collection_widgets/models/bound_collection.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_binding.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_tile.dart';

void main() {
  const bindings = [
    CollectionWidgetBinding(widgetId: 1, collectionId: 'a'),
    CollectionWidgetBinding(widgetId: 2, collectionId: 'gone'),
    CollectionWidgetBinding(widgetId: 3),
    CollectionWidgetBinding(widgetId: 4, collectionId: 'a'),
    CollectionWidgetBinding(widgetId: 5, collectionId: 'theirs'),
  ];

  test('boundIds collects each bound collection once', () {
    expect(CollectionWidgetTilePlanner.boundIds(bindings), {
      'a',
      'gone',
      'theirs',
    });
  });

  test('live collections show their title, deleted ones the removed state, '
      'unbound widgets are left alone, read-only ones get no quick input', () {
    expect(
      CollectionWidgetTilePlanner.plan(bindings, const {
        'a': BoundCollection(title: 'Coffee', canAddCards: true),
        'theirs': BoundCollection(title: 'Kyoto', canAddCards: false),
      }),
      const [
        LiveCollectionWidgetTile(widgetId: 1, title: 'Coffee'),
        RemovedCollectionWidgetTile(widgetId: 2),
        LiveCollectionWidgetTile(widgetId: 4, title: 'Coffee'),
        LiveCollectionWidgetTile(
          widgetId: 5,
          title: 'Kyoto',
          quickInput: false,
        ),
      ],
    );
  });
}
