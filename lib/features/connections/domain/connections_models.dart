/// View-models for the Connections view (§4.4). Primitives only — never a
/// `Snapshot` or other sync-core type (widgets.md §1) — so the presentation
/// layer and shared widgets never reach into the merge core.
library;

import 'package:flutter/foundation.dart';
import 'package:knit/shared/links/models/collection_opening.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/connection_direction.dart';
import 'package:knit/shared/links/models/connection_item.dart';
import 'package:knit/shared/links/models/endpoint_preview.dart';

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
