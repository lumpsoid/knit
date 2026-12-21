import 'package:knit/features/collection_media/models/media_month.dart';
import 'package:knit/shared/media/models/collection_media.dart';
import 'package:knit/shared/media/models/media_kind.dart';
import 'package:knit/shared/media/models/media_photo.dart';

/// What the Media overview shows.
sealed class CollectionMediaState {
  const CollectionMediaState();
}

/// The media has not been read yet.
final class CollectionMediaLoading extends CollectionMediaState {
  const CollectionMediaLoading();
}

/// Reading the media failed.
final class CollectionMediaFailed extends CollectionMediaState {
  const CollectionMediaFailed();
}

/// The media, one tab per kind, each grouped by month.
final class CollectionMediaReady extends CollectionMediaState {
  CollectionMediaReady(this.media)
    : photos = media.photos,
      _months = {
        for (final kind in MediaKind.values)
          kind: MediaMonth.of(media.ofKind(kind)),
      };

  final CollectionMedia media;

  /// Every image of the photo cards, newest card first: the gallery's order.
  final List<MediaPhoto> photos;

  final Map<MediaKind, List<MediaMonth>> _months;

  /// [kind]'s items by month, newest first; empty when there are none.
  List<MediaMonth> monthsOf(MediaKind kind) => _months[kind] ?? const [];
}
