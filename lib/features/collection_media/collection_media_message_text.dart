import 'package:flutter/widgets.dart';
import 'package:knit/features/collection_media/collection_media_message.dart';
import 'package:knit/l10n/app_localizations.dart';

extension CollectionMediaMessageText on CollectionMediaMessage {
  String text(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      CollectionMediaMessage.linkOpenFailed =>
        l10n.collectionMediaLinkOpenFailed,
      CollectionMediaMessage.fileMissing => l10n.collectionMediaFileMissing,
      CollectionMediaMessage.shareFailed => l10n.collectionMediaShareFailed,
    };
  }
}
