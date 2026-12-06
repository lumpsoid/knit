import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/attachments.dart';
import 'package:knit/core/files/files.dart';
import 'package:knit/features/collection/presentation/collection_route_args.dart';
import 'package:knit/features/collection_share/domain/domain.dart';
import 'package:knit/features/collection_share/infra/infra.dart';
import 'package:knit/features/collection_share/presentation/collection_share_import_controller.dart';
import 'package:knit/features/collection_share/presentation/collection_share_import_state.dart';
import 'package:knit/features/timeline/domain/timeline_channel.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

import 'share_fixture.dart';

class _RecordingChannel implements TimelineChannelEmitter {
  final events = <TimelineChannelEvent>[];
  @override
  void emit(TimelineChannelEvent event) => events.add(event);
}

/// Polls [done] for up to two seconds, since a real-IO delete outlasts one turn
/// of the event queue.
Future<void> eventually(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  late SyncStore sender;
  late AppGraph senderGraph;
  late SyncStore recipient;
  late AppGraph recipientGraph;
  late SyncStoreCollectionShareImportRepository importer;
  late Directory tmp;

  Future<String> exportPath({bool media = true}) async {
    final file = (await SyncStoreCollectionShareExportRepository(
      graph: senderGraph,
    ).export('trip', includeMedia: media)).getOrThrow();
    return file.path;
  }

  final imageBytes = Uint8List.fromList([1, 2, 3]);
  late String imageHash;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('share-import-');
    imageHash = await sha256Hex(imageBytes);
    sender = await device('mira');
    await seedTrip(sender, imageHash: imageHash);
    senderGraph = graphOf(sender);
    await senderGraph.blobStore.put(imageHash, imageBytes);
    recipient = await device('kai');
    await recipient.create(EntityType.profile, await recipient.authorPubkey(), {
      'nickname': 'kai',
    });
    recipientGraph = graphOf(recipient);
    importer = SyncStoreCollectionShareImportRepository(graph: recipientGraph);
  });

  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  group('SyncStoreCollectionShareImportRepository', () {
    test('plans a preview from the verified ops, then imports', () async {
      final plan = (await importer.plan(await exportPath())).getOrThrow();
      expect(plan.title, 'Trip to Kyoto');
      expect(plan.cardCount, 3);
      expect(plan.ownerNickname, 'mira');
      expect(
        plan.ownerFingerprint,
        await recipient.signer.fingerprintOf(await sender.authorPubkey()),
      );
      expect(plan.isUpdate, isFalse);
      expect(plan.isOwn, isFalse);
      expect(plan.mediaIncluded, isTrue);

      final pendingBefore = await recipient.pendingCount();
      final result = (await importer.apply(plan)).getOrThrow();
      expect(result.collectionId, 'trip');
      expect(result.blobsRestored, 1);
      expect((await recipient.feed('trip')).map((c) => c.id), [
        'c1',
        'c2',
        'c3',
      ]);
      expect(await recipientGraph.blobStore.readBytes(imageHash), [1, 2, 3]);
      expect(await recipient.pendingCount(), pendingBefore);
    });

    test(
      'a newer file updates the copy; an older one changes nothing',
      () async {
        final older = await exportPath(media: false);
        await importer.apply((await importer.plan(older)).getOrThrow());

        await sender.edit(EntityType.card, 'c1', {'text': 'c1 v2'});
        final newer = await exportPath(media: false);
        final update = (await importer.plan(newer)).getOrThrow();
        expect(update.isUpdate, isTrue);
        await importer.apply(update);
        expect(
          (await recipient.get(EntityType.card, 'c1'))!.content['text'],
          'c1 v2',
        );

        await importer.apply((await importer.plan(older)).getOrThrow());
        expect(
          (await recipient.get(EntityType.card, 'c1'))!.content['text'],
          'c1 v2',
        );
      },
    );

    test(
      'a file without media leaves the blob out until one brings it',
      () async {
        await importer.apply(
          (await importer.plan(await exportPath(media: false))).getOrThrow(),
        );
        expect(await recipientGraph.blobStore.exists(imageHash), isFalse);
        await importer.apply(
          (await importer.plan(await exportPath())).getOrThrow(),
        );
        expect(await recipientGraph.blobStore.exists(imageHash), isTrue);
      },
    );

    test('your own file is a mini-restore', () async {
      final own = SyncStoreCollectionShareImportRepository(graph: senderGraph);
      final plan = (await own.plan(await exportPath())).getOrThrow();
      expect(plan.isOwn, isTrue);
      expect(plan.isUpdate, isTrue);
      final result = (await own.apply(plan)).getOrThrow();
      expect(result.opsApplied, 0);
    });

    test('a file targeting the recipient\'s own ids is refused', () async {
      // Kai already has a card with id c1 (his own).
      await recipient.create(EntityType.collection, 'kai-col', {'title': 'K'});
      await recipient.create(EntityType.card, 'c1', {
        'collection_id': 'kai-col',
        'kind': 'text',
        'text': 'mine',
      }, position: 'a0');
      final failure = (await importer.plan(await exportPath())).error;
      expect(failure, isA<CollectionShareRejectedFailure>());
      expect(
        (failure! as CollectionShareRejectedFailure).reason,
        ShareRejection.foreignOverwrite,
      );
      expect(
        (await recipient.get(EntityType.card, 'c1'))!.content['text'],
        'mine',
      );
    });

    test('a tampered payload fails its signature', () async {
      final bundle = await const CollectionShareCodec().read(
        await exportPath(),
        blobDir: tmp.path,
      );
      final forged = [
        for (final op in bundle.ops)
          op.entityId == 'c2'
              ? PersistedOp.fromDb({
                  ...op.toDb(),
                  'payload': op.payload.replaceFirst(
                    '"text":"c2"',
                    '"text":"forged"',
                  ),
                })
              : op,
      ];
      final path = '${tmp.path}/forged.knitc';
      const CollectionShareCodec().write(
        path,
        manifest: bundle.manifest,
        ops: forged,
        blobs: const [],
      );
      final failure = (await importer.plan(path)).error;
      expect(
        (failure! as CollectionShareRejectedFailure).reason,
        ShareRejection.badSignature,
      );
    });

    test('junk is corrupt', () async {
      final junk = '${tmp.path}/junk.knitc';
      File(junk).writeAsBytesSync([1, 2, 3]);
      expect(
        (await importer.plan(junk)).error,
        isA<CollectionShareCorruptFailure>(),
      );
    });

    test('a refused file leaves no staged blobs', () async {
      final staging = Directory('${tmp.path}/knit-share-import');
      final staged = SyncStoreCollectionShareImportRepository(
        graph: recipientGraph,
        scratch: DirectoryScratchSpace(() async => tmp),
      );

      // A file that plans fine keeps its image blob staged until apply.
      (await staged.plan(await exportPath())).getOrThrow();
      expect(File('${staging.path}/$imageHash').existsSync(), isTrue);

      // Kai already has a card with id c1 (his own), so the file is refused
      // and its staged image goes with it.
      await recipient.create(EntityType.collection, 'kai-col', {'title': 'K'});
      await recipient.create(EntityType.card, 'c1', {
        'collection_id': 'kai-col',
        'kind': 'text',
        'text': 'mine',
      }, position: 'a0');
      final refused = await staged.plan(await exportPath());
      expect(refused.error, isA<CollectionShareRejectedFailure>());
      expect(staging.existsSync(), isFalse);
    });

    test('discarding a plan drops its staged blobs', () async {
      final staging = Directory('${tmp.path}/knit-share-import');
      final staged = SyncStoreCollectionShareImportRepository(
        graph: recipientGraph,
        scratch: DirectoryScratchSpace(() async => tmp),
      );

      (await staged.plan(await exportPath())).getOrThrow();
      expect(staging.existsSync(), isTrue);

      await staged.discard();
      expect(staging.existsSync(), isFalse);
    });

    test('applying a plan leaves no staging dir', () async {
      final staging = Directory('${tmp.path}/knit-share-import');
      final staged = SyncStoreCollectionShareImportRepository(
        graph: recipientGraph,
        scratch: DirectoryScratchSpace(() async => tmp),
      );

      final plan = (await staged.plan(await exportPath())).getOrThrow();
      (await staged.apply(plan)).getOrThrow();
      expect(staging.existsSync(), isFalse);

      await staged.discard();
    });

    test('a blob whose bytes do not match its hash is skipped', () async {
      final bundle = await const CollectionShareCodec().read(
        await exportPath(),
        blobDir: tmp.path,
      );
      final other = File('${tmp.path}/other.src')..writeAsBytesSync([9]);
      final path = '${tmp.path}/tampered.knitc';
      const CollectionShareCodec().write(
        path,
        manifest: bundle.manifest,
        ops: bundle.ops,
        blobs: [LogArchiveBlob(hash: imageHash, path: other.path)],
      );
      final result = (await importer.apply(
        (await importer.plan(path)).getOrThrow(),
      )).getOrThrow();
      expect(result.blobsRestored, 0);
      expect(await recipientGraph.blobStore.exists(imageHash), isFalse);
    });
  });

  group('CollectionShareImportController', () {
    late StubFileSourcePort source;
    late InMemoryCollectionRouteArgsStore routeArgs;
    late _RecordingChannel channel;
    CollectionShareImportController controller() =>
        CollectionShareImportController(
          importRepository: importer,
          sourcePort: source,
          collectionRouteArgs: routeArgs,
          timelineChannel: channel,
          logger: Logger('test'),
        );

    setUp(() {
      source = StubFileSourcePort();
      routeArgs = InMemoryCollectionRouteArgsStore();
      channel = _RecordingChannel();
    });

    test('a cancelled pick previews nothing', () async {
      final c = controller();
      expect(await c.pick(), isFalse);
      expect(source.lastExtensions, isNull, reason: 'any file can be picked');
    });

    test('pick → preview → confirm opens the collection', () async {
      source.path = await exportPath();
      final c = controller();
      expect(await c.pick(), isTrue);
      expect(c.state.status, ShareImportStatus.ready);
      expect(c.state.plan!.title, 'Trip to Kyoto');

      expect(await c.confirm(), 'trip');
      expect(routeArgs.collectionId, 'trip');
      expect(channel.events.single, isA<RefreshChannelEvent>());
      expect(await recipient.get(EntityType.collection, 'trip'), isNotNull);
    });

    test('an opened file is read from its path', () async {
      final c = controller();
      await c.open(await exportPath());
      expect(c.state.status, ShareImportStatus.ready);

      final missing = controller();
      await missing.open('gone.knitc');
      expect(missing.state.status, ShareImportStatus.failed);
      expect(missing.state.problem, ShareImportProblem.unreadable);
    });

    test('a refused file says so and cannot be confirmed', () async {
      await recipient.create(EntityType.collection, 'trip', {'title': 'Mine'});
      source.path = await exportPath();
      final c = controller();
      await c.pick();
      expect(c.state.problem, ShareImportProblem.refused);
      expect(await c.confirm(), isNull);
      expect(channel.events, isEmpty);
    });

    CollectionShareImportController stagedController() {
      final staged = SyncStoreCollectionShareImportRepository(
        graph: recipientGraph,
        scratch: DirectoryScratchSpace(() async => tmp),
      );
      return CollectionShareImportController(
        importRepository: staged,
        sourcePort: source,
        collectionRouteArgs: routeArgs,
        timelineChannel: channel,
        logger: Logger('test'),
      );
    }

    test('dispose without confirm drops the staged blobs', () async {
      final staging = Directory('${tmp.path}/knit-share-import');
      final c = stagedController();
      await c.open(await exportPath());
      expect(c.state.status, ShareImportStatus.ready);
      expect(staging.existsSync(), isTrue);

      c.dispose();
      await eventually(() => !staging.existsSync());
      expect(staging.existsSync(), isFalse);
    });

    test('dispose after an import leaves no staging dir', () async {
      final staging = Directory('${tmp.path}/knit-share-import');
      final c = stagedController();
      await c.open(await exportPath());
      expect(await c.confirm(), 'trip');

      c.dispose();
      await eventually(() => !staging.existsSync());
      expect(staging.existsSync(), isFalse);
    });

    test('a plan that lands after dispose is dropped', () async {
      final staging = Directory('${tmp.path}/knit-share-import');
      final c = stagedController();
      final reading = c.open(await exportPath());

      c.dispose();
      await reading;
      await eventually(() => !staging.existsSync());
      expect(staging.existsSync(), isFalse);
    });
  });

  test('CollectionShareFiles.matches by mime or .knitc name', () {
    expect(
      CollectionShareFiles.matches(name: 'x.bin', mime: kCollectionShareMime),
      isTrue,
    );
    expect(
      CollectionShareFiles.matches(
        name: 'Trip.KNITC',
        mime: 'application/octet-stream',
      ),
      isTrue,
    );
    expect(
      CollectionShareFiles.matches(name: 'photo.jpg', mime: 'image/jpeg'),
      isFalse,
    );
  });
}
