import 'package:flutter/material.dart';
import 'package:knit/l10n/app_localizations.dart';

/// One "Mentioned in" row (§8.6.5): the card's text around the mention and its
/// collection's title. A tap opens the card in its collection; Link makes the
/// card→collection link.
class MentionRow extends StatelessWidget {
  const MentionRow({
    super.key,
    required this.preview,
    required this.collectionTitle,
    required this.onOpen,
    required this.onLink,
  });

  final String preview;
  final String collectionTitle;
  final VoidCallback onOpen;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = collectionTitle.trim();
    return ListTile(
      leading: const Icon(Icons.format_quote_outlined),
      title: Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        title.isEmpty ? l10n.labelUntitled : title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: TextButton(onPressed: onLink, child: Text(l10n.actionLink)),
      onTap: onOpen,
    );
  }
}
