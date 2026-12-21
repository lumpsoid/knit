import 'package:knit/shared/media/models/media_item.dart';

/// One image of a photo card: the [item] it belongs to and its place [index]
/// on the card (§4.2).
final class MediaPhoto {
  const MediaPhoto({
    required this.item,
    required this.index,
    required this.attachmentId,
  });

  final MediaItem item;
  final int index;
  final String attachmentId;

  /// Every image of the photo cards among [items], card by card, each card's
  /// images in order.
  static List<MediaPhoto> of(Iterable<MediaItem> items) => [
    for (final item in items)
      for (final (index, id) in item.photoIds.indexed)
        MediaPhoto(item: item, index: index, attachmentId: id),
  ];
}
