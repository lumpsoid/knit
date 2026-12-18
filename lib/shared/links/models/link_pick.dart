import 'package:flutter/foundation.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/link_target.dart';
import 'package:knit/shared/links/models/linked_targets.dart';

/// What a picker session picks, and which of the listed entities it may pick.
sealed class LinkPick {
  const LinkPick();

  /// Whether [collection] is listed at all.
  bool lists(LinkTarget collection) => true;

  /// The card whose live links out the picker marks ✓ (and toggles off); null
  /// ⇒ no checks but [checked].
  String? get linkedFrom => null;

  /// The targets marked ✓ from the start, with no card's links behind them.
  LinkedTargets get checked => const LinkedTargets();

  /// Whether the collections level offers "New collection" (§4.4): link to a
  /// collection made on the fly. Only where a collection may be the target.
  bool get offersNewCollection => true;

  /// Whether the collection [id] itself may be picked.
  bool canLinkToCollection(String id);

  /// Whether the card [id] may be picked.
  bool canLinkToCard(String id);

  /// Whether the [kind] entity [id] may be picked.
  bool canLinkTo(ConnectedEntityKind kind, String id) => switch (kind) {
    ConnectedEntityKind.collection => canLinkToCollection(id),
    ConnectedEntityKind.card => canLinkToCard(id),
    ConnectedEntityKind.unknown => false,
  };
}

/// The card a link is being made from, and which targets it may link to: never
/// itself, and never its own collection (a card already belongs to it, so the
/// link would say nothing). It may still link to a sibling card. Imported
/// collections are offered: the link is the linker's own op.
@immutable
class LinkSource extends LinkPick {
  const LinkSource({required this.cardId, required this.collectionId});

  final String cardId;

  /// The source card's collection.
  final String collectionId;

  @override
  bool canLinkToCollection(String id) => id != collectionId;

  @override
  bool canLinkToCard(String id) => id != cardId;

  @override
  String? get linkedFrom => cardId;
}

/// "Link from my card…" on a card of an imported collection: pick one of
/// this identity's own cards to link *from* to [targetCardId]. Only own
/// collections are listed, and only their cards can be picked — a link's
/// source is always a card.
@immutable
class LinkFromMine extends LinkPick {
  const LinkFromMine({required this.targetCardId});

  final String targetCardId;

  @override
  bool lists(LinkTarget collection) => collection.own;

  @override
  bool get offersNewCollection => false;

  @override
  bool canLinkToCollection(String id) => false;

  @override
  bool canLinkToCard(String id) => id != targetCardId;
}

/// The "+" sheet's Connection block (§4.2): pick the collection or the card a
/// new Connection card in [collectionId] will point at. Never [collectionId]
/// itself (the [LinkSource] rule), but any card, its own siblings included:
/// the new card doesn't exist yet, so it can't be picked. Imported collections
/// are offered: the link is the linker's own op.
@immutable
class NewConnection extends LinkPick {
  const NewConnection({required this.collectionId});

  /// The collection the new card goes into.
  final String collectionId;

  @override
  bool canLinkToCollection(String id) => id != collectionId;

  @override
  bool canLinkToCard(String id) => true;
}

/// Multi-select "Link to…" (§4.2): link every selected card of
/// [collectionId] to one target. Each card follows the [LinkSource] rule on
/// its own — never to itself, never to its own collection — so a card picked
/// as the target links from the others. A target is offered while at least
/// one card may link to it. A mixed selection has no single "linked" state,
/// so the picker shows no ✓ (pairs already linked are skipped on write,
/// §6.4).
@immutable
class LinkSelection extends LinkPick {
  const LinkSelection({required this.cardIds, required this.collectionId});

  /// The selected cards, in feed order.
  final List<String> cardIds;

  /// The collection every selected card is in.
  final String collectionId;

  /// The selected cards that may link to the [kind] entity [id], in order.
  List<String> sourcesFor(ConnectedEntityKind kind, String id) => [
    for (final cardId in cardIds)
      if (LinkSource(
        cardId: cardId,
        collectionId: collectionId,
      ).canLinkTo(kind, id))
        cardId,
  ];

  @override
  bool canLinkToCollection(String id) =>
      sourcesFor(ConnectedEntityKind.collection, id).isNotEmpty;

  @override
  bool canLinkToCard(String id) =>
      sourcesFor(ConnectedEntityKind.card, id).isNotEmpty;
}

/// Search's "Linked to…" chip (§4.1): pick a collection or a card to filter
/// by. Nothing is linked, so every listed entity may be picked — imported ones
/// and their cards too — and no new collection is offered. The targets
/// already in the filter ([chosen], by kind and id) show ✓; tapping any
/// target toggles it in the filter.
@immutable
class LinkFilterPick extends LinkPick {
  const LinkFilterPick({this.chosen = const {}});

  final Set<(ConnectedEntityKind, String)> chosen;

  @override
  bool get offersNewCollection => false;

  @override
  LinkedTargets get checked => LinkedTargets.marked(chosen);

  @override
  bool canLinkToCollection(String id) => true;

  @override
  bool canLinkToCard(String id) => true;
}
