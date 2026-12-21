import 'package:flutter/widgets.dart';
import 'package:knit/shared/audio_playback/audio_playback.dart';
import 'package:knit/shared/audio_playback/models/playback_phase.dart';
import 'package:knit/shared/audio_playback/models/playback_source.dart';

/// Builds with [clip]'s phase in [playback], rebuilding only when it changes
/// (not on every position tick). Null when [clip] isn't the loaded clip.
class ClipPhaseBuilder extends StatefulWidget {
  const ClipPhaseBuilder({
    super.key,
    required this.playback,
    required this.clip,
    required this.builder,
  });

  final AudioPlayback playback;
  final PlaybackSource clip;
  final Widget Function(PlaybackPhase? phase) builder;

  @override
  State<ClipPhaseBuilder> createState() => _ClipPhaseBuilderState();
}

class _ClipPhaseBuilderState extends State<ClipPhaseBuilder> {
  late final Stream<PlaybackPhase?> _phases = widget.playback
      .watch()
      .map((state) => state.phaseOf(widget.clip))
      .distinct();

  @override
  Widget build(BuildContext context) => StreamBuilder<PlaybackPhase?>(
    stream: _phases,
    builder: (context, snapshot) => widget.builder(snapshot.data),
  );
}
