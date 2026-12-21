import 'package:flutter/widgets.dart';
import 'package:knit/features/profile/profile_message.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/identity/models/nickname.dart';

extension ProfileMessageText on ProfileMessage {
  String text(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      ProfileMessage.loadFailed => l10n.profileLoadError,
      ProfileMessage.nicknameBlank => l10n.profileNicknameBlank,
      ProfileMessage.nicknameTooLong => l10n.nicknameTooLong(
        Nickname.maxLength,
      ),
      ProfileMessage.renameFailed => l10n.profileRenameFailed,
    };
  }
}
