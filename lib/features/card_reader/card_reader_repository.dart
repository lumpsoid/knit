import 'package:knit/app/app_graph.dart';
import 'package:knit/core/ownership/collection_ownership.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/card_reader/card_reader_failure.dart';
import 'package:knit/features/card_reader/models/reader_note.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// One card for the reader, over the graph's [SyncStore]. Never throws: a
/// store error is logged here and returned as [CardReaderFailure.storage].
final class CardReaderRepository {
  CardReaderRepository({required AppGraph graph, Logger? logger})
    : _graph = graph,
      _log = logger ?? Logger('knit.card_reader');

  /// Read lazily: the store is bound by App Launch, after this is built.
  final AppGraph _graph;
  final Logger _log;

  /// Reads the card [cardId] and whose its collection is.
  Future<Result<ReaderNote, CardReaderFailure>> read(String cardId) async {
    try {
      final store = _graph.store;
      final card = await store.get(EntityType.card, cardId);
      if (card == null || card.deleted) {
        return const Err(CardReaderFailure.missing);
      }
      final content = card.content;
      final collection = await store.get(
        EntityType.collection,
        (content['collection_id'] as String?) ?? '',
      );
      if (collection == null || collection.deleted) {
        return const Err(CardReaderFailure.missing);
      }
      final settled = content['settled_at'] != null;
      return Ok(
        ReaderNote(
          cardId: cardId,
          text: (content['text'] as String?) ?? '',
          plainText:
              content['kind'] == 'text' && content['attachment_id'] == null,
          settled: settled,
          emphasized: content['emphasized_at'] != null && !settled,
          ownership: CollectionOwnership.of(
            collection.createdBy,
            await store.authorPubkey(),
          ),
        ),
      );
    } catch (e, st) {
      _log.severe('Card reader read failed', e, st);
      return const Err(CardReaderFailure.storage);
    }
  }
}
