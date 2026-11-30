import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/collection/domain/text_selection_tap.dart';

/// A tap while card text selection is showing only clears it (§4.2).
void main() {
  group('TextSelectionTap.of', () {
    test('a tap with a selection showing only clears it', () {
      expect(
        TextSelectionTap.of(selectionShowing: true),
        TextSelectionTap.clearOnly,
      );
    });

    test('a tap with no selection showing acts', () {
      expect(
        TextSelectionTap.of(selectionShowing: false),
        TextSelectionTap.act,
      );
    });
  });
}
