import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/infra/in_memory_attachment_blob_store.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_write_repository.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/features/collection/presentation/collection_route.dart';
import 'package:knit/features/search/search_page.dart';
import 'package:knit/features/search/search_repository.dart';
import 'package:knit/features/search/search_route.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

import '../../support/links.dart';

/// The Search page's wiring: the "Linked to…" chips and picker (§4.1), and
/// where a tapped hit goes (§4.2), over an in-memory store.
void main() {
  late SyncStore store;
  late AppGraph graph;

  Future<void> seed(WidgetTester tester) => tester.runAsync(() async {
    store = SyncStore.inMemory();
    await store.open();
    graph = AppGraph()
      ..bindStore(store)
      ..bindBlobStore(InMemoryAttachmentBlobStore());
    var now = 1000000;
    for (final (id, title) in [
      ('recipes', 'Recipes'),
      ('veg', 'Vegetarian'),
      ('quick', 'Quick'),
    ]) {
      await store.create(EntityType.collection, id, {
        'title': title,
        'cover_attachment_id': null,
      }, physicalNowMs: now += 1000);
    }
    for (final (id, text, links) in [
      ('soup', 'Soup', ['veg', 'quick']),
      ('salad', 'Salad', ['veg']),
      ('steak', 'Steak', ['quick']),
    ]) {
      await store.create(
        EntityType.card,
        id,
        {'collection_id': 'recipes', 'kind': 'text', 'text': text},
        position: 'a0',
        physicalNowMs: now += 1000,
      );
      for (final target in links) {
        await store.create(EntityType.link, '$id-$target', {
          'source_type': 'card',
          'source_id': id,
          'target_type': 'collection',
          'target_id': target,
          'label': null,
        }, physicalNowMs: now += 1000);
      }
    }
  });

  /// A router with a home page that pushes [searchPath] and shows what it
  /// popped with, the Search page, and a stand-in Collection page.
  Future<void> pumpApp(WidgetTester tester, String searchPath) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => _Home(searchPath: searchPath),
        ),
        GoRoute(
          path: SearchRoute.pattern,
          builder: (context, state) => SearchPage(
            scopeCollectionId: SearchRoute.scopeOf(state.uri.queryParameters),
            linkedCollectionId: SearchRoute.linkedToOf(
              state.uri.queryParameters,
            ),
            search: SearchRepository(graph: graph, logger: Logger('test')),
            collections: CollectionsRepository(
              graph: graph,
              attachments: SyncStoreAttachmentWriteRepository(
                graph: graph,
                ids: const UuidIdGenerator(),
              ),
              logger: Logger('test'),
            ),
            links: linksOver(graph),
          ),
        ),
        GoRoute(
          path: CollectionRoute.pattern,
          builder: (context, state) => Text(
            'collection ${state.pathParameters['id']} '
            'card ${CollectionRoute.focusCardOf(state.uri.queryParameters)}',
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    await tester.tap(find.text('search'));
    await tester.pumpAndSettle();
  }

  testWidgets('browses a tag at once; the picker and ✕ edit the filter', (
    tester,
  ) async {
    await seed(tester);
    await pumpApp(tester, SearchRoute.path(linkedTo: 'veg'));

    expect(find.text('→ Vegetarian'), findsOneWidget);
    expect(find.text('Salad'), findsOneWidget);
    expect(find.text('Soup'), findsOneWidget);
    expect(find.text('Steak'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Salad')).dy,
      lessThan(tester.getTopLeft(find.text('Soup')).dy),
    );

    await tester.tap(find.text('Linked to…'));
    await tester.pumpAndSettle();
    expect(find.text('Chosen'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Quick'),
        matching: find.text('Choose'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('→ Quick'), findsOneWidget);
    expect(find.text('Soup'), findsOneWidget);
    expect(find.text('Salad'), findsNothing);

    await tester.tap(find.byTooltip('Remove from filter').first);
    await tester.pumpAndSettle();
    expect(find.text('→ Vegetarian'), findsNothing);
    expect(find.text('Steak'), findsOneWidget);
    expect(find.text('Soup'), findsOneWidget);
  });

  testWidgets('a hit in the scope collection pops with the card to reveal', (
    tester,
  ) async {
    await seed(tester);
    await pumpApp(tester, SearchRoute.path(inCollection: 'recipes'));
    expect(find.text('In: Recipes'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'soup');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Soup'));
    await tester.pumpAndSettle();

    expect(find.text('popped soup'), findsOneWidget);
  });

  testWidgets('a hit elsewhere opens its collection by path', (tester) async {
    await seed(tester);
    await pumpApp(tester, SearchRoute.path());

    await tester.enterText(find.byType(TextField), 'salad');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salad'));
    await tester.pumpAndSettle();

    expect(find.text('collection recipes card salad'), findsOneWidget);
  });
}

final class _Home extends StatefulWidget {
  const _Home({required this.searchPath});

  final String searchPath;

  @override
  State<_Home> createState() => _HomeState();
}

final class _HomeState extends State<_Home> {
  String? _popped;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        TextButton(
          onPressed: () async {
            final popped = await context.push<String>(widget.searchPath);
            if (mounted) setState(() => _popped = popped);
          },
          child: const Text('search'),
        ),
        Text('popped $_popped'),
      ],
    ),
  );
}
