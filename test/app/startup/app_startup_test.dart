import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/app/startup/app_startup.dart';
import 'package:knit/app/startup/launch_destination.dart';
import 'package:knit/app/startup/startup_failure.dart';
import 'package:knit/app/startup/startup_state.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

import '../../fakes/fake_graph_initializer.dart';

/// [AppStartup] over a fake initializer binding an in-memory [SyncStore]:
/// the store is bound before the destination is read, a fresh device goes to
/// onboarding and an onboarded one to the timeline.
void main() {
  late AppGraph graph;
  late SyncStore store;
  late FakeGraphInitializer initializer;
  late AppStartup startup;

  setUp(() async {
    graph = AppGraph();
    store = SyncStore.inMemory();
    await store.open(provisionIdentity: false);
    initializer = FakeGraphInitializer(graph: graph, store: store);
    startup = AppStartup(
      graph: graph,
      initializer: initializer,
      logger: Logger('test'),
    );
  });

  Matcher readyFor(LaunchDestination destination) => isA<StartupReady>().having(
    (s) => s.destination,
    'destination',
    destination,
  );

  test('starts running, before anything is read', () {
    expect(startup.state, isA<StartupRunning>());
    expect(graph.isReady, isFalse);
  });

  test('a fresh device goes to onboarding', () async {
    await startup.start();

    expect(graph.isReady, isTrue);
    expect(startup.state, readyFor(LaunchDestination.onboarding));
  });

  test('an identity without a profile resumes onboarding', () async {
    await store.provisionIdentity();

    await startup.start();

    expect(startup.state, readyFor(LaunchDestination.onboarding));
  });

  test('an onboarded device goes to the timeline', () async {
    final pubkey = await store.provisionIdentity();
    await store.create(EntityType.profile, pubkey, {'nickname': 'mira'});

    await startup.start();

    expect(startup.state, readyFor(LaunchDestination.timeline));
  });

  test('a failed start can be retried', () async {
    initializer.failure = StartupFailure.storage;
    await startup.start();
    expect(startup.state, isA<StartupFailed>());

    initializer.failure = null;
    final retry = startup.start();
    expect(startup.state, isA<StartupRunning>());
    await retry;

    expect(startup.state, readyFor(LaunchDestination.onboarding));
    expect(initializer.initializeCalls, 2);
  });

  test('a start while one runs joins it', () async {
    initializer.hold = Completer<void>();

    final first = startup.start();
    final second = startup.start();
    initializer.hold?.complete();
    await Future.wait([first, second]);

    expect(initializer.initializeCalls, 1);
  });

  test('a start once ready does nothing', () async {
    await startup.start();
    var notified = 0;
    startup.addListener(() => notified++);

    await startup.start();

    expect(initializer.initializeCalls, 1);
    expect(notified, 0);
  });
}
