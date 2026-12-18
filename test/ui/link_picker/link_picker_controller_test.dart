import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/recents/recents.dart';
import 'package:knit/shared/links/links_repository.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/link_pick.dart';
import 'package:knit/shared/links/models/link_picker_choice.dart';
import 'package:knit/shared/links/models/link_target.dart';
import 'package:knit/sync/sync.dart';
import 'package:knit/ui/link_picker/link_picker_controller.dart';

import '../../support/links.dart';

LinkTarget _col(String id) =>
    LinkTarget(kind: ConnectedEntityKind.collection, id: id, label: id);

LinkTarget _card(String id) =>
    LinkTarget(kind: ConnectedEntityKind.card, id: id, label: id);

/// One picker session over a real [LinksRepository] and an in-memory store
/// holding col-1 (cards c1, c2) and col-2 (no cards). The source card is c1.
void main() {
  late SyncStore store;
  late InMemoryRecentTargetsRepository recents;
  late LinksRepository links;

  const source = LinkSource(cardId: 'c1', collectionId: 'col-1');

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    await seedCollection(store, 'col-1', 'col-1');
    await seedCollection(store, 'col-2', 'col-2');
    await seedCard(store, 'c1', 'col-1', 'c1', 'a0');
    await seedCard(store, 'c2', 'col-1', 'c2', 'a1');
    recents = InMemoryRecentTargetsRepository();
    links = linksOver(AppGraph()..bindStore(store), recents: recents);
  });

  /// A loaded session for [pick] over [over] (the store's links by default).
  Future<LinkPickerController> open(
    LinkPick pick, {
    LinksRepository? over,
  }) async {
    final picker = LinkPickerController(links: over ?? links, pick: pick);
    addTearDown(picker.dispose);
    await picker.load();
    return picker;
  }

  group('levels', () {
    test('loading lists the collections', () async {
      final picker = LinkPickerController(links: links, pick: source);
      addTearDown(picker.dispose);
      expect(picker.state.collections, isNull, reason: 'loading');
      await picker.load();
      expect(picker.state.collections!.map((c) => c.id).toSet(), {
        'col-1',
        'col-2',
      });
      expect(picker.state.source, source);
    });

    test('a failed read shows an empty list', () async {
      final picker = await open(source, over: linksOver(AppGraph()));
      expect(picker.state.collections, isEmpty);
      expect(picker.state.recentCollections, isEmpty);
    });

    test('drilling reads a collection\'s cards once', () async {
      final picker = await open(source);
      await picker.openCollection('col-1');
      await seedCard(store, 'c3', 'col-1', 'c3', 'a2');
      await picker.openCollection('col-1');
      expect(picker.state.hasCardsOf('col-1'), isTrue);
      expect(picker.state.cardsIn('col-1')!.map((c) => c.id), ['c2']);
    });

    test('a new session reads afresh', () async {
      final first = await open(source);
      await first.openCollection('col-1');
      await seedCard(store, 'c3', 'col-1', 'c3', 'a2');

      final second = await open(source);
      expect(second.state.hasCardsOf('col-1'), isFalse);
      await second.openCollection('col-1');
      expect(second.state.cardsIn('col-1')!.map((c) => c.id), ['c2', 'c3']);
    });
  });

  group('search', () {
    test('a blank query is no search', () async {
      final picker = await open(source);
      await picker.search('  ');
      expect(picker.state.searching, isFalse);
      expect(picker.state.hasAllCards, isFalse);
    });

    test('reads every card once, on the first query', () async {
      final picker = await open(source);
      await picker.search('c');
      await seedCard(store, 'c22', 'col-2', 'c22', 'a0');
      await picker.search('c2');
      // The source card is never offered, and the cards were read once.
      expect(picker.state.matchingCards!.map((c) => c.card.id), ['c2']);
      expect(picker.state.matchingCollections, isEmpty);
    });

    test('matches collections by their label', () async {
      final picker = await open(source);
      await picker.search('col');
      expect(picker.state.matchingCollections.map((c) => c.id).toSet(), {
        'col-1',
        'col-2',
      });
    });
  });

  group('✓ linked targets', () {
    Future<String> linkC1ToCol2() async => valueOf(
      await links.link(
        sourceId: 'c1',
        targetKind: ConnectedEntityKind.collection,
        targetId: 'col-2',
      ),
    );

    test('the source card\'s links mark ✓ and toggle to unlink', () async {
      final linkId = await linkC1ToCol2();
      final picker = await open(source);
      expect(picker.state.isLinked(_col('col-2')), isTrue);
      expect(picker.state.isLinked(_card('c2')), isFalse);

      final unpick = picker.state.choose(_col('col-2'));
      expect(
        unpick,
        isA<LinkTargetUnpicked>().having((c) => c.linkId, 'linkId', linkId),
      );
      expect(picker.state.choose(_card('c2')), isA<LinkTargetPicked>());
    });

    test('no source card (a new Connection), no ✓', () async {
      await linkC1ToCol2();
      final picker = await open(const NewConnection(collectionId: 'col-1'));
      expect(picker.state.isLinked(_col('col-2')), isFalse);
    });
  });

  group('recent row', () {
    test('lists recent collections the source may link to', () async {
      await seedCollection(store, 'col-3', 'col-3');
      // col-1 is the card's own collection; gone was never there.
      for (final id in ['col-3', 'gone', 'col-1', 'col-2']) {
        await recents.record(RecentPurpose.link, id);
      }
      final picker = await open(source);
      expect(picker.state.recentCollections.map((c) => c.id), [
        'col-2',
        'col-3',
      ]);
    });

    test('"Link from my card…" shows no recent row', () async {
      await recents.record(RecentPurpose.link, 'col-2');
      final picker = await open(const LinkFromMine(targetCardId: 'x'));
      expect(picker.state.recentCollections, isEmpty);
    });

    test('move recents never show in the link picker', () async {
      await recents.record(RecentPurpose.move, 'col-2');
      final picker = await open(source);
      expect(picker.state.recentCollections, isEmpty);
    });
  });

  group('link rules (LinkSource)', () {
    test('a card never offers itself as a target', () async {
      final picker = await open(source);
      await picker.openCollection('col-1');
      expect(picker.state.cardsIn('col-1')!.map((c) => c.id), ['c2']);
    });

    test('a card never links to its own collection, only to others', () async {
      final picker = await open(source);
      expect(picker.state.canLinkToCollection('col-1'), isFalse);
      expect(picker.state.canLinkToCollection('col-2'), isTrue);
    });
  });
}
