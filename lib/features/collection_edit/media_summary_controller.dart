import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/features/collection_edit/media_summary_state.dart';
import 'package:knit/features/collection_media/domain/collection_media_read_repository.dart';
import 'package:logging/logging.dart';
import 'package:result_dart/result_dart.dart' as rd;

/// The Collection Edit page's Media row (§4.2): one collection's media counts
/// and its newest photos.
final class MediaSummaryController extends ChangeNotifier {
  MediaSummaryController({
    required String collectionId,
    required CollectionMediaReadRepository media,
    required AttachmentImageCache images,
    Logger? logger,
  }) : _collectionId = collectionId,
       _media = media,
       _images = images,
       _log = logger ?? Logger('knit.collection_edit');

  /// How many of the newest photos the row previews.
  static const previewCount = 4;

  final String _collectionId;
  final CollectionMediaReadRepository _media;
  final AttachmentImageCache _images;
  final Logger _log;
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
    switch (await _media.loadMedia(_collectionId)) {
      case rd.Ok(:final value):
        final previewIds = [
          for (final photo in value.recentPhotos(previewCount))
            photo.attachmentId,
        ];
        _emit(MediaSummaryLoaded(counts: value.counts, previewIds: previewIds));
        if (!_disposed) unawaited(_images.show(this, previewIds));
      case rd.Failure(:final error):
        _log.severe('Media summary read failed', error.error, error.stackTrace);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _images.release(this);
    super.dispose();
  }
}
