import 'package:go_router/go_router.dart';
import 'package:knit/app/dependencies.dart';
import 'package:knit/app/incoming/onboard_requests_gate.dart';
import 'package:knit/app/incoming/timeline_requests_gate.dart';
import 'package:knit/app/startup/launch_destination.dart';
import 'package:knit/app/startup/launch_page.dart';
import 'package:knit/app/startup/startup_state.dart';
import 'package:knit/features/card_edit/presentation/card_edit_by_id_page.dart';
import 'package:knit/features/card_edit/presentation/card_edit_route.dart';
import 'package:knit/features/card_reader/card_reader_page.dart';
import 'package:knit/features/card_reader/card_reader_route.dart';
import 'package:knit/features/collection/presentation/collection_by_id_page.dart';
import 'package:knit/features/collection/presentation/collection_route.dart';
import 'package:knit/features/collection_edit/collection_edit_page.dart';
import 'package:knit/features/collection_edit/collection_edit_route.dart';
import 'package:knit/features/collection_media/collection_media_page.dart';
import 'package:knit/features/collection_media/collection_media_route.dart';
import 'package:knit/features/collection_present/collection_present_route.dart';
import 'package:knit/features/collection_present/present_page.dart';
import 'package:knit/features/onboard/onboard_page.dart';
import 'package:knit/features/onboard/onboard_route.dart';
import 'package:knit/features/profile/profile_page.dart';
import 'package:knit/features/profile/profile_route.dart';
import 'package:knit/features/search/search_page.dart';
import 'package:knit/features/search/search_route.dart';
import 'package:knit/features/timeline/presentation/timeline_page.dart';
import 'package:knit/features/timeline/presentation/timeline_route.dart';

/// The only place that maps a path to a page, and the only reader of
/// [Dependencies]. Pages not migrated yet are still pushed with `Navigator`
/// from the Timeline onward; each moves here when its feature migrates.
///
/// Until [Dependencies.startup] is ready every path redirects to the launch
/// page at `/`, so no page reads the store before it is bound; once ready, `/`
/// redirects to the first page. Nothing goes back to `/` after that: the
/// destination is the one read at launch.
///
/// Every other root swap (Onboard → Timeline, an identity reset → Onboard)
/// goes through `context.go`: a path pushed over a root that
/// `Navigator.pushReplacement` swapped is lost, and `/` rebuilt. A path pushed
/// from a `Navigator` page lands above it and pops back to it
/// (`test/app/router_mixed_navigation_test.dart`).
GoRouter buildRouter(Dependencies dependencies) => GoRouter(
  refreshListenable: dependencies.startup,
  redirect: (context, state) {
    final atLaunch = state.matchedLocation == _launch;
    return switch (dependencies.startup.state) {
      StartupReady(:final destination) =>
        atLaunch ? _pathOf(destination) : null,
      StartupRunning() || StartupFailed() => atLaunch ? null : _launch,
    };
  },
  routes: [
    GoRoute(
      path: _launch,
      builder: (context, state) => LaunchPage(startup: dependencies.startup),
    ),
    GoRoute(
      path: OnboardRoute.path,
      // No identity yet: shares and widget taps are refused.
      builder: (context, state) => OnboardRequestsGate(
        shares: dependencies.incomingShares,
        widgets: dependencies.collectionWidgets,
        child: OnboardPage(
          profiles: dependencies.profiles,
          backupSource: dependencies.backupSource,
          backups: dependencies.backupImport,
        ),
      ),
    ),
    GoRoute(
      path: TimelineRoute.path,
      // Shares and widget taps open over the Timeline.
      builder: (context, state) => TimelineRequestsGate(
        shares: dependencies.incomingShares,
        widgets: dependencies.collectionWidgets,
        shareCapture: dependencies.shareCapture,
        widgetTargets: dependencies.collectionWidgetTargets,
        collectionRouteArgs: dependencies.collectionRouteArgs,
        timeline: dependencies.timelineChannel,
        child: const TimelinePage(),
      ),
    ),
    GoRoute(
      path: ProfileRoute.path,
      builder: (context, state) => ProfilePage(profiles: dependencies.profiles),
    ),
    GoRoute(
      path: CollectionRoute.pattern,
      builder: (context, state) => CollectionByIdPage(
        collectionId: state.pathParameters['id'] ?? '',
        focusCardId: CollectionRoute.focusCardOf(state.uri.queryParameters),
        routeArgs: dependencies.collectionRouteArgs,
      ),
    ),
    GoRoute(
      path: SearchRoute.pattern,
      builder: (context, state) => SearchPage(
        scopeCollectionId: SearchRoute.scopeOf(state.uri.queryParameters),
        linkedCollectionId: SearchRoute.linkedToOf(state.uri.queryParameters),
        search: dependencies.search,
        collections: dependencies.collections,
        links: dependencies.links,
      ),
    ),
    GoRoute(
      path: CollectionEditRoute.pattern,
      builder: (context, state) => CollectionEditPage(
        collectionId: state.pathParameters['id'] ?? '',
        collections: dependencies.collections,
        attachments: dependencies.attachments,
        picker: dependencies.imagePicker,
        images: dependencies.images,
        media: dependencies.collectionMedia,
      ),
    ),
    GoRoute(
      path: CollectionMediaRoute.pattern,
      builder: (context, state) => CollectionMediaPage(
        collectionId: state.pathParameters['id'] ?? '',
        media: dependencies.collectionMedia,
        attachments: dependencies.attachmentReads,
        images: dependencies.images,
        sharer: dependencies.cardSharer,
        urls: dependencies.urls,
        playback: dependencies.playback,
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
        presentations: dependencies.presentations,
        progress: dependencies.presentProgress,
        screen: dependencies.presentScreen,
        images: dependencies.images,
        playback: dependencies.playback,
        urls: dependencies.urls,
      ),
    ),
    GoRoute(
      path: CardEditRoute.pattern,
      builder: (context, state) => CardEditByIdPage(
        cardId: state.pathParameters['id'] ?? '',
        targets: dependencies.cardEditTargets,
      ),
    ),
    GoRoute(
      path: CardReaderRoute.pattern,
      builder: (context, state) => CardReaderPage(
        cardId: state.pathParameters['id'] ?? '',
        cards: dependencies.cardReader,
        urls: dependencies.urls,
      ),
    ),
  ],
);

const _launch = '/';

String _pathOf(LaunchDestination destination) => switch (destination) {
  LaunchDestination.onboarding => OnboardRoute.path,
  LaunchDestination.timeline => TimelineRoute.path,
};
