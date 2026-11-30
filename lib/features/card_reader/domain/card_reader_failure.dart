/// Per-feature failure family for the card reader (result.md §9.3). Carries the
/// original [error] (and [stackTrace] when caught from an exception) so the
/// shell logs the real cause, not a re-typed summary.
sealed class CardReaderFailure {
  const CardReaderFailure(this.error, [this.stackTrace]);

  /// The underlying error: a caught exception, or a domain-condition message.
  final Object error;

  /// The stack trace from the caught exception, when there was one.
  final StackTrace? stackTrace;
}

/// Reading the card failed with an exception.
final class CardReaderReadFailure extends CardReaderFailure {
  const CardReaderReadFailure(super.error, [super.stackTrace]);
}

/// The card does not exist, or it was deleted.
final class CardReaderNotFound extends CardReaderFailure {
  const CardReaderNotFound() : super('card not found');
}
