import 'package:flutter_test/flutter_test.dart';
import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/features/collection_present/models/present_card.dart';
import 'package:knit/features/collection_present/models/present_link.dart';
import 'package:knit/features/collection_present/models/present_link_kind.dart';
import 'package:knit/features/collection_present/models/present_source.dart';
import 'package:knit/features/collection_present/models/slide.dart';
import 'package:knit/features/collection_present/models/slide_deck.dart';
import 'package:knit/features/collection_present/slide_planner.dart';

PresentCard _img(String id, {bool emphasized = false}) =>
    PresentCard(id: id, kind: CardKind.image, emphasized: emphasized);

PresentCard _txt(String id, {bool emphasized = false, bool settled = false}) =>
    PresentCard(
      id: id,
      kind: CardKind.text,
      text: id,
      emphasized: emphasized,
      settled: settled,
    );

PresentCard _audio(String id) => PresentCard(id: id, kind: CardKind.audio);

/// A Connection card (§4.2): a short label and one link out.
PresentCard _connection(String id, {String? text, bool settled = false}) =>
    PresentCard(
      id: id,
      kind: CardKind.text,
      text: text,
      settled: settled,
      links: [
        PresentLink(
          kind: PresentLinkKind.collection,
          id: 'museums',
          label: 'Museums',
          collectionId: 'museums',
          imageAttachmentId: 'museums-cover',
        ),
      ],
    );

SlideDeck _plan(List<PresentCard> cards) => const SlidePlanner().plan(
  PresentSource(
    collectionId: 'col',
    title: 'Old town',
    description: 'A walk',
    coverAttachmentId: 'cover',
    cards: cards,
  ),
);

/// The card ids of each card slide, title slide left out; a link slide is
/// its card's id in angle brackets.
List<List<String>> _ids(SlideDeck deck) => [
  for (final s in deck.slides.skip(1))
    switch (s) {
      CardSlide(:final cards) => [for (final c in cards) c.id],
      LinkSlide(:final card) => ['<${card.id}>'],
      TitleSlide() => throw StateError('a second title slide'),
    },
];

