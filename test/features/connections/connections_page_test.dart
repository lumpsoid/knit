import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache_state.dart';
import 'package:knit/core/recents/recents.dart';
import 'package:knit/features/card_links/domain/card_links_failure.dart';
import 'package:knit/features/card_links/domain/card_links_models.dart';
import 'package:knit/features/card_links/domain/card_links_write_repository.dart';
import 'package:knit/features/card_links/domain/link_targets_read_repository.dart';
import 'package:knit/features/card_links/presentation/card_links_controller.dart';
import 'package:knit/features/collection/presentation/collection_route_args.dart';
import 'package:knit/features/connections/domain/connections_failure.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/features/connections/domain/connections_read_repository.dart';
import 'package:knit/features/connections/domain/mention_read_repository.dart';
import 'package:knit/features/connections/domain/unlinked_mentions.dart';
import 'package:knit/features/connections/presentation/connections_action.dart';
import 'package:knit/features/connections/presentation/connections_controller.dart';
import 'package:knit/features/connections/presentation/connections_page.dart';
import 'package:knit/features/connections/presentation/connections_route_args.dart';
import 'package:knit/features/connections/presentation/connections_scope.dart';
import 'package:knit/features/connections/presentation/widgets/connection_card_row.dart';
import 'package:knit/features/connections/presentation/widgets/connection_collection_row.dart';
import 'package:knit/features/connections/presentation/widgets/connection_row_sheet.dart';
import 'package:knit/features/connections/presentation/widgets/connections_breadcrumb.dart';
import 'package:knit/features/connections/presentation/widgets/mention_row.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:result_dart/result_dart.dart';

/// The Connections page's rows, header and sheet (§4.4) over fake ports: a
/// row tap opens the endpoint in its collection, the "⇄ N" pill drills in,
/// long-press and ⋮ open one sheet, Remove offers Undo, an imported link
/// can't be removed, and a settled card's row is faded. A "Mentioned in" row
/// quotes the card with the title highlighted, and its Link moves the card
/// into "Linked from", whose row flashes once.
class _Read implements ConnectionsReadRepository {
  _Read(this.byId);
  final Map<String, ConnectionsData> byId;

  @override
  Future<Result<ConnectionsData, ConnectionsFailure>> loadConnections(
    ConnectedEntityKind kind,
    String id,
  ) async => Ok(byId[id]!);
}

/// The Bacalhau card names "Lisbon 2027" without linking, until [linked].
class _Mentioning implements MentionReadRepository {
  bool linked = false;

  @override
  Future<Result<MentionCorpus, ConnectionsFailure>> loadMentionCorpus(
    String collectionId,
  ) async => Ok(
    MentionCorpus(
      cards: const [
        MentionCandidate(
          cardId: 'bacalhau',
          collectionId: 'recipes',
          collectionTitle: 'Recipes',
          text: _bacalhauText,
          updatedAtMs: 1,
          canLink: true,
        ),
      ],
      linkedCardIds: linked ? const {'bacalhau'} : const <String>{},
    ),
  );
}

const _bacalhauText = 'Bacalhau à Brás, as we had in lisbon 2027 at the tasca';

/// Lisbon before and after the Bacalhau card links to it.
class _LinkingRead implements ConnectionsReadRepository {
  _LinkingRead(this.mentions);
  final _Mentioning mentions;

  @override
  Future<Result<ConnectionsData, ConnectionsFailure>> loadConnections(
    ConnectedEntityKind kind,
    String id,
  ) async => Ok(
    mentions.linked
        ? ConnectionsData(
            focusKind: _lisbon.focusKind,
            focusId: _lisbon.focusId,
            focus: _lisbon.focus,
            outgoing: _lisbon.outgoing,
            incoming: [
              ..._lisbon.incoming,
              const ConnectionItem(
                linkId: 'link-new',
                direction: ConnectionDirection.incoming,
                otherKind: ConnectedEntityKind.card,
                otherId: 'bacalhau',
                preview: CardEndpointPreview(
                  text: _bacalhauText,
                  collectionId: 'recipes',
                  collectionTitle: 'Recipes',
                ),
                linkCount: 1,
                ownSource: true,
              ),
            ],
          )
        : _lisbon,
  );
}

