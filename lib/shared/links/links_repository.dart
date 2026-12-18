import 'package:knit/app/app_graph.dart';
import 'package:knit/core/ids/id_generator.dart';
import 'package:knit/core/ownership/collection_ownership.dart';
import 'package:knit/core/recents/domain/recent_targets.dart';
import 'package:knit/core/recents/domain/recent_targets_repository.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/links/links_failure.dart';
import 'package:knit/shared/links/models/card_in_collection.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/link_target.dart';
import 'package:knit/shared/links/models/linked_targets.dart';
import 'package:knit/shared/links/models/links_added.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// Card links (§4.4) over the graph's [SyncStore]: every link write, the
/// link picker's reads, and the picker's device-local "Recent" collections.
///
/// A write is one signed transaction (§8.5). Links are neutral and point at a
/// collection or a card; one link per pair (§6.4), so a pair already linked
/// is left as it is and a removal takes every duplicate of its pair. A
/// collection linked to is remembered as recent once the link is written.
///
/// Never throws: a store error is logged here and returned as
/// [LinksFailure.storage].
final class LinksRepository {
  LinksRepository({
    required AppGraph graph,
    required IdGenerator ids,
    required RecentTargetsReadRepository recentsRead,
    required RecentTargetsWriteRepository recentsWrite,
    Logger? logger,
  }) : _graph = graph,
       _ids = ids,
       _recentsRead = recentsRead,
       _recentsWrite = recentsWrite,
       _log = logger ?? Logger('knit.links');

  /// Read lazily: the store is bound by App Launch, after this is built.
  final AppGraph _graph;
  final IdGenerator _ids;
  final RecentTargetsReadRepository _recentsRead;
  final RecentTargetsWriteRepository _recentsWrite;
  final Logger _log;

  // --- writes ---------------------------------------------------------------

  /// Links the card [sourceId] to the [targetKind] entity [targetId] and
  /// returns the id of the link that joins them (the existing one when the
  /// pair was already linked).
  Future<Result<String, LinksFailure>> link({
    required String sourceId,
    required ConnectedEntityKind targetKind,
    required String targetId,
  }) async {
    final result = await _addLink(
      sourceKind: ConnectedEntityKind.card,
      sourceId: sourceId,
      targetKind: targetKind,
      targetId: targetId,
      what: 'Link',
    );
    if (result is Ok && targetKind == ConnectedEntityKind.collection) {
      await _recordRecent(targetId);
    }
    return result;
  }

  /// Puts back a link a Remove or Clear took away (Connections' Undo, §4.4,
  /// §8.6.1): the [sourceKind] entity [sourceId] (a card or a collection) to
  /// the [targetKind] entity [targetId]. Restoring is no new choice of
  /// target, so recents stay as they are.
  Future<Result<String, LinksFailure>> relink({
    required ConnectedEntityKind sourceKind,
    required String sourceId,
    required ConnectedEntityKind targetKind,
    required String targetId,
  }) => _addLink(
    sourceKind: sourceKind,
    sourceId: sourceId,
    targetKind: targetKind,
    targetId: targetId,
    what: 'Relink',
  );

  /// Links every card of [sourceIds] to the [targetKind] entity [targetId]
  /// in one transaction (multi-select "Link to…", §4.2). Pairs already
  /// linked, and repeats, are skipped; [LinksAdded.count] says how many
  /// links were written.
  Future<Result<LinksAdded, LinksFailure>> linkAll({
    required List<String> sourceIds,
    required ConnectedEntityKind targetKind,
    required String targetId,
  }) async {
    final result = await _write('Link cards', () async {
      final ops = await _graph.store.createLinks(
        _links(sourceIds, EntityType.fromTag(targetKind.tag), targetId),
      );
      return LinksAdded(targetId: targetId, count: ops.length);
    });
    if (result is Ok && targetKind == ConnectedEntityKind.collection) {
      await _recordRecent(targetId);
    }
    return result;
  }

  /// Creates a collection titled [title] and links every card of
  /// [sourceIds] to it, in one transaction (the picker's "New collection",
  /// §4.4). [LinksAdded.targetId] is the new collection's id; it is
  /// remembered as recent.
  Future<Result<LinksAdded, LinksFailure>> linkToNewCollection({
    required List<String> sourceIds,
    required String title,
  }) async {
    final result = await _write('Link to a new collection', () async {
      final collectionId = _ids.newId();
      final ops = await _graph.store.createLinks(
        _links(sourceIds, EntityType.collection, collectionId),
        newCollection: (
          id: collectionId,
          content: {'title': title, 'cover_attachment_id': null},
        ),
      );
      // The first op made the collection; the rest are its links.
      return LinksAdded(targetId: collectionId, count: ops.length - 1);
    });
    if (result case Ok(value: final added)) {
      await _recordRecent(added.targetId);
    }
    return result;
  }

