/// What the presentation's controller and page tests share: an attachment
/// read that counts, and the two seeded collections.
library;

import 'dart:typed_data';

import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/domain/attachment_failure.dart';
import 'package:knit/core/attachments/domain/attachment_models.dart';
import 'package:knit/core/attachments/domain/attachment_read_repository.dart';
import 'package:knit/sync/sync.dart';
import 'package:result_dart/result_dart.dart';

/// Serves every attachment and records which were read.
class CountingAttachments implements AttachmentReadRepository {
  final List<String> reads = [];

  @override
  Future<Result<AttachmentBytes, AttachmentFailure>> bytesOf(String id) async {
    reads.add(id);
    return Ok(AttachmentBytes(bytes: Uint8List(4), mime: 'image/png'));
  }
}

/// A graph over a fresh in-memory [SyncStore], opened.
Future<({SyncStore store, AppGraph graph})> openGraph() async {
  final store = SyncStore.inMemory();
  await store.open();
  return (store: store, graph: AppGraph()..bindStore(store));
}

Future<void> addCollection(
  SyncStore store,
  String id,
  String title, {
  String? description,
  String? coverAttachmentId,
}) => store.create(EntityType.collection, id, {
  'title': title,
  'description': description,
  'cover_attachment_id': coverAttachmentId,
});

Future<void> addCard(
  SyncStore store,
  String id,
  String collectionId,
  String position, {
  String kind = 'text',
  String? text,
  String? attachmentId,
}) => store.create(EntityType.card, id, {
  'collection_id': collectionId,
  'kind': kind,
  'text': text,
  'attachment_id': attachmentId,
}, position: position);

Future<void> addLink(
  SyncStore store,
  String id,
  String sourceId,
  String targetType,
  String targetId,
) => store.create(EntityType.link, id, {
  'source_type': 'card',
  'source_id': sourceId,
  'target_type': targetType,
  'target_id': targetId,
});
