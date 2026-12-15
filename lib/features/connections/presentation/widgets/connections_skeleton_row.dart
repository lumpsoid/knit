import 'package:flutter/material.dart';

/// A placeholder row while the Connections view loads (§4.4): a rounded block
/// the size of a row, with a slow shimmer. A [small] one stands for the
/// "Mentioned in" section still being read. With animations off it holds
/// still.
class ConnectionsSkeletonRow extends StatefulWidget {
  const ConnectionsSkeletonRow({super.key, this.small = false});

  final bool small;

  @override
  State<ConnectionsSkeletonRow> createState() => _ConnectionsSkeletonRowState();
}

class _ConnectionsSkeletonRowState extends State<ConnectionsSkeletonRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _shimmer.stop();
    } else if (!_shimmer.isAnimating) {
      _shimmer.repeat();
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.surfaceContainer;
    final glow = scheme.surfaceContainerHigh;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: AnimatedBuilder(
        animation: _shimmer,
        builder: (context, _) {
          // The band crosses the row once per cycle, left to right.
          final x = -1 + 3 * _shimmer.value;
          return Container(
            height: widget.small ? 44 : 64,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment(x - 1, 0),
                end: Alignment(x + 1, 0),
                colors: [base, glow, base],
              ),
            ),
          );
        },
      ),
    );
  }
}
