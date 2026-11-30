import 'package:knit/app/app_graph.dart';
import 'package:knit/features/card_reader/domain/card_reader_failure.dart';
import 'package:knit/features/card_reader/domain/card_reader_read_repository.dart';
import 'package:knit/features/card_reader/domain/reader_note.dart';
import 'package:knit/sync/sync.dart';
import 'package:result_dart/result_dart.dart';

/// [CardReaderReadRepository] over the graph's [SyncStore]: one card read back
/// through [SyncStore.get], its content mapped to a [ReaderNote].
class SyncStoreCardReaderReadRepository implements CardReaderReadRepository {
  SyncStoreCardReaderReadRepository({required AppGraph graph}) : _graph = graph;

  final AppGraph _graph;

  @override
  Future<Result<ReaderNote, CardReaderFailure>> read(String cardId) async {
    try {
      final snapshot = await _graph.store.get(EntityType.card, cardId);
      if (snapshot == null || snapshot.deleted) {
        return const Failure(CardReaderNotFound());
      }
      final content = snapshot.content;
      final settled = content['settled_at'] != null;
      return Ok(
        ReaderNote(
          cardId: cardId,
          text: (content['text'] as String?) ?? '',
          plainText:
              content['kind'] == 'text' && content['attachment_id'] == null,
          settled: settled,
          emphasized: content['emphasized_at'] != null && !settled,
        ),
      );
    } catch (e, st) {
      return Failure(CardReaderReadFailure(e, st));
    }
  }
}
