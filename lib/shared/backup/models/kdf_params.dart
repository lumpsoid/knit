/// The key-derivation settings a `SealedIdentity` was sealed with. Stored in
/// the bundle so a later reader derives the same key even if the defaults
/// change.
final class KdfParams {
  const KdfParams({
    required this.memoryKib,
    required this.iterations,
    required this.parallelism,
  });

  /// Argon2id at the OWASP minimum (19 MiB, 2 passes, 1 lane): slow enough to
  /// make guessing a passphrase costly, fast enough for a phone.
  static const recommended = KdfParams(
    memoryKib: 19456,
    iterations: 2,
    parallelism: 1,
  );

  final int memoryKib;
  final int iterations;
  final int parallelism;
}
