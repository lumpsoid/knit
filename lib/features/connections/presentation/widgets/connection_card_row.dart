import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:knit/features/connections/presentation/widgets/connection_row_frame.dart';
import 'package:knit/features/connections/presentation/widgets/connection_row_meta.dart';
import 'package:knit/features/connections/presentation/widgets/connection_thumb.dart';
import 'package:knit/l10n/app_localizations.dart';

/// A live card at the far end of a link (§4.4): its image (or a note glyph),
/// its first line as the title, the rest as a one-line excerpt, and where it
/// lives ("in Trips", "from nickname#fp" when imported, "settled"). A settled
/// card is faded. A [flash] row (a mention just linked) flashes once.
class ConnectionCardRow extends StatelessWidget {
  const ConnectionCardRow({
    super.key,
    required this.text,
    required this.collectionTitle,
    required this.imageBytes,
    required this.linkCount,
    required this.onOpen,
    required this.onDrill,
    required this.onMore,
    this.settled = false,
    this.importedFrom,
    this.flash = false,
  });

  final String text;
  final String collectionTitle;
  final Uint8List? imageBytes;
  final int linkCount;
  final bool settled;
  final String? importedFrom;
  final bool flash;
  final VoidCallback onOpen;
  final VoidCallback onDrill;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final trimmed = text.trim();
    final breakAt = trimmed.indexOf('\n');
    final title = breakAt < 0 ? trimmed : trimmed.substring(0, breakAt).trim();
    final excerpt = breakAt < 0
        ? ''
        : trimmed.substring(breakAt + 1).replaceAll(RegExp(r'\s+'), ' ').trim();
    final collection = collectionTitle.trim();
    final from = importedFrom;
    return ConnectionRowFrame(
      lead: ConnectionThumb(
        imageBytes: imageBytes,
        glyph: Icons.sticky_note_2_outlined,
        tinted: false,
      ),
      lines: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(fontSize: 15),
        ),
        if (excerpt.isNotEmpty)
          Text(
            excerpt,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 13,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ConnectionRowMeta(
          pieces: [
            ConnectionMetaText(
              l10n.connectionsInCollection(
                collection.isEmpty ? l10n.labelUntitled : collection,
              ),
              icon: Icons.folder_outlined,
            ),
            if (from != null)
              ConnectionMetaText(
                l10n.connectionsFromHandle(from),
                icon: Icons.lock_outline,
              ),
            if (settled) ConnectionMetaText(l10n.connectionsSettled),
          ],
        ),
      ],
      linkCount: linkCount,
      onOpen: onOpen,
      onDrill: onDrill,
      onMore: onMore,
      faded: settled,
      flash: flash,
    );
  }
}
