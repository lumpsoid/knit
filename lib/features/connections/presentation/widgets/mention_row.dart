import 'package:flutter/material.dart';
import 'package:knit/l10n/app_localizations.dart';

/// One "Mentioned in" row (§4.4, §8.6.5), outlined rather than filled: the
/// card's text around the mention behind a quote bar, the collection title
/// highlighted at [matchStart]..[matchEnd] (end exclusive, into [preview]),
/// an "in `<collection>`" line, and a tonal Link. A tap opens the card in its
/// collection; Link makes the card→collection link.
class MentionRow extends StatelessWidget {
  const MentionRow({
    super.key,
    required this.preview,
    required this.matchStart,
    required this.matchEnd,
    required this.collectionTitle,
    required this.onOpen,
    required this.onLink,
  });

  final String preview;
  final int matchStart;
  final int matchEnd;
  final String collectionTitle;
  final VoidCallback onOpen;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final title = collectionTitle.trim();
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: scheme.outlineVariant),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: Material(
        type: MaterialType.transparency,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          color: scheme.outlineVariant,
                          width: 3,
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text.rich(
                            _quote(theme),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            l10n.connectionsInCollection(
                              title.isEmpty ? l10n.labelUntitled : title,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.tonalIcon(
                  onPressed: onLink,
                  icon: const Icon(Icons.link, size: 17),
                  label: Text(l10n.actionLink),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The preview with the title highlighted; a span that doesn't fit the
  /// preview draws it plain.
  TextSpan _quote(ThemeData theme) {
    final scheme = theme.colorScheme;
    final base = theme.textTheme.bodyMedium?.copyWith(fontSize: 13.5);
    final fits =
        matchStart >= 0 && matchStart < matchEnd && matchEnd <= preview.length;
    if (!fits) return TextSpan(text: preview, style: base);
    return TextSpan(
      style: base,
      children: [
        TextSpan(text: preview.substring(0, matchStart)),
        TextSpan(
          text: preview.substring(matchStart, matchEnd),
          style: TextStyle(
            backgroundColor: scheme.primaryContainer,
            color: scheme.onPrimaryContainer,
          ),
        ),
        TextSpan(text: preview.substring(matchEnd)),
      ],
    );
  }
}
