import 'dart:async';

import 'package:flutter/services.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/collection_widgets/collection_widget_failure.dart';
import 'package:knit/shared/collection_widgets/collection_widget_host.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_binding.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_request.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_tile.dart';
import 'package:logging/logging.dart';

/// The Android home-screen widget over the `knit/collection_widget` method
/// channel (`CollectionWidgetChannel.kt`): requests flow in (a tapped or newly
/// placed widget), bindings and tiles flow out (the native provider redraws
/// from what it is handed).
final class MethodChannelCollectionWidgetHost implements CollectionWidgetHost {
  MethodChannelCollectionWidgetHost({MethodChannel? channel, Logger? logger})
    : _channel = channel ?? const MethodChannel(channelName),
      _log = logger ?? Logger('knit.collection_widgets') {
    _channel.setMethodCallHandler(_handle);
  }

  static const String channelName = 'knit/collection_widget';

  final MethodChannel _channel;
  final Logger _log;
  final StreamController<CollectionWidgetRequest> _requests =
      StreamController.broadcast();

  Future<Object?> _handle(MethodCall call) async {
    if (call.method != 'request') return null;
    final request = parseRequest(call.arguments);
    if (request != null) _requests.add(request);
    return null;
  }

  @override
  Future<Result<CollectionWidgetRequest?, CollectionWidgetFailure>>
  initial() async {
    try {
      return Ok(
        parseRequest(await _channel.invokeMethod<Object?>('initialRequest')),
      );
    } catch (e, st) {
      _log.severe('Reading the launch widget request failed', e, st);
      return const Err(CollectionWidgetFailure.host);
    }
  }

  @override
  Stream<CollectionWidgetRequest> get requests => _requests.stream;

  @override
  Future<Result<List<CollectionWidgetBinding>, CollectionWidgetFailure>>
  bindings() async {
    try {
      final raw = await _channel.invokeListMethod<Object?>('bindings') ?? [];
      return Ok([
        for (final entry in raw.whereType<Map<Object?, Object?>>())
          if (entry['widgetId'] case final int widgetId)
            CollectionWidgetBinding(
              widgetId: widgetId,
              collectionId: switch (entry['collectionId']) {
                final String id => id,
                _ => null,
              },
            ),
      ]);
    } catch (e, st) {
      _log.severe('Reading the widgets failed', e, st);
      return const Err(CollectionWidgetFailure.host);
    }
  }

  @override
  Future<Result<void, CollectionWidgetFailure>> bind(
    int widgetId, {
    required String collectionId,
    required String title,
  }) => _invoke('bind', {
    'widgetId': widgetId,
    'collectionId': collectionId,
    'title': title,
  });

  @override
  Future<Result<void, CollectionWidgetFailure>> publish(
    List<CollectionWidgetTile> tiles,
  ) => _invoke('publish', [
    for (final t in tiles)
      switch (t) {
        LiveCollectionWidgetTile() => {
          'widgetId': t.widgetId,
          'title': t.title,
          'removed': false,
          'quickInput': t.quickInput,
        },
        RemovedCollectionWidgetTile() => {
          'widgetId': t.widgetId,
          'title': null,
          'removed': true,
          'quickInput': false,
        },
      },
  ]);

  @override
  Future<Result<void, CollectionWidgetFailure>> returnToHomeScreen() =>
      _invoke('returnToHomeScreen', null);

  Future<Result<void, CollectionWidgetFailure>> _invoke(
    String method,
    Object? arguments,
  ) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
      return const Ok(null);
    } catch (e, st) {
      _log.severe('The widget call $method failed', e, st);
      return const Err(CollectionWidgetFailure.host);
    }
  }

  /// Decodes a request map from the platform: `{type: open, collectionId}`,
  /// `{type: quickInput, collectionId}` or `{type: configure, widgetId}`;
  /// anything else is null.
  static CollectionWidgetRequest? parseRequest(Object? raw) {
    if (raw is! Map) return null;
    return switch ((raw['type'], raw['collectionId'], raw['widgetId'])) {
      ('open', final String id, _) when id.isNotEmpty => OpenCollectionRequest(
        id,
      ),
      ('quickInput', final String id, _) when id.isNotEmpty =>
        QuickInputRequest(id),
      ('configure', _, final int widgetId) => ConfigureWidgetRequest(widgetId),
      _ => null,
    };
  }
}
