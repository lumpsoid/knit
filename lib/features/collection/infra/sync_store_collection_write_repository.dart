import 'package:knit/app/app_graph.dart';
import 'package:knit/core/ids/id_generator.dart';
import 'package:knit/features/collection/domain/collection_failure.dart';
import 'package:knit/features/collection/domain/collection_models.dart';
import 'package:knit/features/collection/domain/collection_write_repository.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/sync/sync.dart';
import 'package:result_dart/result_dart.dart';

/// [CollectionWriteRepository] over the graph's [SyncStore] §6.8 write path.
/// Each method is one signed local write committed in a single transaction
/// (§8.5); ids are minted via the injected [IdGenerator] (§6.1) and positions
/// arrive pre-computed from the pure updater, so no ordering logic lives here.
class SyncStoreCollectionWriteRepository implements CollectionWriteRepository {
  SyncStoreCollectionWriteRepository({
    required AppGraph graph,
    required IdGenerator ids,
  }) : _graph = graph,
       _ids = ids;

  final AppGraph _graph;
  final IdGenerator _ids;

  @override
  Future<Result<String, CollectionFailure>> addCard({
    required String collectionId,
    required CardKind kind,
    required String position,
    String? text,
    String? attachmentId,
    List<String> moreAttachmentIds = const [],
  }) => _write(() async {
    final id = _ids.newId();
    await _graph.store.create(EntityType.card, id, {
      'collection_id': collectionId,
      'kind': kind.tag,
      'text': text,
      // Only an image card carries an attachment; omit the key for
      // text/link cards so their signed payloads stay byte-identical.
      'attachment_id': ?attachmentId,
      CardSchema.colMoreAttachmentIds: ?CardSchema.encodeMoreAttachmentIds(
        moreAttachmentIds,
      ),
    }, position: position);
    return id;
  });

  @override
  Future<Result<String, CollectionFailure>> addConnectionCard({
    required String collectionId,
    required String position,
    required ConnectedEntityKind targetKind,
    required String targetId,
    CardKind kind = CardKind.link,
    String? text,
  }) => _write(() async {
    final id = _ids.newId();
    await _graph.store.createLinkedCard(
      cardId: id,
      content: {'collection_id': collectionId, 'kind': kind.tag, 'text': text},
      position: position,
      linkId: _ids.newId(),
      targetType: EntityType.fromTag(targetKind.tag),
      targetId: targetId,
    );
    return id;
  });

  @override
  Future<Result<String, CollectionFailure>> addConnectionCardToNewCollection({
    required String collectionId,
    required String position,
    required String title,
    CardKind kind = CardKind.link,
    String? text,
  }) => _write(() async {
    final targetId = _ids.newId();
    await _graph.store.createLinkedCard(
      cardId: _ids.newId(),
      content: {'collection_id': collectionId, 'kind': kind.tag, 'text': text},
      position: position,
      linkId: _ids.newId(),
      targetType: EntityType.collection,
      targetId: targetId,
      newTargetContent: {'title': title, 'cover_attachment_id': null},
    );
    return targetId;
  });

  @override
  Future<Result<String, CollectionFailure>> deleteCard(String cardId) =>
      _write(() async {
        await _graph.store.delete(EntityType.card, cardId);
        return cardId;
      });

  @override
  Future<Result<String, CollectionFailure>> deleteCards(List<String> cardIds) =>
      _write(() async {
        await _graph.store.deleteCards(cardIds);
        return cardIds.first;
      });

  @override
  Future<Result<String, CollectionFailure>> deleteCollection(
    String collectionId,
  ) => _write(() async {
    await _graph.store.delete(EntityType.collection, collectionId);
    return collectionId;
  });

  @override
  Future<Result<String, CollectionFailure>> reorderCard(
    String cardId,
    String position,
  ) => _write(() async {
    await _graph.store.reorder(cardId, position);
    return cardId;
  });

  @override
  Future<Result<String, CollectionFailure>> setCardsSettled(
    List<String> cardIds, {
    required bool settled,
  }) => _write(() async {
    await _graph.store.setCardsSettled(cardIds, settled: settled);
    return cardIds.first;
  });

  @override
  Future<Result<String, CollectionFailure>> setCardsEmphasized(
    List<String> cardIds, {
    required bool emphasized,
  }) => _write(() async {
    await _graph.store.setCardsEmphasized(cardIds, emphasized: emphasized);
    return cardIds.first;
  });

  @override
  Future<Result<String, CollectionFailure>> createCollection(String title) =>
      _write(() async {
        final id = _ids.newId();
        await _graph.store.create(EntityType.collection, id, {
          'title': title,
          'cover_attachment_id': null,
        });
        return id;
      });

  @override
  Future<Result<String, CollectionFailure>> moveCards(
    String collectionId,
    Map<String, String> positions,
  ) => _write(() async {
    await _graph.store.moveCards(collectionId, positions);
    return collectionId;
  });

  @override
  Future<Result<String, CollectionFailure>> splitCard(
    String cardId, {
    required String text,
    required String kind,
    required List<({String kind, String text, String position})> newCards,
  }) => _write(() async {
    await _graph.store.splitCard(
      cardId,
      text: text,
      kind: kind,
      newCards: [
        for (final c in newCards)
          (id: _ids.newId(), kind: c.kind, text: c.text, position: c.position),
      ],
    );
    return cardId;
  });

  Future<Result<String, CollectionFailure>> _write(
    Future<String> Function() op,
  ) async {
    try {
      return Ok(await op());
    } catch (e, st) {
      return Failure(CollectionWriteFailure(e, st));
    }
  }
}
