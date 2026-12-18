import 'package:knit/app/app_graph.dart';
import 'package:knit/core/ownership/collection_ownership.dart';
import 'package:knit/features/connections/domain/connections_failure.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/connection_direction.dart';
import 'package:knit/shared/links/models/connection_item.dart';
import 'package:knit/features/connections/domain/connections_read_repository.dart';
import 'package:knit/shared/links/endpoint_previews.dart';
import 'package:knit/sync/sync.dart';
import 'package:result_dart/result_dart.dart';

/// [ConnectionsReadRepository] over the graph's [SyncStore]: links-out via
/// [SyncStore.linksOut] (§4.4) and backlinks via [SyncStore.backlinks]
/// (§8.6.2). The far endpoints and the focus are read together through
/// [EndpointPreviews] — one batch per type, never a read per row — and each far
/// endpoint's liveness is the pure §8.6.1 [endpointBroken] on its row. Whether
/// the link's source is this identity's own ([CollectionOwnership]) — the
/// focus for a link out, the far end for a backlink — decides if its link may
/// be removed.
class SyncStoreConnectionsReadRepository implements ConnectionsReadRepository {
  SyncStoreConnectionsReadRepository({required AppGraph graph})
    : _graph = graph;

  final AppGraph _graph;

  @override
  Future<Result<ConnectionsData, ConnectionsFailure>> loadConnections(
    ConnectedEntityKind kind,
    String id,
  ) async {
    try {
      final store = _graph.store;
      final outLinks = [
        for (final l in await store.linksOut(id)) _Far.of(l, outgoing: true),
      ];
      final inLinks = [
        for (final l in await store.backlinks(id)) _Far.of(l, outgoing: false),
      ];
      final far = [...outLinks, ...inLinks];
      final ends = await EndpointPreviews.read(
        store,
        cardIds: [
          if (kind == ConnectedEntityKind.card) id,
          for (final f in far)
            if (f.kind == ConnectedEntityKind.card) f.id,
        ],
        collectionIds: [
          if (kind == ConnectedEntityKind.collection) id,
          for (final f in far)
            if (f.kind == ConnectedEntityKind.collection) f.id,
        ],
        withLinkCounts: true,
      );
      final focus = ends.previewOf(kind, id);
      if (focus == null) {
        return const Failure(ConnectionsLoadFailure('entity not found'));
      }

      final focusOwn = ends.ownOf(kind, id);
      ConnectionItem item(_Far f, ConnectionDirection direction) {
        final preview = ends.previewOf(f.kind, f.id);
        return ConnectionItem(
          linkId: f.linkId,
          direction: direction,
          otherKind: f.kind,
          otherId: f.id,
          preview: preview,
          linkCount: preview == null ? 0 : ends.linkCountOf(f.id),
          ownSource:
              preview != null &&
              (direction == ConnectionDirection.outgoing
                  ? focusOwn
                  : ends.ownOf(f.kind, f.id)),
        );
      }

      return Ok(
        ConnectionsData(
          focusKind: kind,
          focusId: id,
          focus: focus,
          outgoing: [
            for (final f in outLinks) item(f, ConnectionDirection.outgoing),
          ],
          incoming: [
            for (final f in inLinks) item(f, ConnectionDirection.incoming),
          ],
        ),
      );
    } catch (e, st) {
      return Failure(ConnectionsLoadFailure(e, st));
    }
  }
}

/// A link's *far* endpoint: the target for a link out, the source for a
/// backlink (§8.6.2).
class _Far {
  const _Far(this.linkId, this.kind, this.id);

  factory _Far.of(Snapshot link, {required bool outgoing}) => _Far(
    link.id,
    ConnectedEntityKind.fromTag(
      link.content[outgoing
              ? LinkSchema.colTargetType
              : LinkSchema.colSourceType]
          as String?,
    ),
    link.content[outgoing ? LinkSchema.colTargetId : LinkSchema.colSourceId]
        as String,
  );

  final String linkId;
  final ConnectedEntityKind kind;
  final String id;
}
