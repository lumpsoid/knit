import 'package:flutter/gestures.dart';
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
    ValueChanged<String>? onOpenUrl,
    ValueChanged<String>? onCopyUrl,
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
        onOpenUrl: onOpenUrl,
        onCopyUrl: onCopyUrl,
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

  const note = 'Read https://example.com/a today';
  const url = 'https://example.com/a';

  testWidgets('a tap on a URL opens it and not the actions', (tester) async {
    final opened = <String>[];
    var taps = 0;
    await tester.pumpWidget(
      bubble(
        kind: CardKind.text,
        text: note,
        onTap: () {
          taps++;
        },
        onOpenUrl: opened.add,
      ),
    );

    await tester.tapAt(_centreOf(tester, note, url));
    expect(opened, [url]);
    expect(taps, 0);
  });

  testWidgets('a tap on the plain words of a note with a URL opens actions', (
    tester,
  ) async {
    final opened = <String>[];
    var taps = 0;
    await tester.pumpWidget(
      bubble(
        kind: CardKind.text,
        text: note,
        onTap: () {
          taps++;
        },
        onOpenUrl: opened.add,
      ),
    );

    await tester.tapAt(_centreOf(tester, note, 'Read'));
    expect(taps, 1);
    expect(opened, isEmpty);
  });

  testWidgets('a long-press on a URL copies it and not its words', (
    tester,
  ) async {
    final opened = <String>[];
    final copied = <String>[];
    await tester.pumpWidget(
      bubble(
        kind: CardKind.text,
        text: note,
        onTap: () {},
        onOpenUrl: opened.add,
        onCopyUrl: copied.add,
      ),
    );

    await tester.longPressAt(_centreOf(tester, note, url));
    expect(copied, [url]);
    expect(opened, isEmpty);
  });

  testWidgets('a long-press that moves over a URL copies it once', (
    tester,
  ) async {
    final copied = <String>[];
    await tester.pumpWidget(
      bubble(
        kind: CardKind.text,
        text: note,
        onTap: () {},
        onOpenUrl: (_) {},
        onCopyUrl: copied.add,
      ),
    );

    final gesture = await tester.startGesture(_centreOf(tester, note, url));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(4, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(4, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(copied, [url]);
    expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);

    // A press inside the double-tap window is a second tap, not a long-press.
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    await tester.longPressAt(_centreOf(tester, note, url));
    expect(copied, [url, url]);
  });

  testWidgets('a long-press on a plain word does not copy a URL', (
    tester,
  ) async {
    final opened = <String>[];
    final copied = <String>[];
    await tester.pumpWidget(
      bubble(
        kind: CardKind.text,
        text: note,
        onTap: () {},
        onOpenUrl: opened.add,
        onCopyUrl: copied.add,
      ),
    );

    await tester.longPressAt(_centreOf(tester, note, 'today'));
    expect(copied, isEmpty);
  });

  testWidgets('a note without a URL is still a plain selectable text', (
    tester,
  ) async {
    await tester.pumpWidget(
      bubble(
        kind: CardKind.text,
        text: 'Pack the tent',
        onTap: () {},
        onOpenUrl: (_) {},
      ),
    );

    final selectable = tester.widget<SelectableText>(
      find.byType(SelectableText),
    );
    expect(selectable.data, 'Pack the tent');
    expect(selectable.textSpan, isNull);
  });

  testWidgets('a URL in a note is an underlined span of its own', (
    tester,
  ) async {
    await tester.pumpWidget(
      bubble(kind: CardKind.text, text: note, onTap: () {}, onOpenUrl: (_) {}),
    );

    final selectable = tester.widget<SelectableText>(
      find.byType(SelectableText),
    );
    final root = selectable.textSpan!;
    final link = root.children!.whereType<TextSpan>().singleWhere(
      (span) => span.text == url,
    );
    expect(link.style?.decoration, TextDecoration.underline);
  });

  testWidgets('a link card still opens its link, never a URL in its label', (
    tester,
  ) async {
    final opened = <String>[];
    var linkTaps = 0;
    await tester.pumpWidget(
      bubble(
        kind: CardKind.link,
        text: 'https://example.com',
        onTap: () {},
        onLinkTap: () {
          linkTaps++;
        },
        onOpenUrl: opened.add,
      ),
    );

    await tester.tap(find.text('https://example.com'));
    expect(linkTaps, 1);
    expect(opened, isEmpty);
  });
}

/// The centre of [part] in [text]'s selectable text, in global coordinates.
/// `find.textRange` cannot target a SelectableText (it searches paragraphs,
/// and SelectableText lays out through a RenderEditable), so the boxes come
/// from the render object.
Offset _centreOf(WidgetTester tester, String text, String part) {
  final editable = tester
      .state<EditableTextState>(find.byType(EditableText))
      .renderEditable;
  final start = text.indexOf(part);
  final box = editable
      .getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + part.length),
      )
      .first;
  return editable.localToGlobal(box.toRect().center);
}
