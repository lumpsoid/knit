import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/app/device_eraser.dart';
import 'package:knit/core/result.dart';
import 'package:knit/core/attachments/attachments.dart';
import 'package:knit/core/files/domain/domain.dart';
import 'package:knit/core/files/infra/infra.dart';
import 'package:knit/shared/backup/backup_failure.dart';
import 'package:knit/shared/backup/models/kdf_params.dart';
import 'package:knit/shared/backup/models/restore_kind.dart';
import 'package:knit/shared/backup/models/import_summary.dart';
import 'package:knit/shared/backup/argon2_identity_key_cipher.dart';
import 'package:knit/shared/backup/backup_archive_codec.dart';
import 'package:knit/shared/backup/models/backup_manifest.dart';
import 'package:knit/shared/backup/models/parsed_backup.dart';
import 'package:knit/shared/backup/backup_export_repository.dart';
import 'package:knit/shared/backup/backup_import_repository.dart';
import 'package:knit/sync/sync.dart';

/// Tiny Argon2id settings so the tests don't spend seconds per derivation.
final testCipher = Argon2IdentityKeyCipher(
  params: const KdfParams(memoryKib: 8, iterations: 1, parallelism: 1),
);

const passphrase = 'correct horse';

BackupExportRepository exporter(AppGraph graph) =>
    BackupExportRepository(graph: graph, cipher: testCipher);

BackupImportRepository importer(AppGraph graph, {ScratchSpace? scratch}) =>
    BackupImportRepository(
      graph: graph,
      eraser: DeviceEraser(graph: graph),
      cipher: testCipher,
      scratch: scratch,
    );

/// The value of an [Ok], failing the test on an [Err].
T unwrap<T>(Result<T, BackupFailure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final failure) => fail('expected Ok, got $failure'),
};

/// The failure of an [Err], or null on an [Ok].
BackupFailure? failureOf(Result<Object?, BackupFailure> result) =>
    switch (result) {
      Ok() => null,
      Err(:final failure) => failure,
    };

/// Stage the bundle file at [path] onto [graph] and merge it (the
/// same-identity restore).
Future<ImportSummary> mergeInto(AppGraph graph, String path) async {
  final repo = importer(graph);
  final staged = unwrap(await repo.stage(path));
  expect(staged.kind, RestoreKind.merge);
  return unwrap(await repo.merge(staged));
}

/// The staged blobs of a read bundle, as the codec's write takes them.
List<LogArchiveBlob> _blobsOf(ParsedBackup parsed) => [
  for (final entry in parsed.blobs.entries)
    LogArchiveBlob(hash: entry.key, path: entry.value),
];

