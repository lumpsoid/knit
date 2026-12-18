import 'package:flutter/foundation.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';

/// One selectable link target (§4.4) — a collection or a card. [kind] chooses
/// the wire `target_type`; [label] is its display title/preview. Primitives
/// only (widgets.md §1), never a `Snapshot`.
@immutable
class LinkTarget {
  const LinkTarget({
    required this.kind,
    required this.id,
    required this.label,
    this.own = true,
  });

  final ConnectedEntityKind kind;
  final String id;
  final String label;

  /// For a collection: whether it is this identity's own, not an imported,
  /// read-only one (docs/collection_share.md).
  final bool own;
}
