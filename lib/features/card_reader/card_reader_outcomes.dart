import 'package:knit/features/card_reader/card_reader_message.dart';

/// How [CardReaderController.openUrl] ended.
sealed class OpenUrlOutcome {
  const OpenUrlOutcome();
}

/// The browser has the URL.
final class UrlOpened extends OpenUrlOutcome {
  const UrlOpened();
}

/// The URL could not be opened.
final class UrlOpenFailed extends OpenUrlOutcome {
  const UrlOpenFailed(this.message);

  final CardReaderMessage message;
}
