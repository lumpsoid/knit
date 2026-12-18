import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart' as crypto;
import 'package:cryptography/dart.dart';
import 'package:logging/logging.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/backup/backup_failure.dart';
import 'package:knit/shared/backup/identity_key_cipher.dart';
import 'package:knit/shared/backup/models/kdf_params.dart';
import 'package:knit/shared/backup/models/sealed_identity.dart';
import 'package:knit/sync/identity/identity.dart';

/// [IdentityKeyCipher] over `package:cryptography`: the passphrase is stretched
/// with Argon2id ([KdfParams]) into a 256-bit key that seals the secret with
/// XChaCha20-Poly1305, the public key bound as associated data.
///
/// Argon2id is pure Dart and deliberately slow, so it runs on a background
/// isolate to keep the UI responsive. Tests pass tiny [params].
final class Argon2IdentityKeyCipher implements IdentityKeyCipher {
  Argon2IdentityKeyCipher({
    this.params = KdfParams.recommended,
    Random? random,
    Logger? logger,
  }) : _random = random ?? Random.secure(),
       _log = logger ?? Logger('knit.backup');

  final KdfParams params;
  final Random _random;
  final Logger _log;

  static const int _saltLength = 16;

  static final crypto.Cipher _aead = crypto.Xchacha20.poly1305Aead();

  @override
  Future<Result<SealedIdentity, BackupFailure>> seal(
    Keypair keypair,
    String passphrase,
  ) async {
    try {
      final salt = List<int>.generate(_saltLength, (_) => _random.nextInt(256));
      final key = await _deriveKey(passphrase, salt, params);
      final box = await _aead.encrypt(
        keypair.secretKey,
        secretKey: key,
        nonce: _aead.newNonce(),
        aad: utf8.encode(keypair.publicKeyHex),
      );
      return Ok(
        SealedIdentity(
          publicKeyHex: keypair.publicKeyHex,
          kdf: params,
          salt: salt,
          nonce: box.nonce,
          cipherText: box.cipherText,
          mac: box.mac.bytes,
        ),
      );
    } catch (e, st) {
      _log.severe('Sealing the keypair failed', e, st);
      return const Err(BackupFailure.storage);
    }
  }

  @override
  Future<Result<Keypair, BackupFailure>> open(
    SealedIdentity sealed,
    String passphrase,
  ) async {
    try {
      final key = await _deriveKey(passphrase, sealed.salt, sealed.kdf);
      final secret = await _aead.decrypt(
        crypto.SecretBox(
          sealed.cipherText,
          nonce: sealed.nonce,
          mac: crypto.Mac(sealed.mac),
        ),
        secretKey: key,
        aad: utf8.encode(sealed.publicKeyHex),
      );
      return Ok(Keypair(publicKeyHex: sealed.publicKeyHex, secretKey: secret));
    } on crypto.SecretBoxAuthenticationError {
      return const Err(BackupFailure.wrongPassphrase);
    } catch (e, st) {
      _log.severe('Opening the keypair failed', e, st);
      return const Err(BackupFailure.storage);
    }
  }

  static Future<crypto.SecretKey> _deriveKey(
    String passphrase,
    List<int> salt,
    KdfParams kdf,
  ) async {
    final bytes = await Isolate.run(() async {
      final argon = DartArgon2id(
        memory: kdf.memoryKib,
        iterations: kdf.iterations,
        parallelism: kdf.parallelism,
        hashLength: 32,
      );
      final key = await argon.deriveKeyFromPassword(
        password: passphrase,
        nonce: salt,
      );
      return key.extractBytes();
    });
    return crypto.SecretKey(bytes);
  }
}
