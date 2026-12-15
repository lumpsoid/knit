import 'package:flutter/material.dart';
import 'package:knit/features/connections/presentation/widgets/link_count_pill.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The frame every live Connections row shares (§4.4), drawn like a feed
/// bubble: the [lead] thumbnail, the row's [lines], the "⇄ N" pill and a ⋮.
/// A tap calls [onOpen] (open it in its collection), the pill [onDrill] (its
/// own connections), and a long-press or the ⋮ [onMore] (the row sheet). A
/// [faded] row (a settled card) recedes.
class ConnectionRowFrame extends StatelessWidget {
  const ConnectionRowFrame({
    super.key,
    required this.lead,
    required this.lines,
    required this.linkCount,
    required this.onOpen,
    required this.onDrill,
    required this.onMore,
    this.faded = false,
  });

  final Widget lead;
  final List<Widget> lines;
  final int linkCount;
  final VoidCallback onOpen;
  final VoidCallback onDrill;
  final VoidCallback onMore;
  final bool faded;

  static const double _fadedOpacity = 0.6;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final light = theme.brightness == Brightness.light;
    final row = Material(
      color: light
          ? scheme.surfaceContainerLowest
          : scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      elevation: light ? 0.5 : 0,
      shadowColor: Colors.black26,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        onLongPress: onMore,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 2, 10),
          child: Row(
            children: [
              lead,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: lines,
                ),
              ),
              const SizedBox(width: 8),
              LinkCountPill(
                count: linkCount,
                tooltip: l10n.connectionsShowConnections,
                onTap: onDrill,
              ),
              IconButton(
                icon: const Icon(Icons.more_vert),
                tooltip: l10n.connectionsLinkActions,
                color: scheme.onSurfaceVariant,
                visualDensity: VisualDensity.compact,
                onPressed: onMore,
              ),
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: faded ? Opacity(opacity: _fadedOpacity, child: row) : row,
    );
  }
}
