import 'package:knit/shared/cards/models/card_kind.dart';

/// The kinds of media a collection holds. Each maps from exactly one
/// [CardKind]; text cards are not media.
enum MediaKind {
  photo,
  audio,
  file,
  link;

  /// The media kind a card of [kind] is, or null when the card is not media
  /// (a text note, or an unknown newer kind).
  static MediaKind? fromCardKind(CardKind kind) => switch (kind) {
    CardKind.image => MediaKind.photo,
    CardKind.audio => MediaKind.audio,
    CardKind.file => MediaKind.file,
    CardKind.link => MediaKind.link,
    CardKind.text || CardKind.unknown => null,
  };

  /// Whether items of this kind carry an attachment (vs a link's URL text).
  bool get hasAttachment => this != MediaKind.link;
}
