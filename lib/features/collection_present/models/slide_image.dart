import 'package:flutter/foundation.dart';

/// One image a card slide shows (§4.9): a card with several images (§4.2)
/// gives the slide each of them.
@immutable
class SlideImage {
  const SlideImage({
    required this.key,
    required this.attachmentId,
    this.caption,
  });

  /// Tells this image apart on the slide: the card's id, with the image's
  /// place after the first.
  final String key;
  final String attachmentId;

  /// The card's text.
  final String? caption;
}
