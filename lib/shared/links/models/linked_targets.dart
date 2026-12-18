import 'package:flutter/foundation.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/link_picker_choice.dart';
import 'package:knit/shared/links/models/link_target.dart';

/// The targets a card already links to (§4.4), each with the id of the link
/// that joins them — one per pair (§6.4). Marks the picker's ✓ and decides
/// what a tap does: a linked target unlinks, any other links.
@immutable
class LinkedTargets {
  const LinkedTargets([this._linkIds = const {}]);

  /// [targets] checked with no link behind them — a search filter's chosen
  /// targets ([LinkFilterPick]). Tapping one comes back as a
  /// [LinkTargetUnpicked] with an empty link id: there is nothing to remove,
  /// only the target to drop from the filter.
  LinkedTargets.marked(Iterable<(ConnectedEntityKind, String)> targets)
    : _linkIds = {for (final t in targets) t: ''};

  /// The link id per linked target, keyed by its kind and id.
  final Map<(ConnectedEntityKind, String), String> _linkIds;

  /// The id of the link to [target], or null when not linked.
  String? linkIdTo(LinkTarget target) => _linkIds[(target.kind, target.id)];

  /// Whether the card already links to [target].
  bool has(LinkTarget target) => linkIdTo(target) != null;

  /// What tapping [target] in the picker means: unlink a linked one, link any
  /// other.
  LinkPickerChoice toggle(LinkTarget target) => switch (linkIdTo(target)) {
    final linkId? => LinkTargetUnpicked(target, linkId),
    null => LinkTargetPicked(target),
  };
}
