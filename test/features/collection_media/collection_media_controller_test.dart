import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/domain/picked_file.dart';
import 'package:knit/core/attachments/infra/in_memory_attachment_blob_store.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_read_repository.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_write_repository.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/features/collection_media/collection_media_controller.dart';
import 'package:knit/features/collection_media/collection_media_message.dart';
import 'package:knit/features/collection_media/collection_media_outcomes.dart';
import 'package:knit/features/collection_media/collection_media_state.dart';
import 'package:knit/shared/cards/card_share_failure.dart';
import 'package:knit/shared/media/collection_media_repository.dart';
import 'package:knit/shared/media/models/media_kind.dart';
import 'package:knit/shared/url_opener/url_open_failure.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

import '../../fakes/fake_card_sharer.dart';
import '../../fakes/fake_url_opener.dart';

/// The Media overview over the real media read on an in-memory [SyncStore],
/// with the share sheet and the browser faked.
void main() {
  late SyncStore store;
  late AppGraph graph;
  late FakeCardSharer sharer;
  late FakeUrlOpener urls;
  late CollectionMediaController controller;

  CollectionMediaController overview(AppGraph graph) {
    final reads = SyncStoreAttachmentReadRepository(graph: graph);
    return CollectionMediaController(
      collectionId: 'trip',
      media: CollectionMediaRepository(graph: graph, logger: Logger('test')),
      attachments: reads,
      images: AttachmentImageCache(attachmentReadRepository: reads),
      sharer: sharer,
      urls: urls,
      logger: Logger('test'),
    );
  }

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    await store.create(EntityType.collection, 'trip', {'title': 'Trip'});
    graph = AppGraph()
      ..bindStore(store)
      ..bindBlobStore(InMemoryAttachmentBlobStore());
    sharer = FakeCardSharer();
    urls = FakeUrlOpener();
    controller = overview(graph);
  });

  tearDown(() => controller.dispose());

  var position = 0;
  Future<void> addCard(
    String id,
    String kind, {
    String? text,
    String? attachmentId,
  }) => store.create(EntityType.card, id, {
    'collection_id': 'trip',
    'kind': kind,
    'text': ?text,
    'attachment_id': ?attachmentId,
  }, position: 'a${position++}');

  Future<String> storeFile(String name) async =>
      (await SyncStoreAttachmentWriteRepository(
            graph: graph,
            ids: const UuidIdGenerator(),
          ).createFromFile(
            PickedFile(
              bytes: Uint8List.fromList([1, 2, 3]),
              mime: 'application/pdf',
              name: name,
            ),
          ))
          .getOrThrow();

  test('loads the media into one tab per kind, by month', () async {
    await addCard('note', 'text', text: 'just a note');
    await addCard('link', 'link', text: 'https://knit.example');
    await addCard('file', 'file', attachmentId: await storeFile('a.pdf'));

    await controller.load();

    final state = controller.state;
    expect(state, isA<CollectionMediaReady>());
    final ready = state as CollectionMediaReady;
    expect(ready.monthsOf(MediaKind.link).single.items.single.cardId, 'link');
    expect(ready.monthsOf(MediaKind.file).single.items.single.cardId, 'file');
    expect(ready.monthsOf(MediaKind.photo), isEmpty);
    expect(ready.monthsOf(MediaKind.audio), isEmpty);
  });

  test('a failed read shows the failure', () async {
    final failing = overview(AppGraph());
    addTearDown(failing.dispose);

    await failing.load();

    expect(failing.state, isA<CollectionMediaFailed>());
  });

  test('a file goes to the share sheet with its name and caption', () async {
    await addCard(
      'file',
      'file',
      text: ' tickets ',
      attachmentId: await storeFile('ticket.pdf'),
    );
    await controller.load();

    final outcome = await controller.shareFile('file');

    expect(outcome, isA<MediaOpened>());
    final card = sharer.shared.single;
    expect(card.text, 'tickets');
    expect(card.files.single.fileName, 'ticket.pdf');
    expect(card.files.single.bytes, [1, 2, 3]);
  });

  test('a file the share sheet refuses tells the user', () async {
    await addCard('file', 'file', attachmentId: await storeFile('a.pdf'));
    await controller.load();
    sharer.failure = CardShareFailure.failed;

    final outcome = await controller.shareFile('file');

    expect(
      outcome,
      isA<MediaOpenFailed>().having(
        (o) => o.message,
        'message',
        CollectionMediaMessage.shareFailed,
      ),
    );
  });

  test('a file whose bytes are not on this device tells the user', () async {
    await addCard('file', 'file', attachmentId: 'not-here');
    await controller.load();

    final outcome = await controller.shareFile('file');

    expect(
      outcome,
      isA<MediaOpenFailed>().having(
        (o) => o.message,
        'message',
        CollectionMediaMessage.fileMissing,
      ),
    );
    expect(sharer.shared, isEmpty);
  });

  test('a second tap while the share sheet opens is skipped', () async {
    await addCard('file', 'file', attachmentId: await storeFile('a.pdf'));
    await controller.load();
    final sheet = sharer.pending = Completer<void>();

    final first = controller.shareFile('file');
    final second = await controller.shareFile('file');
    sheet.complete();

    expect(second, isA<MediaOpenSkipped>());
    expect(await first, isA<MediaOpened>());
    expect(sharer.shared, hasLength(1));
  });

  test('a link opens its trimmed URL; a failed open tells the user', () async {
    await addCard('link', 'link', text: ' https://knit.example ');
    await controller.load();

    expect(await controller.openLink('link'), isA<MediaOpened>());
    expect(urls.opened, ['https://knit.example']);

    urls.failure = UrlOpenFailure.declined;
    expect(
      await controller.openLink('link'),
      isA<MediaOpenFailed>().having(
        (o) => o.message,
        'message',
        CollectionMediaMessage.linkOpenFailed,
      ),
    );
  });
}
