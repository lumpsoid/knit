import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/collection_share/domain/domain.dart';
import 'package:knit/features/collection_share/infra/infra.dart';
import 'package:knit/sync/sync.dart';

import 'share_fixture.dart';

void main() {
  late SyncStoreCollectionMarkdownExportRepository repository;

  setUp(() async {
    final sender = await device('mira');
    await seedTrip(sender);
    final graph = graphOf(sender);
    await graph.blobStore.put('h-1', Uint8List.fromList([7, 8, 9]));
    repository = SyncStoreCollectionMarkdownExportRepository(graph: graph);
  });

  group('SyncStoreCollectionMarkdownExportRepository', () {
    test('media off writes a .md with the rendered collection', () async {
      final file = (await repository.export(
        'trip',
        includeMedia: false,
        labels: MarkdownLabels.english,
      )).getOrThrow();
      expect(file.fileName, 'Trip to Kyoto.md');
      expect(file.mimeType, 'text/markdown');
      expect(file.extension, 'md');
      expect(
        File(file.path).readAsStringSync(),
        '# Trip to Kyoto\n\n---\n\nc1\n\n- → c2 (in Trip to Kyoto)\n\n'
        '---\n\nc2\n\n---\n\nc3\n\n*[photo]*\n',
      );
    });

    test('media on writes a .zip with the .md and its media', () async {
      final file = (await repository.export(
        'trip',
        includeMedia: true,
        labels: MarkdownLabels.english,
      )).getOrThrow();
      expect(file.fileName, 'Trip to Kyoto.zip');
      expect(file.mimeType, 'application/zip');
      expect(file.extension, 'zip');

      final archive = ZipDecoder().decodeBytes(
        File(file.path).readAsBytesSync(),
      );
      final markdown = utf8.decode(
        archive.findFile('Trip to Kyoto.md')!.content,
      );
      expect(markdown, contains('![](Trip%20to%20Kyoto-media/01-photo.png)'));
      expect(archive.findFile('Trip to Kyoto-media/01-photo.png')!.content, [
        7,
        8,
        9,
      ]);
    });

    test('media on with the blob missing writes a .md placeholder', () async {
      final sender = await device('mira');
      await seedTrip(sender);
      final file =
          (await SyncStoreCollectionMarkdownExportRepository(
                graph: graphOf(sender),
              ).export(
                'trip',
                includeMedia: true,
                labels: MarkdownLabels.english,
              ))
              .getOrThrow();
      expect(file.fileName, 'Trip to Kyoto.md');
      expect(File(file.path).readAsStringSync(), contains('*[photo]*'));
    });

    test('a broken link is left out of its card', () async {
      final sender = await device('mira');
      await seedTrip(sender);
      await sender.delete(EntityType.card, 'c2', physicalNowMs: 2000);
      final file =
          (await SyncStoreCollectionMarkdownExportRepository(
                graph: graphOf(sender),
              ).export(
                'trip',
                includeMedia: false,
                labels: MarkdownLabels.english,
              ))
              .getOrThrow();
      expect(
        File(file.path).readAsStringSync(),
        '# Trip to Kyoto\n\n---\n\nc1\n\n---\n\nc3\n\n*[photo]*\n',
      );
    });

    test('settled and emphasized cards are marked', () async {
      final sender = await device('mira');
      await seedTrip(sender);
      await sender.edit(EntityType.card, 'c2', {'settled_at': 5000});
      await sender.edit(EntityType.card, 'c1', {'emphasized_at': 5000});
      final file =
          (await SyncStoreCollectionMarkdownExportRepository(
                graph: graphOf(sender),
              ).export(
                'trip',
                includeMedia: false,
                labels: MarkdownLabels.english,
              ))
              .getOrThrow();
      expect(
        File(file.path).readAsStringSync(),
        '# Trip to Kyoto\n\n---\n\n**c1**\n\n- → c2 (in Trip to Kyoto)\n\n'
        '---\n\n~~c2~~\n\n---\n\nc3\n\n*[photo]*\n',
      );
    });

    test('labels reach the file', () async {
      final file = (await repository.export(
        'trip',
        includeMedia: false,
        labels: const MarkdownLabels(
          photo: 'фото',
          audio: 'a',
          file: 'f',
          card: 'c',
          untitled: 'u',
          within: 'в',
        ),
      )).getOrThrow();
      expect(File(file.path).readAsStringSync(), contains('*[фото]*'));
    });

    test('an unknown collection fails', () async {
      expect(
        (await repository.export(
          'nope',
          includeMedia: true,
          labels: MarkdownLabels.english,
        )).error,
        isA<CollectionShareExportFailure>(),
      );
    });

    test('discard deletes the file', () async {
      final file = (await repository.export(
        'trip',
        includeMedia: false,
        labels: MarkdownLabels.english,
      )).getOrThrow();
      expect(File(file.path).existsSync(), isTrue);
      await repository.discard(file);
      expect(File(file.path).existsSync(), isFalse);
    });
  });
}
