import 'package:go_router/go_router.dart';
import 'package:knit/app/dependencies.dart';
import 'package:knit/features/app_launch/presentation/app_launch_page.dart';
import 'package:knit/features/onboard/presentation/onboard_page.dart';
import 'package:knit/features/onboard/presentation/onboard_route.dart';
import 'package:knit/features/profile/profile_page.dart';
import 'package:knit/features/profile/profile_route.dart';
import 'package:knit/features/timeline/presentation/timeline_page.dart';
import 'package:knit/features/timeline/presentation/timeline_route.dart';

/// The only place that maps a path to a page, and the only reader of
/// [Dependencies]. Pages not migrated yet are still pushed with `Navigator`
/// from the Timeline onward; each moves here when its feature migrates.
///
/// Every root swap (launch → Onboard or Timeline, Onboard → Timeline, an
/// identity reset → Onboard) goes through `context.go`: a path pushed over a
/// root that `Navigator.pushReplacement` swapped is lost, and `/` rebuilt
/// (`test/app/router_mixed_navigation_test.dart`).
GoRouter buildRouter(Dependencies dependencies) => GoRouter(
  routes: [
    GoRoute(path: '/', builder: (context, state) => const AppLaunchPage()),
    GoRoute(
      path: OnboardRoute.path,
      builder: (context, state) => const OnboardPage(),
    ),
    GoRoute(
      path: TimelineRoute.path,
      builder: (context, state) => const TimelinePage(),
    ),
    GoRoute(
      path: ProfileRoute.path,
      builder: (context, state) => ProfilePage(profiles: dependencies.profiles),
    ),
  ],
);
