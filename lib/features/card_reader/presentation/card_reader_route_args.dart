/// Route-args carrier for the full-screen card reader (cross_feature.md §2).
/// The Collection page writes the card before pushing the reader; the reader's
/// controller reads it once, when it is built.
library;

/// Read side — what the reader consumes on construction.
abstract interface class CardReaderRouteArgs {
  /// The card to read. Empty before any origin has written one.
  String get cardId;

  /// Whether the reader may offer Edit: the card's collection is own (not an
  /// imported, read-only one).
  bool get canEdit;
}

/// Write side — what the Collection page sets before pushing the reader.
abstract interface class CardReaderRouteArgsWriter {
  void open({required String cardId, required bool canEdit});
}

/// The store implements both halves.
abstract interface class CardReaderRouteArgsStore
    implements CardReaderRouteArgs, CardReaderRouteArgsWriter {}

/// Plain in-memory carrier — a single most-recent card.
class InMemoryCardReaderRouteArgsStore implements CardReaderRouteArgsStore {
  String _cardId = '';
  bool _canEdit = false;

  @override
  String get cardId => _cardId;

  @override
  bool get canEdit => _canEdit;

  @override
  void open({required String cardId, required bool canEdit}) {
    _cardId = cardId;
    _canEdit = canEdit;
  }
}