  /// Deletes the link [linkId] and every duplicate of its pair (§6.4); both
  /// ends stay. Also how a broken link (§8.6.1) is cleared. Returns
  /// [linkId].
  Future<Result<String, LinksFailure>> unlink(String linkId) =>
      _write('Unlink', () async {
        await _graph.store.deleteLink(linkId);
        return linkId;
      });

  // --- the picker's reads ---------------------------------------------------

  /// The device's live collections, the picker's first level.
  Future<Result<List<LinkTarget>, LinksFailure>> collections() =>
      _read('Link collections', () async {
        final store = _graph.store;
        final me = await store.authorPubkey();
        return [
          for (final col in await store.readAll(EntityType.collection))
            if (!col.deleted)
              LinkTarget(
                kind: ConnectedEntityKind.collection,
                id: col.id,
                label: endpointLabel(col),
                own: CollectionOwnership.of(col.createdBy, me).canEdit,
              ),
        ];
      });

  /// [collectionId]'s live cards in feed order, the drilled level.
  Future<Result<List<LinkTarget>, LinksFailure>> cardsIn(String collectionId) =>
      _read('Link cards', () async {
        return [
          for (final card in await _graph.store.feed(collectionId))
            if (!card.deleted)
              LinkTarget(
                kind: ConnectedEntityKind.card,
                id: card.id,
                label: endpointLabel(card),
              ),
        ];
      });

  /// Every live card in a live collection, for the picker's search.
  Future<Result<List<CardInCollection>, LinksFailure>> allCards() => _read(
    'Link search cards',
    () async {
      final store = _graph.store;
      final live = {
        for (final col in await store.readAll(EntityType.collection))
          if (!col.deleted) col.id,
      };
      return [
        for (final card in await store.readAll(EntityType.card))
          if (!card.deleted &&
              live.contains(card.content[CardSchema.colCollectionId]))
            CardInCollection(
              card: LinkTarget(
                kind: ConnectedEntityKind.card,
                id: card.id,
                label: endpointLabel(card),
              ),
              collectionId: card.content[CardSchema.colCollectionId] as String,
            ),
      ];
    },
  );

  /// The targets [cardId] already links to, one per pair (§6.4): the
  /// picker's ✓ marks.
  Future<Result<LinkedTargets, LinksFailure>> linkedFrom(String cardId) =>
      _read('Linked targets', () async {
        return LinkedTargets({
          for (final link in await _graph.store.linksOut(cardId))
            (
              ConnectedEntityKind.fromTag(
                link.content['target_type'] as String?,
              ),
              link.content['target_id'] as String,
            ): link.id,
        });
      });

  /// The collections recently linked to, most recent first (device-local).
  Future<Result<RecentTargets, LinksFailure>> recentCollections() async =>
      (await _recentsRead.load(RecentPurpose.link)).fold(Ok.new, (failure) {
        _log.warning('Recent link targets load failed', failure.error);
        return const Err(LinksFailure.storage);
      });

  // --- helpers --------------------------------------------------------------

  Future<Result<String, LinksFailure>> _addLink({
    required ConnectedEntityKind sourceKind,
    required String sourceId,
    required ConnectedEntityKind targetKind,
    required String targetId,
    required String what,
  }) => _write(
    what,
    () => _graph.store.createLink(
      linkId: _ids.newId(),
      sourceType: EntityType.fromTag(sourceKind.tag),
      sourceId: sourceId,
      targetType: EntityType.fromTag(targetKind.tag),
      targetId: targetId,
    ),
  );

  /// A new link from each card of [sourceIds] to the [targetType] entity
  /// [targetId], each with a fresh id.
  List<({String linkId, LinkPair pair})> _links(
    List<String> sourceIds,
    EntityType targetType,
    String targetId,
  ) => [
    for (final sourceId in sourceIds)
      (
        linkId: _ids.newId(),
        pair: LinkPair(
          sourceType: EntityType.card.name,
          sourceId: sourceId,
          targetType: targetType.name,
          targetId: targetId,
        ),
      ),
  ];

  /// Remembers [collectionId] as recently linked to. Non-fatal: the link is
  /// written either way.
  Future<void> _recordRecent(String collectionId) async {
    (await _recentsWrite.record(RecentPurpose.link, collectionId)).onFailure(
      (failure) =>
          _log.warning('Recent link target save failed', failure.error),
    );
  }

  Future<Result<T, LinksFailure>> _write<T>(
    String what,
    Future<T> Function() op,
  ) async {
    try {
      return Ok(await op());
    } catch (e, st) {
      _log.severe('$what failed', e, st);
      return const Err(LinksFailure.storage);
    }
  }

  Future<Result<T, LinksFailure>> _read<T>(
    String what,
    Future<T> Function() op,
  ) async {
    try {
      return Ok(await op());
    } catch (e, st) {
      _log.severe('$what load failed', e, st);
      return const Err(LinksFailure.storage);
    }
  }
}
