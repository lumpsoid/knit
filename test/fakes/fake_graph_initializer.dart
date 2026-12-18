import 'dart:async';

import 'package:knit/app/app_graph.dart';
import 'package:knit/app/startup/graph_initializer.dart';
import 'package:knit/app/startup/startup_failure.dart';
import 'package:knit/core/result.dart';
import 'package:knit/sync/sync.dart';

/// [GraphInitializer] that binds [store] into [graph], or answers with
/// [failure] when it is set. Waits on [hold] when one is set, so a test can
/// act while it runs.
final class FakeGraphInitializer implements GraphInitializer {
  FakeGraphInitializer({required this.graph, required this.store});

  final AppGraph graph;
  final SyncStore store;
  StartupFailure? failure;
  Completer<void>? hold;
  int initializeCalls = 0;

  @override
  Future<Result<void, StartupFailure>> initialize() async {
    initializeCalls++;
    await hold?.future;
    final failure = this.failure;
    if (failure != null) return Err(failure);
    graph.bindStore(store);
    return const Ok(null);
  }
}
