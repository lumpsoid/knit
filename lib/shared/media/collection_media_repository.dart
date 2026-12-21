import 'package:knit/app/app_graph.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/shared/media/collection_media_failure.dart';
import 'package:knit/shared/media/models/collection_media.dart';
import 'package:knit/shared/media/models/media_item.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// A collection's media cards (photo, audio, file, link), over the graph's
/// [SyncStore]. Read-only: media is edited through its cards. Never throws: a
/// store error is logged here and returned as [CollectionMediaFailure.storage].
final class CollectionMediaRepository {
  CollectionMediaRepository({required AppGraph graph, Logger? logger})
    : _graph = graph,
      _log = logger ?? Logger('knit.media');

  /// Read lazily: the store is bound by App Launch, after this is built.
  final AppGraph _graph;
  final Logger _log;

  /// Reads [collectionId]'s live cards (§8.7) and keeps the ones
  /// [MediaItem.fromCard] calls media. Audio and file cards carry their
  /// attachment's name and size.
  Future<Result<CollectionMedia, CollectionMediaFailure>> read(
    String collectionId,
  ) async {
    try {
      final store = _graph.store;
      final items = <MediaItem>[];
      for (final card in await store.feed(collectionId)) {
        if (card.deleted) continue;
        final content = card.content;
        final kind = CardKind.fromTag(content[CardSchema.colKind] as String?);
        final attachmentId = content[CardSchema.colAttachmentId] as String?;
        String? fileName;
        int? fileSize;
        if (kind.namedByFile && attachmentId != null) {
          final att = await store.get(EntityType.attachment, attachmentId);
          if (att != null && !att.deleted) {
            fileName = att.content[AttachmentSchema.colName] as String?;
            fileSize = att.content[AttachmentSchema.colSize] as int?;
          }
        }
        final item = MediaItem.fromCard(
          cardId: card.id,
          cardKind: kind,
          capturedAt: DateTime.fromMillisecondsSinceEpoch(card.createdAt),
          text: content[CardSchema.colText] as String?,
          attachmentId: attachmentId,
          moreAttachmentIds: CardSchema.decodeMoreAttachmentIds(
            content[CardSchema.colMoreAttachmentIds],
          ),
          fileName: fileName,
          fileSize: fileSize,
        );
        if (item != null) items.add(item);
      }
      return Ok(CollectionMedia(items));
    } catch (e, st) {
      _log.severe('Collection media read failed', e, st);
      return const Err(CollectionMediaFailure.storage);
    }
  }
}
