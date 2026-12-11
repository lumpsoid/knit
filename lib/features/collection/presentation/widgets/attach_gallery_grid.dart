import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:knit/l10n/app_localizations.dart';

/// Gallery's body with library access (§4.2): a Camera tile, the recent
/// photos newest first in three columns, and a last "All photos…" tile (the
/// system picker). A tap picks or unpicks a photo; picked ones shrink a little
/// and carry their number in the pick order. With [limited] access a banner
/// leads, with "Manage".
///
/// Takes primitives (widgets.md §1): photo ids, and functions for what each
/// one shows. Thumbnails come from [thumbnail], which caches them; one already
/// read ([readThumbnail]) shows on the cell's first frame, so coming back to
/// Gallery doesn't blank the grid. The scroll offset survives a mode switch.
class AttachGalleryGrid extends StatelessWidget {
  const AttachGalleryGrid({
    super.key,
    required this.photoIds,
    required this.pickNumberOf,
    required this.isLoading,
    required this.thumbnail,
    required this.readThumbnail,
    required this.onToggle,
    required this.onCamera,
    required this.onBrowse,
    required this.onNearEnd,
    this.limited = false,
    this.onManage,
  });

  final List<String> photoIds;
  final int? Function(String id) pickNumberOf;
  final bool Function(String id) isLoading;
  final Future<Uint8List?> Function(String id) thumbnail;
  final Uint8List? Function(String id) readThumbnail;
  final ValueChanged<String> onToggle;
  final VoidCallback onCamera;
  final VoidCallback onBrowse;

  /// The grid scrolled close to its end: time for the next page.
  final VoidCallback onNearEnd;
  final bool limited;
  final VoidCallback? onManage;

  /// How close to the end (in pixels) the next page is asked for.
  static const double _nearEnd = 600;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < _nearEnd) onNearEnd();
        return false;
      },
      child: CustomScrollView(
        key: const PageStorageKey('attach-gallery-grid'),
        slivers: [
          if (limited)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.collectionAttachLimitedBanner,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: onManage,
                      child: Text(l10n.collectionAttachManage),
                    ),
                  ],
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
              ),
              itemCount: photoIds.length + 2,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _ActionTile(
                    icon: Icons.photo_camera_outlined,
                    label: l10n.collectionPhotoSourceCamera,
                    dark: true,
                    onTap: onCamera,
                  );
                }
                if (index == photoIds.length + 1) {
                  return _ActionTile(
                    icon: Icons.photo_library_outlined,
                    label: l10n.collectionAttachAllPhotos,
                    onTap: onBrowse,
                  );
                }
                final id = photoIds[index - 1];
                return _PhotoCell(
                  key: ValueKey(id),
                  thumbnail: thumbnail(id),
                  thumbnailNow: readThumbnail(id),
                  number: pickNumberOf(id),
                  loading: isLoading(id),
                  onTap: () => onToggle(id),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoCell extends StatelessWidget {
  const _PhotoCell({
    super.key,
    required this.thumbnail,
    required this.thumbnailNow,
    required this.number,
    required this.loading,
    required this.onTap,
  });

  final Future<Uint8List?> thumbnail;

  /// The thumbnail when it has been read already.
  final Uint8List? thumbnailNow;

  /// Place in the pick order; null ⇒ not picked.
  final int? number;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final number = this.number;
    final picked = number != null;
    return Semantics(
      button: true,
      selected: picked,
      child: GestureDetector(
        onTap: onTap,
        child: ColoredBox(
          color: scheme.surfaceContainerHighest,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedScale(
                scale: picked ? 0.88 : 1,
                duration: const Duration(milliseconds: 150),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(picked ? 8 : 0),
                  child: FutureBuilder<Uint8List?>(
                    future: thumbnail,
                    initialData: thumbnailNow,
                    builder: (context, snapshot) {
                      final bytes = snapshot.data;
                      if (bytes == null) return const SizedBox.expand();
                      return Image.memory(
                        bytes,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                      );
                    },
                  ),
                ),
              ),
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: picked ? scheme.primary : Colors.black26,
                    border: Border.all(
                      color: picked ? scheme.primary : Colors.white,
                      width: 2,
                    ),
                  ),
                  child: loading
                      ? const SizedBox.square(
                          dimension: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : picked
                      ? Text(
                          '$number',
                          style: TextStyle(
                            color: scheme.onPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.dark = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// The camera's tile: a dark "viewfinder".
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = dark ? Colors.white : theme.colorScheme.onSurfaceVariant;
    return Material(
      color: dark
          ? const Color(0xFF1F2328)
          : theme.colorScheme.surfaceContainerHighest,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 30, color: fg),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
