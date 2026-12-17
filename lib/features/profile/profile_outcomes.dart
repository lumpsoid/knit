import 'package:knit/features/profile/profile_message.dart';

/// How [ProfileController.rename] ended.
sealed class RenameOutcome {
  const RenameOutcome();
}

/// The new nickname is written and on screen.
final class Renamed extends RenameOutcome {
  const Renamed();
}

/// The nickname typed is the current one; nothing was written.
final class RenameUnchanged extends RenameOutcome {
  const RenameUnchanged();
}

/// Not now: no profile is loaded, or a rename is already being written.
final class RenameRefused extends RenameOutcome {
  const RenameRefused();
}

/// The typed nickname is not one; nothing was written.
final class RenameInvalid extends RenameOutcome {
  const RenameInvalid(this.message);

  final ProfileMessage message;
}

/// The write failed; the old nickname stays.
final class RenameFailed extends RenameOutcome {
  const RenameFailed(this.message);

  final ProfileMessage message;
}
