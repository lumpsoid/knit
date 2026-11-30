import 'package:flutter/foundation.dart';
import 'package:knit/features/collection/domain/text_selection_tap.dart';

/// The feed's one showing card-text selection, and the tap rule over it
/// ([TextSelectionTap], §4.2). The page owns one; each `CardSelectableText`
/// reports to it, and every card tap asks [admitTap] first.
class CardTextSelection {
  Object? _owner;
  VoidCallback? _clear;
  bool _showingAtPointerDown = false;
  VoidCallback? _clearAtPointerDown;

  /// Whether some card's text selection is showing.
  bool get isShowing => _owner != null;

  /// [owner]'s text now shows a selection; [clear] dismisses it. Replaces
  /// any other showing selection.
  void showing(Object owner, VoidCallback clear) {
    _owner = owner;
    _clear = clear;
  }

  /// [owner]'s selection is gone. Ignored unless [owner] is the showing one.
  void hidden(Object owner) {
    if (identical(_owner, owner)) {
      _owner = null;
      _clear = null;
    }
  }

  /// A pointer went down in the feed: remember whether a selection showed and
  /// its clear callback, before the gesture changes them. A tap that collapses
  /// the selection first still unfocuses the text through that callback.
  void pointerDown() {
    _showingAtPointerDown = isShowing;
    _clearAtPointerDown = _clear;
  }

  /// Whether a card tap may act. A tap that began while a selection showed
  /// only clears it and returns false.
  bool admitTap() {
    final tap = TextSelectionTap.of(
      selectionShowing: _showingAtPointerDown || isShowing,
    );
    final clearAtDown = _clearAtPointerDown;
    _showingAtPointerDown = false;
    _clearAtPointerDown = null;
    switch (tap) {
      case TextSelectionTap.clearOnly:
        // The tap may already have collapsed the selection (`_clear` is then
        // null), so clear through the callback kept at pointer-down.
        if (isShowing) {
          clear();
        } else {
          clearAtDown?.call();
        }
        return false;
      case TextSelectionTap.act:
        return true;
    }
  }

  /// Dismisses the showing selection, if any.
  void clear() {
    final clear = _clear;
    _owner = null;
    _clear = null;
    clear?.call();
  }
}
