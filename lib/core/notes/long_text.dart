/// When a text is long enough for the full-screen editor, how many lines it
/// shows in the feed, and how big it reads (§4.2/§4.3): the thresholds the
/// composer, Card Edit, the feed and the reader share.
library;

/// Long-note measures for a text. Stateless, so it is a class of static rules.
abstract final class LongText {
  /// Lines from which the full-screen editor is offered.
  static const int editorLines = 5;

  /// Characters from which the full-screen editor is offered.
  static const int editorChars = 280;

  /// Laid-out lines a card's text shows in the Collection feed (§4.2); a
  /// longer text is cut there, faded, and offers the reader (§4.10).
  static const int feedLines = 12;

  static final RegExp _word = RegExp(r'\S+');

  /// Whether [text] is long enough to offer the full-screen editor: a line
  /// count of [editorLines] (so [editorLines] - 1 newlines) or more, or
  /// [editorChars] characters or more.
  static bool wantsEditor(String text) =>
      _newlines(text) >= editorLines - 1 || text.length >= editorChars;

  /// The words in [text]: runs of non-whitespace characters.
  static int wordCount(String text) => _word.allMatches(text).length;

  static int _newlines(String text) => text.split('\n').length - 1;
}
