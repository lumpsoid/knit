import 'package:knit/shared/text/text_folding.dart';

/// Typed text ready to match: the folded whole [phrase] (whitespace
/// collapsed) and its distinct [terms], in order.
final class FoldedPhrase {
  const FoldedPhrase._(this.phrase, this.terms);

  factory FoldedPhrase.parse(String raw) {
    final phrase = TextFolding.fold(
      raw.trim(),
    ).split(_whitespace).where((t) => t.isNotEmpty).join(' ');
    final terms = phrase.isEmpty ? const <String>[] : phrase.split(' ');
    return FoldedPhrase._(phrase, terms.toSet().toList(growable: false));
  }

  static final RegExp _whitespace = RegExp(r'\s+');

  final String phrase;
  final List<String> terms;

  bool get isEmpty => terms.isEmpty;
}
