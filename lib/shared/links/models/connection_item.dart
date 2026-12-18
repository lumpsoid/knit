import 'package:knit/shared/links/models/collection_opening.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/connection_direction.dart';
import 'package:knit/shared/links/models/endpoint_preview.dart';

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
