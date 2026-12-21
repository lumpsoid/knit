import 'package:knit/features/collection_present/present_screen_port.dart';

/// The presentation screen, shared by every presentation on the stack
/// (§4.9): each one holds it while it shows, and the screen goes back to
/// normal only once the last lets go, so closing a presentation opened on
/// top of another keeps the screen on and the bars hidden. One per app.
final class PresentScreenHold {
  PresentScreenHold(this._screen);

  final PresentScreenPort _screen;
  int _holders = 0;

  /// One more presentation shows. Never throws.
  Future<void> hold() async {
    if (_holders++ == 0) await _screen.enter();
  }

  /// A presentation closed; the last one lets the screen go. Never throws.
  Future<void> release() async {
    if (_holders > 0 && --_holders == 0) await _screen.leave();
  }
}
