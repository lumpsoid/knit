import 'package:flutter/material.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The Connections view with nothing to show (§4.4): no links either way and
/// no unlinked mentions. Two unjoined knots, a line on what would show up
/// here, and — for a card the user may link from — "Make a link"
/// ([onMakeLink]; null hides it).
class ConnectionsEmptyView extends StatelessWidget {
  const ConnectionsEmptyView({
    super.key,
    required this.cardFocus,
    this.onMakeLink,
  });

  /// The focus is a card (else a collection): picks the copy.
  final bool cardFocus;
  final VoidCallback? onMakeLink;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(
            size: const Size(120, 80),
            painter: _TwoKnotsPainter(
              left: scheme.primaryContainer,
              right: scheme.surfaceContainerHigh,
              thread: scheme.outlineVariant,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.connectionsEmptyTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            cardFocus
                ? l10n.connectionsEmptyBodyCard
                : l10n.connectionsEmptyBodyCollection,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: 13.5,
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (onMakeLink != null) ...[
            const SizedBox(height: 18),
            FilledButton.tonalIcon(
              onPressed: onMakeLink,
              icon: const Icon(Icons.add),
              label: Text(l10n.connectionsMakeLink),
            ),
          ],
        ],
      ),
    );
  }
}

/// Two round knots with a dashed, unjoined thread between them.
class _TwoKnotsPainter extends CustomPainter {
  const _TwoKnotsPainter({
    required this.left,
    required this.right,
    required this.thread,
  });

  final Color left;
  final Color right;
  final Color thread;

  @override
  void paint(Canvas canvas, Size size) {
    // Laid out on a 120×80 grid, scaled to [size].
    canvas.scale(size.width / 120, size.height / 80);
    canvas.drawCircle(const Offset(30, 40), 16, Paint()..color = left);
    canvas.drawCircle(const Offset(90, 40), 16, Paint()..color = right);
    final dash = Paint()
      ..color = thread
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var x = 46.0; x < 74; x += 9) {
      canvas.drawLine(Offset(x, 40), Offset((x + 4).clamp(0, 74), 40), dash);
    }
  }

  @override
  bool shouldRepaint(_TwoKnotsPainter old) =>
      old.left != left || old.right != right || old.thread != thread;
}
