/// What [ProfileRepository] can report.
enum ProfileFailure {
  /// The device has no live `profile` record (§7.4.7).
  missing,

  /// The store threw; the cause is logged where it was caught.
  storage,
}
