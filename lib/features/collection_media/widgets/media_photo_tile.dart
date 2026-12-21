import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// A square photo thumbnail. [bytes] null ⇒ still loading, or [missing] (the
/// blob isn't on this device yet): a placeholder.
class MediaPhotoTile extends StatelessWidget {
  const MediaPhotoTile({
    super.key,
    required this.heroTag,
    required this.bytes,
    required this.missing,
    required this.onTap,
    required this.onLongPress,
  });

  /// Decoded thumbnail width: a third of a phone screen at 3x is ~400px.
  static const int _cacheWidth = 400;

  final Object heroTag;
  final Uint8List? bytes;
  final bool missing;
  final VoidCallback? onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = bytes;
    final Widget content = data == null
        ? ColoredBox(
            color: theme.colorScheme.surfaceContainerHighest,
            child: Center(
              child: Icon(
                missing ? Icons.broken_image_outlined : Icons.image_outlined,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        : Hero(
            tag: heroTag,
            child: Image.memory(
              data,
              fit: BoxFit.cover,
              cacheWidth: _cacheWidth,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) =>
                  const Center(child: Icon(Icons.broken_image_outlined)),
            ),
          );
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: content,
    );
  }
}
