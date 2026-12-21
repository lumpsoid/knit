import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/infra/in_memory_attachment_blob_store.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_write_repository.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/features/search/models/search_card_kind.dart';
import 'package:knit/features/search/models/search_field.dart';
import 'package:knit/features/search/models/search_hit.dart';
import 'package:knit/features/search/models/search_hit_kind.dart';
import 'package:knit/features/search/models/search_link_target.dart';
import 'package:knit/features/search/models/search_result_type.dart';
import 'package:knit/features/search/models/settled_filter.dart';
import 'package:knit/features/search/search_controller.dart';
import 'package:knit/features/search/search_destination.dart';
import 'package:knit/features/search/search_repository.dart';
import 'package:knit/features/search/search_state.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/link_picker_choice.dart';
import 'package:knit/shared/links/models/link_target.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// [SearchController] over the real [SearchRepository] and
/// [CollectionsRepository] on an in-memory store. Each write gets the next
/// wall-clock second, so "newest first" is fixed.
void main() {
  late SyncStore store;
  late AppGraph graph;
  late int clock;
  final controllers = <SearchController>[];

  int tick() => clock += 1000;

  Future<void> collection(String id, String title) => store.create(
    EntityType.collection,
    id,
    {'title': title, 'cover_attachment_id': null},
    physicalNowMs: tick(),
  );

  Future<void> card(String id, String collectionId, String text) =>
      store.create(
        EntityType.card,
        id,
        {'collection_id': collectionId, 'kind': 'text', 'text': text},
        position: 'a0',
        physicalNowMs: tick(),
      );

  Future<void> link(String id, String sourceId, String targetCollection) =>
      store.create(EntityType.link, id, {
        'source_type': 'card',
        'source_id': sourceId,
        'target_type': 'collection',
        'target_id': targetCollection,
        'label': null,
      }, physicalNowMs: tick());

  SearchController searching({String? scope, String? linked, AppGraph? over}) {
    final g = over ?? graph;
    final controller = SearchController(
      search: SearchRepository(graph: g, logger: Logger('test')),
      collections: CollectionsRepository(
        graph: g,
        attachments: SyncStoreAttachmentWriteRepository(
          graph: g,
          ids: const UuidIdGenerator(),
        ),
        logger: Logger('test'),
      ),
      scopeCollectionId: scope,
      linkedCollectionId: linked,
    );
    controllers.add(controller);
    return controller;
  }

  List<String> hitIds(SearchController c) => switch (c.state) {
    SearchReady(:final hits) => [for (final h in hits) h.id],
    final other => fail('expected SearchReady, got $other'),
  };

  SearchHit hit(String id, String collectionId, {bool isCard = true}) =>
      SearchHit(
        kind: isCard ? SearchHitKind.card : SearchHitKind.collection,
        id: id,
        collectionId: collectionId,
        collectionTitle: '',
        field: SearchField.cardText,
        snippet: '',
        ranges: const [],
      );

  LinkTargetPicked pickCollection(String id) => LinkTargetPicked(
    LinkTarget(kind: ConnectedEntityKind.collection, id: id, label: id),
  );

  setUp(() async {
    clock = 1000000;
    store = SyncStore.inMemory();
    await store.open();
    graph = AppGraph()
      ..bindStore(store)
      ..bindBlobStore(InMemoryAttachmentBlobStore());
    await collection('col', 'Col');
    await collection('tea-col', 'Tea');
    await card('card-1', 'col', 'tea notes');
    await card('card-2', 'col', 'coffee');
  });

  tearDown(() {
    for (final c in controllers) {
      c.dispose();
    }
    controllers.clear();
  });

  test('starts idle; a blank query stays idle', () async {
    final search = searching();
    expect(search.state, isA<SearchIdle>());
    await search.submit('  ');
    expect(search.state, isA<SearchIdle>());
  });

  test('submit loads, then shows the ranked hits', () async {
    final search = searching();
    final done = search.submit('tea');
    expect(search.state, isA<SearchLoading>());
    await done;
    expect(hitIds(search), ['tea-col', 'card-1']);
  });

  test('a load failure shows the error; retry re-runs the query', () async {
    final unbound = AppGraph();
    final search = searching(over: unbound);
    await search.submit('tea');
    expect(
      search.state,
      isA<SearchFailed>().having((s) => s.query, 'query', 'tea'),
    );

    unbound
      ..bindStore(store)
      ..bindBlobStore(InMemoryAttachmentBlobStore());
    await search.retry();
    expect(hitIds(search), ['tea-col', 'card-1']);
  });

  test('the newest submit wins', () async {
    final search = searching();
    final older = search.submit('coffee');
    final newer = search.submit('tea');
    await Future.wait([older, newer]);
    expect(
      search.state,
      isA<SearchReady>().having((s) => s.query, 'query', 'tea'),
    );
    expect(hitIds(search), ['tea-col', 'card-1']);
  });

  test('a filter change re-ranks the documents already read', () async {
    final search = searching();
    await search.submit('tea');
    // Written after the read: a re-rank must not see it.
    await card('card-late', 'col', 'tea later');

    await search.setResultType(SearchResultType.cards);
    expect(hitIds(search), ['card-1']);
    await search.setResultType(SearchResultType.collections);
    expect(hitIds(search), ['tea-col']);
    await search.setResultType(SearchResultType.all);
    // A kind chip hides collection hits.
    await search.toggleKind(SearchCardKind.text);
    expect(hitIds(search), ['card-1']);
    await search.toggleKind(SearchCardKind.image);
    await search.toggleKind(SearchCardKind.text);
    expect(hitIds(search), isEmpty);
  });

  test('settled and archived filters narrow the hits', () async {
    await collection('old', 'Old');
    await card('card-old', 'old', 'tea old');
    await store.setCollectionArchived('old', archived: true);
    await store.setCardsSettled(['card-2'], settled: true);
    await card('card-3', 'col', 'tea live');
    await store.create(EntityType.card, 'card-settled', {
      'collection_id': 'col',
      'kind': 'text',
      'text': 'tea settled',
    }, position: 'a1');
    await store.setCardsSettled(['card-settled'], settled: true);
    final search = searching();
    await search.submit('tea');
    await search.setResultType(SearchResultType.cards);

    await search.cycleSettled();
    expect(search.state.filter.settled, SettledFilter.live);
    expect(hitIds(search), unorderedEquals(['card-1', 'card-3', 'card-old']));
    await search.cycleSettled();
    expect(hitIds(search), ['card-settled']);
    await search.cycleSettled();
    expect(search.state.filter.settled, SettledFilter.any);

    await search.setIncludeArchived(false);
    expect(
      hitIds(search),
      unorderedEquals(['card-1', 'card-3', 'card-settled']),
    );
  });

  test('a filter change before any search stays idle', () async {
    final search = searching();
    await search.toggleKind(SearchCardKind.link);
    expect(search.state, isA<SearchIdle>());
    expect(search.state.filter.kinds, {SearchCardKind.link});
  });

  test('a filter change after a failure runs the query again', () async {
    final unbound = AppGraph();
    final search = searching(over: unbound);
    await search.submit('tea');
    expect(search.state, isA<SearchFailed>());

    unbound
      ..bindStore(store)
      ..bindBlobStore(InMemoryAttachmentBlobStore());
    await search.toggleKind(SearchCardKind.text);
    expect(hitIds(search), ['card-1']);
  });

  group('scoped to a collection', () {
    setUp(() async {
      await card('card-other', 'tea-col', 'tea elsewhere');
    });

    test('ranks only its cards; the chip shows its title', () async {
      final search = searching(scope: 'col');
      await search.start();
      await search.submit('tea');
      await pumpEventQueue();
      expect(hitIds(search), ['card-1']);
      expect(search.state.scope?.title, 'Col');
      expect(search.state.offersCollectionFilters, isFalse);
    });

    test('clearing the scope widens to the documents already read', () async {
      final search = searching(scope: 'col');
      await search.submit('tea');
      await search.clearScope();
      expect(search.state.scope, isNull);
      expect(search.state.offersCollectionFilters, isTrue);
      expect(
        hitIds(search),
        unorderedEquals(['tea-col', 'card-1', 'card-other']),
      );
    });

    test('a hit in the origin returns to it, revealing the card', () {
      final search = searching(scope: 'col');
      expect(
        search.open(hit('card-1', 'col')),
        isA<ReturnToOrigin>().having((d) => d.focusCardId, 'card', 'card-1'),
      );
    });

    test('after widening, a hit elsewhere opens its collection', () async {
      final search = searching(scope: 'col');
      await search.clearScope();
      expect(
        search.open(hit('card-other', 'tea-col')),
        isA<OpenCollection>()
            .having((d) => d.collectionId, 'collection', 'tea-col')
            .having((d) => d.focusCardId, 'card', 'card-other'),
      );
      // The origin stays the origin once widened.
      expect(search.open(hit('card-1', 'col')), isA<ReturnToOrigin>());
    });
  });

  test('a collection hit opens its collection with no card', () {
    expect(
      searching().open(hit('tea-col', 'tea-col', isCard: false)),
      isA<OpenCollection>()
          .having((d) => d.collectionId, 'collection', 'tea-col')
          .having((d) => d.focusCardId, 'card', isNull),
    );
  });

  group('linked to (§4.1)', () {
    setUp(() async {
      await collection('veg', 'Vegetarian');
      await collection('quick', 'Quick');
      await card('soup', 'col', 'tea soup');
      await card('steak', 'col', 'tea steak');
      await card('salad', 'col', 'salad');
      await link('l1', 'soup', 'veg');
      await link('l2', 'soup', 'quick');
      await link('l3', 'salad', 'veg');
      await link('l4', 'steak', 'quick');
    });

    test('a picked target browses what links to it, newest first', () async {
      final search = searching();
      await search.toggleLinkedTo(pickCollection('veg'));
      expect(
        search.state,
        isA<SearchReady>().having((s) => s.isBrowse, 'browse', isTrue),
      );
      expect(hitIds(search), ['salad', 'soup']);
    });

    test('a dismissed picker changes nothing', () async {
      final search = searching();
      await search.toggleLinkedTo(null);
      await search.toggleLinkedTo(const LinkToNewCollection('New'));
      expect(search.state, isA<SearchIdle>());
      expect(search.state.filter.linkedTo, isEmpty);
    });

    test('targets narrow by AND; the last one gone goes idle', () async {
      final search = searching();
      await search.toggleLinkedTo(pickCollection('veg'));
      await search.toggleLinkedTo(pickCollection('quick'));
      expect(hitIds(search), ['soup']);
      // Picking a chosen target again (the picker's ✓) removes it.
      await search.toggleLinkedTo(pickCollection('veg'));
      expect(hitIds(search), ['steak', 'soup']);

      await search.removeLinkedTo(
        const SearchLinkTarget(
          kind: ConnectedEntityKind.collection,
          id: 'quick',
        ),
      );
      expect(search.state, isA<SearchIdle>());
    });

    test('with a query, the targets narrow the ranked hits', () async {
      final search = searching();
      await search.submit('tea');
      expect(hitIds(search), containsAll(['soup', 'steak']));
      await search.toggleLinkedTo(pickCollection('veg'));
      expect(hitIds(search), ['soup']);
    });

    test('clearing the query keeps browsing the targets', () async {
      final search = searching();
      await search.toggleLinkedTo(pickCollection('veg'));
      await search.submit('tea');
      expect(hitIds(search), ['soup']);
      await search.submit('');
      expect(hitIds(search), ['salad', 'soup']);
    });

    test('opened with a linked collection, start browses at once and the '
        'chip shows its title', () async {
      final search = searching(linked: 'veg');
      await search.start();
      await pumpEventQueue();
      expect(hitIds(search), ['salad', 'soup']);
      expect(search.state.filter.linkedTo.single.label, 'Vegetarian');
      expect(search.state.filter.linkPick.chosen, {
        (ConnectedEntityKind.collection, 'veg'),
      });
    });

    test('start without a target waits for a query', () async {
      final search = searching();
      await search.start();
      expect(search.state, isA<SearchIdle>());
    });
  });
}
