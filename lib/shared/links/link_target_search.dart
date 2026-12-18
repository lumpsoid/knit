import 'package:knit/shared/links/models/link_target.dart';
import 'package:knit/shared/links/models/card_in_collection.dart';
import 'package:knit/shared/text/folded_phrase.dart';

/// The link picker's search (§4.4): a target matches when every typed word
/// starts a word of its label, with search's folding (case, accents). Kept in
/// list order; cards are capped at [maxCards].
abstract final class LinkTargetSearch {
  static const int maxCards = 30;

  static bool matches(FoldedPhrase query, String label) {
    if (query.isEmpty) return false;
    final words = FoldedPhrase.parse(label).terms;
    return query.terms.every((t) => words.any((w) => w.startsWith(t)));
  }

  static List<LinkTarget> collections(String typed, List<LinkTarget> all) {
    final query = FoldedPhrase.parse(typed);
    return [
      for (final c in all)
        if (matches(query, c.label)) c,
    ];
  }

  static List<CardInCollection> cards(
    String typed,
    List<CardInCollection> all,
  ) {
    final query = FoldedPhrase.parse(typed);
    return [
      for (final c in all)
        if (matches(query, c.card.label)) c,
    ].take(maxCards).toList();
  }
}
