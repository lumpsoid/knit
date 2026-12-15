import 'package:flutter/foundation.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/features/connections/domain/unlinked_mentions.dart';

/// One of the Connections view's three lists (§4.4).
enum ConnectionsSection { linksOut, linkedFrom, mentions }

/// The filter chip row above the Connections lists (§4.4): All, or one list
/// alone. [all] is always first; the rest follow the lists' order.
enum ConnectionsFilter {
  all,
  linksOut,
  linkedFrom,
  mentions;

  /// Whether this filter shows [section]: [all] shows every list, the others
  /// their own.
  bool shows(ConnectionsSection section) => switch (this) {
    all => true,
    linksOut => section == ConnectionsSection.linksOut,
    linkedFrom => section == ConnectionsSection.linkedFrom,
    mentions => section == ConnectionsSection.mentions,
  };
}

/// How many rows each list holds for one focus, and the chip rule built on
/// them: a chip shows only for a non-zero count, and a chosen list that has
/// emptied (its last link removed) falls back to [ConnectionsFilter.all].
@immutable
class ConnectionsFilterCounts {
  const ConnectionsFilterCounts({
    this.linksOut = 0,
    this.linkedFrom = 0,
    this.mentions = 0,
  });

  /// The counts of [data] (none while it loads) and [mentions] (null until
  /// loaded, and for a card focus). Mentions count every match, the rows shown
  /// and the "+N more".
  factory ConnectionsFilterCounts.of(
    ConnectionsData? data,
    UnlinkedMentions? mentions,
  ) => ConnectionsFilterCounts(
    linksOut: data?.outgoing.length ?? 0,
    linkedFrom: data?.incoming.length ?? 0,
    mentions: mentions == null ? 0 : mentions.items.length + mentions.more,
  );

  final int linksOut;
  final int linkedFrom;
  final int mentions;

  int get all => linksOut + linkedFrom + mentions;

  int countOf(ConnectionsFilter filter) => switch (filter) {
    ConnectionsFilter.all => all,
    ConnectionsFilter.linksOut => linksOut,
    ConnectionsFilter.linkedFrom => linkedFrom,
    ConnectionsFilter.mentions => mentions,
  };

  /// The chips to draw, in order: each filter with a non-zero count (so All,
  /// first, whenever anything is listed).
  List<ConnectionsFilter> get visible => [
    for (final filter in ConnectionsFilter.values)
      if (countOf(filter) > 0) filter,
  ];

  /// The filter to apply when [chosen] is wanted: itself while its list has
  /// rows, else [ConnectionsFilter.all].
  ConnectionsFilter settle(ConnectionsFilter chosen) =>
      countOf(chosen) > 0 ? chosen : ConnectionsFilter.all;

  @override
  bool operator ==(Object other) =>
      other is ConnectionsFilterCounts &&
      other.linksOut == linksOut &&
      other.linkedFrom == linkedFrom &&
      other.mentions == mentions;

  @override
  int get hashCode => Object.hash(linksOut, linkedFrom, mentions);
}
