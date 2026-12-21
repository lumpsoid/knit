import 'package:knit/shared/collections/models/collection_title.dart';
import 'package:knit/shared/collections/similar_collection_finder.dart';

/// What the capture screen shows (§4.7).
sealed class ShareCaptureState {
  const ShareCaptureState();
}

/// The collections are being read.
final class ShareCaptureLoading extends ShareCaptureState {
  const ShareCaptureLoading();
}

/// Reading the collections failed.
final class ShareCaptureLoadFailed extends ShareCaptureState {
  const ShareCaptureLoadFailed();
}

/// The collections to save into, narrowed by the typed [query]; [saving]
/// while a save runs.
final class ShareCaptureReady extends ShareCaptureState {
  const ShareCaptureReady(this.targets, {this.query = '', this.saving = false});

  /// Every collection the share can go into, most recently updated first.
  final List<CollectionTitle> targets;
  final String query;
  final bool saving;

  /// The [targets] the filter keeps.
  List<CollectionTitle> get visible => [
    for (final t in targets)
      if (t.matches(query)) t,
  ];

  /// The target with [collectionId], or null.
  CollectionTitle? target(String collectionId) {
    for (final t in targets) {
      if (t.collectionId == collectionId) return t;
    }
    return null;
  }

  /// The existing collection a [typed] new title reads like, or null.
  CollectionTitle? similarTo(String typed) =>
      SimilarCollectionFinder.find(typed, targets);

  ShareCaptureReady withQuery(String query) =>
      ShareCaptureReady(targets, query: query, saving: saving);

  ShareCaptureReady withSaving(bool saving) =>
      ShareCaptureReady(targets, query: query, saving: saving);
}
