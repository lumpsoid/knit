import 'package:knit/core/result.dart';
import 'package:knit/features/collection_present/present_progress_store.dart';

/// [PresentProgressStore] in memory: [anchors] by collection id. Set
/// [failing] to make every call fail.
final class FakePresentProgressStore implements PresentProgressStore {
  FakePresentProgressStore([Map<String, String> initial = const {}])
    : anchors = {...initial};

  final Map<String, String> anchors;
  bool failing = false;

  @override
  Future<Result<String?, PresentProgressFailure>> loadAnchor(
    String collectionId,
  ) async => failing
      ? const Err(PresentProgressFailure.storage)
      : Ok(anchors[collectionId]);

  @override
  Future<Result<void, PresentProgressFailure>> saveAnchor(
    String collectionId,
    String? anchorCardId,
  ) async {
    if (failing) return const Err(PresentProgressFailure.storage);
    if (anchorCardId == null) {
      anchors.remove(collectionId);
    } else {
      anchors[collectionId] = anchorCardId;
    }
    return const Ok(null);
  }
}
