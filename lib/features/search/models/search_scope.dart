import 'package:knit/features/search/models/search_document.dart';
import 'package:knit/features/search/models/search_hit_kind.dart';

/// The collection a search is narrowed to (§4.2: search opened from a
/// collection's ⋮ menu): only its cards are searched, never collection hits.
final class SearchScope {
  const SearchScope({required this.collectionId, this.title = ''});

  final String collectionId;

  /// Shown on the "In: <title>" chip; empty until the header is read.
  final String title;

  SearchScope withTitle(String title) =>
      SearchScope(collectionId: collectionId, title: title);

  bool admits(SearchDocument doc) =>
      doc.kind == SearchHitKind.card && doc.collectionId == collectionId;
}
