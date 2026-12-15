import 'package:flutter/material.dart';
import 'package:knit/features/connections/domain/connections_models.dart';

/// The §4.4 back-stack trail under the app bar: one chip per hop (its kind's
/// icon and its title, ellipsized), the last one — the current focus — filled
/// and inert. Tapping an earlier chip jumps back to it. A chip slides in when
/// it first appears, and the row scrolls to the newest one after a drill.
class ConnectionsBreadcrumb extends StatefulWidget
    implements PreferredSizeWidget {
  const ConnectionsBreadcrumb({
    super.key,
    required this.titles,
    required this.kinds,
    required this.onTap,
  }) : assert(titles.length == kinds.length);

  /// Each hop's title, root first.
  final List<String> titles;

  /// Each hop's kind, in the same order as [titles].
  final List<ConnectedEntityKind> kinds;
  final ValueChanged<int> onTap;

  @override
  Size get preferredSize => const Size.fromHeight(36);

  @override
  State<ConnectionsBreadcrumb> createState() => _ConnectionsBreadcrumbState();
}

class _ConnectionsBreadcrumbState extends State<ConnectionsBreadcrumb> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(ConnectionsBreadcrumb old) {
    super.didUpdateWidget(old);
    if (widget.titles.length > old.titles.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;
    final count = widget.titles.length;
    return SizedBox(
      height: 36,
      child: ListView.builder(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        itemCount: count,
        itemBuilder: (context, i) {
          final isLast = i == count - 1;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (i > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    '›',
                    style: TextStyle(color: outline, fontSize: 12),
                  ),
                ),
              _SlideIn(
                child: _CrumbChip(
                  title: widget.titles[i],
                  kind: widget.kinds[i],
                  current: isLast,
                  onTap: isLast ? null : () => widget.onTap(i),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One hop: a rounded chip with the kind's icon and the ellipsized title.
/// The [current] one is filled and has no [onTap].
class _CrumbChip extends StatelessWidget {
  const _CrumbChip({
    required this.title,
    required this.kind,
    required this.current,
    required this.onTap,
  });

  final String title;
  final ConnectedEntityKind kind;
  final bool current;
  final VoidCallback? onTap;

  static const double _maxWidth = 140;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final trimmed = title.trim();
    // A card's title is its text: the chip shows its first line.
    final label = trimmed.isEmpty ? '…' : trimmed.split('\n').first;
    final fg = current ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxWidth),
      child: Material(
        color: current ? scheme.primaryContainer : scheme.surfaceContainer,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 28,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 10, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    kind == ConnectedEntityKind.collection
                        ? Icons.folder_outlined
                        : Icons.sticky_note_2_outlined,
                    size: 15,
                    color: fg,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 12.5,
                        fontWeight: current ? FontWeight.w500 : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Slides [child] in from the right and fades it in, once, when it first
/// builds (a new hop after a drill).
class _SlideIn extends StatelessWidget {
  const _SlideIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(12 * (1 - t), 0),
          child: child,
        ),
      ),
    );
  }
}
