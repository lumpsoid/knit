/// Where a long text cuts into cards (§4.2 split into cards): at runs of one
/// or more blank lines, a blank line being empty or whitespace only. Single
/// newlines never cut, and no heading is detected. Pure, so the split sheet,
/// its preview and the write path agree on the parts.
library;

/// The split rule for a long note (§4.2). Stateless, so it is a class of
/// static rules.
abstract final class NoteSplitter {
  /// How many parts a text needs before it can be split at all.
  static const int minParts = 2;

  /// What re-joins parts merged back together (one blank line apart).
  static const String joiner = '\n\n';

  /// The parts of [text] in order: each trimmed, empty ones dropped.
  static List<String> split(String text) {
    final parts = <String>[];
    final current = <String>[];

    void flush() {
      final part = current.join('\n').trim();
      if (part.isNotEmpty) parts.add(part);
      current.clear();
    }

    for (final line in text.split('\n')) {
      if (line.trim().isEmpty) {
        flush();
      } else {
        current.add(line);
      }
    }
    flush();
    return parts;
  }

  /// Whether [text] yields enough parts to offer the split.
  static bool canSplit(String text) => split(text).length >= minParts;
}
