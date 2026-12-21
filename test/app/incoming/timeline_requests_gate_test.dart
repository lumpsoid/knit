import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/app/incoming/timeline_requests_gate.dart';
import 'package:knit/core/attachments/attachments.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/features/collection/presentation/collection_route_args.dart';
import 'package:knit/features/collection_widget/collection_widget_targets_repository.dart';
import 'package:knit/features/share_capture/share_capture_repository.dart';
import 'package:knit/features/timeline/domain/timeline_channel.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/collection_widgets/collection_widgets.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_binding.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_request.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_tile.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/shared/incoming_share/incoming_shares.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';
import 'package:knit/sync/sync.dart';

import '../../fakes/fake_collection_widget_host.dart';
import '../../fakes/fake_incoming_share_source.dart';
import '../../support/links.dart';

final class _Channel implements TimelineChannelEmitter {
  final List<TimelineChannelEvent> events = [];

  @override
  void emit(TimelineChannelEvent event) => events.add(event);
}

void main() {
  late SyncStore store;
  late FakeCollectionWidgetHost host;
  late FakeIncomingShareSource source;
  late IncomingShares shares;
  late CollectionWidgets widgets;
  late InMemoryCollectionRouteArgsStore routeArgs;
  late _Channel timeline;

  const pickerTitle = 'Choose a collection for the widget';
  const removed =
      'That collection was removed — tap the widget to pick another';

  // Built inside each testWidgets body: the processes' streams must live in
  // the test's fake-async zone, or the gate's continuations never run during
  // pumps. The store is seeded with real async.
  Future<void> wire(
    WidgetTester tester, {
    List<CollectionWidgetBinding> placed = const [
      CollectionWidgetBinding(widgetId: 3),
    ],
  }) async {
    store = SyncStore.inMemory();
    await tester.runAsync(() async {
      await store.open();
      await seedCollection(store, 'a', 'Coffee');
    });
    final graph = AppGraph()
      ..bindStore(store)
      ..bindBlobStore(InMemoryAttachmentBlobStore());
    const ids = UuidIdGenerator();
    final attachments = SyncStoreAttachmentWriteRepository(
      graph: graph,
      ids: ids,
    );
    host = FakeCollectionWidgetHost(placed: List.of(placed));
    source = FakeIncomingShareSource();
    shares = IncomingShares(source: source);
    widgets = CollectionWidgets(
      host: host,
      graph: graph,
      collections: CollectionsRepository(
        graph: graph,
        attachments: attachments,
      ),
    );
    routeArgs = InMemoryCollectionRouteArgsStore();
    timeline = _Channel();
    await shares.start();
    await widgets.start();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TimelineRequestsGate(
          shares: shares,
          widgets: widgets,
          shareCapture: ShareCaptureRepository(
            graph: graph,
            ids: ids,
            attachments: attachments,
          ),
          widgetTargets: CollectionWidgetTargetsRepository(graph: graph),
          collectionRouteArgs: routeArgs,
          timeline: timeline,
          child: const Scaffold(body: Text('home')),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('mounting draws the tiles once', (tester) async {
    await wire(
      tester,
      placed: const [CollectionWidgetBinding(widgetId: 1, collectionId: 'a')],
    );

    expect(host.published.single, const [
      LiveCollectionWidgetTile(widgetId: 1, title: 'Coffee'),
    ]);
  });

  testWidgets('configure opens the picker; picking binds the widget and '
      'returns to the home screen', (tester) async {
    await wire(tester);
    host.tap(const ConfigureWidgetRequest(3));
    await tester.pumpAndSettle();

    expect(find.text(pickerTitle), findsOneWidget);
    await tester.tap(find.text('Coffee'));
    await tester.pumpAndSettle();

    expect(find.text(pickerTitle), findsNothing);
    expect(host.bound.single, (3, 'a', 'Coffee'));
    expect(host.returnedHome, 1);
  });

  testWidgets('a tap starts over from home instead of stacking on what the '
      'user left open', (tester) async {
    await wire(tester);
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('left open')),
          ),
        )
        .ignore();
    await tester.pumpAndSettle();

    host.tap(const ConfigureWidgetRequest(3));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coffee'));
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
    expect(find.text('left open', skipOffstage: false), findsNothing);
  });

  testWidgets('a removed collection stays home with a message', (tester) async {
    await wire(tester);
    host.tap(const OpenCollectionRequest('gone'));
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
    expect(find.text(removed), findsOneWidget);
    expect(routeArgs.collectionId, isEmpty);
  });

  testWidgets('quick input for a removed collection stays home with a '
      'message', (tester) async {
    await wire(tester);
    host.tap(const QuickInputRequest('gone'));
    await tester.pumpAndSettle();

    expect(find.text(removed), findsOneWidget);
    expect(routeArgs.quickInput, isFalse);
    expect(host.returnedHome, 0);
  });

  testWidgets('a share opens capture; saving confirms with Open and '
      'refreshes the Timeline', (tester) async {
    await wire(tester);
    source.share(const [SharedText('a note')]);
    await tester.pumpAndSettle();

    expect(find.text('Save to Knit'), findsOneWidget);
    expect(find.text('a note'), findsOneWidget);

    await tester.tap(find.text('Coffee'));
    await tester.pumpAndSettle();

    expect(find.text('Save to Knit'), findsNothing);
    expect(find.text('Saved 1 card to “Coffee”'), findsOneWidget);
    expect(find.widgetWithText(SnackBarAction, 'Open'), findsOneWidget);
    expect(timeline.events.single, isA<RefreshChannelEvent>());
    expect(shares.take(), isNull);
    expect(source.resets, 1);
    final feed = await tester.runAsync(() => store.feed('a'));
    expect(feed?.single.content['text'], 'a note');
  });

  testWidgets('closing capture without saving still refreshes the '
      'Timeline', (tester) async {
    await wire(tester);
    source.share(const [SharedText('a note')]);
    await tester.pumpAndSettle();

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    expect(find.text('Save to Knit'), findsNothing);
    expect(find.textContaining('Saved'), findsNothing);
    expect(timeline.events.single, isA<RefreshChannelEvent>());
  });
}
