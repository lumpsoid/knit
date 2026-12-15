/// View-models for the Connections view (§4.4). Primitives only — never a
/// `Snapshot` or other sync-core type (widgets.md §1) — so the presentation
/// layer and shared widgets never reach into the merge core.
library;

import 'package:flutter/foundation.dart';

/// The kind of entity a connection touches (spec §4.4). Presentation-level
/// mirror of the sync-core `EntityType`, kept primitive so the UI never imports
/// the merge core. Only collections and cards participate as link endpoints in
/// the MVP; an unknown tag (a newer peer's endpoint kind) degrades rather than
/// throwing, exactly like a card `kind`.
enum ConnectedEntityKind {
  collection,
  card,
  unknown;

  /// The stored `*_type` tag on a link (spec §7.4 — the sync-core enum name).
  String get tag => this == ConnectedEntityKind.unknown ? 'collection' : name;

  static ConnectedEntityKind fromTag(String? tag) => switch (tag) {
    'collection' => ConnectedEntityKind.collection,
    'card' => ConnectedEntityKind.card,
    _ => ConnectedEntityKind.unknown,
  };
}

/// Which way a link points relative to the focused entity (spec §4.4):
/// [outgoing] = a link this entity is the source of (links-out); [incoming] =
/// a link this entity is the target of (linked-from / backlink, §8.6.2).
enum ConnectionDirection { outgoing, incoming }

/// What a row (or the focus header) shows of a live endpoint (§4.4): a card's
/// excerpt and where it lives, or a collection's cover and size. Only a live
/// endpoint has one — a broken item carries none — so a preview never has to
/// say "missing".
sealed class EndpointPreview {
  const EndpointPreview({this.importedFrom});

  /// The `nickname#fingerprint` of the endpoint's collection's creator when
  /// that collection is someone else's (imported, read-only); null when own.
  final String? importedFrom;

  /// The one-line name of the endpoint: a collection's title, or a card's text
  /// (falling back to a kind-based summary).
  String get label;

  /// The image a row or the focus header shows for the endpoint: a card's
  /// first image, or a collection's cover; null when it has none.
  String? get thumbnailId;
}

/// A live card endpoint.
class CardEndpointPreview extends EndpointPreview {
  const CardEndpointPreview({
    required this.text,
    required this.collectionId,
    required this.collectionTitle,
    this.imageId,
    this.settled = false,
    super.importedFrom,
  });

  /// The card's text, trimmed; a kind-based summary when it has none.
  final String text;

  /// The collection that holds the card, and its title.
  final String collectionId;
  final String collectionTitle;

  /// The card's first image attachment (image cards only); null otherwise.
  final String? imageId;

  /// The card is settled (§3.3).
  final bool settled;

  @override
  String get label => text;

  @override
  String? get thumbnailId => imageId;
}

/// A live collection endpoint.
class CollectionEndpointPreview extends EndpointPreview {
  const CollectionEndpointPreview({
    required this.title,
    required this.cardCount,
    this.coverId,
    this.archived = false,
    super.importedFrom,
  });

  final String title;

  /// Live card count.
  final int cardCount;

  /// The cover image attachment; null when unset.
  final String? coverId;

  /// The collection is archived (§3.4).
  final bool archived;

  @override
  String get label => title;

  @override
  String? get thumbnailId => coverId;
}

/// Where to open an endpoint so it can be seen inside its collection (§4.2):
/// the collection, and the card to scroll to and highlight for a card endpoint.
@immutable
class CollectionOpening {
  const CollectionOpening({required this.collectionId, this.focusCardId});

  final String collectionId;
  final String? focusCardId;

  /// The opening of the live endpoint [id] described by [preview].
  static CollectionOpening of(String id, EndpointPreview preview) =>
      switch (preview) {
        CollectionEndpointPreview() => CollectionOpening(collectionId: id),
        CardEndpointPreview(:final collectionId) => CollectionOpening(
          collectionId: collectionId,
          focusCardId: id,
        ),
      };

  @override
  bool operator ==(Object other) =>
      other is CollectionOpening &&
      other.collectionId == collectionId &&
      other.focusCardId == focusCardId;

  @override
  int get hashCode => Object.hash(collectionId, focusCardId);
}

/// One connection in the §4.4 view: the *other* endpoint of a link touching the
/// focused entity, plus its liveness. A broken connection ([preview] null)
/// drives the §8.6.1 chip — it is always shown (never hidden) and is not
/// tappable-to-jump; it offers clear instead. The link itself is never
/// auto-deleted (§8.6.1).
class ConnectionItem {
  const ConnectionItem({
    required this.linkId,
    required this.direction,
    required this.otherKind,
    required this.otherId,
    this.preview,
    this.linkCount = 0,
    this.ownSource = false,
  });

