import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/collection/presentation/widgets/collection_menu_sheet.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The Collection ⋮ sheet's "Find linked cards" (§4.1/§4.2): the entry pops
/// its action, own or imported.
void main() {
  Future<List<CollectionMenuAction?>> pumpSheet(
    WidgetTester tester, {
    bool canEdit = true,
  }) async {
    final choices = <CollectionMenuAction?>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => choices.add(
              await showModalBottomSheet<CollectionMenuAction>(
                context: context,
                builder: (_) => CollectionMenuSheet(
                  canPresent: true,
                  canReorder: false,
                  canEdit: canEdit,
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return choices;
  }

  for (final canEdit in [true, false]) {
    testWidgets('"Find linked cards" pops its action (own: $canEdit)', (
      tester,
    ) async {
      final choices = await pumpSheet(tester, canEdit: canEdit);
      await tester.tap(find.text('Find linked cards'));
      await tester.pumpAndSettle();
      expect(choices.single, CollectionMenuAction.findLinked);
    });
  }
}
