/// What a tap on a feed card does while card text may be selected (§4.2).
///
/// While a card's text selection is showing, the next tap only clears it,
/// so the user can dismiss a selection without opening the actions sheet,
/// following a link or toggling anything. Otherwise the tap acts.
enum TextSelectionTap {
  /// The tap only clears the showing selection.
  clearOnly,

  /// The tap does what it always does.
  act;

  /// The tap's outcome, given whether a selection was showing when it began.
  static TextSelectionTap of({required bool selectionShowing}) =>
      selectionShowing ? clearOnly : act;
}
