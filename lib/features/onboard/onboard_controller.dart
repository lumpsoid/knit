import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:knit/core/files/domain/file_ports.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/onboard/onboard_message.dart';
import 'package:knit/features/onboard/onboard_state.dart';
import 'package:knit/shared/backup/backup_failure.dart';
import 'package:knit/shared/backup/backup_import_repository.dart';
import 'package:knit/shared/backup/models/restore_kind.dart';
import 'package:knit/shared/identity/models/nickname.dart';
import 'package:knit/shared/identity/profile_repository.dart';
import 'package:logging/logging.dart';
import 'package:result_dart/result_dart.dart' as legacy;

/// The onboarding ceremony (spec §5): a new identity from a nickname, or the
/// one a backup brings back. One controller: both paths start at the welcome
/// and end at the same reveal.
final class OnboardController extends ChangeNotifier {
  OnboardController({
    required ProfileRepository profiles,
    required FileSourcePort backupSource,
    required BackupImportRepository backups,
    Logger? logger,
  }) : _profiles = profiles,
       _source = backupSource,
       _backups = backups,
       _log = logger ?? Logger('knit.onboard');

  final ProfileRepository _profiles;
  final FileSourcePort _source;
  final BackupImportRepository _backups;
  final Logger _log;
  bool _disposed = false;

  OnboardState _state = const OnboardWelcome();
  OnboardState get state => _state;

  void _emit(OnboardState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Leaves the welcome for the nickname step, with what was typed before.
  void getStarted() {
    if (_state case OnboardWelcome(:final draft, picking: false)) {
      _emit(OnboardNaming(draft));
    }
  }

  /// Records the nickname as typed so far.
  void typeNickname(String typed) {
    if (_state is OnboardNaming) _emit(OnboardNaming(typed));
  }

  /// Goes on to the explanation once the typed text is a nickname.
  void submitNickname() {
    if (_state case OnboardNaming(:final typed)) {
      if (Nickname.parse(typed) case Ok(value: final nickname)) {
        _emit(OnboardExplaining(nickname));
      }
    }
  }

  /// Steps back one step. Backing out of the passphrase drops the picked
  /// backup. Only the nickname, explain and passphrase steps have a back.
  /// Never throws.
  Future<void> back() async {
    switch (_state) {
      case OnboardNaming(:final typed):
        _emit(OnboardWelcome(draft: typed));
      case OnboardExplaining(:final nickname):
        _emit(OnboardNaming(nickname.value));
      case OnboardPassphrase(:final backup):
        _emit(const OnboardWelcome());
        await _backups.discard(backup);
      case OnboardWelcome() ||
          OnboardGenerating() ||
          OnboardRestoring() ||
          OnboardRevealed():
        break;
    }
  }

  /// Makes this device's identity from the explained nickname. Refused unless
  /// the explain step shows, so a second tap can't run it twice. Ends on the
  /// reveal, or back on the explain step with [OnboardMessage.identityFailed].
  /// Never throws.
  Future<void> generate() async {
    final current = _state;
    if (current is! OnboardExplaining) return;
    final nickname = current.nickname;
    _emit(OnboardGenerating(nickname));

    switch (await _profiles.create(nickname)) {
      case Ok(:final value):
        _emit(OnboardRevealed(value, restored: false));
      case Err():
        _emit(
          OnboardExplaining(nickname, error: OnboardMessage.identityFailed),
        );
    }
  }

  /// Lets the user pick a backup and, when it can restore an identity, asks
  /// for its passphrase. Refused unless the welcome shows with no picker
  /// open. Any other end is the welcome, with an error when there is one to
  /// tell. Never throws.
  Future<void> pickBackup() async {
    final current = _state;
    if (current is! OnboardWelcome || current.picking) return;
    final draft = current.draft;
    _emit(OnboardWelcome(draft: draft, picking: true));

    final String path;
    switch (await _source.pick(extensions: const ['zip'])) {
      case legacy.Ok(value: null):
        _emit(OnboardWelcome(draft: draft));
        return;
      case legacy.Ok(:final value?):
        path = value;
      case legacy.Failure(:final error):
        // The file port doesn't log; it returns result_dart until the picker
        // ports move to core Result.
        _log.severe('Backup pick failed', error.error, error.stackTrace);
        _emit(
          OnboardWelcome(draft: draft, error: OnboardMessage.restoreFailed),
        );
        return;
    }

    switch (await _backups.stage(path)) {
      case Ok(value: final staged)
          when staged.kind == RestoreKind.replaceDevice:
        _emit(OnboardPassphrase(staged));
      case Ok(value: final staged):
        // No identity here and none in the bundle: nothing to restore.
        await _backups.discard(staged);
        _emit(
          OnboardWelcome(draft: draft, error: OnboardMessage.restoreNoIdentity),
        );
      case Err(failure: BackupFailure.corrupt):
        _emit(
          OnboardWelcome(draft: draft, error: OnboardMessage.restoreUnreadable),
        );
      case Err():
        _emit(
          OnboardWelcome(draft: draft, error: OnboardMessage.restoreFailed),
        );
    }
  }

  /// Restores the picked backup with [passphrase]: its keypair becomes this
  /// device's identity and its data is replayed. Refused unless the
  /// passphrase step shows and [passphrase] is not empty, so it runs once.
  /// Ends on the reveal, on the passphrase step with
  /// [OnboardMessage.wrongPassphrase], or on the welcome with why.
  /// Never throws.
  Future<void> restore(String passphrase) async {
    final current = _state;
    if (current is! OnboardPassphrase || passphrase.isEmpty) return;
    final backup = current.backup;
    _emit(OnboardRestoring(backup));

    switch (await _backups.replaceDevice(backup, passphrase)) {
      case Ok():
        switch (await _profiles.load()) {
          case Ok(:final value):
            _emit(OnboardRevealed(value, restored: true));
          case Err():
            _emit(const OnboardWelcome(error: OnboardMessage.restoreFailed));
        }
      case Err(failure: BackupFailure.wrongPassphrase):
        _emit(OnboardPassphrase(backup, error: OnboardMessage.wrongPassphrase));
      case Err(failure: BackupFailure.missingIdentity):
        await _backups.discard(backup);
        _emit(const OnboardWelcome(error: OnboardMessage.restoreNoIdentity));
      case Err():
        // The repository logged the cause and dropped the staged files.
        _emit(const OnboardWelcome(error: OnboardMessage.restoreFailed));
    }
  }

  /// Drops a picked backup still waiting for its passphrase.
  @override
  void dispose() {
    _disposed = true;
    if (_state case OnboardPassphrase(:final backup)) {
      unawaited(_backups.discard(backup));
    }
    super.dispose();
  }
}
