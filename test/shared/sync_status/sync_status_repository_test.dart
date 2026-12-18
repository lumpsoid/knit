import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/shared/sync_status/models/sync_status.dart';
import 'package:knit/shared/sync_status/sync_status_repository.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// The repository over an in-memory [SyncStore]: with no relay, every local
/// op is unacked (§6.6), so the pending count is the number of local writes.
void main() {
  late SyncStore store;
  late SyncStatusRepository status;
  late List<SyncStatus> seen;

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open();
    status = SyncStatusRepository(
      graph: AppGraph()..bindStore(store),
      logger: Logger('test'),
    );
    seen = [];
    status.watch().listen(seen.add);
    await pumpEventQueue();
  });

  test('watching starts unknown and reads nothing', () {
    expect(seen, [isA<SyncStatusUnknown>()]);
  });

  test('a refresh shows the unacked local writes', () async {
    await status.refresh();
    await store.create(EntityType.collection, 'col', {'title': 'C'});
    await status.refresh();
    await pumpEventQueue();

    expect(seen.skip(1), [
      isA<SyncStatusKnown>()
          .having((s) => s.pending, 'pending', 0)
          .having((s) => s.allShared, 'allShared', isTrue),
      isA<SyncStatusKnown>()
          .having((s) => s.pending, 'pending', 1)
          .having((s) => s.allShared, 'allShared', isFalse),
    ]);
  });

  test('an unchanged count is not emitted again', () async {
    await status.refresh();
    await status.refresh();
    await pumpEventQueue();

    expect(seen, hasLength(2));
  });

  test('a refresh while one runs joins it', () {
    expect(identical(status.refresh(), status.refresh()), isTrue);
  });

  test('a late watcher gets the cached status first', () async {
    await status.refresh();
    final cached = await status.watch().first;

    expect(cached, const SyncStatusKnown(0));
  });

  test('an unbound store is unavailable', () async {
    final unbound = SyncStatusRepository(
      graph: AppGraph(),
      logger: Logger('test'),
    );

    await unbound.refresh();

    expect(await unbound.watch().first, isA<SyncStatusUnavailable>());
  });
}
