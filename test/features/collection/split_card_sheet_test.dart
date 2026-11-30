import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/collection/presentation/widgets/split_card_sheet.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The split sheet (§4.2): it previews the parts of a long text, a Merge
/// toggle joins two neighbouring parts, and confirming pops the card texts.
void main() {
  testWidgets('merging a gap lowers the count and confirm pops the pieces', (
    tester,
  ) async {
    List<String>? popped;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              popped = await showModalBottomSheet<List<String>>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => const SplitCardSheet(text: 'p1\n\np2\n\np3'),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Make 3 cards'), findsOneWidget);

    await tester.tap(find.text('Merge').first);
    await tester.pumpAndSettle();
    expect(find.text('Make 2 cards'), findsOneWidget);

    await tester.tap(find.text('Make 2 cards'));
    await tester.pumpAndSettle();
    expect(popped, ['p1\n\np2', 'p3']);
  });
}
