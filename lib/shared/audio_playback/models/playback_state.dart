import 'package:knit/shared/audio_playback/models/playback_phase.dart';
import 'package:knit/shared/audio_playback/models/playback_source.dart';

/// The app's one audio player: idle, or holding one clip.
sealed class PlaybackState {
  const PlaybackState();

  /// [source]'s phase when it is the loaded clip, otherwise null.
  PlaybackPhase? phaseOf(PlaybackSource source);
}

/// Nothing loaded: no player bar, no clip marked as playing.
final class PlaybackIdle extends PlaybackState {
  const PlaybackIdle();

  @override
  PlaybackPhase? phaseOf(PlaybackSource source) => null;
}

/// [source] is loaded. A finished clip stays loaded, rewound, so it can be
/// replayed.
final class PlaybackActive extends PlaybackState {
  const PlaybackActive({
    required this.source,
    required this.phase,
    this.position = Duration.zero,
    this.duration = Duration.zero,
  });

  final PlaybackSource source;
  final PlaybackPhase phase;
  final Duration position;

  /// [Duration.zero] until the player knows the clip's length.
  final Duration duration;

  @override
  PlaybackPhase? phaseOf(PlaybackSource source) =>
      source == this.source ? phase : null;

  PlaybackActive copyWith({
    PlaybackPhase? phase,
    Duration? position,
    Duration? duration,
  }) => PlaybackActive(
    source: source,
    phase: phase ?? this.phase,
    position: position ?? this.position,
    duration: duration ?? this.duration,
  );
}
