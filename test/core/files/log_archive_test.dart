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
  });

  test(
    'a file written by write decodes with the old in-memory decode',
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

      final entries = LogArchive.decode(
        File(zipPath()).readAsBytesSync(),
        extras: {'identity.json'},
      );
      expect(entries.manifest, {'format': 'knit'});
      expect(entries.opLines, ['{"seq":1}', '{"seq":2}']);
      expect(entries.extras, {'identity.json': '{"k":1}'});
      expect(entries.blobs.keys, [photoHash]);
      expect(entries.blobs[photoHash], photo);
    },
  );

  test('an archive from encode reads back through read', () async {
    final photo = Uint8List.fromList([4, 5, 6]);
    final photoHash = await sha256Hex(photo);

    File(zipPath()).writeAsBytesSync(
      LogArchive.encode(
        LogArchiveEntries(
          manifest: {'format': 'knit'},
          opLines: ['{"seq":1}'],
          blobs: {photoHash: photo},
          extras: {'identity.json': '{}'},
        ),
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
        ..addFile(ArchiveFile.bytes('blobs/../evil', [1])),
    );
    File(zipPath()).writeAsBytesSync(zipBytes);

    final contents = await LogArchive.read(zipPath(), blobDir: stagingDir());
    expect(contents.blobs, isEmpty);
    expect(File('${dir.path}/evil').existsSync(), isFalse);
  });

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
