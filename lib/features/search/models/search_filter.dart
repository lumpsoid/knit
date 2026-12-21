import 'package:knit/features/search/models/search_card_kind.dart';
import 'package:knit/features/search/models/search_document.dart';
import 'package:knit/features/search/models/search_hit_kind.dart';
import 'package:knit/features/search/models/search_link_target.dart';
import 'package:knit/features/search/models/search_result_type.dart';
import 'package:knit/features/search/models/search_scope.dart';
import 'package:knit/features/search/models/settled_filter.dart';
import 'package:knit/shared/links/models/link_pick.dart';

/// One search session's filters (§3.2/§4.1), applied to the documents before
/// they are ranked. Not persisted. The defaults admit everything: all result
/// types, no kind chip (all kinds), any settled state, archived included
/// (§3.4: search still offers archived collections).
///
/// A collection document obeys only [type], [includeArchived] and
/// [linkedTo], and is hidden while any kind chip is on (a collection has no
/// card kind).
final class SearchFilter {
  const SearchFilter({
    this.type = SearchResultType.all,
    this.kinds = const {},
    this.settled = SettledFilter.any,
    this.includeArchived = true,
    this.linkedTo = const {},
  });

  final SearchResultType type;

  /// The card kinds to keep; empty keeps every kind.
  final Set<SearchCardKind> kinds;
  final SettledFilter settled;
  final bool includeArchived;

  /// The targets a document must link out to — every one of them (AND), so
  /// two tags narrow to what carries both. Empty asks for nothing. Each
  /// document is judged on its own links: a collection's cards don't inherit
  /// the collection's.
  final Set<SearchLinkTarget> linkedTo;

  /// Whether an empty query still lists documents: with a "Linked to…"
  /// target set, search browses everything linked to it (newest first)
  /// instead of waiting for words.
  bool get browsesWithoutQuery => linkedTo.isNotEmpty;

  SearchFilter copyWith({
    SearchResultType? type,
    Set<SearchCardKind>? kinds,
    SettledFilter? settled,
    bool? includeArchived,
    Set<SearchLinkTarget>? linkedTo,
  }) => SearchFilter(
    type: type ?? this.type,
    kinds: kinds ?? this.kinds,
    settled: settled ?? this.settled,
    includeArchived: includeArchived ?? this.includeArchived,
    linkedTo: linkedTo ?? this.linkedTo,
  );

  /// This filter with [kind] turned on, or off when it already is.
  SearchFilter toggleKind(SearchCardKind kind) => copyWith(
    kinds: kinds.contains(kind) ? ({...kinds}..remove(kind)) : {...kinds, kind},
  );

  /// This filter with [target] added to [linkedTo], or removed when it
  /// already is there.
  SearchFilter toggleLinkedTo(SearchLinkTarget target) => copyWith(
    linkedTo: linkedTo.contains(target)
        ? ({...linkedTo}..remove(target))
        : {...linkedTo, target},
  );

  /// What the link picker opens with: the chosen targets checked, a tap
  /// toggling one.
  LinkFilterPick get linkPick =>
      LinkFilterPick(chosen: {for (final t in linkedTo) (t.kind, t.id)});

  /// This filter with each collection target labelled by its title in
  /// [titles] (by collection id); a target not in it keeps its label.
  SearchFilter withCollectionTitles(Map<String, String> titles) => copyWith(
    linkedTo: {
      for (final t in linkedTo)
        switch (titles[t.id]) {
          final title? when t.isCollection => t.withLabel(title),
          _ => t,
        },
    },
  );

  bool admits(SearchDocument doc) {
    if (!includeArchived && doc.archived) return false;
    if (!linkedTo.every((t) => doc.linksOut.contains(t.id))) return false;
    switch (doc.kind) {
      case SearchHitKind.collection:
        return type != SearchResultType.cards && kinds.isEmpty;
      case SearchHitKind.card:
        if (type == SearchResultType.collections) return false;
        if (kinds.isNotEmpty &&
            !kinds.contains(SearchCardKind.fromTag(doc.cardKind))) {
          return false;
        }
        return switch (settled) {
          SettledFilter.any => true,
          SettledFilter.live => !doc.settled,
          SettledFilter.settled => doc.settled,
        };
    }
  }

  /// The [documents] this filter — and [scope], when the search is narrowed
  /// to one collection — keeps, in their order.
  List<SearchDocument> narrow(
    List<SearchDocument> documents, {
    SearchScope? scope,
  }) => [
    for (final d in documents)
      if ((scope == null || scope.admits(d)) && admits(d)) d,
  ];
}
