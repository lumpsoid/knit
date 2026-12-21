/// The screen while a presentation shows (§4.9): kept on, with the system
/// bars hidden. A boundary: the wakelock and the platform's system UI.
/// Implementations never throw; they log what they catch.
abstract interface class PresentScreenPort {
  /// Keep the screen on and hide the system bars.
  Future<void> enter();

  /// Let the screen sleep and bring the system bars back.
  Future<void> leave();
}
