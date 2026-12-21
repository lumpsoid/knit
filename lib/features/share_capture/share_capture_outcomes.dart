import 'package:knit/features/share_capture/share_capture_message.dart';

/// What a save ([ShareCaptureController.saveTo],
/// [ShareCaptureController.saveToNew]) did.
sealed class SaveOutcome {
  const SaveOutcome();
}

/// Every shared item is saved: [cardCount] cards into [collectionId].
final class SharedItemsSaved extends SaveOutcome {
  const SharedItemsSaved({
    required this.collectionId,
    required this.title,
    required this.cardCount,
  });

  final String collectionId;
  final String title;
  final int cardCount;
}

/// Not started: nothing is loaded, a save is running, or the new title is
/// blank.
final class SaveRefused extends SaveOutcome {
  const SaveRefused();
}

/// The save failed; the cards written before the failure stay.
final class SaveFailed extends SaveOutcome {
  const SaveFailed(this.message);

  final ShareCaptureMessage message;
}
