import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/text_editor/expand_text_button.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The expand affordance (§4.2/§4.3): it shows only once the text is long
/// enough for the full-screen editor, and a tap calls back once.
void main() {
  testWidgets('the expand button shows only for long text', (tester) async {
    final controller = TextEditingController(text: 'short');
    addTearDown(controller.dispose);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ExpandTextButton(
            controller: controller,
            onPressed: () {
              taps++;
            },
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.open_in_full), findsNothing);

    controller.text = 'one\ntwo\nthree\nfour\nfive';
    await tester.pump();
    expect(find.byIcon(Icons.open_in_full), findsOneWidget);

    await tester.tap(find.byIcon(Icons.open_in_full));
    expect(taps, 1);

    controller.text = 'short';
    await tester.pump();
    expect(find.byIcon(Icons.open_in_full), findsNothing);
  });
}
