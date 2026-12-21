import 'package:knit/shared/media/models/media_counts.dart';
import 'package:knit/shared/media/models/media_item.dart';
import 'package:knit/shared/media/models/media_kind.dart';
import 'package:knit/shared/media/models/media_photo.dart';

/// A collection's media, newest first (by capture time, then card id so the
/// order is total).
final class CollectionMedia {
  CollectionMedia(Iterable<MediaItem> items)
    : items = List.unmodifiable(items.toList()..sort(_newestFirst));

  final List<MediaItem> items;

  bool get isEmpty => items.isEmpty;

  List<MediaItem> ofKind(MediaKind kind) => [
    for (final item in items)
      if (item.kind == kind) item,
  ];

  MediaCounts get counts {
    var photos = 0, audio = 0, files = 0, links = 0;
    for (final item in items) {
      switch (item.kind) {
        case MediaKind.photo:
          photos += item.photoIds.length;
        case MediaKind.audio:
          audio++;
        case MediaKind.file:
          files++;
        case MediaKind.link:
          links++;
      }
    }
    return MediaCounts(
      photos: photos,
      audio: audio,
      files: files,
      links: links,
    );
  }

  /// Every image of the photo cards, newest card first.
  List<MediaPhoto> get photos => MediaPhoto.of(ofKind(MediaKind.photo));

  /// The newest [count] photos.
  List<MediaPhoto> recentPhotos(int count) => photos.take(count).toList();

  MediaItem? byCardId(String cardId) {
    for (final item in items) {
      if (item.cardId == cardId) return item;
    }
    return null;
  }

  static int _newestFirst(MediaItem a, MediaItem b) {
    final byTime = b.capturedAt.compareTo(a.capturedAt);
    return byTime != 0 ? byTime : b.cardId.compareTo(a.cardId);
  }
}
