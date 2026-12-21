import 'package:flutter/material.dart';
import 'package:knit/features/search/models/search_card_kind.dart';
import 'package:knit/features/search/models/search_field.dart';
import 'package:knit/features/search/models/search_hit.dart';
import 'package:knit/features/search/models/search_hit_kind.dart';
import 'package:knit/features/search/widgets/highlighted_text.dart';
import 'package:knit/features/search/widgets/search_card_kind_view.dart';
import 'package:knit/l10n/app_localizations.dart';

/// One result row. A collection hit shows its title, plus the matched snippet
/// when the match was in its description or a link label; a card hit shows the
/// matched snippet and the collection it lives in. A hit in an archived
/// collection (§3.4) is marked as such.
final class SearchHitTile extends StatelessWidget {
  const SearchHitTile({super.key, required this.hit, required this.onTap});

  final SearchHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final collectionTitle = hit.collectionTitle.trim().isEmpty
        ? l10n.labelUntitled
        : hit.collectionTitle;
    final isCollection = hit.kind == SearchHitKind.collection;
    // A browsed hit (no query) with no text — an untitled collection, a bare
    // photo — still needs a line.
    final Widget snippet = hit.snippet.isEmpty
        ? Text(
            isCollection
                ? collectionTitle
                : switch (SearchCardKind.fromTag(hit.cardKind)) {
                    SearchCardKind.text => l10n.labelEmptyNote,
                    final kind => kind.label(context),
                  },
            maxLines: 1,
          )
        : HighlightedText(text: hit.snippet, ranges: hit.ranges);
    return ListTile(
      leading: Icon(_iconFor(hit)),
      title: isCollection
          ? (hit.field == SearchField.collectionTitle
                ? snippet
                : Text(collectionTitle, maxLines: 1))
          : snippet,
      subtitle: isCollection
          ? (hit.field == SearchField.collectionTitle ? null : snippet)
          : Text(
              l10n.searchInCollection(collectionTitle),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
      trailing: hit.archived ? const _ArchivedMark() : null,
      onTap: onTap,
    );
  }

  static IconData _iconFor(SearchHit hit) =>
      hit.kind == SearchHitKind.collection
      ? Icons.folder_outlined
      : SearchCardKind.fromTag(hit.cardKind).icon;
}

/// A small "Archived" label on a hit in an archived collection (§3.4).
class _ArchivedMark extends StatelessWidget {
  const _ArchivedMark();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.archive_outlined, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          AppLocalizations.of(context).searchArchived,
          style: theme.textTheme.labelSmall?.copyWith(color: color),
        ),
      ],
    );
  }
}
