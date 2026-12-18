import 'package:knit/core/recents/domain/recent_targets.dart';
import 'package:knit/shared/links/link_target_search.dart';
import 'package:knit/shared/links/models/card_in_collection.dart';
import 'package:knit/shared/links/models/link_pick.dart';
import 'package:knit/shared/links/models/link_picker_choice.dart';
import 'package:knit/shared/links/models/link_target.dart';
import 'package:knit/shared/links/models/linked_targets.dart';

/// One link picker session (§4.4): what it picks ([source]), the collections
/// level, the targets already linked (the ✓ marks), each drilled
/// collection's cards, and the typed search. Each level is null while it
/// loads.
final class LinkPickerState {
  const LinkPickerState._({
    required this.source,
    required List<LinkTarget>? collections,
    required RecentTargets recents,
    required LinkedTargets linked,
    required Map<String, List<LinkTarget>> cards,
    required this.query,
    required List<CardInCollection>? allCards,
  }) : _collections = collections,
       _recents = recents,
       _linked = linked,
       _cards = cards,
       _allCards = allCards;

  /// A fresh session for [source]: nothing loaded yet.
  const LinkPickerState.start(LinkPick source)
    : this._(
        source: source,
        collections: null,
        recents: const RecentTargets(),
        linked: const LinkedTargets(),
        cards: const {},
        query: '',
        allCards: null,
      );

  /// What the session picks.
  final LinkPick source;

  final List<LinkTarget>? _collections;
  final RecentTargets _recents;
  final LinkedTargets _linked;
  final Map<String, List<LinkTarget>> _cards;
  final List<CardInCollection>? _allCards;

  /// The search typed in the picker; blank ⇒ the two levels show.
  final String query;

  /// The device's collections the [source] lists; null while loading.
  List<LinkTarget>? get collections {
    final collections = _collections;
    if (collections == null) return null;
    return [
      for (final c in collections)
        if (source.lists(c)) c,
    ];
  }

  /// The "Recent" row: up to three collections recently linked to that the
  /// [source] may link to right now (never the card's own collection), most
  /// recent first. Empty ⇒ no row.
  List<LinkTarget> get recentCollections {
    final listed = collections;
    if (listed == null) return const [];
    return _recents.among([
      for (final c in listed)
        if (canLinkToCollection(c.id)) c,
    ], (c) => c.id);
  }

  /// The collections the [source] may link to itself: the "New collection"
  /// line's similar-title offers.
  List<LinkTarget> get linkableCollections => [
    for (final c in collections ?? const <LinkTarget>[])
      if (canLinkToCollection(c.id)) c,
  ];

  /// The collection [id] among the loaded ones, or null.
  LinkTarget? collection(String id) {
    for (final c in _collections ?? const <LinkTarget>[]) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Whether [collectionId]'s cards have loaded.
  bool hasCardsOf(String collectionId) => _cards.containsKey(collectionId);

  /// The cards of [collectionId] the [source] may link to; null while loading.
  List<LinkTarget>? cardsIn(String collectionId) {
    final cards = _cards[collectionId];
    if (cards == null) return null;
    return [
      for (final card in cards)
        if (source.canLinkToCard(card.id)) card,
    ];
  }

  bool get searching => query.trim().isNotEmpty;

  /// Whether every card has loaded for the search.
  bool get hasAllCards => _allCards != null;

  /// The [collections] the search matches.
  List<LinkTarget> get matchingCollections =>
      LinkTargetSearch.collections(query, collections ?? const []);

  /// The cards the search matches that the [source] may link to; null while
  /// they load.
  List<CardInCollection>? get matchingCards {
    final all = _allCards;
    if (all == null) return null;
    final listed = {for (final c in collections ?? const []) c.id};
    return LinkTargetSearch.cards(query, [
      for (final c in all)
        if (listed.contains(c.collectionId) && source.canLinkToCard(c.card.id))
          c,
    ]);
  }

  /// Whether the source card already links to [target]: its ✓ (§4.4).
  bool isLinked(LinkTarget target) => _linked.has(target);

  /// What tapping [target] means: unlink a ✓ one, link any other.
  LinkPickerChoice choose(LinkTarget target) => _linked.toggle(target);

  /// Whether the [source] may link to the collection [id] itself.
  bool canLinkToCollection(String id) => source.canLinkToCollection(id);

  LinkPickerState withCollections(
    List<LinkTarget> collections, {
    required RecentTargets recents,
    required LinkedTargets linked,
  }) => _copy(collections: collections, recents: recents, linked: linked);

  LinkPickerState withCards(String collectionId, List<LinkTarget> cards) =>
      _copy(cards: {..._cards, collectionId: cards});

  LinkPickerState withQuery(String query) => _copy(query: query);

  LinkPickerState withAllCards(List<CardInCollection> cards) =>
      _copy(allCards: cards);

  LinkPickerState _copy({
    List<LinkTarget>? collections,
    RecentTargets? recents,
    LinkedTargets? linked,
    Map<String, List<LinkTarget>>? cards,
    String? query,
    List<CardInCollection>? allCards,
  }) => LinkPickerState._(
    source: source,
    collections: collections ?? _collections,
    recents: recents ?? _recents,
    linked: linked ?? _linked,
    cards: cards ?? _cards,
    query: query ?? this.query,
    allCards: allCards ?? _allCards,
  );
}
