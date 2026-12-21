/// This device's own identity (spec §5/§7.4.7): the nickname on the signed
/// `profile` record, plus the public key (the real identity) and its
/// fingerprint.
final class Profile {
  const Profile({
    required this.nickname,
    required this.publicKeyHex,
    required this.fingerprint,
  });

  /// As stored. Empty when the record carries none; a remote edit may hold
  /// any string, so this is not a [Nickname].
  final String nickname;

  /// Lowercase hex. Never changes.
  final String publicKeyHex;

  /// First 4 hex chars of `SHA-256(pubkey)` (§5), stable per key.
  final String fingerprint;

  /// `nickname#a4f9`, the human handle (§5).
  String get handle => '$nickname#$fingerprint';
}
