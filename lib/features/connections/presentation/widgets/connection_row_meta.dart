import 'package:flutter/material.dart';
import 'package:knit/core/archived/archived_marker.dart';

/// One piece of a [ConnectionRowMeta] line.
sealed class ConnectionMetaPiece {
  const ConnectionMetaPiece();
}

/// A piece of text, optionally led by an [icon].
final class ConnectionMetaText extends ConnectionMetaPiece {
  const ConnectionMetaText(this.text, {this.icon});

  final String text;
  final IconData? icon;
}

/// The shared [ArchivedMarker], in the line's colour and style.
final class ConnectionMetaArchived extends ConnectionMetaPiece {
  const ConnectionMetaArchived();
}

/// The small muted meta line under a row's title (§4.4): pieces joined by
/// " · ".
class ConnectionRowMeta extends StatelessWidget {
  const ConnectionRowMeta({super.key, required this.pieces});

  final List<ConnectionMetaPiece> pieces;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.85);
    final style = theme.textTheme.labelSmall?.copyWith(color: color);
    final spans = <InlineSpan>[];
    for (final piece in pieces) {
      if (spans.isNotEmpty) spans.add(const TextSpan(text: ' · '));
      switch (piece) {
        case ConnectionMetaText(:final text, :final icon):
          if (icon != null) {
            spans.add(
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(right: 3),
                  child: Icon(icon, size: 13, color: color),
                ),
              ),
            );
          }
          spans.add(TextSpan(text: text));
        case ConnectionMetaArchived():
          spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: ArchivedMarker(color: color, style: style),
            ),
          );
      }
    }
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text.rich(
        TextSpan(children: spans),
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
