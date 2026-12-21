import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/app/incoming/onboard_requests_gate.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_write_repository.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/collection_widgets/collection_widgets.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_request.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/shared/incoming_share/incoming_shares.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';

import '../../fakes/fake_collection_widget_host.dart';
import '../../fakes/fake_incoming_share_source.dart';

void main() {
  late FakeCollectionWidgetHost host;
  late FakeIncomingShareSource source;
  late IncomingShares shares;
  late CollectionWidgets widgets;

  // Built inside each testWidgets body: the processes' streams must live in
  // the test's fake-async zone, or the gate's continuations never run during
  // pumps. No store is bound: onboarding has none to read.
  Future<void> wire(WidgetTester tester) async {
    final graph = AppGraph();
    host = FakeCollectionWidgetHost();
    source = FakeIncomingShareSource();
    shares = IncomingShares(source: source);
    widgets = CollectionWidgets(
      host: host,
      graph: graph,
      collections: CollectionsRepository(
        graph: graph,
        attachments: SyncStoreAttachmentWriteRepository(
          graph: graph,
          ids: const UuidIdGenerator(),
        ),
      ),
    );
    await shares.start();
    await widgets.start();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OnboardRequestsGate(
          shares: shares,
          widgets: widgets,
          child: const Scaffold(body: Text('onboard')),
        ),
      ),
    );
  }

  testWidgets('a share is dropped with a message', (tester) async {
    await wire(tester);
    source.share(const [SharedText('a note')]);
    await tester.pumpAndSettle();

    expect(find.text('Save to Knit'), findsNothing);
    expect(
      find.text("Set up Knit first — the shared item wasn't saved"),
      findsOneWidget,
    );
    expect(shares.take(), isNull);
  });

  testWidgets('configuring a widget asks to set up Knit first', (tester) async {
    await wire(tester);
    host.tap(const ConfigureWidgetRequest(3));
    await tester.pumpAndSettle();

    expect(find.text('Choose a collection for the widget'), findsNothing);
    expect(
      find.text('Set up Knit first, then tap the widget again'),
      findsOneWidget,
    );
    expect(widgets.take(), isNull);
    expect(host.published, isEmpty);
  });

  testWidgets('a tap on a set-up widget just lands in onboarding', (
    tester,
  ) async {
    await wire(tester);
    host.tap(const QuickInputRequest('a'));
    await tester.pumpAndSettle();

    expect(find.text('onboard'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(widgets.take(), isNull);
  });
}
