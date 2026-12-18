import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/audio_playback/models/playback_phase.dart';
import 'package:knit/shared/audio_playback/models/playback_source.dart';
import 'package:knit/shared/audio_playback/models/playback_state.dart';

/// The shared player's [state] and the [clip] an audio chip plays.
typedef AudioChipPlayback = ({
  ValueListenable<PlaybackState> state,
  PlaybackSource clip,
});

/// An audio card's in-feed chip. Tapping its icon starts/toggles playback in the
/// shared player; when this card is the one playing it flips — a primary-tinted
/// pause/play icon and a "Now playing" label — so the user can scroll back and
/// find it. [playback] null ⇒ no attachment to play: a plain, static mic chip.
class AudioCardChip extends StatelessWidget {
  const AudioCardChip({
    super.key,
    required this.name,
    required this.playback,
    required this.onToggle,
  });

  /// The picked file's name, shown in place of the generic "Audio" label; null
  /// or empty for an in-app recording.
  final String? name;
  final AudioChipPlayback? playback;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final playback = this.playback;
    if (playback == null) {
      return _chip(context, active: false, playing: false, loading: false);
    }
    return ValueListenableBuilder<PlaybackState>(
      valueListenable: playback.state,
      builder: (context, state, _) {
        final phase = state.phaseOf(playback.clip);
        return _chip(
          context,
          active: phase != null,
          playing: phase == PlaybackPhase.playing,
          loading: phase == PlaybackPhase.loading,
        );
      },
    );
  }

  Widget _chip(
    BuildContext context, {
    required bool active,
    required bool playing,
    required bool loading,
  }) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final color = active
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Own circular Material so the tap ripple clips to a circle around the
        // button instead of splashing onto the bubble's rounded rectangle (where
        // it would spill past the left corner and clip square on the right).
        Material(
          type: MaterialType.transparency,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkResponse(
            onTap: onToggle,
            containedInkWell: true,
            radius: 30,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: loading
                  ? const SizedBox(
                      width: 48,
                      height: 48,
                      child: Padding(
                        padding: EdgeInsets.all(2),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : Icon(
                      playing ? Icons.pause_circle : Icons.play_circle,
                      size: 48,
                      color: color,
                    ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 180),
          child: Text(
            active
                ? l10n.collectionAudioNowPlaying
                : (name?.isNotEmpty == true ? name! : l10n.collectionCardAudio),
            style: active ? TextStyle(color: color) : null,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
