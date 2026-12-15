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

  /// The collection to open so the far endpoint can be seen *inside* it (§4.2):
  /// for a collection endpoint, the endpoint itself; for a card endpoint, the
  /// collection that holds it. Null when it is broken — the View then shows no
  /// "open" affordance.
  String? get openCollectionId => switch (preview) {
    CollectionEndpointPreview() => otherId,
    CardEndpointPreview(:final collectionId) => collectionId,
    null => null,
  };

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
