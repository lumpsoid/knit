/// Why a collection couldn't be read to present it.
enum PresentLoadFailure {
  /// The collection is gone (deleted, or never here).
  missing,

  /// The store couldn't be read.
  storage,
}
