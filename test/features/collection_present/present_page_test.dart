import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/features/collection_present/collection_present_route.dart';
import 'package:knit/features/collection_present/present_page.dart';
import 'package:knit/features/collection_present/present_repository.dart';
import 'package:knit/features/collection_present/present_screen_hold.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/audio_playback/audio_playback.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

import '../../fakes/fake_audio_player.dart';
import '../../fakes/fake_present_progress_store.dart';
import '../../fakes/fake_present_screen.dart';
import '../../fakes/fake_url_opener.dart';
import 'present_support.dart';

/// A smoke test of the presentation page, routed as in the app: the title
/// slide, the resume offer, turning slides with the keyboard, the overlay's
/// position, following a "See also" chip into another presentation on top,
/// and the screen held while any presentation shows.
void main() {
  late FakePresentProgressStore progress;
  late FakePresentScreen screen;

  Future<void> pumpApp(WidgetTester tester) async {
    final opened = await tester.runAsync(openGraph);
    final store = opened!.store;
    await tester.runAsync(() async {
      await addCollection(
        store,
        'col',
        'Old town',
        description: 'A walk through it',
      );
      await addCard(store, 'intro', 'col', 'a1', text: 'Start at the gate');
      await addCard(store, 'part', 'col', 'a2', text: 'The square');
      await addCard(store, 'market', 'col', 'a3', text: 'Market on Fridays');
      await store.setCardsEmphasized(['part'], emphasized: true);
      await addCollection(store, 'museums', 'Museums');
      await addCard(store, 'm1', 'museums', 'b1', text: 'The city museum');
      await store.create(EntityType.link, 'l1', {
        'source_type': 'collection',
        'source_id': 'museums',
        'target_type': 'card',
        'target_id': 'market',
      });
    });
    final attachments = CountingAttachments();
    final presentations = PresentRepository(
      graph: opened.graph,
      logger: Logger('test'),
    );
    final hold = PresentScreenHold(screen);
    final images = AttachmentImageCache(attachmentReadRepository: attachments);
    final playback = AudioPlayback(
      player: FakeAudioPlayer(),
      attachments: attachments,
    );
    final urls = FakeUrlOpener();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push(PresentRoute.path('col')),
              child: const Text('Present'),
            ),
          ),
        ),
        GoRoute(
          path: PresentRoute.pattern,
          builder: (context, state) => PresentPage(
            collectionId: state.pathParameters['id'] ?? '',
            focusCardId: PresentRoute.focusCardOf(state.uri.queryParameters),
            presentedBelow: PresentRoute.presentedBelowOf(
              state.uri.queryParameters,
            ),
            presentations: presentations,
            progress: progress,
            screen: hold,
            images: images,
            playback: playback,
            urls: urls,
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    await tester.tap(find.text('Present'));
    await settle(tester);
  }

  setUp(() {
    progress = FakePresentProgressStore();
    screen = FakePresentScreen();
  });

  testWidgets('opens on the title slide and turns with the keyboard', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('Old town'), findsOneWidget);
    expect(find.text('A walk through it'), findsOneWidget);
    expect(find.text('Swipe up to start'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('Start at the gate'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('The square'), findsOneWidget);
    expect(find.text('Market on Fridays'), findsOneWidget);
    expect(progress.anchors['col'], 'part');
  });

  testWidgets('continues from the remembered slide', (tester) async {
    progress.anchors['col'] = 'part';
    await pumpApp(tester);

    await tester.tap(find.text('Continue from slide 3'));
    await tester.pumpAndSettle();
    expect(find.text('Market on Fridays'), findsOneWidget);
    // The overlay hides once the viewer moves on; a tap brings it back.
    await tester.tapAt(const Offset(200, 500));
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);
  });

  testWidgets('a See also chip presents its collection on top; closing it '
      'returns to the slide, and the screen is let go after the last', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(screen.calls, ['enter']);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('Market on Fridays'), findsOneWidget);

    await tester.tap(find.widgetWithText(ActionChip, 'Museums'));
    await settle(tester);
    expect(find.text('Swipe up to start'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Market on Fridays'), findsOneWidget);
    expect(find.text('Swipe up to start'), findsNothing);
    expect(screen.calls, ['enter']);

    // The overlay hid on the way down; bring it back to close.
    await tester.tapAt(const Offset(200, 500));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Present'), findsOneWidget);
    expect(screen.calls, ['enter', 'leave']);
  });
}

/// Lets the store reads finish (real async), then the frames.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}
