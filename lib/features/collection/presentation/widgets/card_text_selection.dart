import 'package:flutter/foundation.dart';
import 'package:knit/features/collection/domain/text_selection_tap.dart';

/// The feed's one showing card-text selection, and the tap rule over it
/// ([TextSelectionTap], §4.2). The page owns one; each `CardSelectableText`
/// reports to it, and every card tap asks [admitTap] first.
class CardTextSelection {
  Object? _owner;
  VoidCallback? _clear;
  bool _showingAtPointerDown = false;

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

  /// A pointer went down in the feed: remember whether a selection showed,
  /// before the gesture changes it.
  void pointerDown() => _showingAtPointerDown = isShowing;

  /// Whether a card tap may act. A tap that began while a selection showed
  /// only clears it and returns false.
  bool admitTap() {
    final tap = TextSelectionTap.of(
      selectionShowing: _showingAtPointerDown || isShowing,
    );
    _showingAtPointerDown = false;
    switch (tap) {
      case TextSelectionTap.clearOnly:
        clear();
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
