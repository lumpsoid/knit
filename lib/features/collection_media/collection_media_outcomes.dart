import 'package:knit/features/collection_media/collection_media_message.dart';

/// How opening a file or a link from the overview ended.
sealed class MediaOpenOutcome {
  const MediaOpenOutcome();
}

/// The share sheet or the browser has it.
final class MediaOpened extends MediaOpenOutcome {
  const MediaOpened();
}

/// Nothing was done: another item is still opening, or this one is no longer
/// shown.
final class MediaOpenSkipped extends MediaOpenOutcome {
  const MediaOpenSkipped();
}

/// It could not be opened; tell the user [message].
final class MediaOpenFailed extends MediaOpenOutcome {
  const MediaOpenFailed(this.message);

  final CollectionMediaMessage message;
}
