import 'package:flutter/material.dart';
import 'package:knit/features/connections/domain/connections_filter.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The filter chip row above the Connections lists (§4.4): one chip per
/// non-empty list in [counts] (All first, [ConnectionsFilterCounts.visible]),
/// each with its count, [selected] filled. Scrolls sideways when the labels overflow.
class ConnectionsFilterChips extends StatelessWidget {
  const ConnectionsFilterChips({
    required this.counts,
    required this.selected,
    required this.onChosen,
    super.key,
  });

  final ConnectionsFilterCounts counts;
  final ConnectionsFilter selected;
  final ValueChanged<ConnectionsFilter> onChosen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          for (final filter in counts.visible) ...[
            ChoiceChip(
              label: Text(
                '${switch (filter) {
                  ConnectionsFilter.all => l10n.connectionsFilterAll,
                  ConnectionsFilter.linksOut => l10n.connectionsLinksOut,
                  ConnectionsFilter.linkedFrom => l10n.connectionsLinkedFrom,
                  ConnectionsFilter.mentions => l10n.connectionsFilterMentions,
                }} ${counts.countOf(filter)}',
              ),
              selected: filter == selected,
              showCheckmark: false,
              // The prototype's 32 px chip (connections.html .fchip).
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onSelected: (_) => onChosen(filter),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}
