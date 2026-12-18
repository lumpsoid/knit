import 'package:flutter/material.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/sync_status/models/sync_status.dart';

/// The calm app-bar sync marker (§4.8, §6.6): whether this device's changes
/// are shared. A tap asks for a fresh count through [onRefresh].
///
/// Relay-less, the pending count only grows, so it reads as "saved on this
/// device", never an alarm: every state uses the same quiet colour, and the
/// icons are clouds, never a "tap to save" disk.
final class SyncStatusMarker extends StatelessWidget {
  const SyncStatusMarker({
    super.key,
    required this.status,
    required this.onRefresh,
  });

  final SyncStatus status;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (icon, tooltip) = switch (status) {
      SyncStatusKnown(allShared: false, :final pending) => (
        Icons.cloud_upload_outlined,
        l10n.syncPending(pending),
      ),
      SyncStatusUnknown() ||
      SyncStatusKnown() => (Icons.cloud_done_outlined, l10n.syncAllSaved),
      SyncStatusUnavailable() => (
        Icons.cloud_off_outlined,
        l10n.syncUnavailable,
      ),
    };
    return IconButton(
      tooltip: tooltip,
      onPressed: onRefresh,
      icon: Icon(icon, color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}
