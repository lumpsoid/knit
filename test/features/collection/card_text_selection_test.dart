import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/collection/presentation/widgets/card_text_selection.dart';

/// The feed's one card-text selection and its tap rule (§4.2): a tap that
/// began while a selection showed only clears it.
void main() {
  group('CardTextSelection', () {
    test('nothing showing, so a tap acts', () {
      final selection = CardTextSelection();

      expect(selection.isShowing, isFalse);
      expect(selection.admitTap(), isTrue);
    });

    test('a showing selection makes the next tap only clear it', () {
      final selection = CardTextSelection();
      final a = Object();
      var clearedA = 0;
      selection.showing(a, () {
        clearedA++;
      });

      expect(selection.isShowing, isTrue);
      expect(selection.admitTap(), isFalse);
      expect(clearedA, 1);
      expect(selection.isShowing, isFalse);
      expect(selection.admitTap(), isTrue);
    });

    test('a tap that began while a selection showed still only clears it', () {
      final selection = CardTextSelection();
      final a = Object();
      var clearedA = 0;
      selection.showing(a, () {
        clearedA++;
      });

      selection.pointerDown();
      // The tap collapses the selection before the card's onTap resolves.
      selection.hidden(a);

      expect(selection.admitTap(), isFalse);
      expect(clearedA, 1);
      expect(selection.admitTap(), isTrue);
    });

    test('a long-press selected during the gesture, then the tap only '
        'clears it', () {
      final selection = CardTextSelection();
      final a = Object();
      var clearedA = 0;

      selection.pointerDown();
      selection.showing(a, () {
        clearedA++;
      });

      expect(selection.admitTap(), isFalse);
      expect(clearedA, 1);
      expect(selection.isShowing, isFalse);
    });

    test('a tap that began with nothing showing acts', () {
      final selection = CardTextSelection();

      selection.pointerDown();

      expect(selection.admitTap(), isTrue);
    });

    test('a new selection replaces the showing one; the old owner is '
        'ignored', () {
      final selection = CardTextSelection();
      final a = Object();
      final b = Object();
      var clearedA = 0;
      var clearedB = 0;
      selection.showing(a, () {
        clearedA++;
      });
      selection.showing(b, () {
        clearedB++;
      });

      selection.hidden(a);

      expect(selection.isShowing, isTrue);
      selection.clear();
      expect(clearedB, 1);
      expect(clearedA, 0);
      expect(selection.isShowing, isFalse);
    });

    test('hidden for an owner that never showed is a no-op', () {
      final selection = CardTextSelection();
      final a = Object();
      final b = Object();
      selection.showing(a, () {});

      selection.hidden(b);

      expect(selection.isShowing, isTrue);
    });
  });
}
