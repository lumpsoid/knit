import 'package:knit/app/app_config.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/app/startup/graph_initializer.dart';
import 'package:knit/app/startup/in_memory_graph_initializer.dart';
import 'package:knit/app/startup/sqflite_graph_initializer.dart';

/// Dependency-graph resolvers (composition.md §2): pure functions of [AppConfig]
/// that pick concrete implementations. They read no globals and do no I/O — the
/// I/O happens inside the resolved object's own methods.

GraphInitializer resolveGraphInitializer(AppConfig config, AppGraph graph) =>
    switch (config.environment) {
      AppEnvironment.prod => SqfliteGraphInitializer(graph: graph),
      AppEnvironment.dev => InMemoryGraphInitializer(graph: graph),
    };
