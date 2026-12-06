import 'package:result_dart/result_dart.dart';
import 'package:knit/features/backup/domain/backup_failure.dart';
import 'package:knit/features/backup/domain/backup_models.dart';

/// Restores a backup bundle into the local store by replaying its signed ops
/// through the merge-core (re-verify + dedup + skew guard) and rehydrating the
/// content-addressed blobs.
abstract interface class BackupImportRepository {
  /// Read the bundle at [path] (the path of a picked backup file) and decide
  /// how it restores onto this device.
  Future<Result<RestorePlan, BackupFailure>> plan(String path);

  /// Replay [bundle] onto the current identity ([RestoreKind.merge]).
  Future<Result<ImportSummary, BackupFailure>> merge(BackupBundle bundle);

  /// Unseal the bundle's keypair with [passphrase], erase this device, adopt
  /// the keypair, then replay [bundle] ([RestoreKind.replaceDevice]). A wrong
  /// passphrase fails before anything is erased.
  Future<Result<ImportSummary, BackupFailure>> replaceDevice(
    BackupBundle bundle,
    String passphrase,
  );

  /// Deletes the files the last [plan] staged, when it is dropped without
  /// being merged or replayed. Applying already clears them; then this does
  /// nothing.
  Future<void> discard();
}
