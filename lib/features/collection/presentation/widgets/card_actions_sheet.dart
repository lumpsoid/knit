import 'package:flutter/material.dart';
import 'package:knit/l10n/app_localizations.dart';

enum CardAction {
  edit,
  read,
  split,
  delete,
  link,
  copy,
  share,
  move,
  select,
  settle,
  emphasize,
  connections,
  linkFromMine,
}

class CardActionsSheet extends StatelessWidget {
  const CardActionsSheet({
    super.key,
    required this.canCopy,
    required this.settled,
    required this.emphasized,
    this.readOnly = false,
    this.canRead = false,
    this.canSplit = false,
  });

  /// A card of an imported collection (docs/collection_share.md): only
  /// Connections, Copy and "Link from my card…" are offered.
  final bool readOnly;

  /// Whether the card can open in the full-screen reader (§4.10); hides the
  /// Read entry otherwise.
  final bool canRead;

  /// Whether the card can be split into cards (§4.2); hides the Split entry
  /// otherwise.
  final bool canSplit;

  /// Whether the card has text to copy; hides the Copy entry otherwise.
  final bool canCopy;

  /// Whether the card is settled (§3.3); the entry then reads "Unsettle".
  final bool settled;

  /// Whether the card is emphasized (§3.3); the entry then reads
  /// "Unemphasize".
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    if (readOnly) return _readOnly(context, l10n);
    return SafeArea(
      child: SingleChildScrollView(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.collectionActionEdit),
              onTap: () => Navigator.of(context).pop(CardAction.edit),
            ),
            if (canRead)
              ListTile(
                leading: const Icon(Icons.chrome_reader_mode_outlined),
                title: Text(l10n.collectionActionRead),
                onTap: () => Navigator.of(context).pop(CardAction.read),
              ),
            ListTile(
              leading: const Icon(Icons.link),
              title: Text(l10n.collectionActionMakeLink),
              onTap: () => Navigator.of(context).pop(CardAction.link),
            ),
            if (canCopy)
              ListTile(
                leading: const Icon(Icons.copy),
                title: Text(l10n.collectionActionCopy),
                onTap: () => Navigator.of(context).pop(CardAction.copy),
              ),
            ListTile(
              leading: const Icon(Icons.ios_share),
              title: Text(l10n.collectionActionShare),
              onTap: () => Navigator.of(context).pop(CardAction.share),
            ),
            ListTile(
              leading: const Icon(Icons.drive_file_move_outline),
              title: Text(l10n.collectionActionMove),
              onTap: () => Navigator.of(context).pop(CardAction.move),
            ),
            ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: Text(l10n.collectionActionSelect),
              onTap: () => Navigator.of(context).pop(CardAction.select),
            ),
            ListTile(
              leading: Icon(settled ? Icons.eco : Icons.eco_outlined),
              title: Text(
                settled
                    ? l10n.collectionActionUnsettle
                    : l10n.collectionActionSettle,
              ),
              onTap: () => Navigator.of(context).pop(CardAction.settle),
            ),
            ListTile(
              leading: Icon(
                emphasized ? Icons.auto_awesome : Icons.auto_awesome_outlined,
              ),
              title: Text(
                emphasized
                    ? l10n.collectionActionUnemphasize
                    : l10n.collectionActionEmphasize,
              ),
              onTap: () => Navigator.of(context).pop(CardAction.emphasize),
            ),
            if (canSplit)
              ListTile(
                leading: const Icon(Icons.call_split),
                title: Text(l10n.collectionActionSplit),
                onTap: () => Navigator.of(context).pop(CardAction.split),
              ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: theme.colorScheme.error,
              ),
              title: Text(
                l10n.collectionActionDelete,
                style: TextStyle(color: theme.colorScheme.error),
              ),
              onTap: () => Navigator.of(context).pop(CardAction.delete),
            ),
          ],
        ),
      ),
    );
  }

  Widget _readOnly(BuildContext context, AppLocalizations l10n) => SafeArea(
    child: SingleChildScrollView(
      child: Wrap(
        children: [
          if (canRead)
            ListTile(
              leading: const Icon(Icons.chrome_reader_mode_outlined),
              title: Text(l10n.collectionActionRead),
              onTap: () => Navigator.of(context).pop(CardAction.read),
            ),
          ListTile(
            leading: const Icon(Icons.hub_outlined),
            title: Text(l10n.collectionActionConnections),
            onTap: () => Navigator.of(context).pop(CardAction.connections),
          ),
          if (canCopy)
            ListTile(
              leading: const Icon(Icons.copy),
              title: Text(l10n.collectionActionCopy),
              onTap: () => Navigator.of(context).pop(CardAction.copy),
            ),
          ListTile(
            leading: const Icon(Icons.add_link),
            title: Text(l10n.collectionActionLinkFromMine),
            onTap: () => Navigator.of(context).pop(CardAction.linkFromMine),
          ),
        ],
      ),
    ),
  );
}
