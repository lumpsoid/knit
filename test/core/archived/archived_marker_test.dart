import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/archived/archived_marker.dart';
import 'package:knit/features/collection/presentation/widgets/link_tile_frame.dart';
import 'package:knit/features/connections/presentation/widgets/connection_collection_row.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The feed's link tile and the Connections collection row draw the one
/// shared Archived marker (§3.4), and only for an archived target.
void main() {
  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );

  Widget tile({required bool archived}) => LinkTileFrame(
    imageBytes: null,
    glyph: Icons.folder_outlined,
    lines: const [Text('Trips')],
    semanticLabel: 'Open collection',
    onTap: () {},
    archived: archived,
  );

  Widget row({required bool archived}) => ConnectionCollectionRow(
    title: 'Trips',
    cardCount: 3,
    coverBytes: null,
    linkCount: 1,
    onOpen: () {},
    onDrill: () {},
    onMore: () {},
    archived: archived,
  );

  testWidgets('the link tile draws it for an archived target', (tester) async {
    await pump(tester, tile(archived: false));
    expect(find.byType(ArchivedMarker), findsNothing);

    await pump(tester, tile(archived: true));
    expect(find.byType(ArchivedMarker), findsOneWidget);
    expect(find.text('Archived'), findsOneWidget);
  });

  testWidgets('the Connections row draws it for an archived target', (
    tester,
  ) async {
    await pump(tester, row(archived: false));
    expect(find.byType(ArchivedMarker), findsNothing);

    await pump(tester, row(archived: true));
    expect(find.byType(ArchivedMarker), findsOneWidget);
    expect(find.text('Archived'), findsOneWidget);
  });
}
