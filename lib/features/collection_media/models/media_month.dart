import 'package:knit/shared/media/models/media_item.dart';
import 'package:knit/shared/media/models/media_photo.dart';

/// One month's worth of [items] (newest first), headed by [month] (the 1st).
final class MediaMonth {
  MediaMonth({required this.month, required this.items})
    : photos = MediaPhoto.of(items);

  final DateTime month;
  final List<MediaItem> items;

  /// The images of the photo cards among [items], card by card.
  final List<MediaPhoto> photos;

  /// Groups [items] (already newest first) by the month they were captured
  /// in, newest month first.
  static List<MediaMonth> of(List<MediaItem> items) {
    final months = <MediaMonth>[];
    DateTime? current;
    var bucket = <MediaItem>[];
    for (final item in items) {
      final month = DateTime(item.capturedAt.year, item.capturedAt.month);
      if (month != current) {
        if (current != null) {
          months.add(MediaMonth(month: current, items: bucket));
        }
        current = month;
        bucket = <MediaItem>[];
      }
      bucket.add(item);
    }
    if (current != null) months.add(MediaMonth(month: current, items: bucket));
    return months;
  }
}
