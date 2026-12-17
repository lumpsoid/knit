import 'package:knit/features/collection_media/domain/collection_media_models.dart';

/// The Collection Edit page's Media row: how much media the collection holds
/// and its newest photos.
sealed class MediaSummaryState {
  const MediaSummaryState();
}

/// Not read yet, or the read failed: the row is not shown.
final class MediaSummaryHidden extends MediaSummaryState {
  const MediaSummaryHidden();
}

final class MediaSummaryLoaded extends MediaSummaryState {
  const MediaSummaryLoaded({required this.counts, required this.previewIds});

  final MediaCounts counts;

  /// The newest photos' attachment ids, newest first.
  final List<String> previewIds;

  /// The overview has something to show.
  bool get canOpen => !counts.isEmpty;
}
