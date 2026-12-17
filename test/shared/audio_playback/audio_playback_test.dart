import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/attachments/domain/attachment_failure.dart';
import 'package:knit/core/attachments/domain/attachment_models.dart';
import 'package:knit/core/attachments/domain/attachment_read_repository.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/audio_playback/audio_playback.dart';
import 'package:knit/shared/audio_playback/models/playback_phase.dart';
import 'package:knit/shared/audio_playback/models/playback_source.dart';
import 'package:knit/shared/audio_playback/models/playback_state.dart';
import 'package:knit/shared/audio_playback/playback_failure.dart';
import 'package:result_dart/result_dart.dart' as rd;

import '../../fakes/fake_audio_player.dart';

/// A read port that returns a fixed result and counts its reads (a replay
/// must not read again).
final class _FakeRead implements AttachmentReadRepository {
  _FakeRead(this._result);
  final rd.Result<AttachmentBytes, AttachmentFailure> _result;
  int calls = 0;

  @override
  Future<rd.Result<AttachmentBytes, AttachmentFailure>> bytesOf(
    String id,
  ) async {
    calls++;
    return _result;
  }
}

void main() {
  final clip = AttachmentBytes(
    bytes: Uint8List.fromList([1, 2, 3]),
    mime: 'audio/mp4',
  );
  const a1 = AttachmentClip('a1');
  late FakeAudioPlayer player;
  late _FakeRead read;
  late AudioPlayback playback;
  late List<PlaybackState> seen;

  void startWith(rd.Result<AttachmentBytes, AttachmentFailure> result) {
    player = FakeAudioPlayer();
    read = _FakeRead(result);
    playback = AudioPlayback(player: player, attachments: read);
    seen = [];
    playback.watch().listen(seen.add);
  }

  PlaybackState current() => seen.last;

  tearDown(() => playback.dispose());

  test('watch starts idle', () async {
    startWith(rd.Ok(clip));
    await pumpEventQueue();
    expect(current(), isA<PlaybackIdle>());
  });

  test('toggling a fresh clip reads its bytes and plays them', () async {
    startWith(rd.Ok(clip));
    final played = await playback.toggle(a1);
    await pumpEventQueue();

    expect(played, isA<Ok<void, PlaybackFailure>>());
    expect(current().phaseOf(a1), PlaybackPhase.loading);
    expect(player.calls, ['play']);
    expect(player.lastBytes, clip.bytes);
  });

  test('a phase from the player shows as the clip playing', () async {
    startWith(rd.Ok(clip));
    await playback.toggle(a1);
    player.emitPhase(PlaybackPhase.playing);
    await pumpEventQueue();

    expect(current().phaseOf(a1), PlaybackPhase.playing);
    expect(current().phaseOf(const AttachmentClip('a2')), isNull);
  });

  test('toggling the loaded clip pauses, then resumes', () async {
    startWith(rd.Ok(clip));
    await playback.toggle(a1);
    player.emitPhase(PlaybackPhase.playing);
    await pumpEventQueue();

    await playback.toggle(a1);
    expect(player.calls.last, 'pause');
    player.emitPhase(PlaybackPhase.paused);
    await pumpEventQueue();

    await playback.toggle(a1);
    expect(player.calls.last, 'resume');
  });

  test('progress samples update position and duration', () async {
    startWith(rd.Ok(clip));
    await playback.toggle(a1);
    player.emitProgress(const Duration(seconds: 2), const Duration(seconds: 9));
    await pumpEventQueue();

    expect(
      current(),
      isA<PlaybackActive>()
          .having((s) => s.position, 'position', const Duration(seconds: 2))
          .having((s) => s.duration, 'duration', const Duration(seconds: 9)),
    );
  });

  test('a finished clip stays loaded, rewound', () async {
    startWith(rd.Ok(clip));
    await playback.toggle(a1);
    player.emitProgress(const Duration(seconds: 5), const Duration(seconds: 5));
    player.emitPhase(PlaybackPhase.completed);
    await pumpEventQueue();

    expect(
      current(),
      isA<PlaybackActive>()
          .having((s) => s.phase, 'phase', PlaybackPhase.completed)
          .having((s) => s.position, 'position', Duration.zero),
    );
  });

  test('a replay reuses the loaded bytes', () async {
    startWith(rd.Ok(clip));
    await playback.toggle(a1);
    player.emitPhase(PlaybackPhase.completed);
    await pumpEventQueue();

    await playback.toggle(a1);
    expect(player.calls, ['play', 'play']);
    expect(read.calls, 1);
  });

  test('seek shows the new position at once', () async {
    startWith(rd.Ok(clip));
    await playback.toggle(a1);
    await playback.seek(const Duration(seconds: 3));
    await pumpEventQueue();

    expect(player.calls.last, 'seek:0:00:03.000000');
    expect(
      current(),
      isA<PlaybackActive>().having(
        (s) => s.position,
        'position',
        const Duration(seconds: 3),
      ),
    );
  });

  test('close stops the player and goes idle', () async {
    startWith(rd.Ok(clip));
    await playback.toggle(a1);
    await playback.close();
    await pumpEventQueue();

    expect(current(), isA<PlaybackIdle>());
    expect(player.calls.last, 'stop');
  });

  test('stop leaves another clip playing', () async {
    startWith(rd.Ok(clip));
    await playback.toggle(a1);
    await playback.stop(const AttachmentClip('a2'));
    await pumpEventQueue();
    expect(current().phaseOf(a1), PlaybackPhase.loading);

    await playback.stop(a1);
    await pumpEventQueue();
    expect(current(), isA<PlaybackIdle>());
  });

  test('missing bytes fail as missing and leave nothing loaded', () async {
    startWith(rd.Failure(const AttachmentBytesMissing('h')));
    final played = await playback.toggle(a1);
    await pumpEventQueue();

    expect(
      played,
      isA<Err<void, PlaybackFailure>>().having(
        (e) => e.failure,
        'failure',
        PlaybackFailure.missing,
      ),
    );
    expect(current(), isA<PlaybackIdle>());
    expect(player.calls, isEmpty);
  });

  test('a player failure is returned and leaves nothing loaded', () async {
    startWith(rd.Ok(clip));
    player.failing = true;
    final played = await playback.toggle(a1);
    await pumpEventQueue();

    expect(
      played,
      isA<Err<void, PlaybackFailure>>().having(
        (e) => e.failure,
        'failure',
        PlaybackFailure.unplayable,
      ),
    );
    expect(current(), isA<PlaybackIdle>());
  });

  test('a newer tap wins over a slow read', () async {
    final slow = Completer<rd.Result<AttachmentBytes, AttachmentFailure>>();
    player = FakeAudioPlayer();
    playback = AudioPlayback(player: player, attachments: _SlowRead(slow));
    seen = [];
    playback.watch().listen(seen.add);

    final first = playback.toggle(a1);
    final staged = UnsavedClip(Uint8List.fromList([9]), mime: 'audio/mp4');
    await playback.toggle(staged);
    slow.complete(rd.Ok(clip));
    expect(await first, isA<Ok<void, PlaybackFailure>>());
    await pumpEventQueue();

    expect(current().phaseOf(staged), PlaybackPhase.loading);
    expect(player.calls, ['play']);
  });

  group('a clip not stored yet', () {
    final bytes = Uint8List.fromList([9, 9]);

    test('plays from its bytes, without a read', () async {
      startWith(rd.Failure(const AttachmentNotFound('x')));
      await playback.toggle(UnsavedClip(bytes, mime: 'audio/mp4'));
      await pumpEventQueue();

      expect(
        current().phaseOf(UnsavedClip(bytes, mime: 'audio/mp4')),
        PlaybackPhase.loading,
      );
      expect(player.lastBytes, same(bytes));
      expect(read.calls, 0);
    });

    test('a second tap on the same bytes pauses it', () async {
      startWith(rd.Ok(clip));
      await playback.toggle(UnsavedClip(bytes, mime: 'audio/mp4'));
      player.emitPhase(PlaybackPhase.playing);
      await pumpEventQueue();
      await playback.toggle(UnsavedClip(bytes, mime: 'audio/mp4'));
      expect(player.calls, ['play', 'pause']);
    });

    test('re-recorded bytes start over', () async {
      startWith(rd.Ok(clip));
      await playback.toggle(UnsavedClip(bytes, mime: 'audio/mp4'));
      player.emitPhase(PlaybackPhase.playing);
      await pumpEventQueue();
      final again = Uint8List.fromList([7]);
      await playback.toggle(UnsavedClip(again, mime: 'audio/mp4'));
      expect(player.calls, ['play', 'play']);
      expect(player.lastBytes, same(again));
    });
  });
}

/// A read port that answers when the test completes [_answer].
final class _SlowRead implements AttachmentReadRepository {
  _SlowRead(this._answer);
  final Completer<rd.Result<AttachmentBytes, AttachmentFailure>> _answer;

  @override
  Future<rd.Result<AttachmentBytes, AttachmentFailure>> bytesOf(String id) =>
      _answer.future;
}