  /// The `link` entity id — the handle the "clear" action removes.
  final String linkId;
  final ConnectionDirection direction;

  /// The endpoint at the *far* end of the link (the one a jump navigates to).
  final ConnectedEntityKind otherKind;
  final String otherId;

  /// What the far endpoint shows; null when it is missing or tombstoned
  /// (§8.6.1/§8.6.2) — the item is then [broken].
  final EndpointPreview? preview;

  /// The far endpoint's live link count, both directions (the "⇄ N" pill); 0
  /// when [broken].
  final int linkCount;

  /// The link's source is this identity's own — an own collection, or a card
  /// in one (`CollectionOwnership`) — so its link may be removed. Never for
  /// an imported, read-only source; read for a live link only (false when
  /// [broken]).
  final bool ownSource;

  /// The far endpoint is missing or tombstoned (§8.6.1/§8.6.2) → render broken.
  bool get broken => preview == null;

  /// Title (collection) or text preview (card) of the far endpoint; null when
  /// it is broken.
  String? get label => preview?.label;

  /// Where to open the far endpoint so it can be seen *inside* its collection
  /// (§4.2): a collection itself, or a card's collection focused on the card.
  /// Null when it is broken — the View then offers no "open".
  CollectionOpening? get opening {
    final preview = this.preview;
    return preview == null ? null : CollectionOpening.of(otherId, preview);
  }

  /// Whether the row offers Remove (§4.4): a live link from an own source. A
  /// broken one offers the §8.6.1 clear instead.
  bool get removable => ownSource && !broken;
}

/// The two ends of a link — what an Undo re-links after a Remove (§4.4).
@immutable
class LinkEnds {
  const LinkEnds({
    required this.sourceKind,
    required this.sourceId,
    required this.targetKind,
    required this.targetId,
  });

  final ConnectedEntityKind sourceKind;
  final String sourceId;
  final ConnectedEntityKind targetKind;
  final String targetId;

  @override
  bool operator ==(Object other) =>
      other is LinkEnds &&
      other.sourceKind == sourceKind &&
      other.sourceId == sourceId &&
      other.targetKind == targetKind &&
      other.targetId == targetId;

  @override
  int get hashCode => Object.hash(sourceKind, sourceId, targetKind, targetId);
}

/// A breadcrumb entry — one hop in the §4.4 back-stack so deep wandering doesn't
/// lose you. The page renders the trail; tapping a crumb jumps back to it.
class ConnectionCrumb {
  const ConnectionCrumb({
    required this.kind,
    required this.id,
    required this.title,
  });

  final ConnectedEntityKind kind;
  final String id;
  final String title;
}

/// The full Connections payload for one focused entity (spec §4.4): its
/// links-out and linked-from (backlinks), read together so the View never
/// issues a second load.
class ConnectionsData {
  const ConnectionsData({
    required this.focusKind,
    required this.focusId,
    required this.focus,
    required this.outgoing,
    required this.incoming,
  });

  final ConnectedEntityKind focusKind;
  final String focusId;

  /// What the focus header shows of the focused entity.
  final EndpointPreview focus;

  String get focusTitle => focus.label;

  /// Links this entity is the source of (links-out).
  final List<ConnectionItem> outgoing;

  /// Links this entity is the target of (backlinks, §8.6.2).
  final List<ConnectionItem> incoming;

  bool get isEmpty => outgoing.isEmpty && incoming.isEmpty;

  /// The collection of a focused card the user may link from: their own
  /// card, not one in an imported, read-only collection. Null for a
  /// collection focus or an imported card (no "Make a link", §4.4).
  String? get linkableCardCollectionId => switch (focus) {
    CardEndpointPreview(:final collectionId, importedFrom: null) =>
      collectionId,
    _ => null,
  };

  /// Where the focus header's Open goes: the focused collection, or a focused
  /// card's collection scrolled to the card.
  CollectionOpening get focusOpening => CollectionOpening.of(focusId, focus);

  /// Every image the page shows: the focus header's and each live row's
  /// thumbnail (what the shared image cache is told to hold).
  Set<String> get imageIds => {
    ?focus.thumbnailId,
    for (final item in [...outgoing, ...incoming]) ?item.preview?.thumbnailId,
  };

  /// The ends of [item]'s link: the focus is its source for a link out, its
  /// target for a backlink (§8.6.2).
  LinkEnds endsOf(ConnectionItem item) => switch (item.direction) {
    ConnectionDirection.outgoing => LinkEnds(
      sourceKind: focusKind,
      sourceId: focusId,
      targetKind: item.otherKind,
      targetId: item.otherId,
    ),
    ConnectionDirection.incoming => LinkEnds(
      sourceKind: item.otherKind,
      sourceId: item.otherId,
      targetKind: focusKind,
      targetId: focusId,
    ),
  };
}
