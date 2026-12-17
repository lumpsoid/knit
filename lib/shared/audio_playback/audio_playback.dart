import 'dart:async';
import 'dart:typed_data';

import 'package:knit/core/attachments/domain/attachment_read_repository.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/audio_playback/audio_player_port.dart';
import 'package:knit/shared/audio_playback/models/playback_phase.dart';
import 'package:knit/shared/audio_playback/models/playback_progress.dart';
import 'package:knit/shared/audio_playback/models/playback_source.dart';
import 'package:knit/shared/audio_playback/models/playback_state.dart';
import 'package:knit/shared/audio_playback/playback_failure.dart';
import 'package:logging/logging.dart';
// The attachment read port still returns result_dart's Result.
import 'package:result_dart/result_dart.dart' as rd;

/// The app's one audio player, a process that outlives every page: a clip
/// started in the Media overview keeps playing in the Collection's bar.
///
/// Watch it with [watch]; drive it with [toggle], [seek], [stop] and [close].
/// Position ticks a few times a second, so only what shows playback should
/// listen. Operations never throw.
final class AudioPlayback {
  AudioPlayback({
    required AudioPlayerPort player,
    required AttachmentReadRepository attachments,
    Logger? logger,
  }) : _player = player,
       _attachments = attachments,
       _log = logger ?? Logger('knit.audio_playback') {
    _progressSub = player.progress.listen(_onProgress);
    _phaseSub = player.phases.listen(_onPhase);
  }

  final AudioPlayerPort _player;
  final AttachmentReadRepository _attachments;
  final Logger _log;

  late final StreamSubscription<PlaybackProgress> _progressSub;
  late final StreamSubscription<PlaybackPhase> _phaseSub;

  PlaybackState _state = const PlaybackIdle();
  final StreamController<PlaybackState> _changes =
      StreamController<PlaybackState>.broadcast(sync: true);

  /// Bumped by every start and close, so a slow read can't clobber a newer
  /// tap.
  int _loadToken = 0;

  /// The loaded clip's bytes, kept so a replay needn't read them again.
  ({Uint8List bytes, String mime})? _loaded;

  /// The current state first, then every change.
  Stream<PlaybackState> watch() => Stream.multi((out) {
    out.add(_state);
    final changes = _changes.stream.listen(out.addSync);
    out.onCancel = changes.cancel;
  });

  /// Starts [source] if it isn't the loaded clip; otherwise pauses, resumes
  /// or replays it. A tap superseded by a newer one is [Ok]. On [Err] nothing
  /// changed, or (a failed start) nothing is loaded.
  Future<Result<void, PlaybackFailure>> toggle(PlaybackSource source) async {
    final current = _state;
    if (current is! PlaybackActive || current.source != source) {
      return _start(source);
    }
    return switch (current.phase) {
      PlaybackPhase.playing => _player.pause(),
      PlaybackPhase.paused => _player.resume(),
      PlaybackPhase.completed => _replay(),
      PlaybackPhase.loading => const Ok(null),
    };
  }

  /// Moves the loaded clip to [position]; the state shows it at once.
  Future<Result<void, PlaybackFailure>> seek(Duration position) async {
    final current = _state;
    if (current is! PlaybackActive) return const Ok(null);
    _emit(current.copyWith(position: position));
    return _player.seek(position);
  }

  /// Stops [source] if it is the loaded clip.
  Future<void> stop(PlaybackSource source) async {
    final current = _state;
    if (current is PlaybackActive && current.source == source) await close();
  }

  /// Stops whatever is loaded; the state is [PlaybackIdle] at once.
  Future<void> close() async {
    _loadToken++;
    _loaded = null;
    _emit(const PlaybackIdle());
    // The port logged a failure; nothing is shown as playing either way.
    await _player.stop();
  }

  Future<Result<void, PlaybackFailure>> _start(PlaybackSource source) async {
    final token = ++_loadToken;
    _emit(PlaybackActive(source: source, phase: PlaybackPhase.loading));
    final clip = await _read(source);
    if (token != _loadToken) return const Ok(null);
    if (clip == null) {
      _emit(const PlaybackIdle());
      return const Err(PlaybackFailure.missing);
    }
    _loaded = clip;
    final played = await _player.play(clip.bytes, mime: clip.mime);
    if (played is Err && token == _loadToken) {
      _loaded = null;
      _emit(const PlaybackIdle());
    }
    return played;
  }

  Future<({Uint8List bytes, String mime})?> _read(PlaybackSource source) async {
    switch (source) {
      case UnsavedClip(:final bytes, :final mime):
        return (bytes: bytes, mime: mime);
      case AttachmentClip(:final attachmentId):
        switch (await _attachments.bytesOf(attachmentId)) {
          case rd.Ok(:final value):
            return (bytes: value.bytes, mime: value.mime);
          case rd.Failure(:final error):
            _log.warning('Audio bytes missing for $attachmentId', error);
            return null;
        }
    }
  }

  Future<Result<void, PlaybackFailure>> _replay() async {
    final clip = _loaded;
    if (clip == null) return const Err(PlaybackFailure.missing);
    return _player.play(clip.bytes, mime: clip.mime);
  }

  void _onProgress(PlaybackProgress p) {
    final current = _state;
    if (current is! PlaybackActive) return;
    _emit(current.copyWith(position: p.position, duration: p.duration));
  }

  void _onPhase(PlaybackPhase phase) {
    final current = _state;
    if (current is! PlaybackActive) return;
    // A finished clip stays loaded, rewound, so the bar offers a replay
    // instead of vanishing mid-scroll.
    _emit(
      phase == PlaybackPhase.completed
          ? current.copyWith(phase: phase, position: Duration.zero)
          : current.copyWith(phase: phase),
    );
  }

  void _emit(PlaybackState next) {
    _state = next;
    _changes.add(next);
  }

  /// Releases the platform player. The app's player lives as long as the
  /// app; tests call this.
  Future<void> dispose() async {
    await _progressSub.cancel();
    await _phaseSub.cancel();
    await _changes.close();
    await _player.dispose();
  }
}
