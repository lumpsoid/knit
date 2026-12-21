import 'dart:io';

import 'package:flutter/material.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';

/// A horizontal strip previewing each shared item: a thumbnail for an image,
/// the start of the text for text, an icon and name for any other file.
class SharedPreview extends StatelessWidget {
  const SharedPreview({super.key, required this.items});

  final List<SharedItem> items;

  static const double _height = 96;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            l10n.shareCaptureItemCount(items.length),
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
        SizedBox(
          height: _height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) => _PreviewTile(item: items[i]),
          ),
        ),
      ],
    );
  }
}

class _PreviewTile extends StatelessWidget {
  const _PreviewTile({required this.item});

  final SharedItem item;

  static const double _size = SharedPreview._height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final Widget content = switch (item) {
      SharedText(:final text) => Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          text.trim(),
          maxLines: 5,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall,
        ),
      ),
      SharedFile(:final path, :final mime) when mime.startsWith('image/') =>
        Image.file(
          File(path),
          fit: BoxFit.cover,
          cacheWidth: 256,
          errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
        ),
      SharedFile(:final name, :final mime) => Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              mime.startsWith('audio/')
                  ? Icons.audiotrack_outlined
                  : Icons.insert_drive_file_outlined,
            ),
            const SizedBox(height: 4),
            Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: _size,
        height: _size,
        color: scheme.surfaceContainerHighest,
        child: content,
      ),
    );
  }
}
