/// What a tapped home-screen widget leads to, once its collection is checked.
sealed class CollectionWidgetTap {
  const CollectionWidgetTap();
}

/// Open the live collection the widget is bound to; [quickInput] for the
/// tile's ✎ button (the composer focused, back home once a card is sent).
final class OpenBoundCollection extends CollectionWidgetTap {
  const OpenBoundCollection(this.collectionId, {required this.quickInput});

  final String collectionId;
  final bool quickInput;
}

/// The widget's collection is gone (or could not be read): its tile now shows
/// "removed", and a tap there picks another.
final class BoundCollectionRemoved extends CollectionWidgetTap {
  const BoundCollectionRemoved();
}

/// Pick the collection for widget [widgetId]: it was just placed, the launcher
/// reconfigures it, or it is unbound or orphaned.
final class ChooseWidgetCollection extends CollectionWidgetTap {
  const ChooseWidgetCollection(this.widgetId);

  final int widgetId;
}
