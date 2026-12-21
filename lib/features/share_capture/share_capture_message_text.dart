import 'package:flutter/widgets.dart';
import 'package:knit/features/share_capture/share_capture_message.dart';
import 'package:knit/l10n/app_localizations.dart';

extension ShareCaptureMessageText on ShareCaptureMessage {
  String text(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      ShareCaptureMessage.saveFailed => l10n.shareCaptureSaveError,
    };
  }
}
