import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:knit/features/connections/presentation/widgets/connection_thumb.dart';
import 'package:knit/l10n/app_localizations.dart';

/// What the Connections view is looking at (§4.4): the focused entity's cover
/// or image, a kind line ("Collection · 9 cards" / "Card · in Trips"), its
/// title (a collection) or text (a card), and Open, which shows it in its
/// collection.
class ConnectionsFocusHeader extends StatelessWidget {
  /// A focused collection: [title], its live [cardCount] and [coverBytes].
  const ConnectionsFocusHeader.collection({
    super.key,
    required String title,
    required int cardCount,
    required Uint8List? coverBytes,
    required this.onOpen,
  }) : _isCard = false,
       _text = title,
       _cardCount = cardCount,
       _collectionTitle = '',
       _imageBytes = coverBytes,
       _hasImage = true,
       _pending = false;

  /// A focused card: its [text], the [collectionTitle] it lives in, and its
  /// image when it is an image card ([hasImage]).
  const ConnectionsFocusHeader.card({
    super.key,
    required String text,
    required String collectionTitle,
    required Uint8List? imageBytes,
    required bool hasImage,
    required this.onOpen,
  }) : _isCard = true,
       _text = text,
       _cardCount = 0,
       _collectionTitle = collectionTitle,
       _imageBytes = imageBytes,
       _hasImage = hasImage,
       _pending = false;

  /// The focus before its first load: only what the route args (or the
  /// drilled row) already said — its kind and [title]. No count, no
  /// collection, no image, and Open waits for the load.
  const ConnectionsFocusHeader.pending({
    super.key,
    required bool isCard,
    required String title,
  }) : _isCard = isCard,
       _text = title,
       _cardCount = 0,
       _collectionTitle = '',
       _imageBytes = null,
       _hasImage = !isCard,
       _pending = true,
       onOpen = null;

  final bool _isCard;
  final String _text;
  final int _cardCount;
  final String _collectionTitle;
  final Uint8List? _imageBytes;

  /// Whether to draw the thumbnail at all: a collection always has one (its
  /// cover or a glyph); a card only when it has an image.
  final bool _hasImage;

  /// Loaded yet? A pending header names the kind alone and can't open.
  final bool _pending;

  /// Show it in its collection; null while [_pending].
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final muted = scheme.onSurfaceVariant;
    final text = _text.trim();
    final collection = _collectionTitle.trim();
    final kindLine = _pending
        ? (_isCard
              ? l10n.connectionsKindCardLabel
              : l10n.connectionsKindCollectionLabel)
        : _isCard
        ? '${l10n.connectionsKindCardLabel} · '
              '${l10n.connectionsInCollection(collection.isEmpty ? l10n.labelUntitled : collection)}'
        : '${l10n.connectionsKindCollectionLabel} · '
              '${l10n.connectionsCardCount(_cardCount)}';
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          if (_hasImage) ...[
            ConnectionThumb(
              imageBytes: _imageBytes,
              glyph: _isCard
                  ? Icons.sticky_note_2_outlined
                  : Icons.folder_outlined,
              tinted: !_isCard,
              size: 56,
              radius: 14,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(
                      _isCard
                          ? Icons.sticky_note_2_outlined
                          : Icons.folder_outlined,
                      size: 14,
                      color: muted,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        kindLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  text.isEmpty ? l10n.labelUntitled : text,
                  maxLines: _isCard ? 3 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: _isCard
                      ? theme.textTheme.bodyMedium
                      : theme.textTheme.titleMedium?.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          height: 1.25,
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: onOpen,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            child: Text(l10n.actionOpen),
          ),
        ],
      ),
    );
  }
}
