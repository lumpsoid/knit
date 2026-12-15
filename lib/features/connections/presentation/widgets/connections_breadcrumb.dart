import 'package:flutter/material.dart';

/// The §4.4 back-stack trail under the app bar: one entry per hop, the last
/// one the current focus. Tapping an earlier entry jumps back to it.
class ConnectionsBreadcrumb extends StatelessWidget
    implements PreferredSizeWidget {
  const ConnectionsBreadcrumb({
    super.key,
    required this.titles,
    required this.onTap,
  });

  /// Each hop's title, root first.
  final List<String> titles;
  final ValueChanged<int> onTap;

  @override
  Size get preferredSize => const Size.fromHeight(36);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 36,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: titles.length,
        itemBuilder: (context, i) {
          final isLast = i == titles.length - 1;
          final title = titles[i].trim();
          final label = title.isEmpty ? '…' : title;
          return Row(
            children: [
              if (i > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Icon(
                    Icons.chevron_right,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              InkWell(
                onTap: isLast ? null : () => onTap(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: isLast ? FontWeight.w700 : FontWeight.w400,
                      color: isLast
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
