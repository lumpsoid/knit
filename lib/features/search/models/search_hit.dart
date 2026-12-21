import 'package:knit/features/search/models/match_range.dart';
import 'package:knit/features/search/models/search_field.dart';
import 'package:knit/features/search/models/search_hit_kind.dart';

/// One ranked search result: the document it points at, the field that
/// matched best, and a [snippet] of that field's text with the matched
/// [ranges].
final class SearchHit {
  const SearchHit({
    required this.kind,
    required this.id,
    required this.collectionId,
    required this.collectionTitle,
    required this.field,
    required this.snippet,
    required this.ranges,
    this.cardKind,
    this.archived = false,
  });

  final SearchHitKind kind;
  final String id;
  final String collectionId;
  final String collectionTitle;
  final SearchField field;
  final String snippet;
  final List<MatchRange> ranges;
  final String? cardKind;
  final bool archived;

  /// The card to reveal when this hit opens its collection; null for a
  /// collection hit (it opens the feed at its normal position).
  String? get focusCardId => kind == SearchHitKind.card ? id : null;
}
