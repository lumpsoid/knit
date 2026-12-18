import 'package:flutter/foundation.dart';
import 'package:knit/shared/links/models/link_target.dart';

/// A card the picker's search may offer, with the collection it sits in.
@immutable
class CardInCollection {
  const CardInCollection({required this.card, required this.collectionId});

  final LinkTarget card;
  final String collectionId;
}
