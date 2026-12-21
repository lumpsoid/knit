import 'package:knit/shared/media/models/media_kind.dart';

/// How much media of each kind a collection holds. Photos count images, not
/// cards.
final class MediaCounts {
  const MediaCounts({
    this.photos = 0,
    this.audio = 0,
    this.files = 0,
    this.links = 0,
  });

  final int photos;
  final int audio;
  final int files;
  final int links;

  int get total => photos + audio + files + links;
  bool get isEmpty => total == 0;

  int of(MediaKind kind) => switch (kind) {
    MediaKind.photo => photos,
    MediaKind.audio => audio,
    MediaKind.file => files,
    MediaKind.link => links,
  };
}
