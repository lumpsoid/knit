import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:knit/features/connections/presentation/widgets/connection_row_frame.dart';
import 'package:knit/features/connections/presentation/widgets/connection_row_meta.dart';
import 'package:knit/features/connections/presentation/widgets/connection_thumb.dart';
import 'package:knit/l10n/app_localizations.dart';

/// A live collection at the far end of a link (§4.4), like the feed's
/// collection tile: its cover (or a folder glyph), its title, and
/// "Collection · N cards", with the feed's muted "Archived" marker and
/// "from nickname#fp" when imported.
class ConnectionCollectionRow extends StatelessWidget {
  const ConnectionCollectionRow({
    super.key,
    required this.title,
    required this.cardCount,
    required this.coverBytes,
    required this.linkCount,
    required this.onOpen,
    required this.onDrill,
    required this.onMore,
    this.archived = false,
    this.importedFrom,
  });

  final String title;
  final int cardCount;
  final Uint8List? coverBytes;
  final int linkCount;
  final bool archived;
  final String? importedFrom;
  final VoidCallback onOpen;
  final VoidCallback onDrill;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final name = title.trim();
    final from = importedFrom;
    return ConnectionRowFrame(
      lead: ConnectionThumb(
        imageBytes: coverBytes,
        glyph: Icons.folder_outlined,
        tinted: true,
      ),
      lines: [
        Text(
          name.isEmpty ? l10n.labelUntitled : name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(fontSize: 15),
        ),
        ConnectionRowMeta(
          pieces: [
            ConnectionMetaText(l10n.connectionsKindCollectionLabel),
            ConnectionMetaText(l10n.connectionsCardCount(cardCount)),
            if (archived) const ConnectionMetaArchived(),
            if (from != null)
              ConnectionMetaText(
                l10n.connectionsFromHandle(from),
                icon: Icons.lock_outline,
              ),
          ],
        ),
      ],
      linkCount: linkCount,
      onOpen: onOpen,
      onDrill: onDrill,
      onMore: onMore,
    );
  }
}
