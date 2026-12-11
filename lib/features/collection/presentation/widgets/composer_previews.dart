import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:knit/core/attachments/presentation/byte_size.dart';
import 'package:knit/l10n/app_localizations.dart';

/// One staged photo in a [PendingImagesPreview] — a widget-owned view-model
/// (widgets.md §1): its [bytes], and whether the optimiser is working on it.
@immutable
class PendingImageThumb {
  const PendingImageThumb({required this.bytes, this.optimizing = false});

  final Uint8List bytes;
  final bool optimizing;
}

/// The picked-but-unsent photos shown above the composer (§4.2), in pick
/// order: one send makes one image card holding them all. Each thumbnail's ✕
/// drops that photo via [onRemove]; the trailing "+" tile ([onAdd]) picks more.
///
/// Under them sits their size and the opt-in "Optimize size" chip: when it is
/// on, the size shows what the smaller copies save. Optimizing is a phase of
/// its own: the photo being worked on dims under a spinner and the line says
/// what is happening and that it takes a moment (turning the chip off cancels
/// it). [onOptimizeChanged] is null when no photo's format can be optimized,
/// which hides the chip.
class PendingImagesPreview extends StatelessWidget {
  const PendingImagesPreview({
    super.key,
    required this.images,
    required this.size,
    required this.onRemove,
    required this.onAdd,
    this.optimize = false,
    this.optimizedSize,
    this.optimizing = false,
    this.alreadySmall = false,
    this.onOptimizeChanged,
  });
  final List<PendingImageThumb> images;

  /// The photos' total byte size as picked.
  final int size;
  final ValueChanged<int> onRemove;
  final VoidCallback onAdd;

  /// Whether "Optimize size" is on.
  final bool optimize;

  /// The optimized photos' total byte size, once every one is ready.
  final int? optimizedSize;
  final bool optimizing;

  /// Optimizing found nothing worth saving; the originals are sent.
  final bool alreadySmall;
  final ValueChanged<bool>? onOptimizeChanged;

  static const double _thumbSize = 88;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onOptimizeChanged = this.onOptimizeChanged;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: _thumbSize,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: images.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) => index == images.length
                  ? _AddImageTile(size: _thumbSize, onTap: onAdd)
                  : _PendingThumb(
                      image: images[index],
                      size: _thumbSize,
                      onRemove: () => onRemove(index),
                    ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _ImagesStatus(
                  size: size,
                  optimize: optimize,
                  optimizedSize: optimizedSize,
                  optimizing: optimizing,
                  alreadySmall: alreadySmall,
                ),
              ),
              if (onOptimizeChanged != null) ...[
                const SizedBox(width: 8),
                FilterChip(
                  label: Text(l10n.collectionImageOptimize),
                  selected: optimize,
                  onSelected: onOptimizeChanged,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// The staged photos' size line under the thumbnails or pills: their size as
/// picked, what the optimized copies save once ready, or — while optimizing —
/// what is happening and that it takes a moment.
class _ImagesStatus extends StatelessWidget {
  const _ImagesStatus({
    required this.size,
    required this.optimize,
    required this.optimizedSize,
    required this.optimizing,
    required this.alreadySmall,
  });

  final int size;
  final bool optimize;
  final int? optimizedSize;
  final bool optimizing;
  final bool alreadySmall;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    if (!optimizing) {
      return Text(
        _sizeLabel(l10n),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.collectionImageOptimizing,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          l10n.collectionImageOptimizingHint,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  String _sizeLabel(AppLocalizations l10n) {
    final original = formatByteSize(size);
    if (!optimize) return original;
    if (alreadySmall) return '$original · ${l10n.collectionImageAlreadySmall}';
    final optimizedSize = this.optimizedSize;
    if (optimizedSize == null) return original;
    return l10n.collectionImageSizeSaved(
      original,
      formatByteSize(optimizedSize),
    );
  }
}

/// The attach sheet's caption bar over staged photos (§4.2): pills, not a
/// second gallery. The "Optimize size" chip and "N photos · one card", then
/// the size line. Only the photos the grid can't show ([unseen]: camera shots,
/// system-picker picks) get thumbnails here, each with a ✕ ([onRemove] gets
/// its index in [unseen]); the grid's picks are numbered in the grid itself.
class AttachPhotosBar extends StatelessWidget {
  const AttachPhotosBar({
    super.key,
    required this.count,
    required this.unseen,
    required this.size,
    required this.onRemove,
    this.optimize = false,
    this.optimizedSize,
    this.optimizing = false,
    this.alreadySmall = false,
    this.onOptimizeChanged,
  });

  /// Every staged photo, the grid's picks included.
  final int count;
  final List<PendingImageThumb> unseen;
  final int size;
  final ValueChanged<int> onRemove;
  final bool optimize;
  final int? optimizedSize;
  final bool optimizing;
  final bool alreadySmall;
  final ValueChanged<bool>? onOptimizeChanged;

  static const double _thumbSize = 56;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onOptimizeChanged = this.onOptimizeChanged;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (unseen.isNotEmpty) ...[
            SizedBox(
              height: _thumbSize,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: unseen.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) => _PendingThumb(
                  image: unseen[index],
                  size: _thumbSize,
                  onRemove: () => onRemove(index),
                ),
              ),
            ),
            const SizedBox(height: 6),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (onOptimizeChanged != null)
                FilterChip(
                  label: Text(l10n.collectionImageOptimize),
                  selected: optimize,
                  onSelected: onOptimizeChanged,
                ),
              Chip(label: Text(l10n.collectionAttachPhotosOneCard(count))),
            ],
          ),
          const SizedBox(height: 4),
          _ImagesStatus(
            size: size,
            optimize: optimize,
            optimizedSize: optimizedSize,
            optimizing: optimizing,
            alreadySmall: alreadySmall,
          ),
        ],
      ),
    );
  }
}

