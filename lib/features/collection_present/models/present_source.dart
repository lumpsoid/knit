import 'package:flutter/foundation.dart';
import 'package:knit/features/collection_present/models/present_card.dart';

/// Everything a presentation is planned from: the collection header and its
/// cards in feed order (settled ones included — the planner drops them).
@immutable
class PresentSource {
  const PresentSource({
    required this.collectionId,
    required this.title,
    this.description,
    this.coverAttachmentId,
    this.cards = const [],
  });

  final String collectionId;
  final String title;
  final String? description;
  final String? coverAttachmentId;
  final List<PresentCard> cards;
}
