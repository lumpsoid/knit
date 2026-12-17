import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Until every page is on go_router, the stack mixes path pages with pages
/// pushed by `Navigator`. These pin the rules `router.dart` relies on:
///
/// - a root swap goes through the router (`context.go`); a path pushed over a
///   root replaced by `Navigator.pushReplacement` is lost and `/` rebuilt;
/// - a path page pushed over a path root pops back to it;
/// - `Navigator.pushAndRemoveUntil` may remove a path page (widget taps);
/// - `context.go` from a `Navigator` page above a path root drops that page;
/// - a path pushed from a `Navigator` page above a path root lands on top and
///   pops back to that page, with its result.
void main() {
  late int launches;
  late GoRouter router;

  Future<void> boot(WidgetTester tester) async {
    launches = 0;
    router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) {
            launches++;
            return const _Launch();
          },
        ),
        GoRoute(path: '/home', builder: (context, state) => const _Home()),
        GoRoute(
          path: '/leaf',
          builder: (context, state) => const Scaffold(body: Text('leaf')),
        ),
        GoRoute(
          path: '/start',
          builder: (context, state) => const Scaffold(body: Text('start')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

  NavigatorState navigator(WidgetTester tester) =>
      tester.state<NavigatorState>(find.byType(Navigator));

  testWidgets('a path pushed over the root swapped by go pops back to it', (
    tester,
  ) async {
    await boot(tester);
    expect(find.text('home'), findsOneWidget);

    await tester.tap(find.text('open leaf'));
    await tester.pumpAndSettle();
    expect(find.text('leaf'), findsOneWidget);

    navigator(tester).pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.text('leaf'), findsNothing);
    expect(launches, 1);
  });

  testWidgets('pushAndRemoveUntil the home route removes a path page', (
    tester,
  ) async {
    await boot(tester);
    await tester.tap(find.text('open leaf'));
    await tester.pumpAndSettle();

    final home = router.routerDelegate.navigatorKey.currentState;
    expect(home, isNotNull);
    home?.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('widget tap')),
      ),
      (route) => route.isFirst,
    );
    await tester.pumpAndSettle();
    expect(find.text('widget tap'), findsOneWidget);

    navigator(tester).pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.text('leaf', skipOffstage: false), findsNothing);

    await tester.tap(find.text('open leaf'));
    await tester.pumpAndSettle();
    expect(find.text('leaf'), findsOneWidget);
  });

  testWidgets('go from a Navigator page over the root swaps the whole stack', (
    tester,
  ) async {
    await boot(tester);
    await tester.tap(find.text('open imperative'));
    await tester.pumpAndSettle();
    expect(find.text('imperative'), findsOneWidget);

    await tester.tap(find.text('imperative'));
    await tester.pumpAndSettle();
    expect(find.text('start'), findsOneWidget);
    expect(find.text('home', skipOffstage: false), findsNothing);
    expect(find.text('imperative', skipOffstage: false), findsNothing);
    expect(launches, 1);
  });

  testWidgets('a path pushed from a Navigator page pops back to that page', (
    tester,
  ) async {
    await boot(tester);
    await tester.tap(find.text('open imperative'));
    await tester.pumpAndSettle();

    final imperative = tester.element(find.text('imperative'));
    final popped = imperative.push<String>('/leaf');
    await tester.pumpAndSettle();
    expect(find.text('leaf'), findsOneWidget);

    navigator(tester).pop('done');
    await tester.pumpAndSettle();
    expect(await popped, 'done');
    expect(find.text('imperative'), findsOneWidget);

    navigator(tester).pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(launches, 1);
  });
}

class _Launch extends StatefulWidget {
  const _Launch();

  @override
  State<_Launch> createState() => _LaunchState();
}

class _LaunchState extends State<_Launch> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go('/home');
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        const Text('home'),
        TextButton(
          onPressed: () => context.push('/leaf'),
          child: const Text('open leaf'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => context.go('/start'),
                  child: const Text('imperative'),
                ),
              ),
            ),
          ),
          child: const Text('open imperative'),
        ),
      ],
    ),
  );
}
