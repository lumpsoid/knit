import 'package:flutter/widgets.dart';
import 'package:knit/features/card_reader/card_reader_message.dart';
import 'package:knit/l10n/app_localizations.dart';

extension CardReaderMessageText on CardReaderMessage {
  String text(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      CardReaderMessage.linkOpenFailed => l10n.cardReaderLinkOpenFailed,
    };
  }
}
