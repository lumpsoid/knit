import 'package:knit/features/collection_share/domain/collection_share_failure.dart';
import 'package:knit/features/collection_share/domain/collection_share_models.dart';
import 'package:result_dart/result_dart.dart';

/// Imports a `.knitc` share file (docs/collection_share.md "Import").
abstract interface class CollectionShareImportRepository {
  /// Read the file at [path] and validate the whole file before anything is
  /// applied: signatures, authors, scope and the foreign-overwrite rule
  /// (`CollectionShareImportPolicy`). The plan carries the preview.
  Future<Result<CollectionShareImportPlan, CollectionShareFailure>> plan(
    String path,
  );

  /// Store the blobs by hash, then apply every op through the merge-core.
  /// Partial on a crash; importing again completes it (dedup by `op_id`).
  Future<Result<CollectionShareImportResult, CollectionShareFailure>> apply(
    CollectionShareImportPlan plan,
  );

  /// Deletes the files the last [plan] staged, when it is dropped without
  /// being applied. Applying already clears them; then this does nothing.
  Future<void> discard();
}
