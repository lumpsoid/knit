import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/recents/recents.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/links/links_failure.dart';
import 'package:knit/shared/links/links_repository.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/link_picker_choice.dart';
import 'package:knit/shared/links/models/link_target.dart';
import 'package:knit/shared/links/models/links_added.dart';
import 'package:knit/sync/sync.dart';

import '../../support/links.dart';

/// [LinksRepository] over a real in-memory [SyncStore]: the picker's lazily
/// read levels, every link write, and the "Recent" collections it
/// remembers. A repository with no store bound stands in for a failing one.
void main() {
  late SyncStore store;
  late InMemoryRecentTargetsRepository recents;
  late LinksRepository links;

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    recents = InMemoryRecentTargetsRepository();
    links = linksOver(AppGraph()..bindStore(store), recents: recents);
  });

  Future<List<String>> recentIds() async =>
      (await recents.load(RecentPurpose.link)).getOrThrow().ids;

  /// The ids [sourceId] links out to.
  Future<List<String?>> targetsOf(String sourceId) async => [
    for (final link in await store.linksOut(sourceId))
      link.content['target_id'] as String?,
  ];

  group('the picker\'s reads', () {
    test('the collections level lists every live collection', () async {
      await seedCollection(store, 'espresso', 'Espresso');
      await seedCollection(store, 'recipes', 'Recipes');
      await seedCollection(store, 'gone', 'Gone');
      await store.delete(EntityType.collection, 'gone');

      final level = valueOf(await links.collections());
      expect(level.map((t) => t.id).toSet(), {'espresso', 'recipes'});
      expect(
        level.every((t) => t.kind == ConnectedEntityKind.collection),
        isTrue,
      );
      expect(level.every((t) => t.own), isTrue);
    });

    test(
      'the drilled level lists a collection\'s live cards in order',
      () async {
        await seedCollection(store, 'recipes', 'Recipes');
        await seedCard(store, 'second', 'recipes', 'aeropress', 'a1');
        await seedCard(store, 'first', 'recipes', 'pour-over', 'a0');
        await seedCard(store, 'deleted', 'recipes', 'gone', 'a2');
        await store.delete(EntityType.card, 'deleted');

        final level = valueOf(await links.cardsIn('recipes'));
        expect(level.map((t) => t.id), ['first', 'second']);
        expect(level.first.kind, ConnectedEntityKind.card);
        expect(level.first.label, 'pour-over');
      },
    );

    test('the search reads every live card in a live collection', () async {
      await seedCollection(store, 'recipes', 'Recipes');
      await seedCollection(store, 'gone', 'Gone');
      await seedCard(store, 'kept', 'recipes', 'pour-over', 'a0');
      await seedCard(store, 'old', 'recipes', 'old', 'a1');
      await store.delete(EntityType.card, 'old');
      await seedCard(store, 'orphan', 'gone', 'orphan', 'a0');
      await store.delete(EntityType.collection, 'gone');

      final all = valueOf(await links.allCards());
      expect(all.map((c) => c.card.id), ['kept']);
      expect(all.single.collectionId, 'recipes');
      expect(all.single.card.label, 'pour-over');
    });

    test('a card\'s links out are its ✓ targets', () async {
      const trips = LinkTarget(
        kind: ConnectedEntityKind.collection,
        id: 'trips',
        label: 'Trips',
      );
      final linkId = valueOf(
        await links.link(
          sourceId: 'c1',
          targetKind: ConnectedEntityKind.collection,
          targetId: 'trips',
        ),
      );
      final linked = valueOf(await links.linkedFrom('c1'));
      expect(linked.has(trips), isTrue);
      expect(
        linked.toggle(trips),
        isA<LinkTargetUnpicked>().having((c) => c.linkId, 'linkId', linkId),
      );
    });
  });

  group('writes', () {
    test('link joins the card to the target; a linked pair is kept', () async {
      final first = valueOf(
        await links.link(
          sourceId: 'c1',
          targetKind: ConnectedEntityKind.card,
          targetId: 'c9',
        ),
      );
      final again = valueOf(
        await links.link(
          sourceId: 'c1',
          targetKind: ConnectedEntityKind.card,
          targetId: 'c9',
        ),
      );
      expect(again, first);
      expect(await targetsOf('c1'), ['c9']);
    });

    test('a link to a collection is remembered as recent', () async {
      await links.link(
        sourceId: 'c1',
        targetKind: ConnectedEntityKind.collection,
        targetId: 'col-2',
      );
      expect(await recentIds(), ['col-2']);
    });

    test('a card link remembers nothing', () async {
      await links.link(
        sourceId: 'c1',
        targetKind: ConnectedEntityKind.card,
        targetId: 'c9',
      );
      expect(await recentIds(), isEmpty);
    });

    test(
      'relink puts a collection\'s link back and remembers nothing',
      () async {
        valueOf(
          await links.relink(
            sourceKind: ConnectedEntityKind.collection,
            sourceId: 'hub',
            targetKind: ConnectedEntityKind.collection,
            targetId: 'col-gone',
          ),
        );
        final link = (await store.linksOut('hub')).single;
        expect(link.content['source_type'], 'collection');
        expect(link.content['target_id'], 'col-gone');
        expect(await recentIds(), isEmpty);
      },
    );

    test('unlink deletes the link and leaves both ends', () async {
      await seedCollection(store, 'espresso', 'Espresso');
      await seedCard(store, 'card', 'espresso', 'see recipes', 'a0');
      final linkId = valueOf(
        await links.link(
          sourceId: 'card',
          targetKind: ConnectedEntityKind.collection,
          targetId: 'recipes',
        ),
      );

      expect(valueOf(await links.unlink(linkId)), linkId);
      expect(await store.linksOut('card'), isEmpty);
      expect((await store.get(EntityType.card, 'card'))?.deleted, isFalse);
    });
  });

  group('batched links', () {
    test('linkAll links each card once, skipping linked pairs', () async {
      await links.link(
        sourceId: 'a',
        targetKind: ConnectedEntityKind.collection,
        targetId: 'other',
      );

      final added = valueOf(
        await links.linkAll(
          sourceIds: ['a', 'b', 'b'],
          targetKind: ConnectedEntityKind.collection,
          targetId: 'other',
        ),
      );
      expect(added, const LinksAdded(targetId: 'other', count: 1));
      expect(await store.backlinks('other'), hasLength(2));
      expect(await recentIds(), ['other']);
    });

    test('linkAll to a card is not remembered', () async {
      await links.linkAll(
        sourceIds: ['c1'],
        targetKind: ConnectedEntityKind.card,
        targetId: 'c9',
      );
      expect(await targetsOf('c1'), ['c9']);
      expect(await recentIds(), isEmpty);
    });

    test('linkToNewCollection makes the collection, links to it, and '
        'remembers it', () async {
      final added = valueOf(
        await links.linkToNewCollection(sourceIds: ['a', 'b'], title: 'Trips'),
      );
      expect(added.count, 2);
      final made = (await store.get(EntityType.collection, added.targetId))!;
      expect(made.content['title'], 'Trips');
      expect(
        (await store.backlinks(
          added.targetId,
        )).map((l) => l.content['source_id']),
        unorderedEquals(['a', 'b']),
      );
      expect(await recentIds(), [added.targetId]);
    });
  });

  group('without a store', () {
    late LinksRepository broken;

    setUp(() => broken = linksOver(AppGraph(), recents: recents));

    test('a failed write is an Err and remembers nothing', () async {
      expect(
        await broken.link(
          sourceId: 'c1',
          targetKind: ConnectedEntityKind.collection,
          targetId: 'col-2',
        ),
        isA<Err<String, LinksFailure>>(),
      );
      expect(
        await broken.linkToNewCollection(sourceIds: ['c1'], title: 'Trips'),
        isA<Err<LinksAdded, LinksFailure>>(),
      );
      expect(await broken.unlink('l1'), isA<Err<String, LinksFailure>>());
      expect(await recentIds(), isEmpty);
    });

    test('a failed read is an Err', () async {
      expect(await broken.collections(), isA<Err<Object, LinksFailure>>());
      expect(await broken.allCards(), isA<Err<Object, LinksFailure>>());
    });
  });
}
