import 'package:knit/features/profile/models/profile.dart';
import 'package:knit/features/profile/profile_message.dart';

/// What the Profile screen shows.
sealed class ProfileState {
  const ProfileState();
}

/// The first read has not landed.
final class ProfileLoading extends ProfileState {
  const ProfileLoading();
}

/// The read failed; a retry goes back through [ProfileLoading].
final class ProfileFailed extends ProfileState {
  const ProfileFailed(this.message);

  final ProfileMessage message;
}

/// The profile is on screen; [renaming] while a rename is being written.
final class ProfileLoaded extends ProfileState {
  const ProfileLoaded(this.profile, {this.renaming = false});

  final Profile profile;
  final bool renaming;
}
