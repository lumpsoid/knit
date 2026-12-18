/// Where the card reader lives in `router.dart`, and what it pops with.
abstract final class CardReaderRoute {
  static const pattern = '/cards/:id/read';

  static String path(String cardId) => '/cards/$cardId/read';
}

/// What the reader hands back when it closes (§4.10): Edit opens Card Edit on
/// the card, Split opens the split sheet (§4.2). Back pops with null.
enum CardReaderExit { edit, split }
