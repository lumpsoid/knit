/// Folds text for matching: lower-cases it, strips common Latin accents, and
/// treats `ё` as `е`. Every input UTF-16 unit maps to exactly one output unit,
/// so an index into the folded text is the same index into the original —
/// search's snippet highlights and the unlinked-mention spans rely on that.
abstract final class TextFolding {
  /// Accented letter → its base letter. Values must stay one code unit long.
  static const Map<String, String> foldTable = {
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'å': 'a',
    'ā': 'a',
    'ç': 'c',
    'č': 'c',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ē': 'e',
    'ę': 'e',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ī': 'i',
    'ñ': 'n',
    'ń': 'n',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ø': 'o',
    'ō': 'o',
    'ś': 's',
    'š': 's',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ū': 'u',
    'ý': 'y',
    'ÿ': 'y',
    'ź': 'z',
    'ż': 'z',
    'ž': 'z',
    'ё': 'е',
  };

  /// [text] folded: lower-cased, accents stripped, `ё` as `е`.
  static String fold(String text) {
    final out = StringBuffer();
    for (final unit in text.codeUnits) {
      var ch = String.fromCharCode(unit);
      final lower = ch.toLowerCase();
      // A few letters lower-case to two units (e.g. 'İ'); keep those as-is so
      // the one-unit-per-unit mapping holds.
      if (lower.length == 1) ch = lower;
      out.write(foldTable[ch] ?? ch);
    }
    return out.toString();
  }
}
