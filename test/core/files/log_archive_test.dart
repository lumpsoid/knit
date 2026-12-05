import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/attachments/domain/domain.dart';
import 'package:knit/core/files/files.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('log_archive_test');
  });

  tearDown(() {
    dir.deleteSync(recursive: true);
  });

  String zipPath() => '${dir.path}/archive.zip';

  String writeSource(String name, List<int> bytes) {
    return (File('${dir.path}/$name')..writeAsBytesSync(bytes)).path;
  }

  String stagingDir() {
    return (Directory('${dir.path}/staged')..createSync()).path;
  }

  test(
    'write then read round-trips manifest, log lines, extras and blobs',
    () async {
      final photo = Uint8List.fromList([1, 2, 3, 4, 5]);
      final note = Uint8List.fromList('hello hello hello hello'.codeUnits);
      final photoHash = await sha256Hex(photo);
      final noteHash = await sha256Hex(note);

      LogArchive.write(
        zipPath(),
        manifest: {'format': 'knit', 'version': 2},
        opLines: ['{"seq":1}', '{"seq":2}'],
        extras: {'identity.json': '{"k":1}'},
        blobs: [
          LogArchiveBlob(
            hash: photoHash,
            path: writeSource('photo.jpg', photo),
            stored: true,
          ),
          LogArchiveBlob(hash: noteHash, path: writeSource('note.bin', note)),
        ],
      );

      final contents = await LogArchive.read(
        zipPath(),
        extras: {'identity.json'},
        blobDir: stagingDir(),
      );

      expect(contents.manifest, {'format': 'knit', 'version': 2});
      expect(contents.opLines, ['{"seq":1}', '{"seq":2}']);
      expect(contents.extras, {'identity.json': '{"k":1}'});
      expect(contents.blobs.keys, unorderedEquals([photoHash, noteHash]));
      expect(File(contents.blobs[photoHash]!).readAsBytesSync(), photo);
      expect(File(contents.blobs[noteHash]!).readAsBytesSync(), note);
      expect(contents.mismatchedBlobs, isEmpty);
    },
  );

  test('stored and deflated blobs keep the old entry names', () async {
    final photo = Uint8List.fromList([9, 9, 9]);
    final note = Uint8List.fromList([7, 7, 7, 7]);
    final photoHash = await sha256Hex(photo);
    final noteHash = await sha256Hex(note);

    LogArchive.write(
      zipPath(),
      manifest: {'format': 'knit'},
      opLines: ['{"seq":1}'],
      extras: {'identity.json': '{}'},
      blobs: [
        LogArchiveBlob(
          hash: photoHash,
          path: writeSource('photo.jpg', photo),
          stored: true,
        ),
        LogArchiveBlob(hash: noteHash, path: writeSource('note.bin', note)),
      ],
    );

    final archive = ZipDecoder().decodeBytes(File(zipPath()).readAsBytesSync());
    expect(archive.files.map((file) => file.name).toList(), [
      'manifest.json',
      'log.jsonl',
      'identity.json',
      'blobs/$photoHash',
      'blobs/$noteHash',
    ]);
    // A decoded entry's compression is the zip method it was stored with.
    final methods = {
      for (final file in archive.files) file.name: file.compression,
    };
    expect(methods['manifest.json'], CompressionType.deflate);
    expect(methods['log.jsonl'], CompressionType.deflate);
    expect(methods['identity.json'], CompressionType.deflate);
    expect(methods['blobs/$photoHash'], CompressionType.none);
    expect(methods['blobs/$noteHash'], CompressionType.deflate);
  });

  test(
    'a file written by write decodes with ZipDecoder, names and bytes',
    () async {
      final photo = Uint8List.fromList([1, 2, 3]);
      final photoHash = await sha256Hex(photo);

      LogArchive.write(
        zipPath(),
        manifest: {'format': 'knit'},
        opLines: ['{"seq":1}', '{"seq":2}'],
        extras: {'identity.json': '{"k":1}'},
        blobs: [
          LogArchiveBlob(
            hash: photoHash,
            path: writeSource('photo.jpg', photo),
          ),
        ],
      );

      final archive = ZipDecoder().decodeBytes(
        File(zipPath()).readAsBytesSync(),
      );
      expect(archive.files.map((file) => file.name).toList(), [
        'manifest.json',
        'log.jsonl',
        'identity.json',
        'blobs/$photoHash',
      ]);
      expect(
        utf8.decode(archive.findFile('log.jsonl')!.content),
        '{"seq":1}\n{"seq":2}',
      );
      expect(archive.findFile('blobs/$photoHash')!.content, photo);
    },
  );

  test('an archive in the old shape reads back through read', () async {
    final photo = Uint8List.fromList([4, 5, 6]);
    final photoHash = await sha256Hex(photo);

    File(zipPath()).writeAsBytesSync(
      ZipEncoder().encode(
        Archive()
          ..addFile(ArchiveFile.string('manifest.json', '{"format":"knit"}'))
          ..addFile(ArchiveFile.string('log.jsonl', '{"seq":1}'))
          ..addFile(ArchiveFile.string('identity.json', '{}'))
          ..addFile(ArchiveFile.bytes('blobs/$photoHash', photo)),
      ),
    );

    final contents = await LogArchive.read(
      zipPath(),
      extras: {'identity.json'},
      blobDir: stagingDir(),
    );
    expect(contents.manifest, {'format': 'knit'});
    expect(contents.opLines, ['{"seq":1}']);
    expect(contents.extras, {'identity.json': '{}'});
    expect(File(contents.blobs[photoHash]!).readAsBytesSync(), photo);
    expect(contents.mismatchedBlobs, isEmpty);
  });

  test('read without blobDir stages nothing', () async {
    final photo = Uint8List.fromList([1, 2, 3]);
    final photoHash = await sha256Hex(photo);

    LogArchive.write(
      zipPath(),
      manifest: {'format': 'knit'},
      opLines: ['{"seq":1}'],
      blobs: [
        LogArchiveBlob(hash: photoHash, path: writeSource('photo.jpg', photo)),
      ],
    );

    final contents = await LogArchive.read(zipPath());
    expect(contents.opLines, ['{"seq":1}']);
    expect(contents.blobs, isEmpty);
    expect(contents.mismatchedBlobs, isEmpty);
  });

  test('a blob whose bytes do not match its name is reported', () async {
    final bytes = Uint8List.fromList([1, 2, 3]);

    LogArchive.write(
      zipPath(),
      manifest: {'format': 'knit'},
      opLines: const [],
      blobs: [LogArchiveBlob(hash: 'h-1', path: writeSource('bad.bin', bytes))],
    );

    final contents = await LogArchive.read(zipPath(), blobDir: stagingDir());
    expect(contents.blobs.keys, ['h-1']);
    expect(File(contents.blobs['h-1']!).readAsBytesSync(), bytes);
    expect(contents.mismatchedBlobs, {'h-1'});
  });

  test('unsafe blob names are skipped', () async {
    final zipBytes = ZipEncoder().encode(
      Archive()
        ..addFile(ArchiveFile.string('manifest.json', '{}'))
        ..addFile(ArchiveFile.bytes('blobs/ok', [2]))
        ..addFile(ArchiveFile.bytes('blobs/../evil', [1])),
    );
    File(zipPath()).writeAsBytesSync(zipBytes);

    final staged = stagingDir();
    final contents = await LogArchive.read(zipPath(), blobDir: staged);
    expect(contents.blobs.keys, ['ok']);
    expect(File(contents.blobs['ok']!).readAsBytesSync(), [2]);
    expect(File('${dir.path}/evil').existsSync(), isFalse);
  });

  test(
    'a missing file is a FileSystemException, not a corrupt archive',
    () async {
      await expectLater(
        LogArchive.read(zipPath()),
        throwsA(isA<FileSystemException>()),
      );
    },
  );

  test('junk and a missing manifest are FormatExceptions', () async {
    File(zipPath()).writeAsBytesSync([1, 2, 3, 4]);
    await expectLater(
      LogArchive.read(zipPath()),
      throwsA(isA<FormatException>()),
    );

    File(zipPath()).writeAsBytesSync(
      ZipEncoder().encode(
        Archive()..addFile(ArchiveFile.string('log.jsonl', 'x')),
      ),
    );
    await expectLater(
      LogArchive.read(zipPath()),
      throwsA(isA<FormatException>()),
    );
  });
}
