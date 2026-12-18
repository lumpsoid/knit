import 'package:knit/shared/collections/models/collection_title.dart';
import 'package:knit/shared/text/folded_phrase.dart';

/// Spots an existing collection that a title being typed for a new one looks
/// like, so creating fast doesn't scatter duplicates. Matches folded (case,
/// accents): an identical title wins; otherwise every typed word must start a
/// word of the title. Below [minLength] folded characters nothing matches —
/// too short to mean anything.
abstract final class SimilarCollectionFinder {
  static const int minLength = 3;

  /// The best match in [existing] (kept in its order, so recency-first input
  /// favours the most recent of equal matches), or null.
  static CollectionTitle? find(String typed, List<CollectionTitle> existing) {
    final query = FoldedPhrase.parse(typed);
    if (query.phrase.length < minLength) return null;
    CollectionTitle? close;
    for (final candidate in existing) {
      final title = FoldedPhrase.parse(candidate.title);
      if (title.phrase == query.phrase) return candidate;
      if (close == null && _wordsStartTitle(query, title)) close = candidate;
    }
    return close;
  }

  static bool _wordsStartTitle(FoldedPhrase query, FoldedPhrase title) =>
      query.terms.every((t) => title.terms.any((w) => w.startsWith(t)));
}
