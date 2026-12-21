import 'package:knit/features/search/models/search_hit.dart';
import 'package:knit/features/search/models/search_scope.dart';

/// Where a tapped hit leads (§4.2). A search opened from a collection
/// ([origin]) returns to that page for a hit inside it (revealing the card,
/// if any) instead of stacking a second page of the same collection; every
/// other hit opens its collection anew.
sealed class SearchDestination {
  const SearchDestination();

  static SearchDestination of(SearchHit hit, {SearchScope? origin}) =>
      origin != null && hit.collectionId == origin.collectionId
      ? ReturnToOrigin(hit.focusCardId)
      : OpenCollection(hit.collectionId, focusCardId: hit.focusCardId);
}

/// Pop back to the collection the search was opened from, revealing
/// [focusCardId] (null for the collection's own hit: nothing to reveal).
final class ReturnToOrigin extends SearchDestination {
  const ReturnToOrigin(this.focusCardId);

  final String? focusCardId;
}

/// Open [collectionId], revealing [focusCardId] (null for a collection hit).
final class OpenCollection extends SearchDestination {
  const OpenCollection(this.collectionId, {this.focusCardId});

  final String collectionId;
  final String? focusCardId;
}
