import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/files/files.dart';

void main() {
  late Directory root;
  late ScratchSpace space;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('knit_scratch_test_');
    space = DirectoryScratchSpace(() async => root);
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  group('DirectoryScratchSpace.fresh', () {
    test('returns an empty directory', () async {
      final path = await space.fresh('backup-export');
      await File('$path/stale.txt').writeAsString('old');

      final again = await space.fresh('backup-export');

      expect(again, path);
      expect(await Directory(path).exists(), isTrue);
      expect(await File('$path/stale.txt').exists(), isFalse);
    });

    test('purposes do not share a directory', () async {
      final backup = await space.fresh('backup-export');
      final share = await space.fresh('share-import');
      await File('$backup/keep.txt').writeAsString('kept');

      await space.fresh('share-import');

      expect(backup, isNot(share));
      expect(await File('$backup/keep.txt').exists(), isTrue);
    });

    test('two instances do not share a root', () async {
      final first = DirectoryScratchSpace.systemTemp();
      final second = DirectoryScratchSpace.systemTemp();

      final a = await first.fresh('backup-export');
      final b = await second.fresh('backup-export');
      addTearDown(() => Directory(a).parent.delete(recursive: true));
      addTearDown(() => Directory(b).parent.delete(recursive: true));

      expect(a, isNot(b));
    });
  });

  group('DirectoryScratchSpace.sweep', () {
    test('deletes knit- directories and keeps the rest', () async {
      final export = Directory('${root.path}/knit-backup-export')..createSync();
      File('${export.path}/a.zip').writeAsStringSync('zip');
      final share = Directory('${root.path}/knit-share-import')..createSync();
      File('${share.path}/h').writeAsStringSync('h');
      final other = Directory('${root.path}/other')..createSync();
      File('${other.path}/x').writeAsStringSync('x');
      final recording = File('${root.path}/knit-recording-1.m4a')
        ..writeAsStringSync('audio');

      await space.sweep();

      expect(export.existsSync(), isFalse);
      expect(share.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);
      expect(recording.existsSync(), isTrue);
    });

    test('fresh waits for a sweep still reading the root', () async {
      final gate = Completer<Directory>();
      final delayed = DirectoryScratchSpace(() => gate.future);
      final stale = Directory('${root.path}/knit-share-import')..createSync();
      File('${stale.path}/stale').writeAsStringSync('old');

      final sweeping = delayed.sweep();
      final freshing = delayed.fresh('share-import');
      gate.complete(root);
      final dir = await freshing;
      await sweeping;

      expect(Directory(dir).existsSync(), isTrue);
      expect(Directory(dir).listSync(), isEmpty);
    });

    test('a failing root does not throw', () async {
      final failing = DirectoryScratchSpace(
        () async => throw const FileSystemException('no temp'),
      );

      await expectLater(failing.sweep(), completes);
    });

    test('a missing root is fine', () async {
      final missing = DirectoryScratchSpace(
        () async => Directory('${root.path}/nope'),
      );

      await expectLater(missing.sweep(), completes);
    });
  });
}
