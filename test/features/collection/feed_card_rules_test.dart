import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/collection/domain/collection_models.dart';
import 'package:knit/shared/cards/models/card_kind.dart';

/// The rules a feed card carries itself (§4.2): whether its text opens in the
/// reader, whether it is plain text, and whether it can be split into cards.
void main() {
  group('FeedCard.readable', () {
    test('a text card with text is readable', () {
      const card = FeedCard(
        id: 'c1',
        kind: CardKind.text,
        position: 'a0',
        text: 'hello',
      );
      expect(card.readable, isTrue);
    });

    test('a blank text card is not readable', () {
      const card = FeedCard(
        id: 'c1',
        kind: CardKind.text,
        position: 'a0',
        text: '   ',
      );
      expect(card.readable, isFalse);
    });

    test('a link card is not readable, even with its URL as text', () {
      const card = FeedCard(
        id: 'c1',
        kind: CardKind.link,
        position: 'a0',
        text: 'https://example.com',
      );
      expect(card.readable, isFalse);
    });

    test('an image card with a caption is readable', () {
      const card = FeedCard(
        id: 'c1',
        kind: CardKind.image,
        position: 'a0',
        attachmentId: 'a1',
        text: 'caption',
      );
      expect(card.readable, isTrue);
    });
  });

  group('FeedCard.plainText', () {
    test('a text card without an attachment is plain text', () {
      const card = FeedCard(
        id: 'c1',
        kind: CardKind.text,
        position: 'a0',
        text: 'hi',
      );
      expect(card.plainText, isTrue);
    });

    test('an image card is not plain text', () {
      const card = FeedCard(
        id: 'c1',
        kind: CardKind.image,
        position: 'a0',
        attachmentId: 'a1',
      );
      expect(card.plainText, isFalse);
    });

    test('a text card that points at an attachment is not plain text', () {
      const card = FeedCard(
        id: 'c1',
        kind: CardKind.text,
        position: 'a0',
        text: 'hi',
        attachmentId: 'a1',
      );
      expect(card.plainText, isFalse);
    });
  });

  group('FeedCard.splittable', () {
    test('plain text with two paragraphs is splittable', () {
      const card = FeedCard(
        id: 'c1',
        kind: CardKind.text,
        position: 'a0',
        text: 'one\n\ntwo',
      );
      expect(card.splittable, isTrue);
    });

    test('plain text with one paragraph is not splittable', () {
      const card = FeedCard(
        id: 'c1',
        kind: CardKind.text,
        position: 'a0',
        text: 'one\ntwo',
      );
      expect(card.splittable, isFalse);
    });

    test('an image card with a two-paragraph caption is not splittable', () {
      const card = FeedCard(
        id: 'c1',
        kind: CardKind.image,
        position: 'a0',
        attachmentId: 'a1',
        text: 'one\n\ntwo',
      );
      expect(card.splittable, isFalse);
    });
  });
}
