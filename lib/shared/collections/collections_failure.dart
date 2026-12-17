/// What [CollectionsRepository] can report. The cause is logged where it is
/// caught.
enum CollectionsFailure {
  /// The store could not be read or written.
  storage,
}
