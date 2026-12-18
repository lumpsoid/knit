import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:knit/shared/sync_status/models/sync_status.dart';
import 'package:knit/shared/sync_status/sync_status_repository.dart';

/// [SyncStatusRepository.watch] as a [ValueListenable], for the Timeline
/// page, which is not migrated yet. Delete it once it is (vc-arch timeline
/// task).
///
/// App-wide, like the repository: never disposed in the app.
final class SyncStatusMirror extends ValueNotifier<SyncStatus> {
  SyncStatusMirror(SyncStatusRepository status)
    : _status = status,
      super(const SyncStatusUnknown()) {
    _watching = status.watch().listen((next) => value = next);
  }

  final SyncStatusRepository _status;
  late final StreamSubscription<SyncStatus> _watching;

  /// [SyncStatusRepository.refresh], for the page that shows the marker.
  Future<void> refresh() => _status.refresh();

  @override
  void dispose() {
    unawaited(_watching.cancel());
    super.dispose();
  }
}
