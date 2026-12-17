/// Why a clip did not play.
enum PlaybackFailure {
  /// The attachment's bytes are gone from this device.
  missing,

  /// The platform player could not play, pause, resume or seek it.
  unplayable,
}
