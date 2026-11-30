import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:knit/core/notes/notes.dart';
import 'package:knit/l10n/app_localizations.dart';

/// A card's text in the Collection feed (§4.2). A text that lays out to more
/// than [LongText.feedLines] lines is cut there, faded at the bottom, and
/// offers "Read more", which opens the whole text in the reader (§4.10). A
/// shorter text, or one with no [onReadMore], shows [child] whole.
///
/// The cut is by laid-out lines, not newlines: a single long paragraph has
/// none. [child] is clipped rather than given `maxLines`, so a selectable text
/// keeps its full height and does not scroll inside itself.
class CollapsibleCardText extends StatelessWidget {
  const CollapsibleCardText({
    super.key,
    required this.text,
    required this.onReadMore,
    required this.child,
    this.style,
  });

  /// The text [child] draws, measured to decide whether it is cut.
  final String text;

  /// The style [child] draws [text] with (merged over the default).
  final TextStyle? style;

  /// Opens the whole text; null shows [child] whole.
  final VoidCallback? onReadMore;

  /// The text widget itself (a `CardSelectableText`).
  final Widget child;

  /// How much narrower a [SelectableText] lays out its text than its box: its
  /// default cursor width (2) plus the caret gap (1).
  static const double _caretMargin = 3;

  @override
  Widget build(BuildContext context) {
    if (onReadMore == null) return child;
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: DefaultTextStyle.of(context).style.merge(style),
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: LongText.feedLines,
        )..layout(maxWidth: math.max(0, constraints.maxWidth - _caretMargin));
        final exceeded = painter.didExceedMaxLines;
        final height = painter.height;
        painter.dispose();
        if (!exceeded) return child;
        final l10n = AppLocalizations.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, Colors.transparent],
                stops: [0, 0.7, 1],
              ).createShader(bounds),
              child: SizedBox(
                height: height,
                child: UnconstrainedBox(
                  constrainedAxis: Axis.horizontal,
                  alignment: AlignmentDirectional.topStart,
                  clipBehavior: Clip.hardEdge,
                  child: child,
                ),
              ),
            ),
            TextButton(
              onPressed: onReadMore,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              child: Text(l10n.collectionCardReadMore),
            ),
          ],
        );
      },
    );
  }
}