class _NoMentions implements MentionReadRepository {
  @override
  Future<Result<MentionCorpus, ConnectionsFailure>> loadMentionCorpus(
    String collectionId,
  ) async => const Ok(MentionCorpus(cards: [], linkedCardIds: <String>{}));
}

class _UnusedTargets implements LinkTargetsReadRepository {
  @override
  Future<Result<List<LinkTarget>, CardLinksFailure>> loadCollections() =>
      throw UnimplementedError();

  @override
  Future<Result<List<CardInCollection>, CardLinksFailure>> loadAllCards() =>
      throw UnimplementedError();

  @override
  Future<Result<List<LinkTarget>, CardLinksFailure>> loadCards(
    String collectionId,
  ) => throw UnimplementedError();

  @override
  Future<Result<LinkedTargets, CardLinksFailure>> loadLinkedTargets(
    String cardId,
  ) => throw UnimplementedError();
}

class _Write implements CardLinksWriteRepository {
  final removed = <String>[];
  final added = <(String, String)>[];

  /// Called on every link written.
  void Function()? onLink;

  @override
  Future<Result<String, CardLinksFailure>> addLink({
    required ConnectedEntityKind sourceKind,
    required String sourceId,
    required ConnectedEntityKind targetKind,
    required String targetId,
  }) async {
    added.add((sourceId, targetId));
    onLink?.call();
    return const Ok('link-new');
  }

  @override
  Future<Result<LinksAdded, CardLinksFailure>> addLinks({
    required List<String> sourceIds,
    required ConnectedEntityKind targetKind,
    required String targetId,
  }) => throw UnimplementedError();

  @override
  Future<Result<LinksAdded, CardLinksFailure>> addLinksToNewCollection({
    required List<String> sourceIds,
    required String title,
  }) => throw UnimplementedError();

  @override
  Future<Result<String, CardLinksFailure>> removeLink(String linkId) async {
    removed.add(linkId);
    return Ok(linkId);
  }
}

class _Images implements AttachmentImageCache {
  @override
  final AttachmentImageCacheState state = AttachmentImageCacheState();

  @override
  int get idleBudgetBytes => 0;

  @override
  Future<void> show(Object owner, Iterable<String> attachmentIds) async {}

  @override
  void release(Object owner) {}

  @override
  void put(String attachmentId, Uint8List bytes) {}
}

class _CollectionArgs implements CollectionRouteArgsWriter {
  final opened = <(String, String?)>[];

  @override
  void open(
    String collectionId, {
    String? focusCardId,
    bool quickInput = false,
  }) => opened.add((collectionId, focusCardId));
}

/// Counts page pushes (not sheets), so a tap that leaves for the Collection
/// page is seen.
class _Pushes extends NavigatorObserver {
  int count = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) count++;
  }
}

const _lisbon = ConnectionsData(
  focusKind: ConnectedEntityKind.collection,
  focusId: 'lisbon',
  focus: CollectionEndpointPreview(title: 'Lisbon 2027', cardCount: 9),
  outgoing: [
    ConnectionItem(
      linkId: 'l-hotel',
      direction: ConnectionDirection.outgoing,
      otherKind: ConnectedEntityKind.card,
      otherId: 'hotel',
      preview: CardEndpointPreview(
        text: 'Hotel Alfama\nBooked 3 nights',
        collectionId: 'trips',
        collectionTitle: 'Trips',
      ),
      linkCount: 3,
      ownSource: true,
    ),
    ConnectionItem(
      linkId: 'l-recipes',
      direction: ConnectionDirection.outgoing,
      otherKind: ConnectedEntityKind.collection,
      otherId: 'recipes',
      preview: CollectionEndpointPreview(
        title: 'Recipes',
        cardCount: 31,
        archived: true,
      ),
      linkCount: 1,
      ownSource: true,
    ),
  ],
  incoming: [
    ConnectionItem(
      linkId: 'l-tram',
      direction: ConnectionDirection.incoming,
      otherKind: ConnectedEntityKind.card,
      otherId: 'tram',
      preview: CardEndpointPreview(
        text: 'Tram 28',
        collectionId: 'lisbon',
        collectionTitle: 'Lisbon 2027',
        settled: true,
      ),
      linkCount: 1,
      ownSource: true,
    ),
    ConnectionItem(
      linkId: 'l-ana',
      direction: ConnectionDirection.incoming,
      otherKind: ConnectedEntityKind.card,
      otherId: 'ana-tip',
      preview: CardEndpointPreview(
        text: 'Miradouro at sunset',
        collectionId: 'ana',
        collectionTitle: "Ana's tips",
        importedFrom: 'ana#3f2a',
      ),
      linkCount: 1,
    ),
  ],
);

