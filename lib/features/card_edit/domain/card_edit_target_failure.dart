/// What [CardEditTargetRepository] can report.
enum CardEditTargetFailure {
  /// The card does not exist or was deleted.
  missing,

  /// The store threw; the cause is logged where it was caught.
  storage,
}
