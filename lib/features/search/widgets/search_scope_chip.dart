import 'package:flutter/material.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The "In: <title>" chip under the search field (§4.2); its ✕ widens the
/// search to everything.
final class SearchScopeChip extends StatelessWidget
    implements PreferredSizeWidget {
  const SearchScopeChip({
    super.key,
    required this.title,
    required this.onClear,
  });

  final String title;
  final VoidCallback onClear;

  @override
  Size get preferredSize => const Size.fromHeight(48);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = title.trim().isEmpty ? l10n.labelUntitled : title;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
        child: InputChip(
          avatar: const Icon(Icons.folder_outlined, size: 18),
          label: Text(
            l10n.searchScopeChip(name),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onDeleted: onClear,
          deleteButtonTooltipMessage: l10n.searchScopeClear,
        ),
      ),
    );
  }
}
