import 'package:flutter/foundation.dart';

/// A collection's editable header (spec §3.1): its [title], optional
/// [description] and optional cover image (`cover_attachment_id`, §7.4.1).
@immutable
final class CollectionDetails {
  const CollectionDetails({
    required this.collectionId,
    required this.title,
    this.description,
    this.coverAttachmentId,
  });

  final String collectionId;
  final String title;

  /// The free-text blurb; null when unset.
  final String? description;

  /// The cover image's attachment id; null when the collection has no cover.
  final String? coverAttachmentId;

  /// Compared when the repository decides whether a re-read changed anything.
  @override
  bool operator ==(Object other) =>
      other is CollectionDetails &&
      other.collectionId == collectionId &&
      other.title == title &&
      other.description == description &&
      other.coverAttachmentId == coverAttachmentId;

  @override
  int get hashCode =>
      Object.hash(collectionId, title, description, coverAttachmentId);
}
