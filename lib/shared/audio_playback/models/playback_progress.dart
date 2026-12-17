/// A position/duration sample for the clip in flight, emitted a few times a
/// second while it plays. [duration] is [Duration.zero] until the decoder
/// reports the clip's length.
final class PlaybackProgress {
  const PlaybackProgress({required this.position, required this.duration});

  final Duration position;
  final Duration duration;
}
