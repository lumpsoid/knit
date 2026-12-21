import 'package:knit/shared/collection_widgets/models/bound_collection.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_binding.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_tile.dart';

/// Decides what each placed widget shows, pure. A widget bound to a live
/// collection shows its current title; one bound to a deleted collection shows
/// the removed state (tap to reconfigure); an unbound widget is left alone
/// (it already asks to pick a collection).
abstract final class CollectionWidgetTilePlanner {
  /// The collection ids [bindings] point at: what to look up.
  static Set<String> boundIds(List<CollectionWidgetBinding> bindings) => {
    for (final b in bindings) ?b.collectionId,
  };

  /// One tile per bound widget, given the [live] collections by id; an id
  /// missing from [live] was deleted.
  static List<CollectionWidgetTile> plan(
    List<CollectionWidgetBinding> bindings,
    Map<String, BoundCollection> live,
  ) => [
    for (final b in bindings)
      if (b.collectionId case final id?)
        switch (live[id]) {
          final collection? => LiveCollectionWidgetTile(
            widgetId: b.widgetId,
            title: collection.title,
            quickInput: collection.canAddCards,
          ),
          null => RemovedCollectionWidgetTile(widgetId: b.widgetId),
        },
  ];
}
