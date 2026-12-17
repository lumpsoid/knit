import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:knit/shared/audio_playback/audio_playback.dart';
import 'package:knit/shared/audio_playback/models/playback_state.dart';

/// [AudioPlayback.watch] as a [ValueListenable], for the Collection, Media
/// overview and Present pages, which read playback inside their builders and
/// are not migrated yet. Delete it once all three are (vc-arch
/// collection-media, collection-present and collection tasks).
///
/// App-wide, like the player: never disposed in the app.
final class AudioPlaybackMirror extends ValueNotifier<PlaybackState> {
  AudioPlaybackMirror(AudioPlayback playback) : super(const PlaybackIdle()) {
    _watching = playback.watch().listen((state) => value = state);
  }

  late final StreamSubscription<PlaybackState> _watching;

  @override
  void dispose() {
    unawaited(_watching.cancel());
    super.dispose();
  }
}
