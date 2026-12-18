import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/files/infra/infra.dart';
import 'package:knit/shared/backup/backup_archive_codec.dart';
import 'package:knit/shared/backup/models/backup_manifest.dart';

void main() {
  const codec = BackupArchiveCodec();

  late Directory tmp;
  late Directory staged;
  late String zipPath;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('backup-codec-');
    staged = await Directory('${tmp.path}/staged').create();
    zipPath = '${tmp.path}/bundle.zip';
  });

  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  BackupManifest manifest({
    String format = kBackupFormat,
    int version = kBackupVersion,
  }) => BackupManifest(
    format: format,
    version: version,
    createdAtMs: 123,
    author: 'abcd1234',
    opCount: 2,
    blobCount: 1,
  );

  test('round-trips manifest, op lines, and blobs', () async {
    final opLines = ['{"a":1}', '{"b":2}'];
    final blobSource = '${tmp.path}/source-hash1';
    File(blobSource).writeAsBytesSync([1, 2, 3, 4]);

    codec.write(
      zipPath,
      manifest: manifest(),
      opLines: opLines,
      blobs: [LogArchiveBlob(hash: 'hash1', path: blobSource)],
    );
    final parsed = await codec.read(zipPath, blobDir: staged.path);

    expect(parsed.manifest.format, kBackupFormat);
    expect(parsed.manifest.version, kBackupVersion);
    expect(parsed.manifest.author, 'abcd1234');
    expect(parsed.opLines, opLines);
    expect(parsed.blobs.keys, ['hash1']);
    expect(File(parsed.blobs['hash1']!).readAsBytesSync(), [1, 2, 3, 4]);
  });

  test('round-trips an empty bundle (no ops, no blobs)', () async {
    codec.write(
      zipPath,
      manifest: manifest(),
      opLines: const [],
      blobs: const [],
    );
    final parsed = await codec.read(zipPath, blobDir: staged.path);

    expect(parsed.opLines, isEmpty);
    expect(parsed.blobs, isEmpty);
  });

  test('read rejects bytes that are not a zip', () async {
    File(zipPath).writeAsBytesSync([1, 2, 3, 4, 5]);

    await expectLater(
      codec.read(zipPath, blobDir: staged.path),
      throwsFormatException,
    );
  });

  test('read rejects a zip without a manifest', () async {
    final archive = Archive()..addFile(ArchiveFile.string('log.jsonl', 'x'));
    File(
      zipPath,
    ).writeAsBytesSync(Uint8List.fromList(ZipEncoder().encode(archive)));

    await expectLater(
      codec.read(zipPath, blobDir: staged.path),
      throwsFormatException,
    );
  });

  test('read rejects an unrecognized format', () async {
    codec.write(
      zipPath,
      manifest: manifest(format: 'something-else'),
      opLines: const [],
      blobs: const [],
    );

    await expectLater(
      codec.read(zipPath, blobDir: staged.path),
      throwsFormatException,
    );
  });

  test('read rejects a future bundle version', () async {
    codec.write(
      zipPath,
      manifest: manifest(version: kBackupVersion + 1),
      opLines: const [],
      blobs: const [],
    );

    await expectLater(
      codec.read(zipPath, blobDir: staged.path),
      throwsFormatException,
    );
  });
}
