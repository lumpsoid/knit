import 'package:knit/shared/backup/models/backup_bundle.dart';
import 'package:knit/shared/backup/models/restore_kind.dart';
import 'package:knit/shared/backup/restore_policy.dart';

/// A picked bundle read and staged on disk, waiting to be restored or
/// dropped. It owns its staging directory: `BackupImportRepository.merge`,
/// `replaceDevice` and `discard` each take the handle, so nothing has to
/// remember which bundle was staged last.
final class StagedBackup {
  const StagedBackup({
    required this.bundle,
    required this.deviceAuthor,
    required this.directory,
  });

  final BackupBundle bundle;

  /// This device's public key when the bundle was staged, or null before
  /// onboarding.
  final String? deviceAuthor;

  /// The scratch directory holding the bundle's blobs.
  final String directory;

  /// When the bundle was made.
  int get createdAtMs => bundle.createdAtMs;

  /// How this bundle restores here.
  RestoreKind get kind =>
      const RestorePolicy().decide(deviceAuthor: deviceAuthor, bundle: bundle);
}
