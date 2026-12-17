import 'dart:typed_data';

import 'package:knit/core/result.dart';
import 'package:knit/shared/audio_playback/models/playback_phase.dart';
import 'package:knit/shared/audio_playback/models/playback_progress.dart';
import 'package:knit/shared/audio_playback/playback_failure.dart';

/// The platform audio player (spec §4.2 playback), the twin of
/// `AudioRecorderPort`.
///
/// At most one clip is loaded: [play] → (pause ⇄ resume | [seek])* → [stop];
/// [play] again replaces the loaded clip. Every call catches the platform's
/// errors and returns [PlaybackFailure.unplayable].
abstract interface class AudioPlayerPort {
  /// Loads [bytes] (declared [mime]) and plays them from the start.
  Future<Result<void, PlaybackFailure>> play(
    Uint8List bytes, {
    required String mime,
  });

  /// Pauses the clip, keeping its position for [resume].
  Future<Result<void, PlaybackFailure>> pause();

  Future<Result<void, PlaybackFailure>> resume();

  Future<Result<void, PlaybackFailure>> seek(Duration position);

  /// Stops and releases the clip; nothing loaded is a no-op.
  Future<Result<void, PlaybackFailure>> stop();

  /// Position/duration samples while the clip plays.
  Stream<PlaybackProgress> get progress;

  /// playing ⇄ paused, and [PlaybackPhase.completed] at the clip's end.
  Stream<PlaybackPhase> get phases;

  /// Releases the platform player; the port is unusable afterwards.
  Future<void> dispose();
}
