import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/ordering/fractional_index.dart';
import 'package:knit/sync/sync.dart';

/// `SyncStore.splitCard` (§4.2): the edited card keeps its id, placement and
/// settled mark and takes the new text; each new card joins the same
/// collection at its position. The whole split is one transaction and
/// survives rebuild-from-log.
void main() {
  late SyncStore store;
  // Between c1 ('a0') and c2 ('a1'), in feed order.
  final p1 = FractionalIndex.between('a0', 'a1');
  final p2 = FractionalIndex.between(p1, 'a1');

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    await store.create(EntityType.collection, 'src', {
      'title': 'Source',
    }, physicalNowMs: 1000);
    await store.create(
      EntityType.card,
      'c1',
      {'collection_id': 'src', 'kind': 'text', 'text': 'p1\n\np2\n\np3'},
      position: 'a0',
      physicalNowMs: 1000,
    );
    await store.create(
      EntityType.card,
      'c2',
      {'collection_id': 'src', 'kind': 'text', 'text': 'c2'},
      position: 'a1',
      physicalNowMs: 1000,
    );
  });

  test('keeps the card, takes the text, adds the new cards in order', () async {
    final me = await store.authorPubkey();
    await store.setCardsSettled(['c1'], settled: true, physicalNowMs: 1500);

    final ops = await store.splitCard(
      'c1',
      text: 'p1',
      kind: 'text',
      newCards: [
        (id: 'n1', kind: 'text', text: 'p2', position: p1),
        (id: 'n2', kind: 'text', text: 'p3', position: p2),
      ],
      physicalNowMs: 2000,
    );

    expect(ops, hasLength(3));
    final c1 = (await store.get(EntityType.card, 'c1'))!;
    expect(c1.content['text'], 'p1');
    expect(c1.position, 'a0');
    expect(c1.createdBy, me);
    expect(c1.content['settled_at'], isNotNull);

    for (final (id, text) in [('n1', 'p2'), ('n2', 'p3')]) {
      final card = (await store.get(EntityType.card, id))!;
      expect(card.content['collection_id'], 'src');
      expect(card.content['kind'], 'text');
      expect(card.content['text'], text);
      expect(card.createdBy, me);
    }

    expect((await store.feed('src')).map((s) => s.id), [
      'c1',
      'n1',
      'n2',
      'c2',
    ]);
  });

  test('the first part takes the kind it is given', () async {
    await store.splitCard(
      'c1',
      text: 'https://e.com',
      kind: 'link',
      newCards: [(id: 'n1', kind: 'text', text: 'p2', position: p1)],
      physicalNowMs: 2000,
    );

    final c1 = (await store.get(EntityType.card, 'c1'))!;
    expect(c1.content['text'], 'https://e.com');
    expect(c1.content['kind'], 'link');
  });

  test('rebuild-from-log reproduces the split projection (§8.9)', () async {
    await store.splitCard(
      'c1',
      text: 'p1',
      kind: 'text',
      newCards: [(id: 'n1', kind: 'text', text: 'p2', position: p1)],
      physicalNowMs: 2000,
    );
    final before = await store.feed('src');
    await store.rebuild();
    final after = await store.feed('src');

    expect(after.map((s) => s.id).toList(), before.map((s) => s.id).toList());
    expect(after.map((s) => s.sig).toList(), before.map((s) => s.sig).toList());
    expect(
      after.map((s) => s.position).toList(),
      before.map((s) => s.position).toList(),
    );
  });

  test('a missing card throws and writes nothing', () async {
    final before = await store.feed('src');
    final logged = await store.pendingCount();

    await expectLater(
      store.splitCard(
        'missing',
        text: 'x',
        kind: 'text',
        newCards: [(id: 'n1', kind: 'text', text: 'y', position: p1)],
      ),
      throwsStateError,
    );

    expect(
      (await store.feed('src')).map((s) => s.id).toList(),
      before.map((s) => s.id).toList(),
    );
    expect(await store.pendingCount(), logged);
  });
}
