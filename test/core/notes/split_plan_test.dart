import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/notes/notes.dart';

void main() {
  const text = 'p1\n\np2\n\np3';

  group('SplitPlan.of', () {
    test('has no merges, so pieces are the parts', () {
      final plan = SplitPlan.of(text);
      expect(plan.parts, ['p1', 'p2', 'p3']);
      expect(plan.pieces, ['p1', 'p2', 'p3']);
      expect(plan.isMerged(0), isFalse);
      expect(plan.splits, isTrue);
    });
  });

  group('SplitPlan.toggle', () {
    test('merging the first gap joins two parts into one card', () {
      final plan = SplitPlan.of(text).toggle(0);
      expect(plan.isMerged(0), isTrue);
      expect(plan.pieces, hasLength(2));
      expect(plan.pieces.first, 'p1\n\np2');
    });

    test('toggling twice restores the parts', () {
      final plan = SplitPlan.of(text).toggle(0).toggle(0);
      expect(plan.isMerged(0), isFalse);
      expect(plan.pieces, ['p1', 'p2', 'p3']);
    });

    test('merging every gap leaves one piece that does not split', () {
      final plan = SplitPlan.of(text).toggle(0).toggle(1);
      expect(plan.pieces, ['p1\n\np2\n\np3']);
      expect(plan.splits, isFalse);
    });

    test('throws RangeError for a gap outside the seams', () {
      final plan = SplitPlan.of(text);
      expect(() => plan.toggle(2), throwsRangeError);
      expect(() => plan.toggle(-1), throwsRangeError);
      expect(() => SplitPlan.of('one').toggle(0), throwsRangeError);
    });
  });
}
