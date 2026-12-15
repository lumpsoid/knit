import 'package:flutter/material.dart';
import 'package:knit/features/connections/presentation/widgets/link_count_pill.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The frame every live Connections row shares (§4.4), drawn like a feed
/// bubble: the [lead] thumbnail, the row's [lines], the "⇄ N" pill and a ⋮.
/// A tap calls [onOpen] (open it in its collection), the pill [onDrill] (its
/// own connections), and a long-press or the ⋮ [onMore] (the row sheet). A
/// [faded] row (a settled card) recedes. A [flash] row (a mention just
/// linked) washes in the primary container once and settles; a later rebuild
/// never replays it.
class ConnectionRowFrame extends StatefulWidget {
  const ConnectionRowFrame({
    super.key,
    required this.lead,
    required this.lines,
    required this.linkCount,
    required this.onOpen,
    required this.onDrill,
    required this.onMore,
    this.faded = false,
    this.flash = false,
  });

  final Widget lead;
  final List<Widget> lines;
  final int linkCount;
  final VoidCallback onOpen;
  final VoidCallback onDrill;
  final VoidCallback onMore;
  final bool faded;
  final bool flash;

  @override
  State<ConnectionRowFrame> createState() => _ConnectionRowFrameState();
}

class _ConnectionRowFrameState extends State<ConnectionRowFrame>
    with SingleTickerProviderStateMixin {
  static const double _fadedOpacity = 0.6;
  static const BorderRadius _radius = BorderRadius.all(Radius.circular(16));

  /// The prototype's light-theme row shadow (`0 1px 2px rgba(0,0,0,.06)`):
  /// a soft lift off the page, not an outline. Dark rows have none.
  static const List<BoxShadow> _lightShadow = [
    BoxShadow(color: Color(0x0F000000), offset: Offset(0, 1), blurRadius: 2),
  ];

  /// The prototype's flash: held for the first 30%, then eased out.
  static const Duration _flashDuration = Duration(milliseconds: 1400);
  static const double _flashHold = 0.3;

  AnimationController? _flash;

  @override
  void initState() {
    super.initState();
    if (widget.flash) _startFlash();
  }

  @override
  void didUpdateWidget(ConnectionRowFrame old) {
    super.didUpdateWidget(old);
    if (widget.flash && !old.flash && _flash == null) _startFlash();
  }

  void _startFlash() {
    _flash = AnimationController(vsync: this, duration: _flashDuration)
      ..forward();
  }

  @override
  void dispose() {
    _flash?.dispose();
    super.dispose();
  }

  /// How much of the flash colour shows at controller value [t].
  static double _flashAmount(double t) => t <= _flashHold
      ? 1
      : Curves.easeOut.transform(1 - (t - _flashHold) / (1 - _flashHold));

  @override
  Widget build(BuildContext context) {
    final flash = _flash;
    if (flash == null) return _frame(context, 0);
    return AnimatedBuilder(
      animation: flash,
      builder: (context, _) => _frame(context, _flashAmount(flash.value)),
    );
  }

  Widget _frame(BuildContext context, double flashAmount) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final light = theme.brightness == Brightness.light;
    final surface = light
        ? scheme.surfaceContainerLowest
        : scheme.surfaceContainerHigh;
    final material = Material(
      color: Color.lerp(surface, scheme.primaryContainer, flashAmount),
      borderRadius: _radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onOpen,
        onLongPress: widget.onMore,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 2, 10),
          child: Row(
            children: [
              widget.lead,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: widget.lines,
                ),
              ),
              const SizedBox(width: 8),
              LinkCountPill(
                count: widget.linkCount,
                tooltip: l10n.connectionsShowConnections,
                onTap: widget.onDrill,
              ),
              IconButton(
                icon: const Icon(Icons.more_vert),
                tooltip: l10n.connectionsLinkActions,
                color: scheme.onSurfaceVariant,
                visualDensity: VisualDensity.compact,
                onPressed: widget.onMore,
              ),
            ],
          ),
        ),
      ),
    );
    final row = light
        ? DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: _radius,
              boxShadow: _lightShadow,
            ),
            child: material,
          )
        : material;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: widget.faded ? Opacity(opacity: _fadedOpacity, child: row) : row,
    );
  }
}
