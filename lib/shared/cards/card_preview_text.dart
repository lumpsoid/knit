import 'package:knit/shared/cards/models/card_kind.dart';

/// The text a card is previewed by where another place points at it (a link
/// tile, a slide, an exported link).
abstract final class CardPreviewText {
  /// A linked card's preview: its trimmed text, else (file and audio cards)
  /// its file name; null ⇒ shown by its kind label.
  static String? of(CardKind kind, String? text, String? fileName) {
    final body = text?.trim() ?? '';
    if (body.isNotEmpty) return body;
    final name = fileName?.trim() ?? '';
    return kind.namedByFile && name.isNotEmpty ? name : null;
  }
}
