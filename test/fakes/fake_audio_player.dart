import 'dart:async';
import 'dart:typed_data';

import 'package:knit/core/result.dart';
import 'package:knit/shared/audio_playback/audio_player_port.dart';
import 'package:knit/shared/audio_playback/models/playback_phase.dart';
import 'package:knit/shared/audio_playback/models/playback_progress.dart';
import 'package:knit/shared/audio_playback/playback_failure.dart';

/// [AudioPlayerPort] that records each call in [calls] and lets a test drive
/// the position and phase streams. Set [failing] to make every call but
/// [stop] fail.
final class FakeAudioPlayer implements AudioPlayerPort {
  final _progress = StreamController<PlaybackProgress>.broadcast();
  final _phases = StreamController<PlaybackPhase>.broadcast();
  final List<String> calls = [];
  Uint8List? lastBytes;
  bool failing = false;

  @override
  Stream<PlaybackProgress> get progress => _progress.stream;

  @override
  Stream<PlaybackPhase> get phases => _phases.stream;

  Result<void, PlaybackFailure> _record(String call) {
    calls.add(call);
    return failing ? const Err(PlaybackFailure.unplayable) : const Ok(null);
  }

  @override
  Future<Result<void, PlaybackFailure>> play(
    Uint8List bytes, {
    required String mime,
  }) async {
    lastBytes = bytes;
    return _record('play');
  }

  @override
  Future<Result<void, PlaybackFailure>> pause() async => _record('pause');

  @override
  Future<Result<void, PlaybackFailure>> resume() async => _record('resume');

  @override
  Future<Result<void, PlaybackFailure>> seek(Duration position) async =>
      _record('seek:$position');

  @override
  Future<Result<void, PlaybackFailure>> stop() async {
    calls.add('stop');
    return const Ok(null);
  }

  @override
  Future<void> dispose() async {
    await _progress.close();
    await _phases.close();
  }

  void emitPhase(PlaybackPhase phase) => _phases.add(phase);

  void emitProgress(Duration position, Duration duration) =>
      _progress.add(PlaybackProgress(position: position, duration: duration));
}
