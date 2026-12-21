import 'package:knit/core/result.dart';
import 'package:knit/features/onboard/onboard_message.dart';
import 'package:knit/shared/backup/models/staged_backup.dart';
import 'package:knit/shared/identity/models/nickname.dart';
import 'package:knit/shared/identity/models/profile.dart';

/// Where the onboarding ceremony is (spec §5): welcome → nickname → explain +
/// Generate → generating → reveal. The welcome also restores a backup:
/// passphrase → restoring → the same reveal.
sealed class OnboardState {
  const OnboardState();
}

/// The first step. [draft] is the nickname typed before backing out to here;
/// [picking] while the backup file picker is open; [error] tells why the last
/// restore didn't go through.
final class OnboardWelcome extends OnboardState {
  const OnboardWelcome({this.draft = '', this.picking = false, this.error});

  final String draft;
  final bool picking;
  final OnboardMessage? error;
}

/// Typing a nickname; [typed] is the text as it stands.
final class OnboardNaming extends OnboardState {
  const OnboardNaming(this.typed);

  final String typed;

  /// Whether [typed] is a nickname, so the step can go on.
  bool get canContinue => Nickname.parse(typed) is Ok;
}

/// The identity explained, waiting for Generate. [error] when the last
/// Generate failed.
final class OnboardExplaining extends OnboardState {
  const OnboardExplaining(this.nickname, {this.error});

  final Nickname nickname;
  final OnboardMessage? error;
}

/// The keypair is being made and the profile signed.
final class OnboardGenerating extends OnboardState {
  const OnboardGenerating(this.nickname);

  final Nickname nickname;
}

/// A picked [backup] waits for its passphrase. [error] when the last one
/// didn't open it.
final class OnboardPassphrase extends OnboardState {
  const OnboardPassphrase(this.backup, {this.error});

  final StagedBackup backup;
  final OnboardMessage? error;
}

/// [backup] is replacing this device's (empty) data.
final class OnboardRestoring extends OnboardState {
  const OnboardRestoring(this.backup);

  final StagedBackup backup;
}

/// The identity this device now holds; [restored] when it came from a backup
/// (a "welcome back").
final class OnboardRevealed extends OnboardState {
  const OnboardRevealed(this.profile, {required this.restored});

  final Profile profile;
  final bool restored;
}
