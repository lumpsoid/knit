import 'package:flutter/foundation.dart';
import 'package:knit/shared/links/models/link_target.dart';

/// What the link picker returns (§4.4): a target to link, a linked one
/// tapped again to remove its link, or a new collection to make and link to.
@immutable
sealed class LinkPickerChoice {
  const LinkPickerChoice();
}

/// Link to [target].
final class LinkTargetPicked extends LinkPickerChoice {
  const LinkTargetPicked(this.target);

  final LinkTarget target;
}

/// Remove the link [linkId] to the already linked [target].
final class LinkTargetUnpicked extends LinkPickerChoice {
  const LinkTargetUnpicked(this.target, this.linkId);

  final LinkTarget target;
  final String linkId;
}

/// Create a collection titled [title] (trimmed, non-empty) and link to it —
/// the picker's "New collection" row (§4.4).
final class LinkToNewCollection extends LinkPickerChoice {
  const LinkToNewCollection(this.title);

  final String title;
}
