import 'package:flutter/material.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/l10n/app_localizations.dart';

/// A broken connection (§8.6.1): the far endpoint is gone, so the row is not
/// tappable and offers Clear instead. It is always shown, never hidden.
class BrokenConnectionRow extends StatelessWidget {
  const BrokenConnectionRow({
    super.key,
    required this.kind,
    required this.outgoing,
    required this.onClear,
  });

  /// What the deleted endpoint was.
  final ConnectedEntityKind kind;

  /// The focus linked to it (else it linked to the focus).
  final bool outgoing;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final kindLabel = switch (kind) {
      ConnectedEntityKind.collection => l10n.connectionsKindCollection,
      ConnectedEntityKind.card => l10n.connectionsKindCard,
      ConnectedEntityKind.unknown => l10n.connectionsKindItem,
    };
    return ListTile(
      leading: Icon(Icons.link_off, color: theme.colorScheme.error),
      title: Text(
        l10n.connectionsBrokenLink,
        style: TextStyle(color: theme.colorScheme.error),
      ),
      subtitle: Text(
        outgoing
            ? l10n.connectionsLinkedDeleted(kindLabel)
            : l10n.connectionsLinkingDeleted(kindLabel),
      ),
      trailing: TextButton(onPressed: onClear, child: Text(l10n.actionClear)),
    );
  }
}
