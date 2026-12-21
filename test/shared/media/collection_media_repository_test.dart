import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/result.dart';
import 'package:knit/core/attachments/domain/picked_file.dart';
import 'package:knit/core/attachments/domain/picked_image.dart';
import 'package:knit/core/attachments/infra/in_memory_attachment_blob_store.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_write_repository.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/features/collection/infra/sync_store_collection_write_repository.dart';
import 'package:knit/features/timeline/infra/sync_store_timeline_write_repository.dart';
import 'package:knit/shared/media/collection_media_failure.dart';
import 'package:knit/shared/media/collection_media_repository.dart';
import 'package:knit/shared/media/models/collection_media.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// [CollectionMediaRepository] over a real in-memory [SyncStore]: only media cards of the
/// target collection come back, with file metadata resolved and deleted cards
/// dropped.
void main() {
  late SyncStoreTimelineWriteRepository timelineWrite;
  late SyncStoreCollectionWriteRepository cards;
  late SyncStoreAttachmentWriteRepository attachments;
  late CollectionMediaRepository media;

  setUp(() async {
    final graph = AppGraph();
    final store = SyncStore.inMemory();
    await store.open();
    graph.bindStore(store);
    graph.bindBlobStore(InMemoryAttachmentBlobStore());
    const ids = UuidIdGenerator();
    timelineWrite = SyncStoreTimelineWriteRepository(graph: graph, ids: ids);
    cards = SyncStoreCollectionWriteRepository(graph: graph, ids: ids);
    attachments = SyncStoreAttachmentWriteRepository(graph: graph, ids: ids);
    media = CollectionMediaRepository(graph: graph);
  });

  Future<CollectionMedia> readOk(String collectionId) async =>
      switch (await media.read(collectionId)) {
        Ok(:final value) => value,
        Err(:final failure) => fail('read failed: $failure'),
      };

  Future<String> addCard(
    String collectionId,
    CardKind kind,
    String position, {
    String? text,
    String? attachmentId,
  }) async => (await cards.addCard(
    collectionId: collectionId,
    kind: kind,
    position: position,
    text: text,
    attachmentId: attachmentId,
  )).getOrThrow();

  test('returns only media cards, with file name + size resolved', () async {
    final colId = (await timelineWrite.createCollection('Trip')).getOrThrow();
    final other = (await timelineWrite.createCollection('Other')).getOrThrow();

    final photoAtt = (await attachments.createFromPicked(
      PickedImage(bytes: Uint8List.fromList([1, 2]), mime: 'image/png'),
    )).getOrThrow();
    final fileAtt = (await attachments.createFromFile(
      PickedFile(
        bytes: Uint8List.fromList([7, 7, 7]),
        mime: 'application/pdf',
        name: 'ticket.pdf',
      ),
    )).getOrThrow();

    await addCard(colId, CardKind.text, 'a0', text: 'just a note');
    final photo = await addCard(
      colId,
      CardKind.image,
      'a1',
      attachmentId: photoAtt,
    );
    final file = await addCard(
      colId,
      CardKind.file,
      'a2',
      attachmentId: fileAtt,
    );
    final link = await addCard(colId, CardKind.link, 'a3', text: 'x.io');
    await addCard(colId, CardKind.link, 'a4', text: ' ');
    final gone = await addCard(colId, CardKind.link, 'a5', text: 'y.io');
    await cards.deleteCard(gone);
    await addCard(other, CardKind.link, 'a0', text: 'elsewhere.io');

    final read = await readOk(colId);

    expect(read.items.map((i) => i.cardId).toSet(), {photo, file, link});
    expect(read.counts.photos, 1);
    expect(read.counts.files, 1);
    expect(read.counts.links, 1);
    final fileItem = read.byCardId(file)!;
    expect(fileItem.fileName, 'ticket.pdf');
    expect(fileItem.fileSize, 3);
    expect(read.byCardId(photo)!.attachmentId, photoAtt);
  });

  test('an empty collection has no media', () async {
    final colId = (await timelineWrite.createCollection('Empty')).getOrThrow();
    expect((await readOk(colId)).isEmpty, isTrue);
  });

  test('a store error is a storage failure', () async {
    final unbound = CollectionMediaRepository(
      graph: AppGraph(),
      logger: Logger('test'),
    );

    expect(
      await unbound.read('any'),
      isA<Err<CollectionMedia, CollectionMediaFailure>>().having(
        (e) => e.failure,
        'failure',
        CollectionMediaFailure.storage,
      ),
    );
  });
}
