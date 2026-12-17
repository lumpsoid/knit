import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/audio_playback/audio_player_port.dart';
import 'package:knit/shared/audio_playback/models/playback_phase.dart';
import 'package:knit/shared/audio_playback/models/playback_progress.dart';
import 'package:knit/shared/audio_playback/playback_failure.dart';
import 'package:logging/logging.dart';

/// [AudioPlayerPort] over `package:audioplayers`. Plays the in-memory clip bytes
/// directly via [BytesSource] — the playback twin of [RecordAudioRecorder],
/// matching the content-addressed model where attachment bytes ride in memory
/// (spec §7.4.8) rather than living at a stable path.
///
/// The package exposes position, duration, state and completion as separate
/// streams; this adapter folds position+duration into one [PlaybackProgress]
/// stream (caching the last value of each) and maps player states onto
/// [PlaybackPhase], emitting [PlaybackPhase.completed] when the clip ends.
/// A platform error is logged here and returned as
/// [PlaybackFailure.unplayable].
final class AudioPlayersAudioPlayer implements AudioPlayerPort {
  AudioPlayersAudioPlayer({AudioPlayer? player, Logger? logger})
    : _player = player ?? AudioPlayer(),
      _log = logger ?? Logger('knit.audio_playback') {
    _subs = [
      _player.onPositionChanged.listen((pos) {
        _position = pos;
        _emitProgress();
      }),
      _player.onDurationChanged.listen((dur) {
        _duration = dur;
        _emitProgress();
      }),
      _player.onPlayerStateChanged.listen((state) {
        switch (state) {
          case PlayerState.playing:
            _phases.add(PlaybackPhase.playing);
          case PlayerState.paused:
            _phases.add(PlaybackPhase.paused);
          // Completion resets position too, so it's handled via onPlayerComplete;
          // stopped/disposed are caller-driven and carry no phase of their own.
          case PlayerState.completed:
          case PlayerState.stopped:
          case PlayerState.disposed:
            break;
        }
      }),
      _player.onPlayerComplete.listen((_) {
        _position = Duration.zero;
        _phases.add(PlaybackPhase.completed);
      }),
    ];
  }

  final AudioPlayer _player;
  final Logger _log;
  final StreamController<PlaybackProgress> _progress =
      StreamController<PlaybackProgress>.broadcast();
  final StreamController<PlaybackPhase> _phases =
      StreamController<PlaybackPhase>.broadcast();
  late final List<StreamSubscription<Object?>> _subs;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  void _emitProgress() =>
      _progress.add(PlaybackProgress(position: _position, duration: _duration));

  @override
  Stream<PlaybackProgress> get progress => _progress.stream;

  @override
  Stream<PlaybackPhase> get phases => _phases.stream;

  @override
  Future<Result<void, PlaybackFailure>> play(
    Uint8List bytes, {
    required String mime,
  }) {
    _position = Duration.zero;
    _duration = Duration.zero;
    return _guard(
      'play',
      () => _player.play(BytesSource(bytes, mimeType: mime)),
    );
  }

  @override
  Future<Result<void, PlaybackFailure>> pause() =>
      _guard('pause', _player.pause);

  @override
  Future<Result<void, PlaybackFailure>> resume() =>
      _guard('resume', _player.resume);

  @override
  Future<Result<void, PlaybackFailure>> seek(Duration position) =>
      _guard('seek', () => _player.seek(position));

  @override
  Future<Result<void, PlaybackFailure>> stop() => _guard('stop', _player.stop);

  Future<Result<void, PlaybackFailure>> _guard(
    String call,
    Future<void> Function() run,
  ) async {
    try {
      await run();
      return const Ok(null);
    } catch (e, s) {
      _log.severe('Audio $call failed', e, s);
      return const Err(PlaybackFailure.unplayable);
    }
  }

  @override
  Future<void> dispose() async {
    for (final sub in _subs) {
      await sub.cancel();
    }
    await _progress.close();
    await _phases.close();
    await _player.dispose();
  }
}