/// One staged photo: the thumbnail, dimmed under a spinner while it is being
/// optimized, with a ✕ in its corner.
class _PendingThumb extends StatelessWidget {
  const _PendingThumb({
    required this.image,
    required this.size,
    required this.onRemove,
  });

  final PendingImageThumb image;
  final double size;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            image.bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
          ),
        ),
        if (image.optimizing)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(child: CircularProgressIndicator()),
            ),
          ),
        Positioned(
          top: 2,
          right: 2,
          child: Material(
            color: theme.colorScheme.surface.withValues(alpha: 0.8),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onRemove,
              child: Tooltip(
                message: l10n.actionRemove,
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(Icons.close, size: 18),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The tile after the staged photos that adds more to the same card.
class _AddImageTile extends StatelessWidget {
  const _AddImageTile({required this.size, required this.onTap});

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: AppLocalizations.of(context).collectionAddMorePhotos,
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Icon(
              Icons.add_photo_alternate_outlined,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// The recorded-but-unsent audio clip shown above the composer (§4.2) — the
/// audio twin of [PendingImagesPreview]. Tapping ✕ drops it via [onClear]; the
/// user can add a caption first, then send.
class PendingAudioPreview extends StatelessWidget {
  const PendingAudioPreview({super.key, required this.onClear});
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(Icons.mic, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(child: Text(l10n.collectionAudioMessage)),
            IconButton(
              tooltip: l10n.actionRemove,
              icon: const Icon(Icons.close),
              onPressed: onClear,
            ),
          ],
        ),
      ),
    );
  }
}

/// The picked-but-unsent file shown above the composer (§4.2) — the file twin of
/// [PendingAudioPreview]. Shows the file's name; tapping ✕ drops it via
/// [onClear]. The user can add a caption first, then send.
class PendingFilePreview extends StatelessWidget {
  const PendingFilePreview({
    super.key,
    required this.name,
    required this.onClear,
  });
  final String name;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(
              Icons.insert_drive_file_outlined,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            IconButton(
              tooltip: AppLocalizations.of(context).actionRemove,
              icon: const Icon(Icons.close),
              onPressed: onClear,
            ),
          ],
        ),
      ),
    );
  }
}
