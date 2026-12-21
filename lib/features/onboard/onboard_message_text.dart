import 'package:flutter/widgets.dart';
import 'package:knit/features/onboard/onboard_message.dart';
import 'package:knit/l10n/app_localizations.dart';

extension OnboardMessageText on OnboardMessage {
  String text(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      OnboardMessage.identityFailed => l10n.onboardIdentityError,
      OnboardMessage.restoreUnreadable => l10n.onboardRestoreUnreadable,
      OnboardMessage.restoreNoIdentity => l10n.onboardRestoreNoIdentity,
      OnboardMessage.wrongPassphrase => l10n.onboardRestoreWrongPassphrase,
      OnboardMessage.restoreFailed => l10n.onboardRestoreFailed,
    };
  }
}
