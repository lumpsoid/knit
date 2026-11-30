import 'package:flutter/foundation.dart';
import 'package:knit/features/card_reader/domain/reader_note.dart';

enum CardReaderStatus { loading, ready, gone, failed }

/// The card reader's state (§4.10) — a [ChangeNotifier] the
/// [CardReaderController] owns and mutates, and the page listens to. [note] is
/// set only while [status] is ready.
class CardReaderState extends ChangeNotifier {
  CardReaderStatus _status = CardReaderStatus.loading;
  ReaderNote? _note;

  CardReaderStatus get status => _status;

  /// The card being read; null until it loads, and after it is gone or failed.
  ReaderNote? get note => _note;

  void showNote(ReaderNote note) {
    _status = CardReaderStatus.ready;
    _note = note;
    notifyListeners();
  }

  void showGone() {
    _status = CardReaderStatus.gone;
    _note = null;
    notifyListeners();
  }

  void showFailed() {
    _status = CardReaderStatus.failed;
    _note = null;
    notifyListeners();
  }
}
