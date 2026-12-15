import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:knit/core/attachments/presentation/attachment_image.dart';

/// The square thumbnail that leads a Connections row or the focus header
/// (§4.4): the endpoint's image when it has one, else [glyph] on a tinted
/// square — primary for a collection ([tinted]), neutral for a card.
class ConnectionThumb extends StatelessWidget {
  const ConnectionThumb({
    super.key,
    required this.imageBytes,
    required this.glyph,
    required this.tinted,
    this.size = 44,
    this.radius = 12,
  });

  /// Decoded image bytes; null when there is none or they haven't loaded.
  final Uint8List? imageBytes;
  final IconData glyph;
  final bool tinted;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = SizedBox.square(
      dimension: size,
      child: ColoredBox(
        color: tinted
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest,
        child: Icon(
          glyph,
          size: 20,
          color: tinted ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: imageBytes == null
          ? placeholder
          : AttachmentImage(
              bytes: imageBytes,
              width: size,
              height: size,
              placeholder: placeholder,
            ),
    );
  }
}
