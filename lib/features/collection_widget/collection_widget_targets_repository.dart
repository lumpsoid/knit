import 'package:knit/app/app_graph.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/collection_widgets/collection_widget_failure.dart';
import 'package:knit/shared/collections/models/collection_title.dart';
import 'package:logging/logging.dart';

/// The collections a home-screen widget can open, over the graph's store.
/// Never throws: an error is logged here and returned as
/// [CollectionWidgetFailure.storage].
final class CollectionWidgetTargetsRepository {
  CollectionWidgetTargetsRepository({required AppGraph graph, Logger? logger})
    : _graph = graph,
      _log = logger ?? Logger('knit.collection_widget');

  /// Read lazily: the store is bound by App Launch, after this is built.
  final AppGraph _graph;
  final Logger _log;

  /// Every live collection, most recently updated first (§8.6.3), imported
  /// ones included: a widget only opens them.
  Future<Result<List<CollectionTitle>, CollectionWidgetFailure>>
  targets() async {
    try {
      final summaries = await _graph.store.homeTimeline();
      return Ok([
        for (final s in summaries)
          CollectionTitle(collectionId: s.collectionId, title: s.title),
      ]);
    } catch (e, st) {
      _log.severe('Reading the collections failed', e, st);
      return const Err(CollectionWidgetFailure.storage);
    }
  }
}
