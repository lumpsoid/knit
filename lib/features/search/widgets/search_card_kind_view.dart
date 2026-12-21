import 'package:flutter/material.dart';
import 'package:knit/features/search/models/search_card_kind.dart';
import 'package:knit/l10n/app_localizations.dart';

/// How a card kind is drawn: the hit row's icon and the Kind chips'.
extension SearchCardKindView on SearchCardKind {
  IconData get icon => switch (this) {
    SearchCardKind.image => Icons.image_outlined,
    SearchCardKind.audio => Icons.mic_none,
    SearchCardKind.file => Icons.insert_drive_file_outlined,
    SearchCardKind.link => Icons.link,
    SearchCardKind.text => Icons.notes,
  };

  String label(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      SearchCardKind.text => l10n.searchKindText,
      SearchCardKind.image => l10n.searchKindImage,
      SearchCardKind.link => l10n.searchKindLink,
      SearchCardKind.file => l10n.searchKindFile,
      SearchCardKind.audio => l10n.searchKindAudio,
    };
  }
}
