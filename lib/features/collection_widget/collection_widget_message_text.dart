import 'package:flutter/widgets.dart';
import 'package:knit/features/collection_widget/collection_widget_message.dart';
import 'package:knit/l10n/app_localizations.dart';

extension CollectionWidgetMessageText on CollectionWidgetMessage {
  String text(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      CollectionWidgetMessage.bindFailed => l10n.collectionWidgetSaveError,
    };
  }
}
