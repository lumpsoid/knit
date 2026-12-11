import 'package:knit/app/app_graph.dart';
import 'package:knit/core/ownership/collection_ownership.dart';
import 'package:knit/features/card_links/domain/card_links_failure.dart';
import 'package:knit/features/card_links/domain/card_links_models.dart';
import 'package:knit/features/card_links/domain/link_targets_read_repository.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/sync/sync.dart';
import 'package:result_dart/result_dart.dart';

/// [LinkTargetsReadRepository] over the graph's [SyncStore]: the collections
/// via [SyncStore.readAll], a collection's cards via [SyncStore.feed] — one
/// level per call, as the picker drills — and a card's linked targets via
/// [SyncStore.linksOut] (one per pair, §6.4).
class SyncStoreLinkTargetsReadRepository implements LinkTargetsReadRepository {
  SyncStoreLinkTargetsReadRepository({required AppGraph graph})
    : _graph = graph;

  final AppGraph _graph;

  @override
  Future<Result<List<LinkTarget>, CardLinksFailure>> loadCollections() =>
      _read(() async {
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

  @override
  Future<Result<List<LinkTarget>, CardLinksFailure>> loadCards(
    String collectionId,
  ) => _read(() async {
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

  @override
  Future<Result<List<CardInCollection>, CardLinksFailure>> loadAllCards() =>
      _read(() async {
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
                collectionId:
                    card.content[CardSchema.colCollectionId] as String,
              ),
        ];
      });

  @override
  Future<Result<LinkedTargets, CardLinksFailure>> loadLinkedTargets(
    String cardId,
  ) => _read(() async {
    return LinkedTargets({
      for (final link in await _graph.store.linksOut(cardId))
        (
          ConnectedEntityKind.fromTag(link.content['target_type'] as String?),
          link.content['target_id'] as String,
        ): link.id,
    });
  });

  Future<Result<T, CardLinksFailure>> _read<T extends Object>(
    Future<T> Function() op,
  ) async {
    try {
      return Ok(await op());
    } catch (e, st) {
      return Failure(CardLinksReadFailure(e, st));
    }
  }
}
