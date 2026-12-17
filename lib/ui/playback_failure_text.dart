import 'package:flutter/widgets.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/audio_playback/playback_failure.dart';

/// What the user is told when a clip doesn't play.
extension PlaybackFailureText on PlaybackFailure {
  String text(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      PlaybackFailure.missing => l10n.audioPlaybackMissing,
      PlaybackFailure.unplayable => l10n.audioPlaybackFailed,
    };
  }
}
