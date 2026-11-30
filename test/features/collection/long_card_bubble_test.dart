import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/collection/domain/collection_models.dart';
import 'package:knit/features/collection/presentation/widgets/card_bubble.dart';
import 'package:knit/features/collection/presentation/widgets/collapsible_card_text.dart';
import 'package:knit/l10n/app_localizations.dart';

/// A long card's text is cut in the feed and offers the reader (§4.2).
void main() {
  Widget bubble({
    required CardKind kind,
    required String text,
    VoidCallback? onReadMore,
    VoidCallback? onTap,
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
        onTap: onTap ?? () {},
        onLinkTap: onLinkTap,
        onReadMore: onReadMore,
      ),
    ),
  );

  final fortyLines = List.generate(40, (i) => 'line $i').join('\n');
  final fiveLines = List.generate(5, (i) => 'line $i').join('\n');

  testWidgets('a note longer than the feed shows is cut and offers Read more', (
    tester,
  ) async {
    await tester.pumpWidget(
      bubble(kind: CardKind.text, text: fortyLines, onReadMore: () {}),
    );
    expect(find.text('Read more'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CollapsibleCardText),
        matching: find.byType(ShaderMask),
      ),
      findsOneWidget,
    );
    // The cut is measured on the collapsing widget: the bubble fills the
    // Scaffold body's height, so its own size does not show the cut.
    final cut = tester.getSize(find.byType(CollapsibleCardText)).height;

    await tester.pumpWidget(bubble(kind: CardKind.text, text: fortyLines));
    final whole = tester.getSize(find.byType(CollapsibleCardText)).height;
    expect(cut, lessThan(whole));
  });

  testWidgets('Read more opens the reader', (tester) async {
    var readMore = 0;
    var taps = 0;
    await tester.pumpWidget(
      bubble(
        kind: CardKind.text,
        text: fortyLines,
        onReadMore: () {
          readMore++;
        },
        onTap: () {
          taps++;
        },
      ),
    );

    await tester.tap(find.text('Read more'));
    expect(readMore, 1);
    expect(taps, 0);
  });

  testWidgets('one long paragraph is cut too', (tester) async {
    await tester.pumpWidget(
      bubble(
        kind: CardKind.text,
        text: List.filled(400, 'word').join(' '),
        onReadMore: () {},
      ),
    );
    expect(find.text('Read more'), findsOneWidget);
  });

  testWidgets('a short note is whole', (tester) async {
    await tester.pumpWidget(
      bubble(kind: CardKind.text, text: fiveLines, onReadMore: () {}),
    );
    expect(find.text('Read more'), findsNothing);
  });

  testWidgets('twelve lines are whole', (tester) async {
    await tester.pumpWidget(
      bubble(
        kind: CardKind.text,
        text: List.generate(12, (i) => 'line $i').join('\n'),
        onReadMore: () {},
      ),
    );
    expect(find.text('Read more'), findsNothing);
  });

  testWidgets('thirteen lines are cut', (tester) async {
    await tester.pumpWidget(
      bubble(
        kind: CardKind.text,
        text: List.generate(13, (i) => 'line $i').join('\n'),
        onReadMore: () {},
      ),
    );
    expect(find.text('Read more'), findsOneWidget);
  });

  testWidgets('without a reader the note is whole', (tester) async {
    await tester.pumpWidget(bubble(kind: CardKind.text, text: fortyLines));
    expect(find.text('Read more'), findsNothing);
  });

  testWidgets('a long file caption is cut too', (tester) async {
    await tester.pumpWidget(
      bubble(
        kind: CardKind.file,
        text: fortyLines,
        fileName: 'a.pdf',
        fileSize: 10,
        onReadMore: () {},
      ),
    );
    expect(find.text('Read more'), findsOneWidget);
  });

  testWidgets('a link card label is never cut', (tester) async {
    await tester.pumpWidget(
      bubble(
        kind: CardKind.link,
        text: fortyLines,
        onLinkTap: () {},
        onReadMore: () {},
      ),
    );
    expect(find.text('Read more'), findsNothing);
    expect(find.byType(CollapsibleCardText), findsNothing);
  });
}
