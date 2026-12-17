import 'package:knit/app/app_graph.dart';
import 'package:knit/features/profile/profile_repository.dart';

/// Every app-scope shared module, built once in `main` and handed to the
/// router, which passes each page what it needs. Tests build it with fakes
/// behind the real modules.
///
/// Holds only what migrated features use; unmigrated features are still wired
/// through their static scopes in `main`.
final class Dependencies {
  Dependencies({required this.graph, required this.profiles});

  /// The production graph. Which store backs it (in-memory or sqflite) is the
  /// `AppConfig`'s choice, made when App Launch initializes [graph].
  factory Dependencies.production() {
    final graph = AppGraph();
    return Dependencies(
      graph: graph,
      profiles: ProfileRepository(graph: graph),
    );
  }

  /// The store cell App Launch fills; read it only after launch completes.
  final AppGraph graph;

  /// This device's identity and nickname.
  final ProfileRepository profiles;
}
