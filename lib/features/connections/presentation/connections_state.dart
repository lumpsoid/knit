import 'package:flutter/foundation.dart';
import 'package:knit/features/connections/domain/connections_filter.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/connection_direction.dart';
import 'package:knit/shared/links/models/connection_item.dart';
import 'package:knit/features/connections/domain/unlinked_mentions.dart';

enum ConnectionsStatus { loading, ready, failed }

/// State for the Connections view (§4.4). [breadcrumb] is the back-stack from
/// the root entity to the current focus (`breadcrumb.last`); [data] is the
/// loaded payload for that focus. Jumping a connection pushes a crumb; tapping a
/// crumb truncates the stack — so "deep wandering doesn't lose you" is modelled
/// here, not in the navigator. [mentions] is the collection focus's
/// "Mentioned in" list (§8.6.5), loaded after [data]; null until then, and for
/// a card focus. [filter] is the chosen filter chip; the updater keeps it on a
/// list that has rows ([ConnectionsFilterCounts.settle]). [justLinkedCardId] is
/// the card a mention's Link just linked: once the re-read lists it under
/// "Linked from", that row flashes once and the page clears it.
@immutable
class ConnectionsState {
  const ConnectionsState({
    this.status = ConnectionsStatus.loading,
    this.breadcrumb = const [],
    this.data,
    this.mentions,
    this.filter = ConnectionsFilter.all,
    this.justLinkedCardId,
  });

  final ConnectionsStatus status;
  final List<ConnectionCrumb> breadcrumb;
  final ConnectionsData? data;
  final UnlinkedMentions? mentions;
  final ConnectionsFilter filter;
  final String? justLinkedCardId;

  /// The row count of each list — what the filter chips show.
  ConnectionsFilterCounts get counts =>
      ConnectionsFilterCounts.of(data, mentions);

  /// True once the root focus is the only crumb — the app-bar back then exits
  /// the feature rather than popping a hop.
  bool get atRoot => breadcrumb.length <= 1;

  /// A collection focus whose "Mentioned in" read hasn't answered yet: the
  /// page shows a small placeholder row, and no empty view.
  bool get mentionsPending =>
      status == ConnectionsStatus.ready &&
      data?.focusKind == ConnectedEntityKind.collection &&
      mentions == null;

  /// Nothing to show: no links either way, and no mentions (answered, or a
  /// card focus, which has none).
  bool get isEmpty =>
      (data?.isEmpty ?? true) &&
      !mentionsPending &&
      (mentions?.isEmpty ?? true);

  /// Whether [item], a "Linked from" row, is the one to flash.
  bool flashes(ConnectionItem item) =>
      justLinkedCardId != null &&
      item.direction == ConnectionDirection.incoming &&
      item.otherId == justLinkedCardId;

  /// The focus moved to `breadcrumb.last` (a drill, a crumb, back, a new
  /// root): loading it, with nothing of the previous focus kept — no rows (so
  /// the page shows skeleton rows, §4.4), no mentions, no flash — and the
  /// filter back at All.
  ConnectionsState loadingFocus(List<ConnectionCrumb> breadcrumb) =>
      ConnectionsState(
        status: ConnectionsStatus.loading,
        breadcrumb: breadcrumb,
      );

  /// [clearMentions] drops the mention list and the just-linked card;
  /// [clearJustLinked] drops only the latter (its row flashed).
  ConnectionsState copyWith({
    ConnectionsStatus? status,
    List<ConnectionCrumb>? breadcrumb,
    ConnectionsData? data,
    UnlinkedMentions? mentions,
    String? justLinkedCardId,
    bool clearMentions = false,
    ConnectionsFilter? filter,
    bool clearJustLinked = false,
  }) => ConnectionsState(
    status: status ?? this.status,
    breadcrumb: breadcrumb ?? this.breadcrumb,
    data: data ?? this.data,
    mentions: clearMentions ? null : mentions ?? this.mentions,
    filter: filter ?? this.filter,
    justLinkedCardId: clearMentions || clearJustLinked
        ? null
        : justLinkedCardId ?? this.justLinkedCardId,
  );
}
