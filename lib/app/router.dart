import 'package:go_router/go_router.dart';
import 'package:knit/app/dependencies.dart';
import 'package:knit/features/app_launch/presentation/app_launch_page.dart';

/// The only place that maps a path to a page, and the only reader of
/// [Dependencies]. Pages not migrated yet are still pushed with `Navigator`
/// from App Launch onward; each moves here when its feature migrates.
GoRouter buildRouter(Dependencies dependencies) => GoRouter(
  routes: [
    GoRoute(path: '/', builder: (context, state) => const AppLaunchPage()),
  ],
);
