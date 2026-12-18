/// What [LinksRepository] can report. The cause is logged where it is
/// caught.
enum LinksFailure {
  /// The store (or the device-local recents) could not be read or written.
  storage,
}
