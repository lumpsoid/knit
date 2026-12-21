/// A placed home-screen widget and the collection it is bound to: null until
/// one is picked.
final class CollectionWidgetBinding {
  const CollectionWidgetBinding({required this.widgetId, this.collectionId});

  final int widgetId;
  final String? collectionId;
}
