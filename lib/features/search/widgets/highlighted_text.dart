import 'package:flutter/material.dart';
import 'package:knit/features/search/models/match_range.dart';

/// [text] with the [ranges] drawn bold on a tinted background.
final class HighlightedText extends StatelessWidget {
  const HighlightedText({super.key, required this.text, required this.ranges});

  final String text;
  final List<MatchRange> ranges;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final highlight = TextStyle(
      fontWeight: FontWeight.bold,
      backgroundColor: scheme.primaryContainer,
      color: scheme.onPrimaryContainer,
    );
    final spans = <TextSpan>[];
    var at = 0;
    for (final r in ranges) {
      if (r.start > at) spans.add(TextSpan(text: text.substring(at, r.start)));
      spans.add(
        TextSpan(text: text.substring(r.start, r.end), style: highlight),
      );
      at = r.end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return Text.rich(
      TextSpan(children: spans),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}
