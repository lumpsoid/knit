import 'package:flutter/material.dart';
import 'package:knit/features/collection_media/widgets/media_row_subtitle.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/audio_playback/models/playback_phase.dart';

/// An audio item: a play/pause button, the picked file's name (or "Audio" for
/// a recording), and its caption and date.
class MediaAudioRow extends StatelessWidget {
  const MediaAudioRow({
    super.key,
    required this.title,
    required this.caption,
    required this.date,
    required this.phase,
    required this.onPlay,
    required this.onLongPress,
  });

  final String? title;
  final String? caption;
  final String date;

  /// The clip's phase in the player; null when it isn't the loaded clip.
  final PlaybackPhase? phase;

  /// Null when the item has no clip to play.
  final VoidCallback? onPlay;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final name = title?.trim();
    final phase = this.phase;
    final active = phase != null;
    final color = active
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return ListTile(
      leading: phase == PlaybackPhase.loading
          ? const SizedBox(
              width: 40,
              height: 40,
              child: Padding(
                padding: EdgeInsets.all(8),
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : Icon(
              phase == PlaybackPhase.playing
                  ? Icons.pause_circle
                  : Icons.play_circle,
              size: 40,
              color: color,
            ),
      title: Text(
        active
            ? l10n.collectionAudioNowPlaying
            : (name == null || name.isEmpty ? l10n.collectionCardAudio : name),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: active ? TextStyle(color: color) : null,
      ),
      subtitle: mediaRowSubtitle(caption, date),
      onTap: onPlay,
      onLongPress: onLongPress,
    );
  }
}
