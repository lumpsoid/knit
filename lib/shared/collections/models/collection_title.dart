/// An existing collection by its title: a row of a collection picker, or what
/// a new title is checked against.
final class CollectionTitle {
  const CollectionTitle({required this.collectionId, required this.title});

  final String collectionId;
  final String title;

  /// Whether a picker filtered by the typed [query] keeps this row: the title
  /// contains it, ignoring case. A blank query keeps every row.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    return q.isEmpty || title.toLowerCase().contains(q);
  }
}
