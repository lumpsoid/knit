import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/notes/notes.dart';

void main() {
  group('NoteSplitter.split', () {
    test('cuts two paragraphs into two parts', () {
      expect(NoteSplitter.split('one\n\ntwo'), ['one', 'two']);
    });

    test('treats several blank and whitespace-only lines as one cut', () {
      expect(NoteSplitter.split('a\n\n\n   \n\nb'), ['a', 'b']);
      expect(NoteSplitter.split('a\n\n  \n\nb'), ['a', 'b']);
    });

    test('produces no empty parts from leading and trailing blank lines', () {
      expect(NoteSplitter.split('\n\na\n\nb\n\n'), ['a', 'b']);
    });

    test('does not cut at a single newline', () {
      expect(NoteSplitter.split('line one\nline two'), ['line one\nline two']);
    });

    test('trims each part', () {
      expect(NoteSplitter.split('  a  \n\n b '), ['a', 'b']);
    });
  });

  group('NoteSplitter.canSplit', () {
    test('is true for two or more parts', () {
      expect(NoteSplitter.canSplit('one\n\ntwo'), isTrue);
    });

    test('is false for one paragraph', () {
      expect(NoteSplitter.canSplit('one\ntwo'), isFalse);
      expect(NoteSplitter.canSplit(''), isFalse);
    });
  });
}
