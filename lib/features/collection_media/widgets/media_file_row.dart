import 'package:flutter/material.dart';
import 'package:knit/core/attachments/presentation/byte_size.dart';
import 'package:knit/features/collection_media/widgets/media_row_subtitle.dart';
import 'package:knit/l10n/app_localizations.dart';

/// A file item: its name, size, caption and date.
class MediaFileRow extends StatelessWidget {
  const MediaFileRow({
    super.key,
    required this.name,
    required this.size,
    required this.caption,
    required this.date,
    required this.onTap,
    required this.onLongPress,
  });

  final String? name;
  final int? size;
  final String? caption;
  final String date;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final label = name?.trim();
    final size = this.size;
    return ListTile(
      leading: Icon(
        Icons.insert_drive_file_outlined,
        size: 32,
        color: theme.colorScheme.primary,
      ),
      title: Text(
        label == null || label.isEmpty ? l10n.collectionCardFile : label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: mediaRowSubtitle(
        caption,
        size == null ? date : '${formatByteSize(size)} · $date',
      ),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}
