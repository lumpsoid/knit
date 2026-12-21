import 'package:flutter/widgets.dart';
import 'package:knit/features/collection_present/present_message.dart';
import 'package:knit/l10n/app_localizations.dart';

extension PresentMessageText on PresentMessage {
  String text(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      PresentMessage.linkOpenFailed => l10n.presentLinkOpenFailed,
    };
  }
}
