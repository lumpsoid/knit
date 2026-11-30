import 'note_splitter.dart';

/// The user's choices while splitting one long text into cards (§4.2): the
/// parts from [NoteSplitter.split], and which neighbouring gaps are merged
/// back into one card. Immutable; [toggle] returns a new plan, and [pieces]
/// is what the split sheet previews and what gets written.
final class SplitPlan {
  /// A plan over [text]'s parts with nothing merged.
  SplitPlan.of(String text)
    : this._(List.unmodifiable(NoteSplitter.split(text)), const <int>{});

  SplitPlan._(this._parts, this._merged);

  final List<String> _parts;

  /// Gap `i` is the seam between part `i` and part `i + 1`; a merged gap
  /// keeps those two parts in one card.
  final Set<int> _merged;

  /// The parts, in order, as cut from the text.
  List<String> get parts => _parts;

  /// The card texts: consecutive parts joined across each merged gap with
  /// [NoteSplitter.joiner].
  List<String> get pieces {
    final pieces = <String>[];
    for (var i = 0; i < _parts.length; i++) {
      if (i == 0 || !_merged.contains(i - 1)) {
        pieces.add(_parts[i]);
      } else {
        pieces[pieces.length - 1] =
            '${pieces.last}${NoteSplitter.joiner}${_parts[i]}';
      }
    }
    return List.unmodifiable(pieces);
  }

  /// Whether the plan still yields enough cards to split at all.
  bool get splits => pieces.length >= NoteSplitter.minParts;

  /// Whether gap [gap] is merged.
  bool isMerged(int gap) => _merged.contains(gap);

  /// A plan with gap [gap] merged, or split again if it already was. [gap]
  /// must be a seam between two parts, else a [RangeError] is thrown.
  SplitPlan toggle(int gap) {
    if (gap < 0 || gap >= _parts.length - 1) {
      throw RangeError.range(gap, 0, _parts.length - 2, 'gap');
    }
    final next = <int>{..._merged};
    if (!next.remove(gap)) next.add(gap);
    return SplitPlan._(_parts, Set.unmodifiable(next));
  }
}
