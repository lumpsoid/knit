import 'package:knit/core/result.dart';
import 'package:knit/shared/backup/backup_failure.dart';
import 'package:knit/shared/backup/models/sealed_identity.dart';
import 'package:knit/sync/identity/identity.dart';

/// Seals the device keypair under a user passphrase for the backup bundle, and
/// opens it again on restore. The one place the KDF + cipher live. Never
/// throws.
abstract interface class IdentityKeyCipher {
  /// The sealed keypair, or [BackupFailure.storage] when sealing failed.
  Future<Result<SealedIdentity, BackupFailure>> seal(
    Keypair keypair,
    String passphrase,
  );

  /// The keypair, or [BackupFailure.wrongPassphrase] when [passphrase] doesn't
  /// open [sealed].
  Future<Result<Keypair, BackupFailure>> open(
    SealedIdentity sealed,
    String passphrase,
  );
}
