import 'dart:async';

import 'package:knit/core/result.dart';
import 'package:knit/shared/collection_widgets/collection_widget_failure.dart';
import 'package:knit/shared/collection_widgets/collection_widget_host.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_binding.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_request.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_tile.dart';

/// [CollectionWidgetHost] with in-memory widgets: [launch] is the cold-start
/// tap (handed out once), [tap] sends a warm one, [placed] are the widgets on
/// the home screen. Records what it is asked to bind and draw.
final class FakeCollectionWidgetHost implements CollectionWidgetHost {
  FakeCollectionWidgetHost({this.launch, List<CollectionWidgetBinding>? placed})
    : placed = placed ?? [];

  CollectionWidgetRequest? launch;
  List<CollectionWidgetBinding> placed;

  /// Answers [bind] with this failure, or binds when it is null.
  CollectionWidgetFailure? bindFailure;

  final List<List<CollectionWidgetTile>> published = [];
  final List<(int, String, String)> bound = [];
  int returnedHome = 0;
  int bindingReads = 0;

  final StreamController<CollectionWidgetRequest> _warm =
      StreamController.broadcast();

  /// A tap while the app runs.
  void tap(CollectionWidgetRequest request) => _warm.add(request);

  @override
  Future<Result<CollectionWidgetRequest?, CollectionWidgetFailure>>
  initial() async {
    final request = launch;
    launch = null;
    return Ok(request);
  }

  @override
  Stream<CollectionWidgetRequest> get requests => _warm.stream;

  @override
  Future<Result<List<CollectionWidgetBinding>, CollectionWidgetFailure>>
  bindings() async {
    bindingReads++;
    return Ok(List.of(placed));
  }

  @override
  Future<Result<void, CollectionWidgetFailure>> bind(
    int widgetId, {
    required String collectionId,
    required String title,
  }) async {
    final failure = bindFailure;
    if (failure != null) return Err(failure);
    bound.add((widgetId, collectionId, title));
    placed = [
      for (final b in placed)
        if (b.widgetId != widgetId) b,
      CollectionWidgetBinding(widgetId: widgetId, collectionId: collectionId),
    ];
    return const Ok(null);
  }

  @override
  Future<Result<void, CollectionWidgetFailure>> publish(
    List<CollectionWidgetTile> tiles,
  ) async {
    published.add(tiles);
    return const Ok(null);
  }

  @override
  Future<Result<void, CollectionWidgetFailure>> returnToHomeScreen() async {
    returnedHome++;
    return const Ok(null);
  }
}