void main() {
  const colId = 'col-1';
  const cardId = 'card-1';
  const attId = 'att-1';
  final blobBytes = Uint8List.fromList([10, 20, 30, 40, 50]);

  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('backup-round-trip-');
  });

  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  /// Read the bundle file at [path], its blobs staged under [tmp].
  Future<ParsedBackup> readBackup(String path) =>
      const BackupArchiveCodec().read(path, blobDir: tmp.path);

  /// A fresh in-memory graph (store + blob store), with identity provisioned.
  Future<AppGraph> emptyGraph({String identity = 'fake'}) async {
    final graph = AppGraph()
      ..bindStore(
        SyncStore.inMemory(signer: FakeSigner(identitySeed: identity)),
      )
      ..bindBlobStore(InMemoryAttachmentBlobStore());
    await graph.store.open();
    return graph;
  }

  /// Seed a graph with one collection, one card, and one image attachment whose
  /// bytes live in the blob store under their real content hash.
  Future<AppGraph> seededGraph() async {
    final graph = await emptyGraph();
    final store = graph.store;
    await store.create(EntityType.collection, colId, {'title': 'Espresso'});
    await store.create(EntityType.card, cardId, {
      'kind': 'text',
      'collection_id': colId,
      'text': 'hello',
    }, position: 'a0');
    final hash = await sha256Hex(blobBytes);
    await store.create(EntityType.attachment, attId, {
      'kind': 'image',
      'mime': 'image/png',
      'content_hash': hash,
      'size': blobBytes.length,
      'name': null,
    });
    await graph.blobStore.put(hash, blobBytes);
    return graph;
  }

  test('export → import reproduces the projection and the blobs', () async {
    final src = await seededGraph();
    final hash = await sha256Hex(blobBytes);

    final export = await exporter(src).exportAll(passphrase);
    final archive = unwrap(export);

    final dst = await emptyGraph();
    final summary = await mergeInto(dst, archive.path);

    // Three signed ops (collection, card, attachment), all applied; one blob.
    expect(summary.opsApplied, 3);
    expect(summary.opsDeduped, 0);
    expect(summary.opsQuarantined, 0);
    expect(summary.blobsRestored, 1);
    expect(summary.blobsMismatched, 0);

    final collections = await dst.store.readAll(EntityType.collection);
    expect(collections.single.content['title'], 'Espresso');

    final feed = await dst.store.feed(colId);
    expect(feed.single.content['text'], 'hello');

    final attachment = await dst.store.get(EntityType.attachment, attId);
    expect(attachment, isNotNull);
    expect(attachment!.content[AttachmentSchema.colContentHash], hash);

    expect(await dst.blobStore.readBytes(hash), equals(blobBytes));
  });

  test('re-importing the same bundle dedups every op (idempotent)', () async {
    final src = await seededGraph();
    final archive = unwrap(await exporter(src).exportAll(passphrase));

    final dst = await emptyGraph();
    await mergeInto(dst, archive.path);
    final second = await mergeInto(dst, archive.path);

    expect(second.opsApplied, 0);
    expect(second.opsDeduped, 3);
  });

  test(
    'a blob whose bytes do not match its hash is skipped, op still applies',
    () async {
      final src = await seededGraph();
      final archive = unwrap(await exporter(src).exportAll(passphrase));

      // Corrupt the blob bytes but keep its (now wrong) content-hash name.
      const codec = BackupArchiveCodec();
      final parsed = await codec.read(archive.path, blobDir: tmp.path);
      final blobs = <LogArchiveBlob>[];
      for (final e in parsed.blobs.entries) {
        final path = '${tmp.path}/tampered-${e.key}';
        File(path).writeAsBytesSync([...File(e.value).readAsBytesSync(), 99]);
        blobs.add(LogArchiveBlob(hash: e.key, path: path));
      }
      final tampered = '${tmp.path}/tampered.zip';
      codec.write(
        tampered,
        manifest: parsed.manifest,
        opLines: parsed.opLines,
        blobs: blobs,
      );

      final dst = await emptyGraph();
      final summary = await mergeInto(dst, tampered);

      expect(summary.blobsMismatched, 1);
      expect(summary.blobsRestored, 0);
      expect(summary.opsApplied, 3); // metadata ops still replay
    },
  );

  test('the export stores a jpeg as is and deflates a pdf', () async {
    final photo = Uint8List.fromList(List.filled(64, 3));
    final doc = Uint8List.fromList(List.filled(64, 5));
    final photoHash = await sha256Hex(photo);
    final docHash = await sha256Hex(doc);
    final graph = await emptyGraph();
    await graph.store.create(EntityType.attachment, 'att-jpeg', {
      'kind': 'image',
      'mime': 'image/jpeg',
      'content_hash': photoHash,
      'size': photo.length,
      'name': null,
    });
    await graph.store.create(EntityType.attachment, 'att-pdf', {
      'kind': 'file',
      'mime': 'application/pdf',
      'content_hash': docHash,
      'size': doc.length,
      'name': 'doc.pdf',
    });
    await graph.blobStore.put(photoHash, photo);
    await graph.blobStore.put(docHash, doc);

    final archive = unwrap(await exporter(graph).exportAll(passphrase));
    final zip = ZipDecoder().decodeBytes(File(archive.path).readAsBytesSync());
    final methods = {for (final file in zip.files) file.name: file.compression};
    expect(methods['blobs/$photoHash'], CompressionType.none);
    expect(methods['blobs/$docHash'], CompressionType.deflate);
  });

  test('a non-archive input fails with BackupCorruptArchiveFailure', () async {
    final junk = '${tmp.path}/junk.zip';
    File(junk).writeAsBytesSync([1, 2, 3, 4, 5]);

    final dst = await emptyGraph();
    final result = await importer(dst).stage(junk);

    expect(failureOf(result), BackupFailure.corrupt);
  });

  test('a refused backup leaves no staged blobs', () async {
    // The blob is staged before the manifest's format is checked.
    final blob = File('${tmp.path}/blob.src')..writeAsBytesSync(blobBytes);
    final hash = await sha256Hex(blobBytes);
    final foreign = '${tmp.path}/foreign.zip';
    const BackupArchiveCodec().write(
      foreign,
      manifest: BackupManifest(
        createdAtMs: 0,
        author: 'x',
        opCount: 0,
        blobCount: 1,
        format: 'not-knit',
      ),
      opLines: const [],
      blobs: [LogArchiveBlob(hash: hash, path: blob.path)],
    );

    final staging = Directory('${tmp.path}/knit-backup-import');
    final repo = importer(
      await emptyGraph(),
      scratch: DirectoryScratchSpace(() async => tmp),
    );
    final result = await repo.stage(foreign);

    expect(failureOf(result), BackupFailure.corrupt);
    expect(staging.existsSync(), isFalse);
  });

  test('discarding a staged backup drops its staged blobs', () async {
    final src = await seededGraph();
    final archive = unwrap(await exporter(src).exportAll(passphrase));

    final staging = Directory('${tmp.path}/knit-backup-import');
    final repo = importer(
      await emptyGraph(),
      scratch: DirectoryScratchSpace(() async => tmp),
    );
    final staged = unwrap(await repo.stage(archive.path));
    expect(staged.kind, RestoreKind.merge);
    expect(staging.existsSync(), isTrue);

    await repo.discard(staged);
    expect(staging.existsSync(), isFalse);
  });

  test('a merge leaves no staging dir', () async {
    final src = await seededGraph();
    final archive = unwrap(await exporter(src).exportAll(passphrase));

    final staging = Directory('${tmp.path}/knit-backup-import');
    final repo = importer(
      await emptyGraph(),
      scratch: DirectoryScratchSpace(() async => tmp),
    );
    final staged = unwrap(await repo.stage(archive.path));
    expect(staging.existsSync(), isTrue);
    final summary = unwrap(await repo.merge(staged));
    expect(summary.blobsRestored, 1);
    expect(staging.existsSync(), isFalse);

    await repo.discard(staged);
  });

  test('a wrong passphrase keeps the staged blobs for a retry', () async {
    final src = await seededGraph();
    final archive = unwrap(await exporter(src).exportAll(passphrase));

    final staging = Directory('${tmp.path}/knit-backup-import');
    final repo = importer(
      await emptyGraph(identity: 'other'),
      scratch: DirectoryScratchSpace(() async => tmp),
    );
    final staged = unwrap(await repo.stage(archive.path));
    expect(staged.kind, RestoreKind.replaceDevice);
    expect(staging.listSync(), isNotEmpty);

    final result = await repo.replaceDevice(staged, 'wrong horse');
    expect(failureOf(result), BackupFailure.wrongPassphrase);
    expect(staging.existsSync(), isTrue);

    await repo.discard(staged);
    expect(staging.existsSync(), isFalse);
  });

  test("a deleted attachment's blob is left out", () async {
    final src = await seededGraph();
    final gone = Uint8List.fromList([7, 7, 7]);
    final goneHash = await sha256Hex(gone);
    await src.store.create(EntityType.attachment, 'att-gone', {
      'kind': 'image',
      'mime': 'image/png',
      'content_hash': goneHash,
      'size': gone.length,
      'name': null,
    });
    await src.blobStore.put(goneHash, gone);
    await src.store.delete(EntityType.attachment, 'att-gone');

    final archive = unwrap(await exporter(src).exportAll(passphrase));
    final blobs = (await readBackup(archive.path)).blobs;

    expect(blobs.containsKey(goneHash), isFalse);
    expect(blobs.keys, unorderedEquals([await sha256Hex(blobBytes)]));
  });

  group('the bundle carries the keypair', () {
    test('the exported identity is sealed, not in the clear', () async {
      final src = await seededGraph();
      final archive = unwrap(await exporter(src).exportAll(passphrase));

      final sealed = (await readBackup(archive.path)).identity!;
      final keypair = await src.store.exportKeypair();
      expect(sealed.publicKeyHex, keypair.publicKeyHex);
      expect(sealed.cipherText, isNot(equals(keypair.secretKey)));
    });

    test('another identity plans as a device replace', () async {
      final src = await seededGraph();
      final archive = unwrap(await exporter(src).exportAll(passphrase));

      final dst = await emptyGraph(identity: 'other');
      final staged = unwrap(await importer(dst).stage(archive.path));
      expect(staged.kind, RestoreKind.replaceDevice);
    });

    test('replacing a device adopts the key and drops its old data', () async {
      final src = await seededGraph();
      final srcAuthor = await src.store.authorPubkey();
      final archive = unwrap(await exporter(src).exportAll(passphrase));

      final dst = await emptyGraph(identity: 'other');
      await dst.store.create(EntityType.collection, 'mine', {'title': 'Old'});
      final repo = importer(dst);
      final staged = unwrap(await repo.stage(archive.path));

      final summary = unwrap(await repo.replaceDevice(staged, passphrase));

      expect(summary.opsApplied, 3);
      expect(await dst.store.authorPubkey(), srcAuthor);
      final titles = (await dst.store.readAll(
        EntityType.collection,
      )).map((c) => c.content['title']);
      expect(titles, ['Espresso']);
      // New writes are signed by the adopted key and verify as such.
      await dst.store.create(EntityType.collection, 'next', {'title': 'New'});
      final latest = (await dst.store.get(EntityType.collection, 'next'))!;
      expect(latest.author, srcAuthor);
    });

    test('a wrong passphrase fails and leaves the device untouched', () async {
      final src = await seededGraph();
      final archive = unwrap(await exporter(src).exportAll(passphrase));

      final dst = await emptyGraph(identity: 'other');
      final authorBefore = await dst.store.authorPubkey();
      await dst.store.create(EntityType.collection, 'mine', {'title': 'Old'});
      final repo = importer(dst);
      final staged = unwrap(await repo.stage(archive.path));

      final result = await repo.replaceDevice(staged, 'wrong horse');

      expect(failureOf(result), BackupFailure.wrongPassphrase);
      expect(await dst.store.authorPubkey(), authorBefore);
      expect(await dst.store.readAll(EntityType.collection), hasLength(1));
    });

    test('a device without an identity restores the bundle\'s', () async {
      final src = await seededGraph();
      final archive = unwrap(await exporter(src).exportAll(passphrase));

      final dst = AppGraph()
        ..bindStore(SyncStore.inMemory(signer: FakeSigner(identitySeed: 'x')))
        ..bindBlobStore(InMemoryAttachmentBlobStore());
      await dst.store.open(provisionIdentity: false);
      final repo = importer(dst);
      final staged = unwrap(await repo.stage(archive.path));
      expect(staged.kind, RestoreKind.replaceDevice);

      unwrap(await repo.replaceDevice(staged, passphrase));

      expect(await dst.store.hasIdentity(), isTrue);
      expect(await dst.store.authorPubkey(), await src.store.authorPubkey());
    });

    test('a v1 bundle (no keypair) cannot set up a fresh device', () async {
      final src = await seededGraph();
      final archive = unwrap(await exporter(src).exportAll(passphrase));
      const codec = BackupArchiveCodec();
      final parsed = await readBackup(archive.path);
      final v1 = '${tmp.path}/v1.zip';
      codec.write(
        v1,
        manifest: parsed.manifest,
        opLines: parsed.opLines,
        blobs: _blobsOf(parsed),
      );

      final dst = AppGraph()
        ..bindStore(SyncStore.inMemory(signer: FakeSigner(identitySeed: 'x')))
        ..bindBlobStore(InMemoryAttachmentBlobStore());
      await dst.store.open(provisionIdentity: false);
      final staged = unwrap(await importer(dst).stage(v1));
      expect(staged.kind, RestoreKind.missingIdentity);
    });
  });
}
