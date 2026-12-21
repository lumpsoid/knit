import 'package:flutter/material.dart';
import 'package:knit/features/search/models/search_link_target.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The "Linked to…" row (§4.1): the chip that opens the link picker, then
/// one removable "→ <label>" chip per chosen target, in the order chosen.
final class SearchLinkedToBar extends StatelessWidget {
  const SearchLinkedToBar({
    super.key,
    required this.targets,
    required this.onPick,
    required this.onRemove,
  });

  final List<SearchLinkTarget> targets;
  final VoidCallback onPick;

  /// The ✕ on a target.
  final ValueChanged<SearchLinkTarget> onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          ActionChip(
            avatar: const Icon(Icons.link, size: 18),
            label: Text(l10n.searchLinkedTo),
            onPressed: onPick,
          ),
          for (final target in targets)
            InputChip(
              avatar: Icon(
                target.isCollection
                    ? Icons.workspaces_outline
                    : Icons.sticky_note_2_outlined,
                size: 18,
              ),
              label: Text(
                l10n.searchLinkedToChip(
                  target.label.trim().isEmpty
                      ? (target.isCollection
                            ? l10n.labelUntitled
                            : l10n.labelEmptyNote)
                      : target.label.trim(),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              selected: true,
              showCheckmark: false,
              onPressed: onPick,
              onDeleted: () => onRemove(target),
              deleteButtonTooltipMessage: l10n.searchLinkedToRemove,
            ),
        ],
      ),
    );
  }
}
