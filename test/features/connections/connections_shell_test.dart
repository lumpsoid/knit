import 'dart:typed_data';

import 'package:effect_emitter/effect_emitter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache_state.dart';
import 'package:knit/core/recents/recents.dart';
import 'package:knit/features/card_links/domain/card_links_failure.dart';
import 'package:knit/features/card_links/domain/card_links_models.dart';
import 'package:knit/features/card_links/domain/card_links_write_repository.dart';
import 'package:knit/features/card_links/domain/link_targets_read_repository.dart';
import 'package:knit/features/card_links/presentation/card_links_controller.dart';
import 'package:knit/features/connections/domain/connections_failure.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/connection_direction.dart';
import 'package:knit/shared/links/models/connection_item.dart';
import 'package:knit/shared/links/models/endpoint_preview.dart';
import 'package:knit/features/connections/domain/connections_read_repository.dart';
import 'package:knit/features/connections/domain/mention_read_repository.dart';
import 'package:knit/features/connections/domain/unlinked_mentions.dart';
import 'package:knit/features/connections/presentation/connections_action.dart';
import 'package:knit/features/connections/presentation/connections_effect.dart';
import 'package:knit/features/connections/presentation/connections_shell.dart';
import 'package:knit/features/connections/presentation/connections_state.dart';
import 'package:knit/features/connections/presentation/connections_updater.dart';
import 'package:knit/features/connections/presentation/connections_ui_effect.dart';
import 'package:logging/logging.dart';
import 'package:result_dart/result_dart.dart';

/// The Connections shell's "Mentioned in" half (§4.4, §8.6.5) over fake ports:
/// the read corpus goes through the pure finder, and Link writes a
/// card→collection link through the shared card links, then re-reads.
class _FakeRead implements ConnectionsReadRepository {
  _FakeRead([this.result]);
  final Result<ConnectionsData, ConnectionsFailure>? result;

  @override
  Future<Result<ConnectionsData, ConnectionsFailure>> loadConnections(
    ConnectedEntityKind kind,
    String id,
  ) async => result ?? (throw UnimplementedError());
}

/// Records what the shell tells the shared image cache.
class _FakeImageCache implements AttachmentImageCache {
  final shown = <(Object, Set<String>)>[];
  final released = <Object>[];

  @override
  final AttachmentImageCacheState state = AttachmentImageCacheState();

  @override
  int get idleBudgetBytes => 0;

  @override
  Future<void> show(Object owner, Iterable<String> attachmentIds) async =>
      shown.add((owner, attachmentIds.toSet()));

  @override
  void release(Object owner) => released.add(owner);

  @override
  void put(String attachmentId, Uint8List bytes) {}
}

class _FakeMentions implements MentionReadRepository {
  _FakeMentions(this.result);
  final Result<MentionCorpus, ConnectionsFailure> result;

  @override
  Future<Result<MentionCorpus, ConnectionsFailure>> loadMentionCorpus(
    String collectionId,
  ) async => result;
}

class _UnusedTargets implements LinkTargetsReadRepository {
  @override
  Future<Result<List<LinkTarget>, CardLinksFailure>> loadCollections() =>
      throw UnimplementedError();

  @override
  Future<Result<List<CardInCollection>, CardLinksFailure>> loadAllCards() =>
      throw UnimplementedError();

  @override
  Future<Result<List<LinkTarget>, CardLinksFailure>> loadCards(
    String collectionId,
  ) => throw UnimplementedError();

  @override
  Future<Result<LinkedTargets, CardLinksFailure>> loadLinkedTargets(
    String cardId,
  ) => throw UnimplementedError();
}

class _FakeLinkWrite implements CardLinksWriteRepository {
  _FakeLinkWrite({this.fail = false});

  @override
  Future<Result<LinksAdded, CardLinksFailure>> addLinks({
    required List<String> sourceIds,
    required ConnectedEntityKind targetKind,
    required String targetId,
  }) => throw UnimplementedError();

  final madeCollections = <(List<String>, String)>[];

  @override
  Future<Result<LinksAdded, CardLinksFailure>> addLinksToNewCollection({
    required List<String> sourceIds,
    required String title,
  }) async {
    if (fail) return const Failure(CardLinksWriteFailure('disk full'));
    madeCollections.add((sourceIds, title));
    return const Ok(LinksAdded(targetId: 'new-col', count: 1));
  }

  final bool fail;
  final added = <(String, ConnectedEntityKind, String)>[];
  final sourceKinds = <ConnectedEntityKind>[];
  final removed = <String>[];

