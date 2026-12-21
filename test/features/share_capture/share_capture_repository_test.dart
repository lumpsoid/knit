import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/attachments.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/share_capture/share_capture_planner.dart';
import 'package:knit/features/share_capture/share_capture_repository.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';
import 'package:knit/sync/sync.dart';

import '../../support/links.dart';

/// Saves a share through the real signed write path over an in-memory
/// [SyncStore], then reads it back from the store.
void main() {
  late AppGraph graph;
  late SyncStore store;
  late ShareCaptureRepository repository;
  late Map<String, Uint8List> files;

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    graph = AppGraph()
      ..bindStore(store)
      ..bindBlobStore(InMemoryAttachmentBlobStore());
    const ids = UuidIdGenerator();
    files = {};
    repository = ShareCaptureRepository(
      graph: graph,
      ids: ids,
      attachments: SyncStoreAttachmentWriteRepository(graph: graph, ids: ids),
      readBytes: (path) async => files[path] ?? (throw StateError(path)),
    );
  });

  test('a new collection shows up as a target', () async {
    final id = valueOf(await repository.createCollection('Inbox'));
    final targets = valueOf(await repository.targets());
    expect(targets.single.collectionId, id);
    expect(targets.single.title, 'Inbox');
    expect(valueOf(await repository.lastCardPosition(id)), isNull);
  });

  test('text, link, image and file cards are saved in order', () async {
    final id = valueOf(await repository.createCollection('Inbox'));
    files['/c/photo.jpg'] = Uint8List.fromList([1, 2, 3]);
    files['/c/doc.pdf'] = Uint8List.fromList([4, 5]);
    final cards = ShareCapturePlanner.plan([
      const SharedText('a note'),
      const SharedText('https://example.com'),
      const SharedFile(
        path: '/c/photo.jpg',
        mime: 'image/jpeg',
        name: 'photo.jpg',
      ),
      const SharedFile(
        path: '/c/doc.pdf',
        mime: 'application/pdf',
        name: 'doc.pdf',
      ),
    ]);

    expect(valueOf(await repository.saveCards(id, cards)), 4);

    final feed = await store.feed(id);
    expect(feed.map((c) => c.content['kind']), [
      'text',
      'link',
      'image',
      'file',
    ]);
    expect(feed[0].content['text'], 'a note');
    expect(feed[1].content['text'], 'https://example.com');
    final imageId = feed[2].content['attachment_id'];
    expect(imageId, isA<String>());
    final bytes = (await SyncStoreAttachmentReadRepository(
      graph: graph,
    ).bytesOf(imageId as String)).getOrThrow();
    expect(bytes.bytes, [1, 2, 3]);
    expect(bytes.mime, 'image/jpeg');
    expect(valueOf(await repository.lastCardPosition(id)), feed.last.position);
  });

  test('an unreadable file fails and keeps the cards before it', () async {
    final id = valueOf(await repository.createCollection('Inbox'));
    final cards = ShareCapturePlanner.plan([
      const SharedText('kept'),
      const SharedFile(path: '/gone.pdf', mime: 'application/pdf', name: 'g'),
    ]);

    expect(await repository.saveCards(id, cards), isA<Err<int, Object>>());
    final feed = await store.feed(id);
    expect(feed.map((c) => c.content['text']), ['kept']);
  });
}
