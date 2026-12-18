import 'dart:async';

import 'package:knit/app/app_graph.dart';
import 'package:knit/shared/sync_status/models/sync_status.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// This device's [SyncStatus], over the change log's unacked ops
/// ([SyncStore.pendingCount], §6.6), cached once for the app.
///
/// Writes don't refresh it yet: whoever shows it calls [refresh]. The
/// push-on-change refresh arrives with the relay (cross_feature §1).
/// Never throws: a store error is logged here and becomes
/// [SyncStatusUnavailable].
final class SyncStatusRepository {
  SyncStatusRepository({required AppGraph graph, Logger? logger})
    : _graph = graph,
      _log = logger ?? Logger('knit.sync_status');

  /// Read lazily: the store is bound by App Launch, after this is built.
  final AppGraph _graph;
  final Logger _log;

  SyncStatus _status = const SyncStatusUnknown();
  final StreamController<SyncStatus> _changes =
      StreamController<SyncStatus>.broadcast();
  Future<void>? _reading;

  /// The cached status first, then each change. Watching reads nothing.
  Stream<SyncStatus> watch() => Stream.multi((out) {
    out.add(_status);
    final changes = _changes.stream.listen(out.add);
    out.onCancel = changes.cancel;
  });

  /// Re-reads the count; watchers see it if it changed. A call while a read
  /// runs joins it. Never throws.
  Future<void> refresh() =>
      _reading ??= _read().whenComplete(() => _reading = null);

  Future<void> _read() async {
    SyncStatus next;
    try {
      next = SyncStatusKnown(await _graph.store.pendingCount());
    } catch (e, st) {
      _log.severe('Pending count read failed', e, st);
      next = const SyncStatusUnavailable();
    }
    if (next == _status) return;
    _status = next;
    _changes.add(next);
  }
}
