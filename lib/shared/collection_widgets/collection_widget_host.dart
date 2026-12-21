import 'package:knit/core/result.dart';
import 'package:knit/shared/collection_widgets/collection_widget_failure.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_binding.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_request.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_tile.dart';

/// The platform's home-screen widgets: taps flow in as requests; which widgets
/// are placed, what they are bound to and what they show flow out. The
/// implementation catches and logs every platform error and returns
/// [CollectionWidgetFailure.host].
abstract interface class CollectionWidgetHost {
  /// The request that launched the app (cold start), or null. Consumed: a
  /// second call returns null.
  Future<Result<CollectionWidgetRequest?, CollectionWidgetFailure>> initial();

  /// Requests that arrive while the app is running (warm start). Never emits
  /// an error.
  Stream<CollectionWidgetRequest> get requests;

  /// Every placed widget with its bound collection.
  Future<Result<List<CollectionWidgetBinding>, CollectionWidgetFailure>>
  bindings();

  /// Binds widget [widgetId] to [collectionId], titled [title], and redraws
  /// it.
  Future<Result<void, CollectionWidgetFailure>> bind(
    int widgetId, {
    required String collectionId,
    required String title,
  });

  /// Redraws the widgets in [tiles] with what they now show.
  Future<Result<void, CollectionWidgetFailure>> publish(
    List<CollectionWidgetTile> tiles,
  );

  /// Sends the app to the background, back to the home screen the widget
  /// lives on.
  Future<Result<void, CollectionWidgetFailure>> returnToHomeScreen();
}

/// The host on platforms without home-screen widgets: no request ever
/// arrives, no widget is placed, and every call does nothing.
final class NoCollectionWidgetHost implements CollectionWidgetHost {
  const NoCollectionWidgetHost();

  @override
  Future<Result<CollectionWidgetRequest?, CollectionWidgetFailure>>
  initial() async => const Ok(null);

  @override
  Stream<CollectionWidgetRequest> get requests => const Stream.empty();

  @override
  Future<Result<List<CollectionWidgetBinding>, CollectionWidgetFailure>>
  bindings() async => const Ok([]);

  @override
  Future<Result<void, CollectionWidgetFailure>> bind(
    int widgetId, {
    required String collectionId,
    required String title,
  }) async => const Ok(null);

  @override
  Future<Result<void, CollectionWidgetFailure>> publish(
    List<CollectionWidgetTile> tiles,
  ) async => const Ok(null);

  @override
  Future<Result<void, CollectionWidgetFailure>> returnToHomeScreen() async =>
      const Ok(null);
}
