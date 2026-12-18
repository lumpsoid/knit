import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/connections/domain/connections_filter.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/connection_direction.dart';
import 'package:knit/shared/links/models/connection_item.dart';
import 'package:knit/shared/links/models/endpoint_preview.dart';
import 'package:knit/features/connections/domain/unlinked_mentions.dart';
import 'package:knit/features/connections/presentation/connections_action.dart';
import 'package:knit/features/connections/presentation/connections_effect.dart';
import 'package:knit/features/connections/presentation/connections_state.dart';
import 'package:knit/features/connections/presentation/connections_updater.dart';

void main() {
  const updater = ConnectionsUpdater();

  ConnectionItem item(
    String linkId, {
    required ConnectionDirection direction,
    ConnectedEntityKind otherKind = ConnectedEntityKind.collection,
    String otherId = 'other',
    bool broken = false,
    String label = 'Other',
    bool ownSource = false,
  }) => ConnectionItem(
    linkId: linkId,
    direction: direction,
    otherKind: otherKind,
    otherId: otherId,
    preview: broken
        ? null
        : otherKind == ConnectedEntityKind.card
        ? CardEndpointPreview(
            text: label,
            collectionId: 'holder',
            collectionTitle: 'Holder',
          )
        : CollectionEndpointPreview(title: label, cardCount: 0),
    ownSource: ownSource,
  );

  ConnectionsData data({
    String focusId = 'root',
    String focusTitle = 'Root',
    List<ConnectionItem> outgoing = const [],
    List<ConnectionItem> incoming = const [],
  }) => ConnectionsData(
    focusKind: ConnectedEntityKind.collection,
    focusId: focusId,
    focus: CollectionEndpointPreview(title: focusTitle, cardCount: 0),
    outgoing: outgoing,
    incoming: incoming,
  );

  test('ViewAttached seeds the root crumb and loads it', () {
    final (next, effects) = updater.update(
      const ConnectionsState(),
      const ViewAttached(
        kind: ConnectedEntityKind.collection,
        id: 'root',
        title: 'Root',
      ),
    );
    expect(next.status, ConnectionsStatus.loading);
    expect(next.breadcrumb.single.id, 'root');
    expect(next.atRoot, isTrue);
    final effect = effects!.single as LoadConnectionsEffect;
    expect(effect.id, 'root');
    expect(effect.kind, ConnectedEntityKind.collection);
  });

  test('ConnectionsLoaded becomes ready and retitles the current crumb', () {
    const seeded = ConnectionsState(
      status: ConnectionsStatus.loading,
      breadcrumb: [
        ConnectionCrumb(
          kind: ConnectedEntityKind.collection,
          id: 'root',
          title: '',
        ),
      ],
    );
    final (next, effects) = updater.update(
      seeded,
      ConnectionsLoaded(data(focusTitle: 'Recipes')),
    );
    expect(next.status, ConnectionsStatus.ready);
    expect(next.breadcrumb.single.title, 'Recipes');
    // A collection focus then looks for its unlinked mentions (§8.6.5).
    final mentions = effects!.single as LoadMentionsEffect;
    expect(mentions.collectionId, 'root');
    expect(mentions.title, 'Recipes');
  });

  test('tapping a live connection pushes a crumb and loads the far end', () {
    const seeded = ConnectionsState(
      status: ConnectionsStatus.ready,
      breadcrumb: [
        ConnectionCrumb(
          kind: ConnectedEntityKind.collection,
          id: 'root',
          title: 'Root',
        ),
      ],
    );
    final tapped = item(
      'l1',
      direction: ConnectionDirection.incoming,
      otherKind: ConnectedEntityKind.card,
      otherId: 'card-1',
      label: 'a card',
    );
    final (next, effects) = updater.update(seeded, ConnectionTapped(tapped));

    expect(next.breadcrumb.map((c) => c.id), ['root', 'card-1']);
    expect(next.breadcrumb.last.title, 'a card');
    expect(next.atRoot, isFalse);
    final effect = effects!.single as LoadConnectionsEffect;
    expect(effect.id, 'card-1');
    expect(effect.kind, ConnectedEntityKind.card);
  });

  test('tapping a broken connection is a no-op (no jump, no load)', () {
    const seeded = ConnectionsState(
      status: ConnectionsStatus.ready,
      breadcrumb: [
        ConnectionCrumb(
          kind: ConnectedEntityKind.collection,
          id: 'root',
          title: 'Root',
        ),
      ],
    );
    final (next, effects) = updater.update(
      seeded,
      ConnectionTapped(
        item('l1', direction: ConnectionDirection.outgoing, broken: true),
      ),
    );
    expect(next.breadcrumb, hasLength(1));
    expect(effects, isNull);
  });

  test('CrumbTapped truncates the back-stack and reloads that crumb', () {
    const seeded = ConnectionsState(
      status: ConnectionsStatus.ready,
      breadcrumb: [
        ConnectionCrumb(
          kind: ConnectedEntityKind.collection,
          id: 'a',
          title: 'A',
        ),
        ConnectionCrumb(kind: ConnectedEntityKind.card, id: 'b', title: 'B'),
        ConnectionCrumb(
          kind: ConnectedEntityKind.collection,
          id: 'c',
          title: 'C',
        ),
      ],
    );
    final (next, effects) = updater.update(seeded, const CrumbTapped(0));
    expect(next.breadcrumb.map((c) => c.id), ['a']);
    expect((effects!.single as LoadConnectionsEffect).id, 'a');
  });

  test('tapping the current (last) crumb is a no-op', () {
    const seeded = ConnectionsState(
      status: ConnectionsStatus.ready,
      breadcrumb: [
        ConnectionCrumb(
          kind: ConnectedEntityKind.collection,
          id: 'a',
          title: 'A',
        ),
        ConnectionCrumb(kind: ConnectedEntityKind.card, id: 'b', title: 'B'),
      ],
    );
    final (next, effects) = updater.update(seeded, const CrumbTapped(1));
    expect(next.breadcrumb, hasLength(2));
    expect(effects, isNull);
  });

  test('BackRequested pops one hop; at the root it is a no-op', () {
    const deep = ConnectionsState(
      status: ConnectionsStatus.ready,
      breadcrumb: [
        ConnectionCrumb(
          kind: ConnectedEntityKind.collection,
          id: 'a',
          title: 'A',
        ),
        ConnectionCrumb(kind: ConnectedEntityKind.card, id: 'b', title: 'B'),
      ],
    );
    final (popped, popEffects) = updater.update(deep, const BackRequested());
    expect(popped.breadcrumb.map((c) => c.id), ['a']);
    expect((popEffects!.single as LoadConnectionsEffect).id, 'a');

    final (atRoot, rootEffects) = updater.update(popped, const BackRequested());
    expect(atRoot.breadcrumb, hasLength(1));
    expect(rootEffects, isNull);
  });

  group('Clear + Undo (§8.6.1)', () {
    test('a broken link out is cleared at once; Undo re-links its ends', () {
      final gone = item(
        'l1',
        direction: ConnectionDirection.outgoing,
        otherKind: ConnectedEntityKind.card,
        otherId: 'c9',
        broken: true,
      );
      final state = ConnectionsState(
        status: ConnectionsStatus.ready,
        data: data(outgoing: [gone]),
      );
      final (next, effects) = updater.update(state, ClearLinkRequested(gone));
      expect(next, same(state));
      final effect = effects!.single as ClearLinkEffect;
      expect(effect.linkId, 'l1');
      expect(
        effect.ends,
        const LinkEnds(
          sourceKind: ConnectedEntityKind.collection,
          sourceId: 'root',
          targetKind: ConnectedEntityKind.card,
          targetId: 'c9',
        ),
      );

      final (_, undo) = updater.update(
        state,
        UndoRemoveLinkRequested(effect.ends),
      );
      expect((undo!.single as RestoreLinkEffect).ends, effect.ends);
    });

    test('a broken backlink: its deleted source is the far end', () {
      final gone = item(
        'l2',
        direction: ConnectionDirection.incoming,
        otherKind: ConnectedEntityKind.card,
        otherId: 'deleted',
        broken: true,
      );
      final (_, effects) = updater.update(
        ConnectionsState(data: data(incoming: [gone])),
        ClearLinkRequested(gone),
      );
      expect(
        (effects!.single as ClearLinkEffect).ends,
        const LinkEnds(
          sourceKind: ConnectedEntityKind.card,
          sourceId: 'deleted',
          targetKind: ConnectedEntityKind.collection,
          targetId: 'root',
        ),
      );
    });

    test('a live link is not cleared', () {
      final live = item('l3', direction: ConnectionDirection.outgoing);
      final state = ConnectionsState(data: data(outgoing: [live]));
      final (next, effects) = updater.update(state, ClearLinkRequested(live));
      expect(next, same(state));
      expect(effects, isNull);
    });
  });

  group('Remove + Undo (§4.4)', () {
    test('a removable link out is removed; Undo re-links focus → far end', () {
      final out = item(
        'l1',
        direction: ConnectionDirection.outgoing,
        otherKind: ConnectedEntityKind.card,
        otherId: 'c9',
        ownSource: true,
      );
      final state = ConnectionsState(
        status: ConnectionsStatus.ready,
        data: data(outgoing: [out]),
      );
      final (next, effects) = updater.update(state, RemoveLinkRequested(out));
      expect(next, same(state));
      final effect = effects!.single as RemoveLinkEffect;
      expect(effect.linkId, 'l1');
      expect(
        effect.ends,
        const LinkEnds(
          sourceKind: ConnectedEntityKind.collection,
          sourceId: 'root',
          targetKind: ConnectedEntityKind.card,
          targetId: 'c9',
        ),
      );

      final (_, undo) = updater.update(
        state,
        UndoRemoveLinkRequested(effect.ends),
      );
      expect((undo!.single as RestoreLinkEffect).ends, effect.ends);
    });

    test('a backlink from an own card: its source is the far end', () {
      final back = item(
        'l2',
        direction: ConnectionDirection.incoming,
        otherKind: ConnectedEntityKind.card,
        otherId: 'mine',
        ownSource: true,
      );
      final (_, effects) = updater.update(
        ConnectionsState(data: data(incoming: [back])),
        RemoveLinkRequested(back),
      );
      expect(
        (effects!.single as RemoveLinkEffect).ends,
        const LinkEnds(
          sourceKind: ConnectedEntityKind.card,
          sourceId: 'mine',
          targetKind: ConnectedEntityKind.collection,
          targetId: 'root',
        ),
      );
    });

    test('an imported source, or a broken link, is not removable', () {
      final foreign = item('l3', direction: ConnectionDirection.incoming);
      final broken = item(
        'l4',
        direction: ConnectionDirection.outgoing,
        broken: true,
        ownSource: true,
      );
      expect(foreign.removable, isFalse);
      expect(broken.removable, isFalse);
      final state = ConnectionsState(
        data: data(outgoing: [broken], incoming: [foreign]),
      );
      for (final row in [foreign, broken]) {
        final (next, effects) = updater.update(state, RemoveLinkRequested(row));
        expect(next, same(state));
        expect(effects, isNull);
      }
    });
  });

  group('Mentioned in (§8.6.5)', () {
    const rootCrumb = ConnectionCrumb(
      kind: ConnectedEntityKind.collection,
      id: 'root',
      title: 'Root',
    );
    const mentions = UnlinkedMentions(
      items: [
        UnlinkedMention(
          cardId: 'm1',
          collectionId: 'c1',
          collectionTitle: 'C1',
          preview: 'about root',
          matchStart: 6,
          matchEnd: 10,
        ),
        UnlinkedMention(
          cardId: 'm2',
          collectionId: 'c2',
          collectionTitle: 'C2',
          preview: 'root again',
          matchStart: 0,
          matchEnd: 4,
        ),
      ],
      more: 4,
    );
    final ready = ConnectionsState(
      status: ConnectionsStatus.ready,
      breadcrumb: const [rootCrumb],
      data: data(),
      mentions: mentions,
    );

    test('a card focus loads no mentions', () {
      final (_, effects) = updater.update(
        const ConnectionsState(),
        const ConnectionsLoaded(
          ConnectionsData(
            focusKind: ConnectedEntityKind.card,
            focusId: 'card',
            focus: CardEndpointPreview(
              text: 'A card',
              collectionId: 'holder',
              collectionTitle: 'Holder',
            ),
            outgoing: [],
            incoming: [],
          ),
        ),
      );
      expect(effects, isNull);
    });

    test('MentionsLoaded lands only on the collection still in focus', () {
      final seeded = ready.copyWith(clearMentions: true);
      final (next, _) = updater.update(
        seeded,
        const MentionsLoaded(collectionId: 'root', mentions: mentions),
      );
      expect(next.mentions!.items, hasLength(2));
      expect(next.mentions!.more, 4);

      final (stale, _) = updater.update(
        seeded,
        const MentionsLoaded(collectionId: 'elsewhere', mentions: mentions),
      );
      expect(stale.mentions, isNull);
    });

    test('a reload of the same focus keeps the rows until fresh ones', () {
      final (next, _) = updater.update(ready, ConnectionsLoaded(data()));
      expect(next.mentions, same(mentions));
      final (moved, _) = updater.update(
        ready,
        ConnectionsLoaded(data(focusId: 'other')),
      );
      expect(moved.mentions, isNull);
    });

    test('jumping away drops the rows', () {
      final (next, _) = updater.update(
        ready,
        ConnectionTapped(
          item('l1', direction: ConnectionDirection.outgoing, otherId: 'x'),
        ),
      );
      expect(next.mentions, isNull);
    });

    test('mentions alone keep the page from the empty view', () {
      expect(ready.isEmpty, isFalse);
      expect(ready.copyWith(mentions: UnlinkedMentions.none).isEmpty, isTrue);
    });

    test('no empty view while the mentions are still being read', () {
      final pending = ready.copyWith(clearMentions: true);
      expect(pending.mentionsPending, isTrue);
      expect(pending.isEmpty, isFalse);
      final (answered, _) = updater.update(
        pending,
        const MentionsLoaded(
          collectionId: 'root',
          mentions: UnlinkedMentions.none,
        ),
      );
      expect(answered.mentionsPending, isFalse);
      expect(answered.isEmpty, isTrue);
    });

    test('Link takes the row out and links it to the focus', () {
      final (next, effects) = updater.update(
        ready,
        const LinkMentionRequested('m1'),
      );
      expect(next.mentions!.items.map((m) => m.cardId), ['m2']);
      expect(next.mentions!.more, 4);
      final link = effects!.single as LinkMentionEffect;
      expect(link.cardId, 'm1');
      expect(link.collectionId, 'root');
    });

    test('Link marks the card whose Linked from row is to flash', () {
      final (linked, _) = updater.update(
        ready,
        const LinkMentionRequested('m1'),
      );
      expect(linked.justLinkedCardId, 'm1');

      // The re-read of the same focus keeps it, so the new row can flash.
      final (reloaded, _) = updater.update(linked, ConnectionsLoaded(data()));
      expect(reloaded.justLinkedCardId, 'm1');

      final (cleared, effects) = updater.update(
        reloaded,
        const JustLinkedFlashShown(),
      );
      expect(cleared.justLinkedCardId, isNull);
      expect(effects, isNull);
      expect(cleared.mentions, same(reloaded.mentions));
    });

    test('a failed Link drops the just-linked card, not a newer one', () {
      final (linked, _) = updater.update(
        ready,
        const LinkMentionRequested('m1'),
      );
      final (failed, effects) = updater.update(
        linked,
        const LinkMentionFailed('m1'),
      );
      expect(failed.justLinkedCardId, isNull);
      expect(effects, isNull);

      // A failure answering an earlier Link leaves a newer one's flash.
      final (newer, _) = updater.update(
        linked,
        const LinkMentionRequested('m2'),
      );
      final (kept, _) = updater.update(newer, const LinkMentionFailed('m1'));
      expect(kept.justLinkedCardId, 'm2');
    });

    test('moving the focus drops the just-linked card', () {
      final (linked, _) = updater.update(
        ready,
        const LinkMentionRequested('m1'),
      );
      final (moved, _) = updater.update(
        linked,
        ConnectionsLoaded(data(focusId: 'other')),
      );
      expect(moved.justLinkedCardId, isNull);
      final (jumped, _) = updater.update(
        linked,
        ConnectionTapped(
          item('l1', direction: ConnectionDirection.outgoing, otherId: 'x'),
        ),
      );
      expect(jumped.justLinkedCardId, isNull);
    });
  });

  group('Filter chips (§4.4)', () {
    const rootCrumb = ConnectionCrumb(
      kind: ConnectedEntityKind.collection,
      id: 'root',
      title: 'Root',
    );
    const childCrumb = ConnectionCrumb(
      kind: ConnectedEntityKind.card,
      id: 'child',
      title: 'Child',
    );
    const oneMention = UnlinkedMentions(
      items: [
        UnlinkedMention(
          cardId: 'm1',
          collectionId: 'c1',
          collectionTitle: 'C1',
          preview: 'about root',
          matchStart: 6,
          matchEnd: 10,
        ),
      ],
    );
    final out = item('o1', direction: ConnectionDirection.outgoing);
    final inc = item(
      'i1',
      direction: ConnectionDirection.incoming,
      otherId: 'back',
    );
    final full = data(outgoing: [out], incoming: [inc]);

    ConnectionsState readyWith(
      ConnectionsFilter filter, {
      List<ConnectionCrumb> breadcrumb = const [rootCrumb, childCrumb],
      ConnectionsData? loaded,
      UnlinkedMentions? mentions = oneMention,
    }) => ConnectionsState(
      status: ConnectionsStatus.ready,
      breadcrumb: breadcrumb,
      data: loaded ?? full,
      mentions: mentions,
      filter: filter,
    );

    test('the filter starts at All', () {
      expect(const ConnectionsState().filter, ConnectionsFilter.all);
    });

    test('FilterChosen sets the filter, with no effect', () {
      for (final filter in ConnectionsFilter.values) {
        final (next, effects) = updater.update(
          readyWith(ConnectionsFilter.all),
          FilterChosen(filter),
        );
        expect(next.filter, filter);
        expect(effects, isNull);
      }
    });

    test('FilterChosen on an empty list stays at All', () {
      final (next, _) = updater.update(
        readyWith(ConnectionsFilter.all, mentions: null),
        const FilterChosen(ConnectionsFilter.mentions),
      );
      expect(next.filter, ConnectionsFilter.all);
    });

    test('ViewAttached resets to All', () {
      final (next, _) = updater.update(
        readyWith(ConnectionsFilter.linksOut),
        const ViewAttached(
          kind: ConnectedEntityKind.collection,
          id: 'root',
          title: 'Root',
        ),
      );
      expect(next.filter, ConnectionsFilter.all);
    });

    test('ConnectionTapped (a drill) resets to All', () {
      final (next, _) = updater.update(
        readyWith(ConnectionsFilter.linkedFrom),
        ConnectionTapped(inc),
      );
      expect(next.breadcrumb.last.id, 'back');
      expect(next.filter, ConnectionsFilter.all);
    });

    test('CrumbTapped resets to All', () {
      final (next, _) = updater.update(
        readyWith(ConnectionsFilter.linksOut),
        const CrumbTapped(0),
      );
      expect(next.breadcrumb.single.id, 'root');
      expect(next.filter, ConnectionsFilter.all);
    });

    test('BackRequested resets to All', () {
      final (next, _) = updater.update(
        readyWith(ConnectionsFilter.mentions),
        const BackRequested(),
      );
      expect(next.breadcrumb.single.id, 'root');
      expect(next.filter, ConnectionsFilter.all);
    });

    test('a focus move drops the old rows and mentions (skeleton, §4.4)', () {
      for (final action in <ConnectionsAction>[
        ConnectionTapped(inc),
        const CrumbTapped(0),
        const BackRequested(),
      ]) {
        final (next, _) = updater.update(
          readyWith(ConnectionsFilter.all),
          action,
        );
        expect(next.status, ConnectionsStatus.loading, reason: '$action');
        expect(next.data, isNull, reason: '$action');
        expect(next.mentions, isNull, reason: '$action');
      }
    });

    test('a reload of the same focus keeps its rows until the fresh ones', () {
      final (next, effects) = updater.update(
        readyWith(ConnectionsFilter.all),
        const ReloadRequested(),
      );
      expect(effects!.single, isA<LoadConnectionsEffect>());
      expect(next.data, same(full));
    });

    test('a reload that keeps rows in the chosen list keeps the filter', () {
      final (next, _) = updater.update(
        readyWith(ConnectionsFilter.linksOut, breadcrumb: const [rootCrumb]),
        ConnectionsLoaded(full),
      );
      expect(next.filter, ConnectionsFilter.linksOut);
    });

    test('removing the last link of the chosen list falls back to All', () {
      final own = item(
        'o1',
        direction: ConnectionDirection.outgoing,
        ownSource: true,
      );
      final chosen = readyWith(
        ConnectionsFilter.linksOut,
        breadcrumb: const [rootCrumb],
        loaded: data(outgoing: [own], incoming: [inc]),
      );
      final (removing, effects) = updater.update(
        chosen,
        RemoveLinkRequested(own),
      );
      expect(effects!.single, isA<RemoveLinkEffect>());
      expect(removing.filter, ConnectionsFilter.linksOut);
      // The shell re-reads after the write; the list is gone.
      final (next, _) = updater.update(
        removing,
        ConnectionsLoaded(data(incoming: [inc])),
      );
      expect(next.filter, ConnectionsFilter.all);
    });

    test('a reload that empties Linked from falls back to All', () {
      final (next, _) = updater.update(
        readyWith(ConnectionsFilter.linkedFrom, breadcrumb: const [rootCrumb]),
        ConnectionsLoaded(data(outgoing: [out])),
      );
      expect(next.filter, ConnectionsFilter.all);
    });

    test('linking the last mention falls back to All', () {
      final (next, effects) = updater.update(
        readyWith(ConnectionsFilter.mentions, breadcrumb: const [rootCrumb]),
        const LinkMentionRequested('m1'),
      );
      expect(effects!.single, isA<LinkMentionEffect>());
      expect(next.mentions!.isEmpty, isTrue);
      expect(next.filter, ConnectionsFilter.all);
    });

    test('mentions reloaded empty fall back to All', () {
      final (next, _) = updater.update(
        readyWith(ConnectionsFilter.mentions, breadcrumb: const [rootCrumb]),
        const MentionsLoaded(
          collectionId: 'root',
          mentions: UnlinkedMentions.none,
        ),
      );
      expect(next.filter, ConnectionsFilter.all);
    });
  });

  group('empty view + Make a link (§4.4)', () {
    ConnectionsState cardFocus({String? importedFrom, bool links = false}) =>
        ConnectionsState(
          status: ConnectionsStatus.ready,
          breadcrumb: const [
            ConnectionCrumb(
              kind: ConnectedEntityKind.card,
              id: 'card',
              title: 'A card',
            ),
          ],
          data: ConnectionsData(
            focusKind: ConnectedEntityKind.card,
            focusId: 'card',
            focus: CardEndpointPreview(
              text: 'A card',
              collectionId: 'holder',
              collectionTitle: 'Holder',
              importedFrom: importedFrom,
            ),
            outgoing: links
                ? [item('l1', direction: ConnectionDirection.outgoing)]
                : const [],
            incoming: const [],
          ),
        );

    test('a card with no links is empty at once (it has no mentions)', () {
      expect(cardFocus().mentionsPending, isFalse);
      expect(cardFocus().isEmpty, isTrue);
      expect(cardFocus(links: true).isEmpty, isFalse);
    });

    test('an own card focus links the picked target', () {
      final (next, effects) = updater.update(
        cardFocus(),
        const MakeLinkRequested(
          targetKind: ConnectedEntityKind.collection,
          targetId: 'trips',
        ),
      );
      expect(next.breadcrumb.single.id, 'card');
      final link = effects!.single as MakeLinkEffect;
      expect(link.cardId, 'card');
      expect(link.targetKind, ConnectedEntityKind.collection);
      expect(link.targetId, 'trips');
    });

    test('a new collection is made and linked from the focused card', () {
      final (_, effects) = updater.update(
        cardFocus(),
        const MakeLinkToNewCollectionRequested('  Ideas '),
      );
      final make = effects!.single as MakeLinkToNewCollectionEffect;
      expect(make.cardId, 'card');
      expect(make.title, 'Ideas');
      final (_, blank) = updater.update(
        cardFocus(),
        const MakeLinkToNewCollectionRequested('  '),
      );
      expect(blank, isNull);
    });

    test('an imported card or a collection focus never links', () {
      const pick = MakeLinkRequested(
        targetKind: ConnectedEntityKind.card,
        targetId: 'other',
      );
      final (_, imported) = updater.update(
        cardFocus(importedFrom: 'ana#3f2a'),
        pick,
      );
      expect(imported, isNull);
      final (_, collection) = updater.update(
        ConnectionsState(
          status: ConnectionsStatus.ready,
          breadcrumb: const [
            ConnectionCrumb(
              kind: ConnectedEntityKind.collection,
              id: 'root',
              title: 'Root',
            ),
          ],
          data: data(),
        ),
        pick,
      );
      expect(collection, isNull);
      final (_, unloaded) = updater.update(const ConnectionsState(), pick);
      expect(unloaded, isNull);
    });
  });
}
