import 'package:knit/features/search/models/search_hit_kind.dart';
import 'package:knit/features/search/models/search_text.dart';

/// One searchable entity (a live collection or a live card) flattened to its
/// searchable texts (§3.2). [collectionId]/[collectionTitle] name the
/// collection the hit opens (for a collection document, itself).
final class SearchDocument {
  const SearchDocument({
    required this.kind,
    required this.id,
    required this.collectionId,
    required this.collectionTitle,
    required this.texts,
    required this.updatedAtMs,
    this.cardKind,
    this.settled = false,
    this.archived = false,
    this.linksOut = const {},
  });

  final SearchHitKind kind;
  final String id;
  final String collectionId;
  final String collectionTitle;
  final List<SearchText> texts;

  /// Last-write wall-clock (ms): the final ranking tie-break (newest first).
  final int updatedAtMs;

  /// The card's `kind` tag (text · image · audio · file · link), for its icon.
  /// Null for a collection.
  final String? cardKind;

  /// Whether the card is settled (§3.3). Always false for a collection.
  final bool settled;

  /// Whether the collection the hit opens is archived (§3.4). Archived
  /// collections stay searchable; the row just says so.
  final bool archived;

  /// The ids of the collections and cards this entity has a live link out to
  /// (§6.4): what the "Linked to…" filter matches on.
  final Set<String> linksOut;
}
