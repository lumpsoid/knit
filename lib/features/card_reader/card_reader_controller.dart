import 'package:flutter/foundation.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/card_reader/card_reader_failure.dart';
import 'package:knit/features/card_reader/card_reader_message.dart';
import 'package:knit/features/card_reader/card_reader_outcomes.dart';
import 'package:knit/features/card_reader/card_reader_repository.dart';
import 'package:knit/features/card_reader/card_reader_state.dart';
import 'package:knit/shared/url_opener/url_opener.dart';

/// The card reader (§4.10): one card's whole text, and the links in it.
final class CardReaderController extends ChangeNotifier {
  CardReaderController({
    required String cardId,
    required CardReaderRepository cards,
    required UrlOpener urls,
  }) : _cardId = cardId,
       _cards = cards,
       _urls = urls;

  final String _cardId;
  final CardReaderRepository _cards;
  final UrlOpener _urls;
  bool _disposed = false;

  CardReaderState _state = const CardReaderLoading();
  CardReaderState get state => _state;

  void _emit(CardReaderState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Reads the card into [state]: loaded, gone when it or its collection was
  /// deleted, failed otherwise. Never throws.
  Future<void> load() async {
    final result = await _cards.read(_cardId);
    switch (result) {
      case Ok(:final value):
        _emit(CardReaderLoaded(value));
      case Err(failure: CardReaderFailure.missing):
        _emit(const CardReaderGone());
      case Err(failure: CardReaderFailure.storage):
        _emit(const CardReaderFailed());
    }
  }

  /// Opens [url], a link in the card's text, in the browser. Never throws.
  Future<OpenUrlOutcome> openUrl(String url) async {
    switch (await _urls.open(url)) {
      case Ok():
        return const UrlOpened();
      case Err():
        return const UrlOpenFailed(CardReaderMessage.linkOpenFailed);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
