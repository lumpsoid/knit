import 'package:flutter/foundation.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/app/startup/graph_initializer.dart';
import 'package:knit/app/startup/launch_destination.dart';
import 'package:knit/app/startup/startup_state.dart';
import 'package:knit/core/result.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// Owns the launch order: bring the store up, then pick the first page. The
/// router redirects every path to the launch page until [state] is
/// [StartupReady], so no feature reads the store before it is bound.
///
/// App-wide: built once with the `Dependencies`, never disposed.
final class AppStartup extends ChangeNotifier {
  AppStartup({
    required AppGraph graph,
    required GraphInitializer initializer,
    Logger? logger,
  }) : _graph = graph,
       _initializer = initializer,
       _log = logger ?? Logger('knit.startup');

  final AppGraph _graph;
  final GraphInitializer _initializer;
  final Logger _log;

  StartupState _state = const StartupRunning();
  StartupState get state => _state;

  Future<void>? _starting;

  void _emit(StartupState next) {
    _state = next;
    notifyListeners();
  }

  /// Brings the store up and picks the first page into [state]. Does nothing
  /// once ready; a call while one runs joins it; after a failure it tries
  /// again. Never throws.
  Future<void> start() {
    if (_state is StartupReady) return Future.value();
    return _starting ??= _start().whenComplete(() => _starting = null);
  }

  Future<void> _start() async {
    if (_state is! StartupRunning) _emit(const StartupRunning());
    if (!_graph.isReady) {
      switch (await _initializer.initialize()) {
        case Ok():
          break;
        case Err():
          _emit(const StartupFailed());
          return;
      }
    }
    final destination = await _destination();
    _emit(
      destination == null ? const StartupFailed() : StartupReady(destination),
    );
  }

  /// Reads whether this device is onboarded; null when the store threw.
  Future<LaunchDestination?> _destination() async {
    try {
      final store = _graph.store;
      final hasIdentity = await store.hasIdentity();
      final profile = hasIdentity
          ? await store.get(EntityType.profile, await store.authorPubkey())
          : null;
      return LaunchDestination.of(
        hasIdentity: hasIdentity,
        hasProfile: profile != null && !profile.deleted,
      );
    } catch (e, st) {
      _log.severe('Reading the launch destination failed', e, st);
      return null;
    }
  }
}
