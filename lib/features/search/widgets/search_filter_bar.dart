import 'package:flutter/material.dart';
import 'package:knit/features/search/models/search_card_kind.dart';
import 'package:knit/features/search/models/search_filter.dart';
import 'package:knit/features/search/models/search_result_type.dart';
import 'package:knit/features/search/models/settled_filter.dart';
import 'package:knit/features/search/widgets/search_card_kind_view.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The filter chips (§3.2/§4.1). A global search first picks the result type
/// (all · collections · cards); then, in one scrolling row, the card kinds
/// (none on = every kind), the cycling Settled chip and — globally — whether
/// archived collections are included.
final class SearchFilterBar extends StatelessWidget {
  const SearchFilterBar({
    super.key,
    required this.filter,
    required this.offersCollectionFilters,
    required this.onResultType,
    required this.onKind,
    required this.onSettled,
    required this.onArchived,
  });

  final SearchFilter filter;

  /// Whether the result-type and archived chips show.
  final bool offersCollectionFilters;
  final ValueChanged<SearchResultType> onResultType;
  final ValueChanged<SearchCardKind> onKind;
  final VoidCallback onSettled;
  final ValueChanged<bool> onArchived;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (offersCollectionFilters)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Wrap(
              spacing: 8,
              children: [
                for (final type in SearchResultType.values)
                  ChoiceChip(
                    label: Text(switch (type) {
                      SearchResultType.all => l10n.searchFilterAll,
                      SearchResultType.collections =>
                        l10n.searchFilterCollections,
                      SearchResultType.cards => l10n.searchFilterCards,
                    }),
                    selected: type == filter.type,
                    onSelected: (_) => onResultType(type),
                  ),
              ],
            ),
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              for (final kind in SearchCardKind.values) ...[
                FilterChip(
                  avatar: Icon(kind.icon, size: 18),
                  showCheckmark: false,
                  label: Text(kind.label(context)),
                  selected: filter.kinds.contains(kind),
                  onSelected: (_) => onKind(kind),
                ),
                const SizedBox(width: 8),
              ],
              FilterChip(
                avatar: const Icon(Icons.spa_outlined, size: 18),
                showCheckmark: false,
                label: Text(switch (filter.settled) {
                  SettledFilter.any => l10n.searchSettledAny,
                  SettledFilter.live => l10n.searchSettledLive,
                  SettledFilter.settled => l10n.searchSettledOnly,
                }),
                selected: filter.settled != SettledFilter.any,
                onSelected: (_) => onSettled(),
              ),
              if (offersCollectionFilters) ...[
                const SizedBox(width: 8),
                FilterChip(
                  avatar: const Icon(Icons.archive_outlined, size: 18),
                  showCheckmark: false,
                  label: Text(l10n.searchIncludeArchived),
                  selected: filter.includeArchived,
                  onSelected: onArchived,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
