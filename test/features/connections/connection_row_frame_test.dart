import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/connections/presentation/widgets/connection_row_frame.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The row frame's lift (§4.4, design/connections/connections.html): a soft
/// drop shadow in the light theme, none in the dark, and no Material
/// elevation (which reads as an outline).
void main() {
  Future<void> pumpFrame(WidgetTester tester, Brightness brightness) =>
      tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ConnectionRowFrame(
              lead: const SizedBox(width: 40, height: 40),
              lines: const [Text('Hotel Alfama')],
              linkCount: 2,
              onOpen: () {},
              onDrill: () {},
              onMore: () {},
            ),
          ),
        ),
      );

  List<BoxShadow> shadowsOf(WidgetTester tester) => [
    for (final box in tester.widgetList<DecoratedBox>(
      find.ancestor(
        of: find.text('Hotel Alfama'),
        matching: find.byType(DecoratedBox),
      ),
    ))
      if (box.decoration case BoxDecoration(:final boxShadow?)) ...boxShadow,
  ];

  double rowElevation(WidgetTester tester) => tester
      .widget<Material>(
        find
            .ancestor(
              of: find.text('Hotel Alfama'),
              matching: find.byType(Material),
            )
            .first,
      )
      .elevation;

  testWidgets('light: a soft 1px drop, no elevation', (tester) async {
    await pumpFrame(tester, Brightness.light);
    final shadow = shadowsOf(tester).single;
    expect(shadow.offset, const Offset(0, 1));
    expect(shadow.blurRadius, 2);
    expect(shadow.color.a, closeTo(0.06, 0.01));
    expect(rowElevation(tester), 0);
  });

  testWidgets('dark: no shadow', (tester) async {
    await pumpFrame(tester, Brightness.dark);
    expect(shadowsOf(tester), isEmpty);
    expect(rowElevation(tester), 0);
  });
}
