import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/search/models/search_document.dart';
import 'package:knit/features/search/models/search_field.dart';
import 'package:knit/features/search/models/search_hit_kind.dart';
import 'package:knit/features/search/search_repository.dart';
import '../../support/links.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/sync/sync.dart';

/// [SearchRepository] over a real in-memory [SyncStore]: which
/// entities become documents, and which texts they are searchable by.
void main() {
  late SyncStore store;
  late SearchRepository repo;

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    final graph = AppGraph()..bindStore(store);
    repo = SearchRepository(graph: graph);
  });

  Future<Map<String, SearchDocument>> load() async => {
    for (final d in valueOf(await repo.loadDocuments())) d.id: d,
  };

  Map<SearchField, List<String>> textsOf(SearchDocument d) {
    final out = <SearchField, List<String>>{};
    for (final t in d.texts) {
      (out[t.field] ??= []).add(t.text);
    }
    return out;
  }

  Future<void> addCollection(String id, String title, {String? description}) =>
      store.create(EntityType.collection, id, {
        'title': title,
        'description': description,
      });

  Future<void> addCard(
    String id,
    String collectionId, {
    String kind = 'text',
    String? text,
    String? attachmentId,
  }) => store.create(EntityType.card, id, {
    'collection_id': collectionId,
    'kind': kind,
    'text': text,
    'attachment_id': attachmentId,
  }, position: 'a0');

  test('collections are searchable by title and description', () async {
    await addCollection('col', 'Garden', description: 'veg beds');
    final doc = (await load())['col']!;
    expect(doc.kind, SearchHitKind.collection);
    expect(doc.collectionId, 'col');
    expect(textsOf(doc), {
      SearchField.collectionTitle: ['Garden'],
      SearchField.description: ['veg beds'],
    });
  });

  test('cards carry their text, kind and collection', () async {
    await addCollection('col', 'Garden');
    await addCard('c1', 'col', kind: 'link', text: 'https://example.com');
    final doc = (await load())['c1']!;
    expect(doc.kind, SearchHitKind.card);
    expect(doc.collectionId, 'col');
    expect(doc.collectionTitle, 'Garden');
    expect(doc.cardKind, 'link');
    expect(textsOf(doc), {
      SearchField.cardText: ['https://example.com'],
    });
  });

  test("a card is searchable by its attachment's file name", () async {
    await addCollection('col', 'Garden');
    await store.create(EntityType.attachment, 'att', {
      'kind': 'file',
      'mime': 'application/pdf',
      'content_hash': 'h',
      'size': 1,
      'name': 'seed-catalogue.pdf',
    });
    await addCard('c1', 'col', kind: 'file', attachmentId: 'att');
    expect(textsOf((await load())['c1']!), {
      SearchField.fileName: ['seed-catalogue.pdf'],
    });
  });

  test('a link label is searchable on its source entity', () async {
    await addCollection('col', 'Garden');
    await addCard('c1', 'col', text: 'tomatoes');
    await store.create(EntityType.link, 'l1', {
      'source_type': 'card',
      'source_id': 'c1',
      'target_type': 'collection',
      'target_id': 'col',
      'label': 'see also',
    });
    expect(textsOf((await load())['c1']!)[SearchField.linkLabel], ['see also']);
  });

  test(
    'deleted entities and cards of deleted collections are left out',
    () async {
      await addCollection('live', 'Live');
      await addCollection('gone', 'Gone');
      await addCard('c-live', 'live', text: 'kept');
      await addCard('c-deleted', 'live', text: 'deleted');
      await addCard('c-orphan', 'gone', text: 'orphaned');
      await store.delete(EntityType.card, 'c-deleted');
      await store.delete(EntityType.collection, 'gone');

      expect((await load()).keys.toSet(), {'live', 'c-live'});
    },
  );

  test(
    'archived collections and their cards stay searchable, flagged',
    () async {
      await addCollection('old', 'Old trips');
      await addCard('card-old', 'old', text: 'Rome');
      await addCollection('live', 'Trips');
      await addCard('card-live', 'live', text: 'Oslo');
      await store.setCollectionArchived('old', archived: true);

      final docs = await load();
      expect(docs['old']!.archived, isTrue);
      expect(docs['card-old']!.archived, isTrue);
      expect(docs['live']!.archived, isFalse);
      expect(docs['card-live']!.archived, isFalse);
    },
  );

  test('settled cards are flagged', () async {
    await addCollection('col', 'Garden');
    await addCard('c1', 'col', text: 'old note');
    await addCard('c2', 'col', text: 'new note');
    await store.setCardsSettled(['c1'], settled: true);

    final docs = await load();
    expect(docs['c1']!.settled, isTrue);
    expect(docs['c2']!.settled, isFalse);
    expect(docs['col']!.settled, isFalse);
  });

  group('links out ("Linked to…", §4.1)', () {
    Future<void> link(
      String id,
      String sourceType,
      String sourceId,
      String targetType,
      String targetId,
    ) => store.create(EntityType.link, id, {
      'source_type': sourceType,
      'source_id': sourceId,
      'target_type': targetType,
      'target_id': targetId,
      'label': null,
    });

    test('every document carries its live link-out targets', () async {
      await addCollection('veg', 'Vegetarian');
      await addCollection('quick', 'Quick');
      await addCollection('recipes', 'Recipes');
      await addCard('soup', 'recipes', text: 'Soup');
      await addCard('stew', 'recipes', text: 'Stew');
      await link('l1', 'card', 'soup', 'collection', 'veg');
      await link('l2', 'card', 'soup', 'collection', 'quick');
      await link('l3', 'card', 'soup', 'card', 'stew');
      await link('l4', 'collection', 'recipes', 'collection', 'veg');
      await link('l5', 'card', 'stew', 'collection', 'quick');
      await store.delete(EntityType.link, 'l5');

      final docs = await load();
      expect(docs['soup']!.linksOut, {'veg', 'quick', 'stew'});
      expect(docs['recipes']!.linksOut, {'veg'});
      expect(docs['stew']!.linksOut, isEmpty);
      expect(docs['veg']!.linksOut, isEmpty);
    });

    test('a pair linked twice reads as one link, one label', () async {
      await addCollection('veg', 'Vegetarian');
      await addCollection('recipes', 'Recipes');
      await addCard('soup', 'recipes', text: 'Soup');
      for (final id in ['l1', 'l2']) {
        await store.create(EntityType.link, id, {
          'source_type': 'card',
          'source_id': 'soup',
          'target_type': 'collection',
          'target_id': 'veg',
          'label': 'tag',
        });
      }

      final soup = (await load())['soup']!;
      expect(soup.linksOut, {'veg'});
      expect(textsOf(soup)[SearchField.linkLabel], ['tag']);
    });
  });
}
