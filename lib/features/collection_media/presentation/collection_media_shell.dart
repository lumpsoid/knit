import 'package:effect_emitter/effect_emitter.dart';
import 'package:fcis_core/fcis_core.dart';
import 'package:logging/logging.dart';
import 'package:knit/core/attachments/domain/attachment_read_repository.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/shared/cards/card_sharer.dart';
import 'package:knit/shared/cards/models/shareable_card.dart';
import 'package:knit/shared/cards/models/shareable_image.dart';
import 'package:knit/core/result.dart' as core;
import 'package:knit/shared/url_opener/url_opener.dart';
import 'package:knit/features/collection_media/domain/collection_media_read_repository.dart';
import 'package:knit/features/collection_media/presentation/collection_media_action.dart';
import 'package:knit/features/collection_media/presentation/collection_media_effect.dart';
import 'package:knit/features/collection_media/presentation/collection_media_ui_effect.dart';

/// Imperative shell for the Collection Media page (fcis.md §6.6). Unwraps each
/// [Result] at the seam (result.md §9.3). Everything here is a read or a
/// read-only side-effect (share / open link) — nothing triggers a resync.
class CollectionMediaShell
    extends Shell<CollectionMediaEffect, CollectionMediaAction> {
  CollectionMediaShell({
    required CollectionMediaReadRepository readRepository,
    required AttachmentReadRepository attachmentReadRepository,
    required AttachmentImageCache imageCache,
    required CardSharer sharer,
    required UrlOpener urls,
    required EffectEmitter<CollectionMediaUiEffect> effectEmitter,
    required Logger logger,
  }) : _read = readRepository,
       _attachmentRead = attachmentReadRepository,
       _images = imageCache,
       _share = sharer,
       _urls = urls,
       _effectEmitter = effectEmitter,
       _log = logger;

  /// Share-sheet name for a file attachment that kept no original name.
  static const String _fallbackFileName = 'knit-file';

  final CollectionMediaReadRepository _read;
  final AttachmentReadRepository _attachmentRead;
  final AttachmentImageCache _images;
  final CardSharer _share;
  final UrlOpener _urls;
  final EffectEmitter<CollectionMediaUiEffect> _effectEmitter;
  final Logger _log;

  @override
  Future<void> run(
    CollectionMediaEffect effect, {
    required void Function(CollectionMediaAction) dispatch,
  }) async {
    switch (effect) {
      case LoadMediaEffect(:final collectionId):
        final result = await _read.loadMedia(collectionId);
        result.fold((media) => dispatch(MediaLoaded(media)), (failure) {
          _log.severe(
            'Collection media load failed',
            failure.error,
            failure.stackTrace,
          );
          dispatch(const MediaLoadFailed());
        });

      case ShowPhotosEffect(:final attachmentIds):
        await _images.show(this, attachmentIds);

      case ReleasePhotosEffect():
        _images.release(this);

      case ShareFileEffect(
        :final attachmentId,
        :final fileName,
        :final caption,
      ):
        final result = await _attachmentRead.bytesOf(attachmentId);
        if (result.isFailure) {
          _log.warning('Share: attachment bytes missing for $attachmentId');
          return;
        }
        final file = result.getOrThrow();
        // The sharer logs a failure; there is nothing to tell the user.
        await _share.share(
          ShareableCard(
            text: caption,
            files: [
              ShareableImage(
                bytes: file.bytes,
                mime: file.mime,
                fileName: fileName ?? file.name ?? _fallbackFileName,
              ),
            ],
          ),
        );

      case OpenLinkEffect(:final url):
        // The opener logs why it failed.
        if (await _urls.open(url) case core.Err()) {
          _effectEmitter.push(
            const CollectionMediaShowMessageUiEffect(
              CollectionMediaMessage.linkOpenFailed,
            ),
          );
        }
    }
  }
}
