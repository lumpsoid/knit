import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/files/files.dart';
import 'package:knit/features/collection_share/domain/domain.dart';
import 'package:knit/features/collection_share/infra/infra.dart';
import 'package:knit/features/collection_share/presentation/collection_share_export_controller.dart';
import 'package:knit/features/collection_share/presentation/collection_share_export_state.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';
import 'package:result_dart/result_dart.dart';

import 'share_fixture.dart';

class _FailingSavePort implements FileSavePort {
  OutgoingFile? lastSaved;

  @override
  Future<Result<bool, FileFailure>> save(OutgoingFile file) async {
    lastSaved = file;
    return Failure(FileSaveFailure(StateError('disk full')));
  }
}

void main() {
  late SyncStoreCollectionShareExportRepository repository;
  late AppGraph graph;
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('share-export-');
    final sender = await device('mira');
    await seedTrip(sender);
    await sender.edit(EntityType.collection, 'trip', {
      'title': 'Trip: Kyoto/Osaka',
    });
    graph = graphOf(sender);
    await graph.blobStore.put('h-1', Uint8List.fromList([7, 8, 9]));
    repository = SyncStoreCollectionShareExportRepository(
      graph: graph,
      now: () => DateTime.fromMillisecondsSinceEpoch(4242),
    );
  });

  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  group('SyncStoreCollectionShareExportRepository', () {
    test('estimate counts live cards and media', () async {
      final estimate = (await repository.estimate('trip')).getOrThrow();
      expect(estimate.title, 'Trip: Kyoto/Osaka');
      expect(estimate.cardCount, 3);
      expect(estimate.alone.mediaCount, 1);
      expect(estimate.alone.mediaBytes, 3);
      expect(
        estimate.alone.sizeWith(media: true),
        estimate.alone.baseBytes + 3,
      );
      expect(estimate.reach.outsideCount, 0);
      expect(estimate.withLinked, same(estimate.alone));
    });

    test('export with media round-trips through the codec', () async {
      final file = (await repository.export(
        'trip',
        includeMedia: true,
      )).getOrThrow();
      expect(file.fileName, 'Trip  Kyoto Osaka.knitc');
      expect(file.mimeType, kCollectionShareMime);

      final bundle = await const CollectionShareCodec().read(
        file.path,
        blobDir: tmp.path,
      );
      expect(bundle.manifest.collectionId, 'trip');
      expect(bundle.manifest.createdAtMs, 4242);
      expect(bundle.manifest.mediaIncluded, isTrue);
      expect(bundle.manifest.cardCount, 3);
      expect(bundle.manifest.opCount, bundle.ops.length);
      expect(File(bundle.blobs['h-1']!).readAsBytesSync(), [7, 8, 9]);
    });

    test('export without media ships no blobs', () async {
      final file = (await repository.export(
        'trip',
        includeMedia: false,
      )).getOrThrow();
      final bundle = await const CollectionShareCodec().read(
        file.path,
        blobDir: tmp.path,
      );
      expect(bundle.manifest.mediaIncluded, isFalse);
      expect(bundle.blobs, isEmpty);
    });

    test(
      'media without a recorded size is sized from the blob store',
      () async {
        final sender = await device('mira');
        await seedTrip(sender);
        final graph = graphOf(sender);
        await graph.blobStore.put(
          'h-nosize',
          Uint8List.fromList([1, 2, 3, 4, 5]),
        );
        await sender.create(EntityType.attachment, 'att-nosize', {
          'kind': 'image',
          'mime': 'image/jpeg',
          'content_hash': 'h-nosize',
          'name': null,
        }, physicalNowMs: 1000);
        await sender.create(
          EntityType.card,
          'c5',
          {
            'collection_id': 'trip',
            'kind': 'image',
            'attachment_id': 'att-nosize',
          },
          position: 'a4',
          physicalNowMs: 1000,
        );

        final estimate = (await SyncStoreCollectionShareExportRepository(
          graph: graph,
        ).estimate('trip')).getOrThrow();
        expect(estimate.alone.mediaCount, 2);
        expect(estimate.alone.mediaBytes, 3 + 5);
      },
    );

    test('a long title is cut to 60 characters plus the extension', () async {
      final sender = await device('mira');
      await seedTrip(sender);
      await sender.edit(EntityType.collection, 'trip', {'title': 'x' * 300});
      final file = (await SyncStoreCollectionShareExportRepository(
        graph: graphOf(sender),
      ).export('trip', includeMedia: false)).getOrThrow();
      expect(file.fileName, '${'x' * 60}.knitc');
    });

    test('an emoji title exports under the 255-byte file-name limit', () async {
      final sender = await device('mira');
      await seedTrip(sender);
      await sender.edit(EntityType.collection, 'trip', {'title': '🧶' * 100});
      final file = (await SyncStoreCollectionShareExportRepository(
        graph: graphOf(sender),
      ).export('trip', includeMedia: false)).getOrThrow();
      expect(file.fileName, '${'🧶' * 60}.knitc');
      expect(utf8.encode(file.fileName).length, lessThanOrEqualTo(255));
    });

    test('a title that is only dots exports as collection', () async {
      final sender = await device('mira');
      await seedTrip(sender);
      await sender.edit(EntityType.collection, 'trip', {'title': '..'});
      final file = (await SyncStoreCollectionShareExportRepository(
        graph: graphOf(sender),
      ).export('trip', includeMedia: false)).getOrThrow();
      expect(file.fileName, 'collection.knitc');
    });

    test('an unknown collection fails', () async {
      expect(
        (await repository.export('nope', includeMedia: true)).error,
        isA<CollectionShareExportFailure>(),
      );
    });
  });

  group('CollectionShareExportController', () {
    late RecordingFileDeliveryPort delivery;
    late RecordingFileSavePort save;
    CollectionShareExportController controller({FileSavePort? savePort}) =>
        CollectionShareExportController(
          collectionId: 'trip',
          exportRepository: repository,
          markdownRepository: SyncStoreCollectionMarkdownExportRepository(
            graph: graph,
          ),
          deliveryPort: delivery,
          savePort: savePort ?? save,
          logger: Logger('test'),
        );

    setUp(() {
      delivery = RecordingFileDeliveryPort();
      save = RecordingFileSavePort();
    });

    test('loads the estimate, media on by default', () async {
      final c = controller();
      await c.load();
      expect(c.state.status, ShareExportStatus.ready);
      expect(c.state.includeMedia, isTrue);
      expect(c.state.hasMedia, isTrue);
      expect(c.state.size, c.state.estimate!.alone.sizeWith(media: true));
      c.setIncludeMedia(false);
      expect(c.state.size, c.state.estimate!.alone.baseBytes);
    });

    test('send hands the file to the share sheet', () async {
      final c = controller();
      await c.load();
      c.setIncludeMedia(false);
      expect(
        await c.deliver(ShareExportDestination.send),
        ShareExportOutcome.sent,
      );
      final bundle = await const CollectionShareCodec().read(
        delivery.lastShared!.path,
        blobDir: tmp.path,
      );
      expect(bundle.manifest.mediaIncluded, isFalse);
      expect(File(delivery.lastShared!.path).existsSync(), isTrue);
    });

    test('starts on Knit; Markdown sends a .md without media', () async {
      final c = controller();
      await c.load();
      expect(c.state.format, ShareExportFormat.knit);
      c.setFormat(ShareExportFormat.markdown);
      c.setIncludeMedia(false);
      expect(
        await c.deliver(ShareExportDestination.send),
        ShareExportOutcome.sent,
      );
      final shared = delivery.lastShared!;
      expect(shared.extension, 'md');
      expect(shared.mimeType, 'text/markdown');
      expect(
        File(shared.path).readAsStringSync(),
        startsWith('# Trip: Kyoto/Osaka\n'),
      );
    });

    test('Markdown with media sends a zip, and save discards it', () async {
      final c = controller();
      await c.load();
      c.setFormat(ShareExportFormat.markdown);
      c.setIncludeMedia(true);
      expect(
        await c.deliver(ShareExportDestination.send),
        ShareExportOutcome.sent,
      );
      expect(delivery.lastShared!.extension, 'zip');
      expect(
        await c.deliver(ShareExportDestination.save),
        ShareExportOutcome.saved,
      );
      expect(File(save.lastSaved!.path).existsSync(), isFalse);
    });

    test('save reports saved, cancelled and failed', () async {
      final c = controller();
      await c.load();
      expect(
        await c.deliver(ShareExportDestination.save),
        ShareExportOutcome.saved,
      );
      expect(File(save.lastSaved!.path).existsSync(), isFalse);
      save.saved = false;
      expect(
        await c.deliver(ShareExportDestination.save),
        ShareExportOutcome.cancelled,
      );
      expect(File(save.lastSaved!.path).existsSync(), isFalse);
      expect(c.state.failed, isFalse);

      final failingSave = _FailingSavePort();
      final failing = controller(savePort: failingSave);
      await failing.load();
      expect(
        await failing.deliver(ShareExportDestination.save),
        ShareExportOutcome.failed,
      );
      expect(File(failingSave.lastSaved!.path).existsSync(), isFalse);
      expect(failing.state.failed, isTrue);
      expect(failing.state.busy, isFalse);
    });
  });
}
