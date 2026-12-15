import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:knit/features/connections/presentation/widgets/connection_thumb.dart';
import 'package:knit/l10n/app_localizations.dart';

/// What the row sheet's user picked.
enum ConnectionRowChoice { open, drill, remove }

/// The one sheet a Connections row's long-press and ⋮ open (§4.4): the far
/// endpoint and which way the link points, then Open in collection, Show its
/// connections, and Remove link — or, for a link from an imported collection,
/// a disabled line saying it can't be removed.
class ConnectionRowSheet extends StatelessWidget {
  const ConnectionRowSheet({
    super.key,
    required this.title,
    required this.imageBytes,
    required this.isCollection,
    required this.outgoing,
    required this.removable,
  });

  final String title;
  final Uint8List? imageBytes;
  final bool isCollection;

  /// The focus links to the endpoint (else the endpoint links to the focus).
  final bool outgoing;
  final bool removable;

  /// Show the sheet; completes with the choice, or null when dismissed.
  static Future<ConnectionRowChoice?> show(
    BuildContext context, {
    required String title,
    required Uint8List? imageBytes,
    required bool isCollection,
    required bool outgoing,
    required bool removable,
  }) => showModalBottomSheet<ConnectionRowChoice>(
    context: context,
    showDragHandle: true,
    builder: (_) => ConnectionRowSheet(
      title: title,
      imageBytes: imageBytes,
      isCollection: isCollection,
      outgoing: outgoing,
      removable: removable,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final name = title.trim();
    void pick(ConnectionRowChoice choice) => Navigator.of(context).pop(choice);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              children: [
                ConnectionThumb(
                  imageBytes: imageBytes,
                  glyph: isCollection
                      ? Icons.folder_outlined
                      : Icons.sticky_note_2_outlined,
                  tinted: isCollection,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isEmpty ? l10n.labelUntitled : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        outgoing
                            ? l10n.connectionsLinksToIt
                            : l10n.connectionsLinksHere,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          const SizedBox(height: 6),
          ListTile(
            leading: const Icon(Icons.open_in_new),
            title: Text(l10n.connectionsOpen),
            onTap: () => pick(ConnectionRowChoice.open),
          ),
          ListTile(
            leading: const Icon(Icons.swap_horiz),
            title: Text(l10n.connectionsShowConnections),
            onTap: () => pick(ConnectionRowChoice.drill),
          ),
          if (removable)
            ListTile(
              leading: Icon(Icons.link_off, color: scheme.error),
              title: Text(
                l10n.connectionsRemoveLink,
                style: TextStyle(color: scheme.error),
              ),
              onTap: () => pick(ConnectionRowChoice.remove),
            )
          else
            ListTile(
              enabled: false,
              leading: const Icon(Icons.lock_outline),
              title: Text(l10n.connectionsImportedLink),
            ),
        ],
      ),
    );
  }
}
