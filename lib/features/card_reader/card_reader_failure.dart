/// What [CardReaderRepository] can report.
enum CardReaderFailure {
  /// The card, or its collection, does not exist or was deleted.
  missing,

  /// The store threw; the cause is logged where it was caught.
  storage,
}
