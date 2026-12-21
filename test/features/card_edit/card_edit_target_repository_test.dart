import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/domain/picked_file.dart';
import 'package:knit/core/attachments/infra/in_memory_attachment_blob_store.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_write_repository.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/card_edit/domain/card_edit_target_failure.dart';
import 'package:knit/features/card_edit/infra/card_edit_target_repository.dart';
import 'package:knit/features/card_edit/presentation/card_edit_route_args.dart';
import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// Card Edit's by-id read over an in-memory [SyncStore]: the same input the
/// Collection page writes to the carrier.
void main() {
  late SyncStore store;
  late AppGraph graph;
  late CardEditTargetRepository targets;

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    await store.create(EntityType.collection, 'trip', {'title': 'Trip'});
    graph = AppGraph()
      ..bindStore(store)
      ..bindBlobStore(InMemoryAttachmentBlobStore());
    targets = CardEditTargetRepository(graph: graph, logger: Logger('test'));
  });

  test('reads a file card with its file and its marks', () async {
    final file =
        (await SyncStoreAttachmentWriteRepository(
              graph: graph,
              ids: const UuidIdGenerator(),
            ).createFromFile(
              PickedFile(
                bytes: Uint8List.fromList([1, 2, 3]),
                mime: 'application/pdf',
                name: 'ticket.pdf',
              ),
            ))
            .getOrThrow();
    await store.create(EntityType.card, 'c1', {
      'collection_id': 'trip',
      'kind': 'file',
      'text': 'tickets',
      'attachment_id': file,
      'settled_at': 1,
    }, position: 'a0');

    final read = await targets.read('c1');

    expect(read, isA<Ok<CardEditRouteArgs, CardEditTargetFailure>>());
    final args = (read as Ok<CardEditRouteArgs, CardEditTargetFailure>).value;
    expect(args.cardId, 'c1');
    expect(args.collectionId, 'trip');
    expect(args.initialText, 'tickets');
    expect(args.initialKind, CardKind.file);
    expect(args.initialAttachmentId, file);
    expect(args.initialAttachmentKind, CardKind.file);
    expect(args.initialFileName, 'ticket.pdf');
    expect(args.initialFileSize, 3);
    expect(args.initialSettled, isTrue);
    expect(args.initialEmphasized, isFalse);
  });

  test('a deleted card is missing', () async {
    await store.create(EntityType.card, 'c1', {
      'collection_id': 'trip',
      'kind': 'text',
      'text': 'gone',
    }, position: 'a0');
    await store.delete(EntityType.card, 'c1');

    expect(
      await targets.read('c1'),
      isA<Err<CardEditRouteArgs, CardEditTargetFailure>>().having(
        (e) => e.failure,
        'failure',
        CardEditTargetFailure.missing,
      ),
    );
  });

  test('a store error is a storage failure', () async {
    final unbound = CardEditTargetRepository(
      graph: AppGraph(),
      logger: Logger('test'),
    );

    expect(
      await unbound.read('c1'),
      isA<Err<CardEditRouteArgs, CardEditTargetFailure>>().having(
        (e) => e.failure,
        'failure',
        CardEditTargetFailure.storage,
      ),
    );
  });
}
