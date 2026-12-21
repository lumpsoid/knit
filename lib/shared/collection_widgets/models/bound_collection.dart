/// A live collection a widget is bound to, as its tile needs it.
final class BoundCollection {
  const BoundCollection({required this.title, required this.canAddCards});

  final String title;

  /// False for an imported, read-only collection: no quick input there.
  final bool canAddCards;
}