void main() {
  test('slide 0 is the title slide, even for an empty collection', () {
    final deck = _plan(const []);
    expect(deck.length, 1);
    final title = deck.slides.single as TitleSlide;
    expect(title.title, 'Old town');
    expect(title.description, 'A walk');
    expect(title.coverAttachmentId, 'cover');
  });

  test('an image opens a slide and the notes after it join it', () {
    final deck = _plan([
      _img('gate'),
      _txt('built'),
      _audio('story'),
      _img('square'),
      _txt('market'),
    ]);
    expect(_ids(deck), [
      ['gate', 'built', 'story'],
      ['square', 'market'],
    ]);
    final first = deck.slides[1] as CardSlide;
    expect(first.images.map((c) => c.id), ['gate']);
    expect(first.notes.map((c) => c.id), ['built', 'story']);
  });

  test('consecutive images share one slide (a carousel)', () {
    final deck = _plan([_img('a'), _img('b'), _img('c'), _txt('notes')]);
    expect(_ids(deck), [
      ['a', 'b', 'c', 'notes'],
    ]);
    expect((deck.slides[1] as CardSlide).images.length, 3);
  });

  test('notes before the first image form a text slide', () {
    final deck = _plan([_txt('intro'), _txt('more'), _img('gate')]);
    expect(_ids(deck), [
      ['intro', 'more'],
      ['gate'],
    ]);
  });

  test('settled cards are left out', () {
    final deck = _plan([
      _img('a'),
      _txt('old', settled: true),
      _img('b'),
      _txt('new'),
    ]);
    // With the settled note gone, the two images form one run.
    expect(_ids(deck), [
      ['a', 'b', 'new'],
    ]);
    expect(deck.indexOfCard('old'), isNull);
  });

  test('an emphasized card opens a slide in a text-only collection', () {
    final deck = _plan([
      _txt('intro'),
      _txt('Part 1', emphasized: true),
      _txt('one'),
      _txt('Part 2', emphasized: true),
      _txt('two'),
    ]);
    expect(_ids(deck), [
      ['intro'],
      ['Part 1', 'one'],
      ['Part 2', 'two'],
    ]);
  });

  test('a heading right after images heads them', () {
    final deck = _plan([
      _img('gate'),
      _txt('Old Gate', emphasized: true),
      _txt('built'),
    ]);
    expect(_ids(deck), [
      ['gate', 'Old Gate', 'built'],
    ]);
  });

  test('images right after a lone heading join it', () {
    final deck = _plan([
      _txt('notes'),
      _txt('Old Gate', emphasized: true),
      _img('gate'),
      _img('gate2'),
      _txt('built'),
      _img('square'),
    ]);
    expect(_ids(deck), [
      ['notes'],
      ['Old Gate', 'gate', 'gate2', 'built'],
      ['square'],
    ]);
  });

  test('an emphasized image opens a slide like any image', () {
    final deck = _plan([_txt('intro'), _img('gate', emphasized: true)]);
    expect(_ids(deck), [
      ['intro'],
      ['gate'],
    ]);
  });

  group('Connection cards', () {
    test('a Connection card is a link slide of its own', () {
      final deck = _plan([
        _img('gate'),
        _txt('built'),
        _connection('see', text: 'More inside'),
        _txt('after'),
        _img('square'),
      ]);
      expect(_ids(deck), [
        ['gate', 'built'],
        ['<see>'],
        ['after'],
        ['square'],
      ]);
      final link = deck.slides[2] as LinkSlide;
      expect(link.target.id, 'museums');
      expect(link.caption, 'More inside');
      expect(link.seeAlso, isEmpty);
      expect(deck.indexOfCard('see'), 2);
      expect(deck.anchorOf(2), 'see');
    });

    test("a label that is just the target's name is no caption", () {
      final deck = _plan([_connection('see', text: 'museums')]);
      expect((deck.slides[1] as LinkSlide).caption, isNull);
    });

    test('a settled Connection card is left out', () {
      final deck = _plan([_txt('a'), _connection('see', settled: true)]);
      expect(_ids(deck), [
        ['a'],
      ]);
    });

    test('a card with more to say than a label stays a note', () {
      final note = PresentCard(
        id: 'long',
        kind: CardKind.text,
        text: 'line one\nline two',
        links: _connection('x').links,
      );
      // A backlink alone doesn't make one either.
      const back = PresentCard(
        id: 'back',
        kind: CardKind.text,
        links: [
          PresentLink(
            kind: PresentLinkKind.card,
            id: 'elsewhere',
            label: 'elsewhere',
            collectionId: 'other',
            outgoing: false,
          ),
        ],
      );
      expect(_ids(_plan([note, back])), [
        ['long', 'back'],
      ]);
    });
  });

  test("a slide's photos are each image of its cards, keyed by place", () {
    const multi = PresentCard(
      id: 'pair',
      kind: CardKind.image,
      text: 'two',
      attachmentId: 'p1',
      moreAttachmentIds: ['p2'],
      links: [
        PresentLink(
          kind: PresentLinkKind.collection,
          id: 'c',
          label: 'C',
          collectionId: 'c',
        ),
      ],
    );
    final slide = _plan([multi]).slides[1] as CardSlide;
    expect(slide.photos.map((p) => (p.key, p.attachmentId, p.caption)), [
      ('pair', 'p1', 'two'),
      ('pair-1', 'p2', 'two'),
    ]);
    expect(slide.photoLinks.single.id, 'c');
  });

  group('SlideDeck', () {
    final deck = _plan([_img('gate'), _txt('built'), _img('square')]);

    test('keeps the images of the slides next to one decoded', () {
      final deck = const SlidePlanner().plan(
        const PresentSource(
          collectionId: 'col',
          title: 'Col',
          coverAttachmentId: 'cover',
          cards: [
            PresentCard(id: 'a', kind: CardKind.image, attachmentId: 'a-att'),
            PresentCard(id: 't', kind: CardKind.text, text: 't'),
            PresentCard(id: 'b', kind: CardKind.image, attachmentId: 'b-att'),
            PresentCard(id: 'c', kind: CardKind.image, attachmentId: 'c-att'),
          ],
        ),
      );
      expect(deck.imagesNear(0, reach: 1), ['cover', 'a-att']);
      expect(deck.imagesNear(2, reach: 1), ['a-att', 'b-att', 'c-att']);
    });

    test('finds the slide of a card', () {
      expect(deck.indexOfCard('built'), 1);
      expect(deck.indexOfCard('square'), 2);
      expect(deck.indexOfCard('missing'), isNull);
    });

    test('anchors a card slide by its first card, the title by nothing', () {
      expect(deck.anchorOf(0), isNull);
      expect(deck.anchorOf(1), 'gate');
      expect(deck.anchorOf(2), 'square');
    });

    test("a linked card opens at its slide, a settled one at the nearest "
        'presented card before it, else the title', () {
      final deck = _plan([
        _txt('early', settled: true),
        _img('gate'),
        _txt('built'),
        _txt('old', settled: true),
        _img('square'),
      ]);
      expect(deck.slideOfCard('square'), 2);
      expect(deck.slideOfCard('old'), 1);
      expect(deck.slideOfCard('early'), 0);
      expect(deck.slideOfCard('elsewhere'), 0);
    });

    test('resumes only on a card slide that is still presented', () {
      expect(deck.resumeIndex('square'), 2);
      expect(deck.resumeIndex('built'), 1);
      expect(deck.resumeIndex(null), isNull);
      expect(deck.resumeIndex('gone'), isNull);
    });
  });
}
