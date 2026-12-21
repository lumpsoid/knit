import 'package:flutter/foundation.dart';
import 'package:knit/features/collection_present/models/present_link_kind.dart';

/// One live link of a presented card (§4.4), seen from the card: the [kind] and
/// [id] of the other end, and its [label] (a collection's title or a card's
/// text). Broken links are left out.
@immutable
class PresentLink {
  const PresentLink({
    required this.kind,
    required this.id,
    required this.label,
    required this.collectionId,
    this.outgoing = true,
    this.collectionTitle,
    this.imageAttachmentId,
  });

  final PresentLinkKind kind;
  final String id;
  final String label;

  /// The collection presented to follow this link: the target itself, or the
  /// target card's collection.
  final String collectionId;

  /// Whether the presented card links out to the other end (a backlink when
  /// false). Only a link out makes a Connection card (§4.2).
  final bool outgoing;

  /// A card target's collection title; null for a collection target.
  final String? collectionTitle;

  /// The target's picture: a collection's cover, an image card's first image.
  final String? imageAttachmentId;
}
