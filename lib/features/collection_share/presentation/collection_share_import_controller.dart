import 'dart:async';

import 'package:knit/core/files/domain/domain.dart';
import 'package:knit/features/collection/presentation/collection_route_args.dart';
import 'package:knit/features/collection_share/domain/collection_share_failure.dart';
import 'package:knit/features/collection_share/domain/collection_share_import_repository.dart';
import 'package:knit/features/collection_share/presentation/collection_share_import_state.dart';
import 'package:knit/features/timeline/domain/timeline_channel.dart';
import 'package:logging/logging.dart';
import 'package:result_dart/result_dart.dart';

/// One import of a `.knitc` share file (docs/collection_share.md "Import"):
/// read it — picked in Settings, or opened from another app — validate it
/// into a preview, then apply it, ping the Timeline and point the Collection
/// carrier at it. One per import; the preview sheet disposes it.
class CollectionShareImportController {
  CollectionShareImportController({
    required CollectionShareImportRepository importRepository,
    required FileSourcePort sourcePort,
    required CollectionRouteArgsWriter collectionRouteArgs,
    required TimelineChannelEmitter timelineChannel,
    Logger? logger,
  }) : _import = importRepository,
       _source = sourcePort,
       _collectionRouteArgs = collectionRouteArgs,
       _timelineChannel = timelineChannel,
       _log = logger ?? Logger('knit.collection_share');

  final CollectionShareImportRepository _import;
  final FileSourcePort _source;
  final CollectionRouteArgsWriter _collectionRouteArgs;
  final TimelineChannelEmitter _timelineChannel;
  final Logger _log;

  final CollectionShareImportState state = CollectionShareImportState();

  /// Set first by [dispose], so a plan still being read drops its own staging.
  bool _disposed = false;

  /// Let the user pick a file, then read it. False when the pick was
  /// cancelled or failed (nothing to preview).
  Future<bool> pick() async {
    switch (await _source.pick()) {
      case Ok(:final value):
        if (value == null) return false;
        await read(value);
        return true;
      case Failure(:final error):
        _log.severe(
          'picking a share file failed',
          error.error,
          error.stackTrace,
        );
        return false;
    }
  }

  /// Read the file another app handed over at [path].
  Future<void> open(String path) => read(path);

  /// Validate the file at [path] into a preview.
  Future<void> read(String path) async {
    state.startReading();
    final result = await _import.plan(path);
    if (_disposed) {
      // The sheet closed mid-read: drop what the plan staged, touch no state.
      if (result case Ok()) await _import.discard();
      return;
    }
    result.fold(
      state.showPlan,
      (failure) => _fail(failure, 'the share file was not accepted'),
    );
  }

  /// Apply the previewed file. Returns its collection id — already written to
  /// the Collection carrier, so the caller only navigates — or null.
  Future<String?> confirm() async {
    final plan = state.plan;
    if (plan == null || state.status != ShareImportStatus.ready) return null;
    state.startImporting();
    final result = await _import.apply(plan);
    // Even a partial import changed the home feed.
    _timelineChannel.emit(const RefreshChannelEvent());
    return result.fold(
      (imported) {
        _collectionRouteArgs.open(imported.collectionId);
        return imported.collectionId;
      },
      (failure) {
        _fail(failure, 'importing the share file failed');
        return null;
      },
    );
  }

  void _fail(CollectionShareFailure failure, String message) {
    _log.severe(message, failure.error, failure.stackTrace);
    state.fail(failure);
  }

  /// Drops what a preview staged unless it is being (or was) imported.
  void dispose() {
    _disposed = true;
    if (state.status != ShareImportStatus.importing) {
      unawaited(_import.discard());
    }
    state.dispose();
  }
}
