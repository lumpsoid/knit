import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/notes/notes.dart';

void main() {
  group('LongText.wantsEditor', () {
    test('is false under five lines', () {
      expect(LongText.wantsEditor('a\nb\nc\nd'), isFalse);
    });

    test('is true from five lines', () {
      expect(LongText.wantsEditor('a\nb\nc\nd\ne'), isTrue);
    });

    test('is false under 280 characters', () {
      expect(LongText.wantsEditor('x' * 279), isFalse);
    });

    test('is true from 280 characters', () {
      expect(LongText.wantsEditor('x' * 280), isTrue);
    });
  });

  group('LongText.feedLines', () {
    test('is more lines than the editor threshold', () {
      expect(LongText.feedLines, greaterThan(LongText.editorLines));
    });
  });

  group('LongText.wordCount', () {
    test('counts runs of non-whitespace characters', () {
      expect(LongText.wordCount('  one two\nthree  '), 3);
    });

    test('is zero for an empty text', () {
      expect(LongText.wordCount(''), 0);
    });
  });
}
