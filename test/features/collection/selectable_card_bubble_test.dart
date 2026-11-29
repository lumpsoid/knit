import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/collection/domain/collection_models.dart';
import 'package:knit/features/collection/presentation/widgets/card_bubble.dart';
import 'package:knit/l10n/app_localizations.dart';

/// A card's text is selectable in place (§4.2), and its tap still reaches the
/// card's own action: the actions sheet for a note, the link for a link card.
void main() {
  Widget bubble({
    required CardKind kind,
    required String text,
    required VoidCallback onTap,
    VoidCallback? onLinkTap,
    String? fileName,
    int? fileSize,
  }) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: CardBubble(
        cardId: '0192f1a2-3b4c-7def-8123-00000000000b',
        kind: kind,
        text: text,
        fileName: fileName,
        fileSize: fileSize,
        images: const [],
        onTap: onTap,
        onLinkTap: onLinkTap,
      ),
    ),
  );

  testWidgets('a note’s text is selectable and its tap opens the actions', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      bubble(
        kind: CardKind.text,
        text: 'Pack the tent',
        onTap: () {
          taps++;
        },
      ),
    );
    expect(
      find.widgetWithText(SelectableText, 'Pack the tent'),
      findsOneWidget,
    );

    await tester.tap(find.text('Pack the tent'));
    expect(taps, 1);
  });

  testWidgets('an empty note shows its placeholder as plain text', (
    tester,
  ) async {
    await tester.pumpWidget(
      bubble(kind: CardKind.text, text: '  ', onTap: () {}),
    );
    expect(find.byType(SelectableText), findsNothing);
    expect(find.text('Empty note'), findsOneWidget);
  });

  testWidgets('a link label is selectable and its tap opens the link', (
    tester,
  ) async {
    var linkTaps = 0;
    var taps = 0;
    await tester.pumpWidget(
      bubble(
        kind: CardKind.link,
        text: 'example.com',
        onTap: () {
          taps++;
        },
        onLinkTap: () {
          linkTaps++;
        },
      ),
    );
    expect(find.widgetWithText(SelectableText, 'example.com'), findsOneWidget);

    await tester.tap(find.text('example.com'));
    expect(linkTaps, 1);
    expect(taps, 0);
  });

  testWidgets('a file caption is selectable and its tap opens the actions', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      bubble(
        kind: CardKind.file,
        text: 'Boarding pass',
        fileName: 'pass.pdf',
        fileSize: 1024,
        onTap: () {
          taps++;
        },
      ),
    );
    expect(
      find.widgetWithText(SelectableText, 'Boarding pass'),
      findsOneWidget,
    );

    await tester.tap(find.text('Boarding pass'));
    expect(taps, 1);
  });
}
