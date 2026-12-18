import 'package:knit/features/card_reader/models/reader_note.dart';

/// What the card reader shows.
sealed class CardReaderState {
  const CardReaderState();
}

/// The card has not been read yet.
final class CardReaderLoading extends CardReaderState {
  const CardReaderLoading();
}

/// The card, or its collection, no longer exists.
final class CardReaderGone extends CardReaderState {
  const CardReaderGone();
}

/// Reading the card failed.
final class CardReaderFailed extends CardReaderState {
  const CardReaderFailed();
}

/// The card is on screen.
final class CardReaderLoaded extends CardReaderState {
  const CardReaderLoaded(this.note);

  final ReaderNote note;
}
