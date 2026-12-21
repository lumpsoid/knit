import 'package:flutter/material.dart';

/// A link item: its URL and date.
class MediaLinkRow extends StatelessWidget {
  const MediaLinkRow({
    super.key,
    required this.url,
    required this.date,
    required this.onTap,
    required this.onLongPress,
  });

  final String url;
  final String date;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(Icons.link, size: 32, color: theme.colorScheme.primary),
      title: Text(url, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(date),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}
