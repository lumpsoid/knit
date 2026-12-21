import 'package:knit/features/collection_present/models/slide.dart';

/// A planned presentation: the title slide, then the card slides.
final class SlideDeck {
  /// [feedCardIds] is the whole feed in order, presented or not, so a card
  /// left out can still be placed (see [slideOfCard]).
  SlideDeck(this.slides, {List<String> feedCardIds = const []})
    : _feedCardIds = feedCardIds,
      assert(slides.isNotEmpty);

  final List<Slide> slides;
  final List<String> _feedCardIds;

  int get length => slides.length;

  /// The slide [cardId] is on; null when it isn't presented (settled, or
  /// another collection's card).
  int? indexOfCard(String cardId) => _indexByCard[cardId];

  /// The slide a link to [cardId] opens at (§4.9): the card's own slide; for
  /// a card left out (settled), the slide of the nearest presented card
  /// before it in the feed; else the title slide.
  int slideOfCard(String cardId) {
    final own = indexOfCard(cardId);
    if (own != null) return own;
    final at = _feedCardIds.indexOf(cardId);
    for (var i = at - 1; i >= 0; i--) {
      final index = indexOfCard(_feedCardIds[i]);
      if (index != null) return index;
    }
    return 0;
  }

  /// The slide remembered by [anchorCardId] (§4.9 resume), when it is still a
  /// card slide past the title.
  int? resumeIndex(String? anchorCardId) {
    if (anchorCardId == null) return null;
    final index = indexOfCard(anchorCardId);
    return index == null || index == 0 ? null : index;
  }

  /// The card a slide is remembered by; null for the title slide.
  String? anchorOf(int index) => switch (slides[index]) {
    CardSlide(:final anchorCardId) => anchorCardId,
    LinkSlide(:final card) => card.id,
    TitleSlide() => null,
  };

  /// The attachments of the slides within [reach] of [index]: the images to
  /// keep decoded while [index] shows.
  List<String> imagesNear(int index, {required int reach}) {
    final from = (index - reach).clamp(0, length);
    final to = (index + reach + 1).clamp(0, length);
    return [
      for (final slide in slides.sublist(from, to))
        ...switch (slide) {
          TitleSlide(:final coverAttachmentId) => [?coverAttachmentId],
          CardSlide(:final photos) => [for (final p in photos) p.attachmentId],
          LinkSlide(:final target) => [?target.imageAttachmentId],
        },
    ];
  }

  late final Map<String, int> _indexByCard = {
    for (var i = 0; i < slides.length; i++)
      ...switch (slides[i]) {
        CardSlide(:final cards) => {for (final c in cards) c.id: i},
        LinkSlide(:final card) => {card.id: i},
        TitleSlide() => const <String, int>{},
      },
  };
}
