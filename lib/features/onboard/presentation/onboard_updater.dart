import 'package:fcis_core/fcis_core.dart';
import 'package:knit/features/onboard/presentation/onboard_action.dart';
import 'package:knit/features/onboard/presentation/onboard_effect.dart';
import 'package:knit/features/onboard/presentation/onboard_state.dart';

/// Pure reducer for the onboarding ceremony (fcis.md §6.1/§6.5). Drives the
/// step machine; the keypair generation + profile write is a single effect, as
/// are picking a backup and restoring it.
class OnboardUpdater
    implements Updater<OnboardState, OnboardAction, OnboardEffect> {
  const OnboardUpdater();

  @override
  (OnboardState, List<OnboardEffect>?) update(
    OnboardState state,
    OnboardAction action,
  ) {
    switch (action) {
      case ViewAttached():
        // Each mount is a fresh ceremony — after "Reset identity" the cached
        // controller may still hold the last run's reveal.
        return (const OnboardState(), null);
      case DeactivateFeature():
        return (state, null);

      case GetStartedTapped():
        // Leaving the welcome drops any restore error shown there.
        return (
          OnboardState(step: OnboardStep.nickname, nickname: state.nickname),
          null,
        );

      case NicknameChanged(:final value):
        return (state.copyWith(nickname: value), null);

      case NicknameSubmitted():
        if (!state.canContinueFromNickname) return (state, null);
        return (state.copyWith(step: OnboardStep.explainIdentity), null);

      case BackTapped():
        // Backing out of the passphrase step abandons the held bundle.
        return (
          _back(state),
          switch (state.restoreBackup) {
            final staged? when state.step == OnboardStep.restorePassphrase => [
              DiscardRestoreEffect(staged),
            ],
            _ => null,
          },
        );

      case GenerateIdentityTapped():
        // Fresh state clears any prior error and shows the generating moment.
        return (
          OnboardState(step: OnboardStep.generating, nickname: state.nickname),
          [CreateIdentityEffect(state.nickname.trim())],
        );

      case IdentityCreated(:final card):
        return (state.copyWith(step: OnboardStep.reveal, identity: card), null);

      case IdentityCreationFailed():
        return (
          OnboardState(
            step: OnboardStep.explainIdentity,
            nickname: state.nickname,
            hasError: true,
          ),
          null,
        );

      case EnterAppTapped():
        return (state, const [EnterAppEffect()]);

      case RestoreTapped():
        return (const OnboardState(), const [PickBackupEffect()]);

      case RestorePickCancelled():
        return (state, null);

      case RestorePicked(:final staged):
        return (
          OnboardState(
            step: OnboardStep.restorePassphrase,
            restoreBackup: staged,
          ),
          null,
        );

      case RestoreRejected(:final error):
        return (OnboardState(restoreError: error), null);

      case RestorePassphraseSubmitted(:final passphrase):
        final staged = state.restoreBackup;
        if (staged == null || passphrase.isEmpty) return (state, null);
        return (
          OnboardState(step: OnboardStep.restoring, restoreBackup: staged),
          [RestoreBackupEffect(staged, passphrase)],
        );

      case RestorePassphraseRejected():
        return (
          OnboardState(
            step: OnboardStep.restorePassphrase,
            restoreBackup: state.restoreBackup,
            restoreError: OnboardRestoreError.wrongPassphrase,
          ),
          null,
        );

      case IdentityRestored(:final card):
        return (
          OnboardState(
            step: OnboardStep.reveal,
            nickname: card.nickname,
            identity: card,
            restored: true,
          ),
          null,
        );
    }
  }

  OnboardState _back(OnboardState state) => switch (state.step) {
    OnboardStep.nickname => state.copyWith(step: OnboardStep.welcome),
    OnboardStep.explainIdentity => state.copyWith(step: OnboardStep.nickname),
    OnboardStep.restorePassphrase => const OnboardState(),
    _ => state,
  };
}
