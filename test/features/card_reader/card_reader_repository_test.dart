import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/features/card_reader/domain/card_reader_failure.dart';
import 'package:knit/features/card_reader/domain/reader_note.dart';
import 'package:knit/features/card_reader/infra/sync_store_card_reader_read_repository.dart';
import 'package:knit/sync/sync.dart';

/// Drives the card reader's read port over a real in-memory [SyncStore]: the
/// card's content (text, kind, attachment, the §3.3 marks) maps to a
/// [ReaderNote], and a missing or deleted card is a not-found failure.
void main() {
  late AppGraph graph;
  late SyncStore store;
  late SyncStoreCardReaderReadRepository read;

  setUp(() async {
    graph = AppGraph();
    store = SyncStore.inMemory();
    await store.open();
    graph.bindStore(store);
    read = SyncStoreCardReaderReadRepository(graph: graph);
    await store.create(EntityType.collection, 'col', {
      'title': 'C',
    }, physicalNowMs: 1000);
    await store.create(
      EntityType.card,
      'c1',
      {'collection_id': 'col', 'kind': 'text', 'text': 'Hello'},
      position: 'a0',
      physicalNowMs: 1000,
    );
  });

  test('reads the text of a plain text card', () async {
    final note = (await read.read('c1')).getOrThrow();
    expect(note.cardId, 'c1');
    expect(note.text, 'Hello');
    expect(note.plainText, isTrue);
    expect(note.settled, isFalse);
    expect(note.emphasized, isFalse);
  });

  test('a settled card reads settled and not emphasized', () async {
    await store.setCardsSettled(['c1'], settled: true, physicalNowMs: 2000);
    final note = (await read.read('c1')).getOrThrow();
    expect(note.settled, isTrue);
    expect(note.emphasized, isFalse);
  });

  test('an emphasized card reads emphasized', () async {
    await store.setCardsEmphasized(
      ['c1'],
      emphasized: true,
      physicalNowMs: 2000,
    );
    final ReaderNote note = (await read.read('c1')).getOrThrow();
    expect(note.emphasized, isTrue);
    expect(note.settled, isFalse);
  });

  test('an image card is not plain text', () async {
    await store.create(
      EntityType.card,
      'c2',
      {
        'collection_id': 'col',
        'kind': 'image',
        'attachment_id': 'blob',
        'text': '',
      },
      position: 'a1',
      physicalNowMs: 1000,
    );
    final note = (await read.read('c2')).getOrThrow();
    expect(note.plainText, isFalse);
  });

  test('an unknown card is a not-found failure', () async {
    final result = await read.read('nope');
    expect(result.isFailure, isTrue);
    expect(result.error, isA<CardReaderNotFound>());
  });

  test('a deleted card is a not-found failure', () async {
    await store.deleteCards(['c1'], physicalNowMs: 2000);
    final result = await read.read('c1');
    expect(result.isFailure, isTrue);
    expect(result.error, isA<CardReaderNotFound>());
  });
}
