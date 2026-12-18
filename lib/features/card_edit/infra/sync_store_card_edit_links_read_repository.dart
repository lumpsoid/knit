import 'package:knit/app/app_graph.dart';
import 'package:knit/features/card_edit/domain/card_edit_failure.dart';
import 'package:knit/features/card_edit/domain/card_edit_links_read_repository.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/connection_direction.dart';
import 'package:knit/shared/links/models/connection_item.dart';
import 'package:knit/shared/links/endpoint_previews.dart';
import 'package:knit/sync/sync.dart';
import 'package:result_dart/result_dart.dart';

/// [CardEditLinksReadRepository] over the graph's [SyncStore]: the card's
/// links-out via [SyncStore.linksOut] (§4.4), the targets read in batches by
/// [EndpointPreviews] (liveness is the §8.6.1 [endpointBroken] on their rows).
/// Builds the same [ConnectionItem] shape the Connections view renders,
/// restricted to [ConnectionDirection.outgoing].
class SyncStoreCardEditLinksReadRepository
    implements CardEditLinksReadRepository {
  SyncStoreCardEditLinksReadRepository({required AppGraph graph})
    : _graph = graph;

  final AppGraph _graph;

  @override
  Future<Result<List<ConnectionItem>, CardEditFailure>> linksOf(
    String cardId,
  ) async {
    try {
      final store = _graph.store;
      final links = await store.linksOut(cardId);
      final targets = [
        for (final l in links)
          (
            linkId: l.id,
            kind: ConnectedEntityKind.fromTag(
              l.content[LinkSchema.colTargetType] as String?,
            ),
            id: l.content[LinkSchema.colTargetId] as String,
          ),
      ];
      final ends = await EndpointPreviews.read(
        store,
        cardIds: [
          for (final t in targets)
            if (t.kind == ConnectedEntityKind.card) t.id,
        ],
        collectionIds: [
          for (final t in targets)
            if (t.kind == ConnectedEntityKind.collection) t.id,
        ],
      );
      return Ok([
        for (final t in targets)
          ConnectionItem(
            linkId: t.linkId,
            direction: ConnectionDirection.outgoing,
            otherKind: t.kind,
            otherId: t.id,
            preview: ends.previewOf(t.kind, t.id),
          ),
      ]);
    } catch (e, st) {
      return Failure(CardEditReadFailure(e, st));
    }
  }
}
