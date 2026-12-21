import 'package:flutter/foundation.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/identity/models/nickname.dart';
import 'package:knit/features/profile/profile_message.dart';
import 'package:knit/features/profile/profile_outcomes.dart';
import 'package:knit/shared/identity/profile_repository.dart';
import 'package:knit/features/profile/profile_state.dart';

/// The Profile screen: this device's identity and its nickname.
final class ProfileController extends ChangeNotifier {
  ProfileController({required ProfileRepository profiles})
    : _profiles = profiles;

  final ProfileRepository _profiles;
  Future<void>? _loading;
  bool _disposed = false;

  ProfileState _state = const ProfileLoading();
  ProfileState get state => _state;

  void _emit(ProfileState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Reads the profile into [state]. A reload keeps the shown profile until
  /// it lands; a second call while one runs joins it. Never throws.
  Future<void> load() => _loading ??= _load().whenComplete(() {
    _loading = null;
  });

  Future<void> _load() async {
    if (_state is! ProfileLoaded) _emit(const ProfileLoading());
    final result = await _profiles.load();
    // A rename started meanwhile writes a newer profile than this read.
    if (_state case ProfileLoaded(renaming: true)) return;
    switch (result) {
      case Ok(:final value):
        _emit(ProfileLoaded(value));
      case Err():
        _emit(const ProfileFailed(ProfileMessage.loadFailed));
    }
  }

  /// Renames to the nickname typed as [raw]. Refuses while no profile is
  /// shown or another rename runs; on [Renamed] the new nickname is already
  /// in [state]. Never throws.
  Future<RenameOutcome> rename(String raw) async {
    final current = _state;
    if (current is! ProfileLoaded || current.renaming) {
      return const RenameRefused();
    }
    final Nickname nickname;
    switch (Nickname.parse(raw)) {
      case Ok(:final value):
        nickname = value;
      case Err(failure: NicknameError.blank):
        return const RenameInvalid(ProfileMessage.nicknameBlank);
      case Err(failure: NicknameError.tooLong):
        return const RenameInvalid(ProfileMessage.nicknameTooLong);
    }
    if (nickname.value == current.profile.nickname) {
      return const RenameUnchanged();
    }
    _emit(ProfileLoaded(current.profile, renaming: true));

    final result = await _profiles.rename(nickname);
    switch (result) {
      case Ok(:final value):
        _emit(ProfileLoaded(value));
        return const Renamed();
      case Err():
        _emit(ProfileLoaded(current.profile));
        return const RenameFailed(ProfileMessage.renameFailed);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
