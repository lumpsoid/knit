import 'package:knit/shared/backup/models/staged_backup.dart';

/// Async-work descriptors for Onboard (fcis.md §6.4).
sealed class OnboardEffect {
  const OnboardEffect();
}

/// Provision the identity + publish the profile for [nickname].
class CreateIdentityEffect extends OnboardEffect {
  const CreateIdentityEffect(this.nickname);
  final String nickname;
}

/// Leave onboarding for the timeline (shell pushes the navigate UiEffect).
class EnterAppEffect extends OnboardEffect {
  const EnterAppEffect();
}

/// Open the file picker for a backup and plan its restore.
class PickBackupEffect extends OnboardEffect {
  const PickBackupEffect();
}

/// Unseal [staged]'s keypair with [passphrase], adopt it, replay the data.
class RestoreBackupEffect extends OnboardEffect {
  const RestoreBackupEffect(this.staged, this.passphrase);
  final StagedBackup staged;
  final String passphrase;
}

/// Drop the staged files of [staged], a restore that was abandoned.
class DiscardRestoreEffect extends OnboardEffect {
  const DiscardRestoreEffect(this.staged);
  final StagedBackup staged;
}
