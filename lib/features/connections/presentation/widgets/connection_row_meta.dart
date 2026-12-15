import 'package:flutter/material.dart';

/// The small muted meta line under a row's title (§4.4): pieces joined by
/// " · ", each optionally led by an icon.
class ConnectionRowMeta extends StatelessWidget {
  const ConnectionRowMeta({super.key, required this.pieces});

  final List<(IconData?, String)> pieces;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.85);
    final style = theme.textTheme.labelSmall?.copyWith(color: color);
    final spans = <InlineSpan>[];
    for (final (icon, text) in pieces) {
      if (spans.isNotEmpty) spans.add(const TextSpan(text: ' · '));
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
