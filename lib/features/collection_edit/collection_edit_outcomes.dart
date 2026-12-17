import 'package:knit/features/collection_edit/collection_edit_message.dart';

/// What [CollectionEditController.save] did.
sealed class SaveOutcome {
  const SaveOutcome();
}

/// Saved, or nothing changed: the edit is done.
final class Saved extends SaveOutcome {
  const Saved();
}

/// Not saved: the title is blank, nothing is loaded, or a write is running.
final class SaveRefused extends SaveOutcome {
  const SaveRefused();
}

final class SaveFailed extends SaveOutcome {
  const SaveFailed(this.message);

  final CollectionEditMessage message;
}

/// What a cover change ([CollectionEditController.pickCover],
/// [CollectionEditController.removeCover]) did.
sealed class CoverOutcome {
  const CoverOutcome();
}

/// The cover changed, or the pick was cancelled.
final class CoverDone extends CoverOutcome {
  const CoverDone();
}

/// Not started: nothing is loaded, or a write is running.
final class CoverRefused extends CoverOutcome {
  const CoverRefused();
}

final class CoverFailed extends CoverOutcome {
  const CoverFailed(this.message);

  final CollectionEditMessage message;
}
