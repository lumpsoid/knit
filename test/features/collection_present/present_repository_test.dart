import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/collection_present/models/present_link_kind.dart';
import 'package:knit/features/collection_present/models/present_source.dart';
import 'package:knit/features/collection_present/present_load_failure.dart';
import 'package:knit/features/collection_present/present_repository.dart';
import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

import '../../support/links.dart' show valueOf;

/// [PresentRepository] over a real in-memory [SyncStore].
void main() {
  late SyncStore store;
  late PresentRepository repo;

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    repo = PresentRepository(
      graph: AppGraph()..bindStore(store),
      logger: Logger('test'),
    );
  });

  Future<void> addCollection(String id, String title) => store.create(
    EntityType.collection,
    id,
    {'title': title, 'description': 'about $title'},
  );

  Future<void> addCard(
    String id,
    String position, {
    String collectionId = 'col',
    String kind = 'text',
    String? text,
    String? attachmentId,
  }) => store.create(EntityType.card, id, {
    'collection_id': collectionId,
    'kind': kind,
    'text': text,
    'attachment_id': attachmentId,
  }, position: position);

  Future<void> addLink(
    String id,
    String sourceId,
    String targetType,
    String targetId,
  ) => store.create(EntityType.link, id, {
    'source_type': 'card',
    'source_id': sourceId,
    'target_type': targetType,
    'target_id': targetId,
  });

  Future<PresentSource> load([String id = 'col']) async =>
      valueOf(await repo.read(id));

  test('reads the header and the live cards in feed order', () async {
    await addCollection('col', 'Old town');
    await addCard('b', 'a2', text: 'second');
    await addCard('a', 'a1', text: 'first');
    await addCard('gone', 'a3', text: 'deleted');
    await store.delete(EntityType.card, 'gone');

    final source = await load();
    expect(source.collectionId, 'col');
    expect(source.title, 'Old town');
    expect(source.description, 'about Old town');
    expect(source.cards.map((c) => c.id), ['a', 'b']);
    expect(source.cards.first.text, 'first');
    expect(source.cards.first.kind, CardKind.text);
  });

  test('carries the settled and emphasized marks', () async {
    await addCollection('col', 'Old town');
    await addCard('s', 'a1');
    await addCard('e', 'a2');
    await store.setCardsSettled(['s'], settled: true);
    await store.setCardsEmphasized(['e'], emphasized: true);

    final cards = {for (final c in (await load()).cards) c.id: c};
    expect(cards['s']!.settled, isTrue);
    expect(cards['s']!.emphasized, isFalse);
    expect(cards['e']!.emphasized, isTrue);
  });

  test('carries every image of a card with several, in order', () async {
    await addCollection('col', 'Old town');
    await store.create(EntityType.card, 'p', {
      'collection_id': 'col',
      'kind': 'image',
      'attachment_id': 'i1',
      CardSchema.colMoreAttachmentIds: CardSchema.encodeMoreAttachmentIds([
        'i2',
        'i3',
      ]),
    }, position: 'a1');

    expect((await load()).cards.single.imageIds, ['i1', 'i2', 'i3']);
  });

  test("names an audio card by its attachment's file name", () async {
    await addCollection('col', 'Old town');
    await store.create(EntityType.attachment, 'att', {
      'kind': 'audio',
      'mime': 'audio/mpeg',
      'content_hash': 'h',
      'size': 10,
      'name': 'guide.mp3',
    });
    await addCard('a', 'a1', kind: 'audio', attachmentId: 'att');

    final card = (await load()).cards.single;
    expect(card.kind, CardKind.audio);
    expect(card.fileName, 'guide.mp3');
  });

  test('lists live links both ways, leaving broken ones out', () async {
    await addCollection('col', 'Old town');
    await addCollection('other', 'Museums');
    await addCard('a', 'a1', text: 'gate');
    await addCard('b', 'a2', text: 'square');
    await addCard('dead', 'a3', text: 'removed');
    await addLink('l1', 'a', 'collection', 'other');
    await addLink('l2', 'b', 'card', 'a');
    await addLink('l3', 'a', 'card', 'dead');
    await store.delete(EntityType.card, 'dead');

    final cards = {for (final c in (await load()).cards) c.id: c};
    final aLinks = cards['a']!.links;
    expect(aLinks.map((l) => (l.kind, l.id, l.label)), [
      (PresentLinkKind.collection, 'other', 'Museums'),
      (PresentLinkKind.card, 'b', 'square'),
    ]);
    expect(cards['b']!.links.single.id, 'a');
    // Each link knows where following it goes, and which way it points.
    expect(aLinks.map((l) => (l.collectionId, l.outgoing)), [
      ('other', true),
      ('col', false),
    ]);
    expect(aLinks[1].collectionTitle, 'Old town');
  });

  test("carries a link target's picture, and drops a card in a deleted "
      'collection', () async {
    await addCollection('col', 'Old town');
    await store.create(EntityType.collection, 'other', {
      'title': 'Museums',
      'cover_attachment_id': 'cover',
    });
    await addCollection('dropped', 'Gone');
    await addCard('a', 'a1');
    await addCard(
      'pic',
      'b1',
      collectionId: 'other',
      kind: 'image',
      attachmentId: 'img',
    );
    await addCard('lost', 'c1', collectionId: 'dropped', text: 'lost');
    await addLink('l1', 'a', 'collection', 'other');
    await addLink('l2', 'a', 'card', 'pic');
    await addLink('l3', 'a', 'card', 'lost');
    await store.delete(EntityType.collection, 'dropped');

    final links = (await load()).cards.single.links;
    expect(links.map((l) => (l.id, l.imageAttachmentId)), [
      ('other', 'cover'),
      ('pic', 'img'),
    ]);
  });

  test('a missing collection fails to load', () async {
    expect(
      await repo.read('nope'),
      isA<Err<PresentSource, PresentLoadFailure>>().having(
        (e) => e.failure,
        'failure',
        PresentLoadFailure.missing,
      ),
    );
  });

  test('a store that is not up fails to load, as storage', () async {
    final unbound = PresentRepository(graph: AppGraph(), logger: Logger('t'));
    expect(
      await unbound.read('col'),
      isA<Err<PresentSource, PresentLoadFailure>>().having(
        (e) => e.failure,
        'failure',
        PresentLoadFailure.storage,
      ),
    );
  });
}
