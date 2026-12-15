import 'package:flutter/material.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The small muted "Archived" marker (§3.4) a link target carries: the
/// archive [icon] and the word, in [color] over [style]. The feed's link
/// tiles and the Connections rows both draw it.
class ArchivedMarker extends StatelessWidget {
  const ArchivedMarker({super.key, required this.color, this.style});

  /// The archive glyph, also on its own where there's no room for the word
  /// (the feed's link chips).
  static const IconData icon = Icons.inventory_2_outlined;

  final Color color;

  /// The label's text style; [color] is applied over it.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(
          AppLocalizations.of(context).linkArchived,
          style: (style ?? const TextStyle()).copyWith(color: color),
        ),
      ],
    );
  }
}
