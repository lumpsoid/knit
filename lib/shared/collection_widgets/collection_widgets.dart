import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/ownership/collection_ownership.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/collection_widgets/collection_widget_failure.dart';
import 'package:knit/shared/collection_widgets/collection_widget_host.dart';
import 'package:knit/shared/collection_widgets/collection_widget_tile_planner.dart';
import 'package:knit/shared/collection_widgets/models/bound_collection.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_request.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_tap.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_tile.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// The home-screen collection widgets (Android), a long-lived process.
///
/// It holds the one widget tap waiting to be handled, from launch on, until a
/// page [take]s it; a newer tap replaces one nobody has taken. While someone
/// [keepTilesCurrent], it redraws every placed widget's tile after each
/// collection header change (a rename) and on each [TileKeeping.refresh].
///
/// Never throws: a store or host error is logged where it is caught.
final class CollectionWidgets {
  CollectionWidgets({
    required CollectionWidgetHost host,
    required AppGraph graph,
    required CollectionsRepository collections,
    Logger? logger,
  }) : _host = host,
       _graph = graph,
       _collections = collections,
       _log = logger ?? Logger('knit.collection_widgets');

  final CollectionWidgetHost _host;

  /// Read lazily: the store is bound by App Launch, after this is built.
  final AppGraph _graph;
  final CollectionsRepository _collections;
  final Logger _log;

  CollectionWidgetRequest? _pending;
  final StreamController<CollectionWidgetRequest?> _changes =
      StreamController<CollectionWidgetRequest?>.broadcast();
  StreamSubscription<CollectionWidgetRequest>? _receiving;

  /// The tiles last handed to the host: an unchanged plan isn't re-sent.
  List<CollectionWidgetTile>? _published;
  Future<void>? _refreshing;
  bool _refreshAgain = false;

  /// Listens for taps made while the app runs, then reads the one that
  /// launched it. A second call does nothing.
  Future<void> start() async {
    if (_receiving != null) return;
    _receiving = _host.requests.listen(_set);
    if (await _host.initial() case Ok(:final value?)) _set(value);
  }

  /// The pending request (null when there is none) first, then each change.
  Stream<CollectionWidgetRequest?> watch() => Stream.multi((out) {
    out.add(_pending);
    final changes = _changes.stream.listen(out.add);
    out.onCancel = changes.cancel;
  });

  /// Hands out the pending request, or null.
  CollectionWidgetRequest? take() {
    final request = _pending;
    if (request != null) _set(null);
    return request;
  }

  void _set(CollectionWidgetRequest? next) {
    _pending = next;
    _changes.add(next);
  }

  /// What [request] leads to. A tap on a widget whose collection is gone
  /// redraws the tiles, so it shows "removed"; a collection that cannot be
  /// read counts as gone. Reads the store: call it once the store is bound.
  Future<CollectionWidgetTap> resolve(CollectionWidgetRequest request) async {
    switch (request) {
      case ConfigureWidgetRequest(:final widgetId):
        return ChooseWidgetCollection(widgetId);
      case OpenCollectionRequest(:final collectionId):
        return _openBound(collectionId, quickInput: false);
      case QuickInputRequest(:final collectionId):
        return _openBound(collectionId, quickInput: true);
    }
  }

  Future<CollectionWidgetTap> _openBound(
    String collectionId, {
    required bool quickInput,
  }) async {
    final bound = await _readBound({collectionId});
    if (bound case Ok(:final value) when value.containsKey(collectionId)) {
      return OpenBoundCollection(collectionId, quickInput: quickInput);
    }
    unawaited(_refreshTiles());
    return const BoundCollectionRemoved();
  }

  /// Binds widget [widgetId] to [collectionId], titled [title], and redraws
  /// it.
  Future<Result<void, CollectionWidgetFailure>> bind(
    int widgetId, {
    required String collectionId,
    required String title,
  }) => _host.bind(widgetId, collectionId: collectionId, title: title);

  /// Sends the app to the background, back to the home screen a widget tap
  /// came from.
  Future<void> returnToHomeScreen() async {
    await _host.returnToHomeScreen();
  }

  /// Starts redrawing the tiles after each collection header change, and
  /// draws them once now. Reads the store: call it once the store is bound.
  /// The caller stops it when it no longer can vouch for that.
  TileKeeping keepTilesCurrent() {
    // The first event is the current set: it draws the tiles once now.
    final headers = _collections.watchAll().listen(
      (_) => unawaited(_refreshTiles()),
      onError: (Object _) => unawaited(_refreshTiles()),
    );
    return TileKeeping._(this, headers);
  }

  /// Re-reads every bound collection and redraws the widgets whose tile
  /// changed. Calls made while one runs fold into a single follow-up run.
  Future<void> _refreshTiles() {
    final running = _refreshing;
    if (running != null) {
      _refreshAgain = true;
      return running;
    }
    return _refreshing = _refreshLoop().whenComplete(() => _refreshing = null);
  }

  Future<void> _refreshLoop() async {
    do {
      _refreshAgain = false;
      await _refreshOnce();
    } while (_refreshAgain);
  }

  Future<void> _refreshOnce() async {
    final bindings = switch (await _host.bindings()) {
      Ok(:final value) => value,
      Err() => null,
    };
    if (bindings == null) return;
    final bound = switch (await _readBound(
      CollectionWidgetTilePlanner.boundIds(bindings),
    )) {
      Ok(:final value) => value,
      Err() => null,
    };
    if (bound == null) return;
    final tiles = CollectionWidgetTilePlanner.plan(bindings, bound);
    if (listEquals(tiles, _published)) return;
    if (await _host.publish(tiles) case Ok()) _published = tiles;
  }

  /// The live collections among [collectionIds]; deleted or unknown ids are
  /// absent.
  Future<Result<Map<String, BoundCollection>, CollectionWidgetFailure>>
  _readBound(Set<String> collectionIds) async {
    if (collectionIds.isEmpty) return const Ok({});
    try {
      final store = _graph.store;
      final me = await store.authorPubkey();
      final rows = await store.getMany(EntityType.collection, collectionIds);
      return Ok({
        for (final row in rows)
          if (!row.deleted)
            row.id: BoundCollection(
              title: switch (row.content['title']) {
                final String title => title,
                _ => '',
              },
              canAddCards: CollectionOwnership.of(row.createdBy, me).canEdit,
            ),
      });
    } catch (e, st) {
      _log.severe('Reading the bound collections failed', e, st);
      return const Err(CollectionWidgetFailure.storage);
    }
  }

  /// Stops listening. The app's instance is never closed; tests close theirs.
  Future<void> close() async {
    await _receiving?.cancel();
    await _changes.close();
  }
}

/// A running [CollectionWidgets.keepTilesCurrent]: the tiles follow every
/// collection header change until [stop].
final class TileKeeping {
  TileKeeping._(this._widgets, this._headers);

  final CollectionWidgets _widgets;
  final StreamSubscription<Object?> _headers;

  /// Redraws the tiles now: for what headers don't carry (deletes, restores,
  /// wipes). Never throws.
  Future<void> refresh() => _widgets._refreshTiles();

  /// Stops following header changes.
  void stop() => unawaited(_headers.cancel());
}
