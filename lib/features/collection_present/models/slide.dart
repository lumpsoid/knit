import 'package:knit/features/collection_present/models/present_card.dart';
import 'package:knit/features/collection_present/models/present_link.dart';
import 'package:knit/features/collection_present/models/slide_image.dart';
import 'package:knit/shared/cards/models/card_kind.dart';

/// One full-screen page of a presentation (§4.9).
sealed class Slide {
  const Slide();
}

/// Slide 0: the collection's cover, title and description.
final class TitleSlide extends Slide {
  const TitleSlide({
    required this.title,
    this.description,
    this.coverAttachmentId,
  });

  final String title;
  final String? description;
  final String? coverAttachmentId;
}

/// A slide of [cards] in feed order: its [images] (the image cards, each with
/// all its images) are pinned on top (a carousel when there are several) and
/// its [notes] — the text, link, audio and file cards — sit below.
final class CardSlide extends Slide {
  CardSlide(this.cards) : assert(cards.isNotEmpty);

  final List<PresentCard> cards;

  late final List<PresentCard> images = [
    for (final c in cards)
      if (c.kind == CardKind.image) c,
  ];

  late final List<PresentCard> notes = [
    for (final c in cards)
      if (c.kind != CardKind.image) c,
  ];

  /// Every image of [images], in order, each captioned by its card.
  late final List<SlideImage> photos = [
    for (final c in images)
      for (final (i, id) in c.imageIds.indexed)
        SlideImage(
          key: i == 0 ? c.id : '${c.id}-$i',
          attachmentId: id,
          caption: c.text,
        ),
  ];

  /// The links of [images], shown after the notes.
  late final List<PresentLink> photoLinks = [
    for (final c in images) ...c.links,
  ];

  /// The card a slide is remembered by (§4.9 resume): its first card.
  String get anchorCardId => cards.first.id;
}

/// A Connection card (§4.2) on a slide of its own: the [target]'s title and
/// picture, the card's label as a caption, and an Open that follows the link.
final class LinkSlide extends Slide {
  const LinkSlide({required this.card, required this.target});

  final PresentCard card;
  final PresentLink target;

  /// The card's text, when it says more than the target's name; else null.
  String? get caption {
    final text = card.text?.trim() ?? '';
    if (text.isEmpty || text.toLowerCase() == target.label.toLowerCase()) {
      return null;
    }
    return text;
  }

  /// The card's other links (its backlinks), as "See also" chips.
  List<PresentLink> get seeAlso => [
    for (final l in card.links)
      if (l.id != target.id) l,
  ];
}
