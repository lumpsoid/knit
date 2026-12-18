import 'package:knit/core/ownership/collection_ownership.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/endpoint_preview.dart';
import 'package:knit/sync/sync.dart';

/// The link endpoints of one page, read in batches (§4.4): one `getMany` per
/// entity type, one [SyncStore.collectionSummaries], one profile `getMany` for
/// the imported authors, and (when asked) one [SyncStore.linkCounts] — never a
/// read per row. Liveness is the pure §8.6.1 [endpointBroken] on those rows.
class EndpointPreviews {
  EndpointPreviews._({
    required Map<String, Snapshot> cards,
    required Map<String, Snapshot> collections,
    required Map<String, CollectionSummary> summaries,
    required Map<String, String> handles,
    required Map<String, int> linkCounts,
    required String me,
  }) : _cards = cards,
       _collections = collections,
       _summaries = summaries,
       _handles = handles,
       _linkCounts = linkCounts,
       _me = me;

  final Map<String, Snapshot> _cards;
  final Map<String, Snapshot> _collections;
  final Map<String, CollectionSummary> _summaries;
  final Map<String, String> _handles;
  final Map<String, int> _linkCounts;
  final String _me;

  /// Reads [cardIds] and [collectionIds] (plus the collections holding those
  /// cards). With [withLinkCounts], each live endpoint's link count too.
  static Future<EndpointPreviews> read(
    SyncStore store, {
    required Iterable<String> cardIds,
    required Iterable<String> collectionIds,
    bool withLinkCounts = false,
  }) async {
    final me = await store.authorPubkey();
    final cards = _byId(await store.getMany(EntityType.card, cardIds.toSet()));
    final collections = _byId(
      await store.getMany(EntityType.collection, {
        ...collectionIds,
        for (final c in cards.values)
          if (!endpointBroken(c))
            c.content[CardSchema.colCollectionId] as String,
      }),
    );
    final liveCollectionIds = [
      for (final c in collections.values)
        if (!endpointBroken(c)) c.id,
    ];
    final summaries = {
      for (final s in await store.collectionSummaries(liveCollectionIds))
        s.collectionId: s,
    };
    final authors = {
      for (final c in collections.values)
        if (!CollectionOwnership.of(c.createdBy, me).canEdit) c.createdBy,
    };
    final profiles = _byId(await store.getMany(EntityType.profile, authors));
    final handles = {
      for (final pubkey in authors)
        pubkey:
            '${profiles[pubkey]?.content[ProfileSchema.colNickname] as String? ?? ''}'
            '#${await store.signer.fingerprintOf(pubkey)}',
    };
    final linkCounts = withLinkCounts
        ? await store.linkCounts([
            for (final c in cards.values)
              if (!endpointBroken(c)) c.id,
            ...liveCollectionIds.where(collectionIds.toSet().contains),
          ])
        : const <String, int>{};
    return EndpointPreviews._(
      cards: cards,
      collections: collections,
      summaries: summaries,
      handles: handles,
      linkCounts: linkCounts,
      me: me,
    );
  }

  static Map<String, Snapshot> _byId(List<Snapshot> rows) => {
    for (final r in rows) r.id: r,
  };

  /// The live row of the [kind] endpoint [id]; null when it is broken.
  Snapshot? _live(ConnectedEntityKind kind, String id) {
    final row = switch (kind) {
      ConnectedEntityKind.card => _cards[id],
      ConnectedEntityKind.collection => _collections[id],
      ConnectedEntityKind.unknown => null,
    };
    return endpointBroken(row) ? null : row;
  }

  /// The collection row that decides [entity]'s ownership: itself, or the
  /// card's collection.
  Snapshot? _collectionOf(Snapshot entity) => entity.type == EntityType.card
      ? _collections[entity.content[CardSchema.colCollectionId] as String]
      : entity;

  String? _importedFrom(Snapshot? collection) =>
      collection == null ? null : _handles[collection.createdBy];

  /// What the [kind] endpoint [id] shows; null when it is broken.
  EndpointPreview? previewOf(ConnectedEntityKind kind, String id) {
    final row = _live(kind, id);
    if (row == null) return null;
    final collection = _collectionOf(row);
    switch (row.type) {
      case EntityType.card:
        final c = row.content;
        return CardEndpointPreview(
          text: endpointLabel(row),
          collectionId: c[CardSchema.colCollectionId] as String,
          collectionTitle: collection == null ? '' : endpointLabel(collection),
          imageId: c[CardSchema.colKind] == 'image'
              ? CardSchema.attachmentIdsOf(c).firstOrNull
              : null,
          settled: c[CardSchema.colSettledAt] != null,
          importedFrom: _importedFrom(collection),
        );
      case EntityType.collection:
        final summary = _summaries[row.id];
        return CollectionEndpointPreview(
          title: endpointLabel(row),
          cardCount: summary?.cardCount ?? 0,
          coverId: summary?.coverAttachmentId,
          archived: summary?.archived ?? false,
          importedFrom: _importedFrom(row),
        );
      case EntityType.link:
      case EntityType.profile:
      case EntityType.attachment:
        return null;
    }
  }

  /// Whether the live [kind] endpoint [id] is this identity's own — a
  /// collection by its `created_by`, a card by its collection's
  /// (docs/collection_share.md). False when it is broken.
  bool ownOf(ConnectedEntityKind kind, String id) {
    final row = _live(kind, id);
    final collection = row == null ? null : _collectionOf(row);
    return collection != null &&
        CollectionOwnership.of(collection.createdBy, _me).canEdit;
  }

  /// The live link count of [id], both directions; 0 when not read.
  int linkCountOf(String id) => _linkCounts[id] ?? 0;
}
