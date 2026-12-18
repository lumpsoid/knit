import 'package:knit/app/app_graph.dart';
import 'package:knit/app/startup/graph_initializer.dart';
import 'package:knit/app/startup/startup_failure.dart';
import 'package:knit/core/attachments/infra/in_memory_attachment_blob_store.dart';
import 'package:knit/core/result.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// The dev graph: a fully in-memory [SyncStore] (no SQLite, no platform
/// channel), so it runs on any platform. Identity is left to onboarding, so
/// every fresh run starts at the ceremony. Logs what it catches.
final class InMemoryGraphInitializer implements GraphInitializer {
  InMemoryGraphInitializer({required AppGraph graph, Logger? logger})
    : _graph = graph,
      _log = logger ?? Logger('knit.startup');

  final AppGraph _graph;
  final Logger _log;

  @override
  Future<Result<void, StartupFailure>> initialize() async {
    try {
      final store = SyncStore.inMemory();
      await store.open(provisionIdentity: false);
      _graph
        ..bindStore(store)
        ..bindBlobStore(InMemoryAttachmentBlobStore());
      return const Ok(null);
    } catch (e, st) {
      _log.severe('Opening the in-memory store failed', e, st);
      return const Err(StartupFailure.storage);
    }
  }
}