const _hotel = ConnectionsData(
  focusKind: ConnectedEntityKind.card,
  focusId: 'hotel',
  focus: CardEndpointPreview(
    text: 'Hotel Alfama\nBooked 3 nights',
    collectionId: 'trips',
    collectionTitle: 'Trips',
  ),
  outgoing: [],
  incoming: [
    ConnectionItem(
      linkId: 'l-hotel',
      direction: ConnectionDirection.incoming,
      otherKind: ConnectedEntityKind.collection,
      otherId: 'lisbon',
      preview: CollectionEndpointPreview(title: 'Lisbon 2027', cardCount: 9),
      linkCount: 4,
      ownSource: true,
    ),
  ],
);

const _withBroken = ConnectionsData(
  focusKind: ConnectedEntityKind.collection,
  focusId: 'porto',
  focus: CollectionEndpointPreview(title: 'Porto', cardCount: 2),
  outgoing: [
    ConnectionItem(
      linkId: 'l-gone',
      direction: ConnectionDirection.outgoing,
      otherKind: ConnectedEntityKind.card,
      otherId: 'gone',
      preview: null,
      ownSource: true,
    ),
  ],
  incoming: [],
);

void main() {
  late _CollectionArgs collectionArgs;
  late _Write write;
  late _Pushes pushes;
  late ConnectionsController controller;

  Future<void> pumpPage(
    WidgetTester tester, {
    ConnectedEntityKind kind = ConnectedEntityKind.collection,
    String id = 'lisbon',
    ConnectionsReadRepository? read,
    MentionReadRepository? mentions,
    void Function()? onLink,
  }) async {
    tester.view.physicalSize = const Size(1260, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    collectionArgs = _CollectionArgs();
    write = _Write()..onLink = onLink;
    pushes = _Pushes();
    final images = _Images();
    ConnectionsScope.setFactory(
      () => controller = ConnectionsController(
        readRepository:
            read ??
            _Read({'lisbon': _lisbon, 'hotel': _hotel, 'porto': _withBroken}),
        mentionRepository: mentions ?? _NoMentions(),
        cardLinks: CardLinksController(
          readRepository: _UnusedTargets(),
          writeRepository: write,
          recentsReadRepository: InMemoryRecentTargetsRepository(),
          recentsWriteRepository: InMemoryRecentTargetsRepository(),
        ),
        imageCache: images,
      ),
    );
    ConnectionsScope.setRouteArgs(
      InMemoryConnectionsRouteArgsStore()..open(kind: kind, id: id, title: ''),
    );
    ConnectionsScope.setCollectionRouteArgsWriter(collectionArgs);
    ConnectionsScope.setImages(images.state);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: [pushes],
        home: const ConnectionsPage(),
      ),
    );
    await tester.pumpAndSettle();
    pushes.count = 0;
  }

  /// A tap that opens the Collection page: the carrier was written and the
  /// page pushed. (The Collection page itself isn't composed here, so its
  /// build error is taken and dropped.)
  Future<void> expectOpened(
    WidgetTester tester,
    (String, String?) target,
  ) async {
    await tester.pump();
    tester.takeException();
    expect(collectionArgs.opened.single, target);
    expect(pushes.count, 1);
  }

  testWidgets('the focus header names the collection', (tester) async {
    await pumpPage(tester);
    expect(find.text('Lisbon 2027'), findsWidgets);
    expect(find.text('Collection · 9 cards'), findsOneWidget);
    expect(find.text('Connections'), findsOneWidget);
  });

  testWidgets('a filter chip shows its list alone; empty ones get none', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(find.text('All 4'), findsOneWidget);
    expect(find.text('Links to 2'), findsOneWidget);
    expect(find.text('Linked from 2'), findsOneWidget);
    expect(find.textContaining('Mentions'), findsNothing);

    // The chip row scrolls sideways once the labels overflow.
    await tester.ensureVisible(find.text('Linked from 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Linked from 2'));
    await tester.pumpAndSettle();
    expect(find.text('Recipes'), findsNothing);
    expect(find.text('Tram 28'), findsOneWidget);

    await tester.ensureVisible(find.text('All 4'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All 4'));
    await tester.pumpAndSettle();
    expect(find.text('Recipes'), findsOneWidget);
  });

  testWidgets('a card row tap opens its collection on the card', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(find.text('Hotel Alfama'));
    await expectOpened(tester, ('trips', 'hotel'));
  });

  testWidgets('a collection row tap opens that collection', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('Recipes'));
    await expectOpened(tester, ('recipes', null));
  });

  testWidgets('the pill drills in and pushes a breadcrumb', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    final crumbs = tester.widget<ConnectionsBreadcrumb>(
      find.byType(ConnectionsBreadcrumb),
    );
    expect(crumbs.titles, ['Lisbon 2027', 'Hotel Alfama\nBooked 3 nights']);
    expect(find.text('Card · in Trips'), findsOneWidget);
    expect(collectionArgs.opened, isEmpty);
  });

  testWidgets('long-press and ⋮ open the same sheet', (tester) async {
    await pumpPage(tester);
    await tester.longPress(find.text('Hotel Alfama'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectionRowSheet), findsOneWidget);
    expect(find.text('Open in collection'), findsOneWidget);
    expect(find.text('Show its connections'), findsOneWidget);
    expect(find.text('Remove link'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectionRowSheet), findsNothing);

    await tester.tap(find.byTooltip('Link actions').first);
    await tester.pumpAndSettle();
    final sheet = tester.widget<ConnectionRowSheet>(
      find.byType(ConnectionRowSheet),
    );
    expect(sheet.title, 'Hotel Alfama\nBooked 3 nights');
    expect(sheet.outgoing, isTrue);
    expect(sheet.removable, isTrue);
  });

  testWidgets('the sheet opens the row in its collection, or drills', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.longPress(find.text('Hotel Alfama'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show its connections'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectionsBreadcrumb), findsOneWidget);

    await tester.longPress(
      find.descendant(
        of: find.byType(ConnectionCollectionRow),
        matching: find.text('Lisbon 2027'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open in collection'));
    await tester.pumpAndSettle();
    await expectOpened(tester, ('lisbon', null));
  });

  testWidgets('Remove deletes the link and offers Undo', (tester) async {
    await pumpPage(tester);
    await tester.longPress(find.text('Hotel Alfama'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove link'));
    await tester.pumpAndSettle();
    expect(write.removed, ['l-hotel']);
    expect(find.text('Link removed'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
  });

  testWidgets('a broken row is calm: dashed, muted, no error red', (
    tester,
  ) async {
    await pumpPage(tester, id: 'porto');
    expect(find.text('Deleted card'), findsOneWidget);
    expect(find.text('The linked card was deleted'), findsOneWidget);
    final context = tester.element(find.text('Deleted card'));
    final error = Theme.of(context).colorScheme.error;
    final title = tester.widget<Text>(find.text('Deleted card'));
    expect(title.style?.color, isNot(error));
    expect(title.style?.fontStyle, FontStyle.italic);
    final icon = tester.widget<Icon>(find.byIcon(Icons.link_off));
    expect(icon.color, isNot(error));
  });

  testWidgets('Clear acts at once and offers Undo, which re-links', (
    tester,
  ) async {
    await pumpPage(tester, id: 'porto');
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(write.removed, ['l-gone']);
    expect(find.text('Broken link cleared'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(write.added, [('porto', 'gone')]);
  });

  testWidgets('an imported row shows the disabled line, no Remove', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(
      find.textContaining('from ana#3f2a', findRichText: true),
      findsOneWidget,
    );
    await tester.longPress(find.text('Miradouro at sunset'));
    await tester.pumpAndSettle();
    expect(find.text('Remove link'), findsNothing);
    final line = find.ancestor(
      of: find.text("From an imported collection, can't be removed"),
      matching: find.byType(ListTile),
    );
    expect(tester.widget<ListTile>(line).enabled, isFalse);
  });

  testWidgets('a settled card row is faded', (tester) async {
    await pumpPage(tester);
    final fade = find.ancestor(
      of: find.text('Tram 28'),
      matching: find.byType(Opacity),
    );
    expect(tester.widget<Opacity>(fade.first).opacity, lessThan(1));
    expect(
      find.ancestor(
        of: find.text('Hotel Alfama'),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
  });

  testWidgets("a card focus's Open goes to its collection on the card", (
    tester,
  ) async {
    await pumpPage(tester, kind: ConnectedEntityKind.card, id: 'hotel');
    expect(find.text('Card · in Trips'), findsOneWidget);
    await tester.tap(find.text('Open'));
    await expectOpened(tester, ('trips', 'hotel'));
  });

  testWidgets("a collection focus's Open goes to the collection", (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(find.text('Open'));
    await expectOpened(tester, ('lisbon', null));
  });

  group('Mentioned in', () {
    late _Mentioning mentions;

    Future<void> pumpMentions(WidgetTester tester) {
      mentions = _Mentioning();
      return pumpPage(
        tester,
        read: _LinkingRead(mentions),
        mentions: mentions,
        onLink: () => mentions.linked = true,
      );
    }

    Color rowColor(WidgetTester tester) => tester
        .widget<Material>(
          find
              .ancestor(
                of: find.descendant(
                  of: find.byType(ConnectionCardRow),
                  matching: find.text(_bacalhauText),
                ),
                matching: find.byType(Material),
              )
              .first,
        )
        .color!;

    ColorScheme scheme(WidgetTester tester) =>
        Theme.of(tester.element(find.byType(ConnectionsPage))).colorScheme;

    testWidgets('a row quotes the card, highlights the title, names its '
        'collection and offers a tonal Link', (tester) async {
      await pumpMentions(tester);
      final row = find.byType(MentionRow);
      expect(row, findsOneWidget);

      final marked = <TextSpan>[];
      for (final rich in tester.widgetList<RichText>(
        find.descendant(of: row, matching: find.byType(RichText)),
      )) {
        rich.text.visitChildren((span) {
          if (span is TextSpan && span.style?.backgroundColor != null) {
            marked.add(span);
          }
          return true;
        });
      }
      expect(marked.single.text, 'lisbon 2027');
      expect(
        marked.single.style!.backgroundColor,
        scheme(tester).primaryContainer,
      );

      final quoteBar = find.descendant(
        of: row,
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              ((w.decoration as BoxDecoration).border as Border?)?.left.width ==
                  3,
        ),
      );
      expect(quoteBar, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text('in Recipes')),
        findsOneWidget,
      );
      expect(
        find.ancestor(
          of: find.text('Link'),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Link moves the card into Linked from, which flashes once', (
      tester,
    ) async {
      await pumpMentions(tester);
      await tester.tap(find.text('Link'));
      for (var i = 0; i < 10; i++) {
        if (find.byType(ConnectionCardRow).evaluate().length == 4) break;
        await tester.pump();
      }
      expect(find.byType(MentionRow), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ConnectionCardRow),
          matching: find.text(_bacalhauText),
        ),
        findsOneWidget,
      );
      // Drawn in the flash colour on the frame it appears...
      expect(rowColor(tester), scheme(tester).primaryContainer);
      await tester.pumpAndSettle();
      // ...then back to the row's surface, and the flag is cleared.
      expect(rowColor(tester), isNot(scheme(tester).primaryContainer));
      final settled = rowColor(tester);
      expect(controller.stateHolder.value.justLinkedCardId, isNull);

      // A later reload doesn't flash it again.
      controller.dispatch(const ReloadRequested());
      await tester.pump();
      expect(rowColor(tester), settled);
      await tester.pump(const Duration(milliseconds: 100));
      expect(rowColor(tester), settled);
      await tester.pumpAndSettle();
      expect(rowColor(tester), settled);
    });
  });
}
