import 'package:knit/features/collection/domain/collection_failure.dart';
import 'package:knit/features/collection/domain/recent_files.dart';
import 'package:result_dart/result_dart.dart';

/// Narrow read port for the attach sheet's "Already in Knit" (§4.2,
/// business_logic.md §5): every live file attachment on this device. Which of
/// them show, and in what order, is [RecentFiles]'s call.
abstract interface class RecentFilesReadRepository {
  Future<Result<List<RecentFile>, CollectionFailure>> storedFiles();
}
