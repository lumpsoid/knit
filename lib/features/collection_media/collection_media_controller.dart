import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:knit/core/attachments/domain/attachment_read_repository.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/collection_media/collection_media_message.dart';
import 'package:knit/features/collection_media/collection_media_outcomes.dart';
import 'package:knit/features/collection_media/collection_media_state.dart';
import 'package:knit/shared/cards/card_sharer.dart';
import 'package:knit/shared/cards/models/shareable_card.dart';
import 'package:knit/shared/cards/models/shareable_image.dart';
import 'package:knit/shared/media/collection_media_repository.dart';
import 'package:knit/shared/media/models/media_item.dart';
import 'package:knit/shared/url_opener/url_opener.dart';
import 'package:logging/logging.dart';
import 'package:result_dart/result_dart.dart' as rd;

/// The Media overview (§4.2): one collection's media cards by kind, and the
/// taps that hand a file to the share sheet or a link to the browser.
final class CollectionMediaController extends ChangeNotifier {
  CollectionMediaController({
    required String collectionId,
    required CollectionMediaRepository media,
    required AttachmentReadRepository attachments,
    required AttachmentImageCache images,
    required CardSharer sharer,
    required UrlOpener urls,
    Logger? logger,
  }) : _collectionId = collectionId,
       _media = media,
       _attachments = attachments,
       _images = images,
       _sharer = sharer,
       _urls = urls,
       _log = logger ?? Logger('knit.collection_media');

  /// Share-sheet name for a file attachment that kept no original name.
  static const fallbackFileName = 'knit-file';

  final String _collectionId;
  final CollectionMediaRepository _media;
  final AttachmentReadRepository _attachments;
  final AttachmentImageCache _images;
  final CardSharer _sharer;
  final UrlOpener _urls;
  final Logger _log;
  Future<void>? _loading;
  bool _opening = false;
  bool _disposed = false;

  CollectionMediaState _state = const CollectionMediaLoading();
  CollectionMediaState get state => _state;

  void _emit(CollectionMediaState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Reads the media into [state] and its photos into the image cache. A
  /// reload keeps the shown media until it lands; a call while one runs joins
  /// it. Never throws.
  Future<void> load() => _loading ??= _load().whenComplete(() {
    _loading = null;
  });

  Future<void> _load() async {
    if (_state is CollectionMediaFailed) _emit(const CollectionMediaLoading());
    switch (await _media.read(_collectionId)) {
      case Ok(:final value):
        final ready = CollectionMediaReady(value);
        _emit(ready);
        if (!_disposed) {
          unawaited(
            _images.show(this, [
              for (final photo in ready.photos) photo.attachmentId,
            ]),
          );
        }
      case Err():
        _emit(const CollectionMediaFailed());
    }
  }

  /// Hands the file card [cardId]'s file, with its caption, to the share
  /// sheet. One open at a time. Never throws.
  Future<MediaOpenOutcome> shareFile(String cardId) => _open(cardId, (
    item,
  ) async {
    final attachmentId = item.attachmentId;
    if (attachmentId == null) return const MediaOpenSkipped();
    final bytes = await _attachments.bytesOf(attachmentId);
    switch (bytes) {
      case rd.Failure(:final error):
        _log.warning('Share: no bytes for attachment $attachmentId', error);
        return const MediaOpenFailed(CollectionMediaMessage.fileMissing);
      case rd.Ok(:final value):
        final shared = await _sharer.share(
          ShareableCard(
            text: item.caption,
            files: [
              ShareableImage(
                bytes: value.bytes,
                mime: value.mime,
                fileName: item.fileName ?? value.name ?? fallbackFileName,
              ),
            ],
          ),
        );
        return switch (shared) {
          Ok() => const MediaOpened(),
          Err() => const MediaOpenFailed(CollectionMediaMessage.shareFailed),
        };
    }
  });

  /// Opens the link card [cardId]'s URL in the browser. One open at a time.
  /// Never throws.
  Future<MediaOpenOutcome> openLink(String cardId) =>
      _open(cardId, (item) async {
        final url = item.url;
        if (url == null) return const MediaOpenSkipped();
        return switch (await _urls.open(url)) {
          Ok() => const MediaOpened(),
          Err() => const MediaOpenFailed(CollectionMediaMessage.linkOpenFailed),
        };
      });

  /// Runs [open] on the shown item [cardId], unless another open is running.
  Future<MediaOpenOutcome> _open(
    String cardId,
    Future<MediaOpenOutcome> Function(MediaItem item) open,
  ) async {
    final shown = _state;
    if (_opening || shown is! CollectionMediaReady) {
      return const MediaOpenSkipped();
    }
    final item = shown.media.byCardId(cardId);
    if (item == null) return const MediaOpenSkipped();
    _opening = true;
    try {
      return await open(item);
    } finally {
      _opening = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _images.release(this);
    super.dispose();
  }
}
