import 'dart:async';

import 'package:flutter/material.dart';
import 'package:knit/features/collection/presentation/collection_composer_state.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The attach sheet's Audio body (§4.2): a timer, a live waveform and a big
/// record button. Idle, the button starts; while capturing it stops, with
/// pause/resume beside it. Once a clip is staged ([hasClip]) it shows the clip
/// and its length, with play/pause ([onPlayClip], [clipPlaying]) and a discard.
///
/// The clock and the waveform are view state: the clock ticks while
/// [phase] is recording, and the bars follow [levels] (0 … 1).
class AttachAudioPanel extends StatefulWidget {
  const AttachAudioPanel({
    super.key,
    required this.phase,
    required this.hasClip,
    required this.levels,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onStop,
    required this.onDiscard,
    this.onPlayClip,
    this.clipPlaying = false,
  });

  /// Null ⇒ not recording (idle, or a clip is staged).
  final AudioRecordingPhase? phase;
  final bool hasClip;

  /// Opens the recorder's level stream; listened to while recording.
  final Stream<double> Function() levels;
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onStop;
  final VoidCallback onDiscard;

  /// Play or pause the staged clip; null ⇒ no play button.
  final VoidCallback? onPlayClip;
  final bool clipPlaying;

  @override
  State<AttachAudioPanel> createState() => _AttachAudioPanelState();
}

class _AttachAudioPanelState extends State<AttachAudioPanel> {
  static const int _barCount = 32;
  static const Color _red = Color(0xFFD93025);

  Timer? _ticker;
  Duration _elapsed = Duration.zero;
  StreamSubscription<double>? _levelSub;
  List<double> _bars = List.filled(_barCount, 0);

  @override
  void initState() {
    super.initState();
    _sync(null);
  }

  @override
  void didUpdateWidget(AttachAudioPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.phase != widget.phase) _sync(oldWidget.phase);
  }

  void _sync(AudioRecordingPhase? was) {
    final recording = widget.phase == AudioRecordingPhase.recording;
    // A fresh recording starts the clock at zero; a resume keeps it.
    if (recording && was == null) {
      _elapsed = Duration.zero;
      _bars = List.filled(_barCount, 0);
    }
    if (recording) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => _elapsed += const Duration(seconds: 1));
      });
      _levelSub ??= widget.levels().listen(
        (level) => setState(() => _bars = [..._bars.skip(1), level]),
      );
    } else {
      _ticker?.cancel();
      _ticker = null;
      unawaited(_levelSub?.cancel());
      _levelSub = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    unawaited(_levelSub?.cancel());
    super.dispose();
  }

  static String _format(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final phase = widget.phase;
    if (phase == null && widget.hasClip) return _clip(theme, l10n);
    final recording = phase == AudioRecordingPhase.recording;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _format(_elapsed),
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w300,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            _Waveform(
              bars: _bars,
              color: phase == null
                  ? theme.colorScheme.outlineVariant
                  : theme.colorScheme.primary,
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(width: 48),
                const SizedBox(width: 28),
                _RecordButton(
                  recording: phase != null,
                  color: _red,
                  tooltip: phase == null
                      ? l10n.collectionAudioStart
                      : l10n.collectionAudioStop,
                  onPressed: phase == null ? widget.onStart : widget.onStop,
                ),
                const SizedBox(width: 28),
                SizedBox(
                  width: 48,
                  child: phase == null
                      ? null
                      : IconButton(
                          tooltip: recording
                              ? l10n.collectionAudioPause
                              : l10n.collectionAudioResume,
                          icon: Icon(
                            recording ? Icons.pause : Icons.play_arrow,
                          ),
                          onPressed: recording
                              ? widget.onPause
                              : widget.onResume,
                        ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              switch (phase) {
                null => l10n.collectionAttachRecordHint,
                AudioRecordingPhase.recording => l10n.collectionAudioRecording,
                AudioRecordingPhase.paused => l10n.collectionAudioPaused,
              },
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _clip(ThemeData theme, AppLocalizations l10n) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Row(
              children: [
                IconButton.filled(
                  tooltip: widget.clipPlaying
                      ? l10n.collectionAudioPause
                      : l10n.collectionAudioPlay,
                  icon: Icon(
                    widget.clipPlaying ? Icons.pause : Icons.play_arrow,
                  ),
                  onPressed: widget.onPlayClip,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(l10n.collectionAudioMessage)),
                if (_elapsed > Duration.zero)
                  Text(
                    _format(_elapsed),
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                IconButton(
                  tooltip: l10n.actionRemove,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: widget.onDiscard,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.collectionAttachClipHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Waveform extends StatelessWidget {
  const _Waveform({required this.bars, required this.color});

  final List<double> bars;
  final Color color;

  static const double _height = 56;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _height,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final level in bars)
          AnimatedContainer(
            duration: const Duration(milliseconds: 100),
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            width: 4,
            height: 6 + level * (_height - 6),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    ),
  );
}

/// The big red button: a circle with a mic while idle, a rounded square with a
/// stop glyph while recording.
class _RecordButton extends StatelessWidget {
  const _RecordButton({
    required this.recording,
    required this.color,
    required this.tooltip,
    required this.onPressed,
  });

  final bool recording;
  final Color color;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        onTap: onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(recording ? 24 : 42),
          ),
          child: Icon(
            recording ? Icons.stop : Icons.mic,
            color: Colors.white,
            size: 36,
          ),
        ),
      ),
    ),
  );
}
