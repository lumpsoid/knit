import 'package:knit/features/collection/domain/collection_models.dart';

/// One run of a card's text: plain, or a URL to render as a link (§4.2).
sealed class TextRun {
  const TextRun(this.text);

  /// The run's characters exactly as written in the card.
  final String text;

  @override
  bool operator ==(Object other) =>
      other is TextRun &&
      other.runtimeType == runtimeType &&
      other.text == text;

  @override
  int get hashCode => Object.hash(runtimeType, text);
}

/// Text that is not a link.
final class PlainTextRun extends TextRun {
  const PlainTextRun(super.text);
}

/// A http(s) URL in the card text; [text] is the URL exactly as written.
final class UrlTextRun extends TextRun {
  const UrlTextRun(super.text);
}

/// Splits card text into plain runs and http(s) URL runs (§4.2).
///
/// A URL starts at `http://` or `https://` (any case) at the start of the
/// text or right after a character that is not a letter or digit. It runs to
/// the next whitespace, then trailing punctuation is trimmed off it; the rest
/// must pass [CardKind.isBareUrl] or the text stays plain.
abstract final class TextLinks {
  /// Where a candidate URL starts, through the next whitespace.
  static final RegExp _candidate = RegExp(
    r'(?<![\p{L}\p{N}])https?://\S*',
    caseSensitive: false,
    unicode: true,
  );

  /// Punctuation that ends a sentence, not a URL.
  static const Set<String> trailingPunctuation = {
    '.',
    ',',
    ';',
    ':',
    '!',
    '?',
    "'",
    '"',
    '>',
    ']',
  };

  /// Runs of [text] in order: concatenated, they give [text] back exactly.
  static List<TextRun> split(String text) {
    final runs = <TextRun>[];
    var plainFrom = 0;
    for (final match in _candidate.allMatches(text)) {
      final url = _trimmed(match[0]!);
      if (!CardKind.isBareUrl(url)) continue;
      if (match.start > plainFrom) {
        runs.add(PlainTextRun(text.substring(plainFrom, match.start)));
      }
      runs.add(UrlTextRun(url));
      plainFrom = match.start + url.length;
    }
    if (plainFrom < text.length) {
      runs.add(PlainTextRun(text.substring(plainFrom)));
    }
    return runs;
  }

  /// Whether [text] has at least one URL run.
  static bool hasLinks(String text) =>
      split(text).any((run) => run is UrlTextRun);

  /// [candidate] without trailing punctuation. A closing `)` goes only while
  /// it outnumbers the `(`, so `Foo_(bar)` keeps its parenthesis.
  static String _trimmed(String candidate) {
    var end = candidate;
    while (end.isNotEmpty) {
      final last = end[end.length - 1];
      final drop =
          trailingPunctuation.contains(last) ||
          (last == ')' && _count(end, ')') > _count(end, '('));
      if (!drop) break;
      end = end.substring(0, end.length - 1);
    }
    return end;
  }

  static int _count(String s, String char) => s.split(char).length - 1;
}
