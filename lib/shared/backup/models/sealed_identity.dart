import 'package:knit/shared/backup/models/kdf_params.dart';

/// The device keypair as it travels inside a backup bundle (§5 — identity is
/// backed up by backing up the keypair). The public key is in the clear; the
/// secret is encrypted under a key derived from the user's passphrase, with the
/// public key bound as associated data so the two can't be swapped apart.
final class SealedIdentity {
  const SealedIdentity({
    required this.publicKeyHex,
    required this.kdf,
    required this.salt,
    required this.nonce,
    required this.cipherText,
    required this.mac,
  });

  final String publicKeyHex;
  final KdfParams kdf;
  final List<int> salt;
  final List<int> nonce;
  final List<int> cipherText;
  final List<int> mac;
}
