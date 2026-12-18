import 'package:knit/app/app_graph.dart';
import 'package:knit/core/ids/id_generator.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/core/recents/infra/in_memory_recent_targets_repository.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/links/links_repository.dart';
import 'package:knit/sync/sync.dart';

/// A [LinksRepository] over [graph] with in-memory recents ([recents], or a
/// fresh empty one).
LinksRepository linksOver(
  AppGraph graph, {
  IdGenerator ids = const UuidIdGenerator(),
  InMemoryRecentTargetsRepository? recents,
}) {
  final r = recents ?? InMemoryRecentTargetsRepository();
  return LinksRepository(
    graph: graph,
    ids: ids,
    recentsRead: r,
    recentsWrite: r,
  );
}

/// The value of an [Ok] [result]; fails the test on an [Err].
T valueOf<T, F>(Result<T, F> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final failure) => throw StateError('expected Ok, got Err($failure)'),
};

/// Writes a live collection [id] titled [title] to [store].
Future<void> seedCollection(SyncStore store, String id, String title) =>
    store.create(EntityType.collection, id, {
      'title': title,
      'cover_attachment_id': null,
    });

/// Writes a live text card [id] saying [text] into [collectionId] at
/// [position] to [store].
Future<void> seedCard(
  SyncStore store,
  String id,
  String collectionId,
  String text,
  String position,
) => store.create(EntityType.card, id, {
  'collection_id': collectionId,
  'kind': 'text',
  'text': text,
}, position: position);
