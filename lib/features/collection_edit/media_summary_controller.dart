import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/features/collection_edit/media_summary_state.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/media/collection_media_repository.dart';

/// The Collection Edit page's Media row (§4.2): one collection's media counts
/// and its newest photos.
final class MediaSummaryController extends ChangeNotifier {
  MediaSummaryController({
    required String collectionId,
    required CollectionMediaRepository media,
    required AttachmentImageCache images,
  }) : _collectionId = collectionId,
       _media = media,
       _images = images;

  /// How many of the newest photos the row previews.
  static const previewCount = 4;

  final String _collectionId;
  final CollectionMediaRepository _media;
  final AttachmentImageCache _images;
  Future<void>? _loading;
  bool _disposed = false;

  MediaSummaryState _state = const MediaSummaryHidden();
  MediaSummaryState get state => _state;

  void _emit(MediaSummaryState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Reads the summary into [state] and its photos into the image cache. A
  /// reload keeps the shown row until it lands, and a failed one leaves it;
  /// a call while one runs joins it. Never throws.
  Future<void> load() => _loading ??= _load().whenComplete(() {
    _loading = null;
  });

  Future<void> _load() async {
    switch (await _media.read(_collectionId)) {
      case Ok(:final value):
        final previewIds = [
          for (final photo in value.recentPhotos(previewCount))
            photo.attachmentId,
        ];
        _emit(MediaSummaryLoaded(counts: value.counts, previewIds: previewIds));
        if (!_disposed) unawaited(_images.show(this, previewIds));
      case Err():
        // The repository logged why; the row stays hidden.
        break;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _images.release(this);
    super.dispose();
  }
}
