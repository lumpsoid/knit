/// The outcome of an operation that either succeeds with a [T] or fails with
/// an [F]. Match it with a `switch`; there is no accessor that throws.
///
/// Boundaries return it instead of throwing: the implementation catches and
/// returns [Err], so nothing above a boundary needs `try`/`catch`.
sealed class Result<T, F> {
  const Result();
}

/// The success case, holding the operation's [value].
final class Ok<T, F> extends Result<T, F> {
  const Ok(this.value);

  final T value;
}

/// The failure case, holding what went wrong.
final class Err<T, F> extends Result<T, F> {
  const Err(this.failure);

  final F failure;
}
