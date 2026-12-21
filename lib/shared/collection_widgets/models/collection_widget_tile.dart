/// What one bound home-screen widget shows.
sealed class CollectionWidgetTile {
  const CollectionWidgetTile({required this.widgetId});

  final int widgetId;
}

/// A widget bound to a live collection: its current [title], and the ✎ quick
/// input unless the collection is an imported, read-only one
/// (docs/collection_share.md).
final class LiveCollectionWidgetTile extends CollectionWidgetTile {
  const LiveCollectionWidgetTile({
    required super.widgetId,
    required this.title,
    this.quickInput = true,
  });

  final String title;
  final bool quickInput;

  /// Compared to skip publishing a plan the widgets already show.
  @override
  bool operator ==(Object other) =>
      other is LiveCollectionWidgetTile &&
      other.widgetId == widgetId &&
      other.title == title &&
      other.quickInput == quickInput;

  @override
  int get hashCode => Object.hash(widgetId, title, quickInput);
}

/// A widget whose collection was deleted: it shows "removed", and a tap picks
/// another.
final class RemovedCollectionWidgetTile extends CollectionWidgetTile {
  const RemovedCollectionWidgetTile({required super.widgetId});

  @override
  bool operator ==(Object other) =>
      other is RemovedCollectionWidgetTile && other.widgetId == widgetId;

  @override
  int get hashCode => widgetId.hashCode;
}
