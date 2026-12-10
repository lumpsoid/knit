import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/collection/presentation/collection_composer_state.dart';
import 'package:knit/features/collection/presentation/widgets/attach_sheet.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The "+" attach sheet (§4.2): a mode row, swapped for the caption bar once
/// the mode has a selection.
void main() {
  Widget host(Widget sheet) => MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Align(alignment: Alignment.bottomCenter, child: sheet),
    ),
  );

  testWidgets('the mode row offers every mode and reports a tap', (
    tester,
  ) async {
    final picked = <AttachMode>[];
    await tester.pumpWidget(
      host(
        AttachSheet(
          mode: AttachMode.gallery,
          title: 'Photos',
          body: const SizedBox(),
          onModeSelected: picked.add,
        ),
      ),
    );

    for (final label in ['Gallery', 'File', 'Audio', 'Connection']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('File'));
    expect(picked, [AttachMode.file]);
  });

  testWidgets('a locked row ignores the other modes', (tester) async {
    final picked = <AttachMode>[];
    await tester.pumpWidget(
      host(
        AttachSheet(
          mode: AttachMode.audio,
          title: 'Voice note',
          locked: true,
          body: const SizedBox(),
          onModeSelected: picked.add,
        ),
      ),
    );

    await tester.tap(find.text('Gallery'));
    expect(picked, isEmpty);
  });

  testWidgets('a selection swaps the mode row for the caption bar', (
    tester,
  ) async {
    final caption = TextEditingController(text: 'typed');
    addTearDown(caption.dispose);
    var sends = 0;
    await tester.pumpWidget(
      host(
        AttachSheet(
          mode: AttachMode.gallery,
          title: 'Photos',
          body: const SizedBox(),
          onModeSelected: (_) {},
          captionBar: AttachCaptionBar(
            preview: const Text('3 photos'),
            captionController: caption,
            count: 3,
            onSend: () => sends++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gallery'), findsNothing);
    expect(find.text('typed'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.send));
    expect(sends, 1);
  });

  testWidgets('send waits while a photo is optimized', (tester) async {
    final caption = TextEditingController();
    addTearDown(caption.dispose);
    var sends = 0;
    await tester.pumpWidget(
      host(
        AttachCaptionBar(
          preview: const SizedBox(),
          captionController: caption,
          busy: true,
          onSend: () => sends++,
        ),
      ),
    );

    expect(find.byIcon(Icons.send), findsNothing);
    await tester.tap(find.byType(FloatingActionButton));
    expect(sends, 0);
  });
}
