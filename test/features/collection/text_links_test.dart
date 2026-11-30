import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/collection/domain/text_links.dart';

/// A http(s) URL in card text is a link run; everything else stays plain
/// (§4.2).
void main() {
  group('TextLinks.split', () {
    test('plain text with no URL is one plain run', () {
      expect(
        TextLinks.split('Just a note'),
        equals([const PlainTextRun('Just a note')]),
      );
    });

    test('a URL between words splits into plain, URL, plain', () {
      expect(
        TextLinks.split('see https://example.com/a?b=1 now'),
        equals([
          const PlainTextRun('see '),
          const UrlTextRun('https://example.com/a?b=1'),
          const PlainTextRun(' now'),
        ]),
      );
    });

    test('a URL alone is one URL run', () {
      expect(
        TextLinks.split('https://example.com'),
        equals([const UrlTextRun('https://example.com')]),
      );
    });

    test('a trailing full stop is left out of the URL', () {
      expect(
        TextLinks.split('Go to https://example.com.'),
        equals([
          const PlainTextRun('Go to '),
          const UrlTextRun('https://example.com'),
          const PlainTextRun('.'),
        ]),
      );
    });

    test('a trailing comma is left out of the URL', () {
      expect(
        TextLinks.split('Go to https://example.com,'),
        equals([
          const PlainTextRun('Go to '),
          const UrlTextRun('https://example.com'),
          const PlainTextRun(','),
        ]),
      );
    });

    test('a trailing exclamation mark is left out of the URL', () {
      expect(
        TextLinks.split('Go to https://example.com!'),
        equals([
          const PlainTextRun('Go to '),
          const UrlTextRun('https://example.com'),
          const PlainTextRun('!'),
        ]),
      );
    });

    test('a closing parenthesis that closes one in the URL is kept', () {
      expect(
        TextLinks.split('(https://en.wikipedia.org/wiki/Foo_(bar))'),
        equals([
          const PlainTextRun('('),
          const UrlTextRun('https://en.wikipedia.org/wiki/Foo_(bar)'),
          const PlainTextRun(')'),
        ]),
      );
    });

    test('two URLs separated by a newline are two URL runs', () {
      expect(
        TextLinks.split('https://a.com\nhttps://b.com'),
        equals([
          const UrlTextRun('https://a.com'),
          const PlainTextRun('\n'),
          const UrlTextRun('https://b.com'),
        ]),
      );
    });

    test('the scheme is matched in any case and kept as written', () {
      expect(
        TextLinks.split('HTTPS://Example.com'),
        equals([const UrlTextRun('HTTPS://Example.com')]),
      );
    });

    test('a non-http scheme stays plain', () {
      expect(
        TextLinks.split('ftp://example.com'),
        equals([const PlainTextRun('ftp://example.com')]),
      );
    });

    test('a scheme with no host stays plain', () {
      expect(
        TextLinks.split('https://'),
        equals([const PlainTextRun('https://')]),
      );
    });

    test('a scheme glued to a letter before it stays plain', () {
      expect(
        TextLinks.split('xhttps://a.com'),
        equals([const PlainTextRun('xhttps://a.com')]),
      );
    });

    test('empty text gives no runs', () {
      expect(TextLinks.split(''), equals(<TextRun>[]));
    });

    test('the runs joined give back every input', () {
      const inputs = [
        'Just a note',
        'see https://example.com/a?b=1 now',
        'https://example.com',
        'Go to https://example.com.',
        'Go to https://example.com,',
        'Go to https://example.com!',
        '(https://en.wikipedia.org/wiki/Foo_(bar))',
        'https://a.com\nhttps://b.com',
        'HTTPS://Example.com',
        'ftp://example.com',
        'https://',
        'xhttps://a.com',
        '',
      ];
      for (final input in inputs) {
        final joined = TextLinks.split(input).map((run) => run.text).join();
        expect(joined, input);
      }
    });
  });

  group('TextLinks.hasLinks', () {
    test('text with a URL has links', () {
      expect(TextLinks.hasLinks('see https://a.com'), isTrue);
    });

    test('text with no URL has no links', () {
      expect(TextLinks.hasLinks('no link here'), isFalse);
    });

    test('a rejected candidate is not a link', () {
      expect(TextLinks.hasLinks('xhttps://a.com'), isFalse);
    });

    test('empty text has no links', () {
      expect(TextLinks.hasLinks(''), isFalse);
    });
  });
}
