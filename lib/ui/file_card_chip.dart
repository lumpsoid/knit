import 'package:flutter/material.dart';
import 'package:knit/core/attachments/presentation/byte_size.dart';
import 'package:knit/l10n/app_localizations.dart';

/// A file card's in-feed chip: a file-type icon, the attachment's name, and its
/// size. Tapping it shares the file through the system sheet (via [onTap]); a
/// null [onTap] (e.g. a missing attachment) leaves it inert so the bubble's own
/// tap (the actions sheet) still fires.
class FileCardChip extends StatelessWidget {
  const FileCardChip({
    super.key,
    required this.name,
    required this.size,
    required this.onTap,
  });

  /// The attachment's file name; null or blank shows the generic label.
  final String? name;

  /// The attachment's size in bytes; null hides it.
  final int? size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final name = this.name?.trim();
    final size = this.size;
    final chip = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 240),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.insert_drive_file_outlined,
            size: 32,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name == null || name.isEmpty ? l10n.collectionCardFile : name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (size != null)
                  Text(
                    formatByteSize(size),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return GestureDetector(onTap: onTap, child: chip);
  }
}
