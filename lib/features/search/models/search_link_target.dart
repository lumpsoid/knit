import 'package:flutter/foundation.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/link_target.dart';

/// A collection or a card the "Linked to…" filter asks for (§3.2/§4.1):
/// documents that link out to it. Collections and cards used as tags or
/// categories are such targets. Equal by [kind] and [id]; [label] is the
/// chip's text.
@immutable
final class SearchLinkTarget {
  const SearchLinkTarget({
    required this.kind,
    required this.id,
    this.label = '',
  });

  /// The link picker's [target].
  SearchLinkTarget.of(LinkTarget target)
    : this(kind: target.kind, id: target.id, label: target.label);

  final ConnectedEntityKind kind;
  final String id;
  final String label;

  bool get isCollection => kind == ConnectedEntityKind.collection;

  SearchLinkTarget withLabel(String label) =>
      SearchLinkTarget(kind: kind, id: id, label: label);

  @override
  bool operator ==(Object other) =>
      other is SearchLinkTarget && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);
}
