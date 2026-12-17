import 'package:flutter/widgets.dart';
import 'package:knit/features/collection_edit/collection_edit_message.dart';
import 'package:knit/l10n/app_localizations.dart';

extension CollectionEditMessageText on CollectionEditMessage {
  String text(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      CollectionEditMessage.loadFailed => l10n.collectionEditLoadFailed,
      CollectionEditMessage.collectionGone => l10n.collectionEditGone,
      CollectionEditMessage.saveFailed => l10n.collectionEditSaveFailed,
    };
  }
}
