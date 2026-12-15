import 'package:flutter/material.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/l10n/app_localizations.dart';

/// A broken connection (§8.6.1): the far endpoint is gone, so the row is not
/// tappable and offers Clear instead. It is always shown, never hidden. Drawn
/// calm, not alarming: a dashed, see-through outline and muted text — "Deleted
/// card", "Deleted collection" or "Deleted item" over which way the link ran.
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

  static const double _leadSize = 44;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final (title, kindLabel) = switch (kind) {
      ConnectedEntityKind.collection => (
        l10n.connectionsDeletedCollection,
        l10n.connectionsKindCollection,
      ),
      ConnectedEntityKind.card => (
        l10n.connectionsDeletedCard,
        l10n.connectionsKindCard,
      ),
      ConnectedEntityKind.unknown => (
        l10n.connectionsDeletedItem,
        l10n.connectionsKindItem,
      ),
    };
    final muted = scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: CustomPaint(
        painter: _DashedOutline(color: scheme.outlineVariant, radius: 16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
          child: Row(
            children: [
              CustomPaint(
                painter: _DashedOutline(
                  color: scheme.outlineVariant,
                  radius: 12,
                ),
                child: SizedBox.square(
                  dimension: _leadSize,
                  child: Icon(Icons.link_off, size: 20, color: scheme.outline),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: muted,
                        fontWeight: FontWeight.w400,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      outgoing
                          ? l10n.connectionsLinkedDeleted(kindLabel)
                          : l10n.connectionsLinkingDeleted(kindLabel),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton(onPressed: onClear, child: Text(l10n.actionClear)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A dashed rounded-rectangle outline around its child's box.
class _DashedOutline extends CustomPainter {
  const _DashedOutline({required this.color, required this.radius});

  final Color color;
  final double radius;

  static const double _stroke = 1.5;
  static const double _dash = 5;
  static const double _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    final rect = (Offset.zero & size).deflate(_stroke / 2);
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    for (final metric in outline.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += _dash + _gap) {
        canvas.drawPath(metric.extractPath(d, d + _dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedOutline old) =>
      old.color != color || old.radius != radius;
}
