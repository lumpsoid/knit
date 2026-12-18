import 'package:flutter/foundation.dart';

/// Whether this device's changes have reached a relay (§4.8, §6.6).
sealed class SyncStatus {
  const SyncStatus();
}

/// Not read yet.
final class SyncStatusUnknown extends SyncStatus {
  const SyncStatusUnknown();
}

/// [pending] local ops no relay has acked. Relay-less today, so nothing is
/// ever acked and the count only grows: the changes are saved on this device,
/// not yet shared.
@immutable
final class SyncStatusKnown extends SyncStatus {
  const SyncStatusKnown(this.pending);

  final int pending;

  /// Nothing waits to be shared.
  bool get allShared => pending == 0;

  /// Compared when the repository decides whether a read changed anything.
  @override
  bool operator ==(Object other) =>
      other is SyncStatusKnown && other.pending == pending;

  @override
  int get hashCode => pending.hashCode;
}

/// The count could not be read.
final class SyncStatusUnavailable extends SyncStatus {
  const SyncStatusUnavailable();
}