  @override
  Future<Result<String, CardLinksFailure>> addLink({
    required ConnectedEntityKind sourceKind,
    required String sourceId,
    required ConnectedEntityKind targetKind,
    required String targetId,
  }) async {
    if (fail) return const Failure(CardLinksWriteFailure('disk full'));
    added.add((sourceId, targetKind, targetId));
    sourceKinds.add(sourceKind);
    return const Ok('link-1');
  }

  @override
  Future<Result<String, CardLinksFailure>> removeLink(String linkId) async {
    if (fail) return const Failure(CardLinksWriteFailure('disk full'));
    removed.add(linkId);
    return Ok(linkId);
  }
}

void main() {
  late List<ConnectionsUiEffect> uiEffects;
  late EffectEmitter<ConnectionsUiEffect> emitter;

  setUp(() {
    uiEffects = [];
    emitter = EffectEmitter<ConnectionsUiEffect>()..attach(uiEffects.add);
  });

  ConnectionsShell shell({
    Result<MentionCorpus, ConnectionsFailure>? corpus,
    Result<ConnectionsData, ConnectionsFailure>? data,
    _FakeLinkWrite? write,
    _FakeImageCache? images,
  }) => ConnectionsShell(
    readRepository: _FakeRead(data),
    imageCache: images ?? _FakeImageCache(),
    mentionRepository: _FakeMentions(
      corpus ?? const Ok(MentionCorpus(cards: [], linkedCardIds: <String>{})),
    ),
    cardLinks: CardLinksController(
      readRepository: _UnusedTargets(),
      writeRepository: write ?? _FakeLinkWrite(),
      recentsReadRepository: InMemoryRecentTargetsRepository(),
      recentsWriteRepository: InMemoryRecentTargetsRepository(),
    ),
    effectEmitter: emitter,
    logger: Logger('test.connections'),
  );

  MentionCandidate card(String id, String text, {bool canLink = true}) =>
      MentionCandidate(
        cardId: id,
        collectionId: 'elsewhere',
        collectionTitle: 'Elsewhere',
        text: text,
        updatedAtMs: 1,
        canLink: canLink,
      );

  group('thumbnails (shared image cache)', () {
    const data = ConnectionsData(
      focusKind: ConnectedEntityKind.collection,
      focusId: 'hub',
      focus: CollectionEndpointPreview(
        title: 'Hub',
        cardCount: 3,
        coverId: 'cover-hub',
      ),
      outgoing: [
        ConnectionItem(
          linkId: 'l1',
          direction: ConnectionDirection.outgoing,
          otherKind: ConnectedEntityKind.card,
          otherId: 'photo',
          preview: CardEndpointPreview(
            text: 'a photo',
            collectionId: 'trips',
            collectionTitle: 'Trips',
            imageId: 'img-photo',
          ),
        ),
        ConnectionItem(
          linkId: 'l2',
          direction: ConnectionDirection.outgoing,
          otherKind: ConnectedEntityKind.card,
          otherId: 'note',
          preview: CardEndpointPreview(
            text: 'a note',
            collectionId: 'trips',
            collectionTitle: 'Trips',
          ),
        ),
        ConnectionItem(
          linkId: 'l3',
          direction: ConnectionDirection.outgoing,
          otherKind: ConnectedEntityKind.card,
          otherId: 'gone',
        ),
      ],
      incoming: [
        ConnectionItem(
          linkId: 'l4',
          direction: ConnectionDirection.incoming,
          otherKind: ConnectedEntityKind.collection,
          otherId: 'index',
          preview: CollectionEndpointPreview(
            title: 'Index',
            cardCount: 1,
            coverId: 'cover-index',
          ),
        ),
      ],
    );

    test('a load shows the focus and row thumbnails, then delivers', () async {
      final images = _FakeImageCache();
      final dispatched = <ConnectionsAction>[];
      await shell(images: images, data: const Ok(data)).run(
        const LoadConnectionsEffect(
          kind: ConnectedEntityKind.collection,
          id: 'hub',
        ),
        dispatch: dispatched.add,
      );
      expect(images.shown.single.$2, {'cover-hub', 'img-photo', 'cover-index'});
      expect((dispatched.single as ConnectionsLoaded).data, same(data));
    });

    test('a failed load shows nothing', () async {
      final images = _FakeImageCache();
      final dispatched = <ConnectionsAction>[];
      await shell(
        images: images,
        data: const Failure(ConnectionsLoadFailure('boom')),
      ).run(
        const LoadConnectionsEffect(
          kind: ConnectedEntityKind.collection,
          id: 'hub',
        ),
        dispatch: dispatched.add,
      );
      expect(images.shown, isEmpty);
      expect(dispatched.single, isA<LoadFailed>());
    });

    test('leaving releases what the loads showed', () async {
      final images = _FakeImageCache();
      final s = shell(images: images, data: const Ok(data));
      await s.run(
        const LoadConnectionsEffect(
          kind: ConnectedEntityKind.collection,
          id: 'hub',
        ),
        dispatch: (_) {},
      );
      await s.run(const ReleaseImagesEffect(), dispatch: (_) {});
      expect(images.released.single, same(images.shown.single.$1));
    });

    test('DeactivateFeature asks the shell to release them', () {
      final (_, effects) = const ConnectionsUpdater().update(
        const ConnectionsState(),
        const DeactivateFeature(),
      );
      expect(effects, [isA<ReleaseImagesEffect>()]);
    });
  });

  test('mentions come from the corpus through the finder', () async {
    final dispatched = <ConnectionsAction>[];
    await shell(
      corpus: Ok(
        MentionCorpus(
          cards: [
            card('hit', 'packing for kyoto'),
            card('miss', 'nothing here'),
            card('linked', 'kyoto again'),
            card('foreign', 'kyoto', canLink: false),
          ],
          linkedCardIds: const {'linked'},
        ),
      ),
    ).run(
      const LoadMentionsEffect(collectionId: 'kyoto', title: 'Kyoto'),
      dispatch: dispatched.add,
    );
    final loaded = dispatched.single as MentionsLoaded;
    expect(loaded.collectionId, 'kyoto');
    expect(loaded.mentions.items.map((m) => m.cardId), ['hit']);
  });

  test('a failed mention read delivers none, quietly', () async {
    final dispatched = <ConnectionsAction>[];
    await shell(corpus: const Failure(ConnectionsLoadFailure('boom'))).run(
      const LoadMentionsEffect(collectionId: 'kyoto', title: 'Kyoto'),
      dispatch: dispatched.add,
    );
    final loaded = dispatched.single as MentionsLoaded;
    expect(loaded.collectionId, 'kyoto');
    expect(loaded.mentions.isEmpty, isTrue);
    expect(uiEffects, isEmpty);
  });

  group('Make a link (§4.4)', () {
    test(
      'links the focused card through the card links, then re-reads',
      () async {
        final write = _FakeLinkWrite();
        final dispatched = <ConnectionsAction>[];
        await shell(write: write).run(
          const MakeLinkEffect(
            cardId: 'card',
            targetKind: ConnectedEntityKind.card,
            targetId: 'other',
          ),
          dispatch: dispatched.add,
        );
        expect(write.added.single, ('card', ConnectedEntityKind.card, 'other'));
        expect(write.sourceKinds.single, ConnectedEntityKind.card);
        expect(dispatched.single, isA<ReloadRequested>());
        expect(uiEffects, isEmpty);
      },
    );

    test('a new collection is made with the link, then re-reads', () async {
      final write = _FakeLinkWrite();
      final dispatched = <ConnectionsAction>[];
      await shell(write: write).run(
        const MakeLinkToNewCollectionEffect(cardId: 'card', title: 'Ideas'),
        dispatch: dispatched.add,
      );
      expect(write.madeCollections.single.$1, ['card']);
      expect(write.madeCollections.single.$2, 'Ideas');
      expect(dispatched.single, isA<ReloadRequested>());
    });

    test('a failed write says so and still re-reads', () async {
      final dispatched = <ConnectionsAction>[];
      await shell(write: _FakeLinkWrite(fail: true)).run(
        const MakeLinkEffect(
          cardId: 'card',
          targetKind: ConnectedEntityKind.collection,
          targetId: 'trips',
        ),
        dispatch: dispatched.add,
      );
      expect(
        (uiEffects.single as ConnectionsShowMessageUiEffect).message,
        ConnectionsMessage.linkFailed,
      );
      expect(dispatched.single, isA<ReloadRequested>());
    });

    test(
      'a pick runs through the updater into the link, then a reload',
      () async {
        // Updater → shell → updater: the pick on an own, empty card focus.
        const focused = ConnectionsState(
          status: ConnectionsStatus.ready,
          breadcrumb: [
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
            ),
            outgoing: [],
            incoming: [],
          ),
        );
        final (_, effects) = const ConnectionsUpdater().update(
          focused,
          const MakeLinkRequested(
            targetKind: ConnectedEntityKind.collection,
            targetId: 'trips',
          ),
        );
        final write = _FakeLinkWrite();
        final dispatched = <ConnectionsAction>[];
        await shell(
          write: write,
        ).run(effects!.single, dispatch: dispatched.add);
        expect(write.added.single, (
          'card',
          ConnectedEntityKind.collection,
          'trips',
        ));
        final (_, reload) = const ConnectionsUpdater().update(
          focused,
          dispatched.single,
        );
        expect((reload!.single as LoadConnectionsEffect).id, 'card');
      },
    );
  });

  test('Link writes a card→collection link, then re-reads', () async {
    final write = _FakeLinkWrite();
    final dispatched = <ConnectionsAction>[];
    await shell(write: write).run(
      const LinkMentionEffect(cardId: 'card', collectionId: 'kyoto'),
      dispatch: dispatched.add,
    );
    expect(write.added.single, (
      'card',
      ConnectedEntityKind.collection,
      'kyoto',
    ));
    expect(dispatched.single, isA<ReloadRequested>());
    expect(uiEffects, isEmpty);
  });

  test('a failed Link says so and re-reads', () async {
    final dispatched = <ConnectionsAction>[];
    await shell(write: _FakeLinkWrite(fail: true)).run(
      const LinkMentionEffect(cardId: 'card', collectionId: 'kyoto'),
      dispatch: dispatched.add,
    );
    expect(
      (uiEffects.single as ConnectionsShowMessageUiEffect).message,
      ConnectionsMessage.linkFailed,
    );
    expect(dispatched, [
      isA<LinkMentionFailed>().having((a) => a.cardId, 'cardId', 'card'),
      isA<ReloadRequested>(),
    ]);
  });

  group('Remove / Clear + Undo (§4.4, §8.6.1)', () {
    const ends = LinkEnds(
      sourceKind: ConnectedEntityKind.collection,
      sourceId: 'hub',
      targetKind: ConnectedEntityKind.card,
      targetId: 'c9',
    );

    test('Remove deletes the link, offers Undo, then re-reads', () async {
      final write = _FakeLinkWrite();
      final dispatched = <ConnectionsAction>[];
      await shell(write: write).run(
        const RemoveLinkEffect(linkId: 'l1', ends: ends),
        dispatch: dispatched.add,
      );
      expect(write.removed, ['l1']);
      expect((uiEffects.single as ConnectionsLinkRemovedUiEffect).ends, ends);
      expect(dispatched.single, isA<ReloadRequested>());
    });

    test('a failed Remove says so, offers no Undo, and re-reads', () async {
      final dispatched = <ConnectionsAction>[];
      await shell(write: _FakeLinkWrite(fail: true)).run(
        const RemoveLinkEffect(linkId: 'l1', ends: ends),
        dispatch: dispatched.add,
      );
      expect(
        (uiEffects.single as ConnectionsShowMessageUiEffect).message,
        ConnectionsMessage.removeFailed,
      );
      expect(dispatched.single, isA<ReloadRequested>());
    });

    test('Undo links the same two ends again, then re-reads', () async {
      final write = _FakeLinkWrite();
      final dispatched = <ConnectionsAction>[];
      await shell(
        write: write,
      ).run(const RestoreLinkEffect(ends), dispatch: dispatched.add);
      expect(write.added.single, ('hub', ConnectedEntityKind.card, 'c9'));
      expect(write.sourceKinds.single, ConnectedEntityKind.collection);
      expect(uiEffects, isEmpty);
      expect(dispatched.single, isA<ReloadRequested>());
    });

    test('Clear deletes the broken link, offers Undo, then re-reads', () async {
      final write = _FakeLinkWrite();
      final dispatched = <ConnectionsAction>[];
      await shell(write: write).run(
        const ClearLinkEffect(linkId: 'l1', ends: ends),
        dispatch: dispatched.add,
      );
      expect(write.removed, ['l1']);
      expect((uiEffects.single as ConnectionsLinkClearedUiEffect).ends, ends);
      expect(dispatched.single, isA<ReloadRequested>());
    });

    test('a failed Clear says so, offers no Undo, and re-reads', () async {
      final dispatched = <ConnectionsAction>[];
      await shell(write: _FakeLinkWrite(fail: true)).run(
        const ClearLinkEffect(linkId: 'l1', ends: ends),
        dispatch: dispatched.add,
      );
      expect(
        (uiEffects.single as ConnectionsShowMessageUiEffect).message,
        ConnectionsMessage.clearFailed,
      );
      expect(dispatched.single, isA<ReloadRequested>());
    });

    test('a failed Undo says so', () async {
      final dispatched = <ConnectionsAction>[];
      await shell(
        write: _FakeLinkWrite(fail: true),
      ).run(const RestoreLinkEffect(ends), dispatch: dispatched.add);
      expect(
        (uiEffects.single as ConnectionsShowMessageUiEffect).message,
        ConnectionsMessage.linkFailed,
      );
      expect(dispatched.single, isA<ReloadRequested>());
    });
  });
}
