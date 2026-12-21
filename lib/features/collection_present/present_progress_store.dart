import 'package:knit/core/result.dart';

/// Why the remembered slide couldn't be read or saved.
enum PresentProgressFailure { storage }

/// Where each presentation was left (§4.9): device-local, never synced or
/// signed, like pins. A slide is remembered by its first card's id, so edits
/// elsewhere in the collection don't move it. A boundary: the platform's
/// preferences. Implementations never throw; they log what they catch.
abstract interface class PresentProgressStore {
  /// The remembered card of [collectionId]'s presentation; null when none.
  Future<Result<String?, PresentProgressFailure>> loadAnchor(
    String collectionId,
  );

  /// Remember [anchorCardId] for [collectionId]; null forgets it.
  Future<Result<void, PresentProgressFailure>> saveAnchor(
    String collectionId,
    String? anchorCardId,
  );
}
