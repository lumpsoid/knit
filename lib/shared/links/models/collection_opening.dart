import 'package:flutter/foundation.dart';
import 'package:knit/shared/links/models/endpoint_preview.dart';

/// Where to open an endpoint so it can be seen inside its collection (§4.2):
/// the collection, and the card to scroll to and highlight for a card endpoint.
@immutable
class CollectionOpening {
  const CollectionOpening({required this.collectionId, this.focusCardId});

  final String collectionId;
  final String? focusCardId;

  /// The opening of the live endpoint [id] described by [preview].
  static CollectionOpening of(String id, EndpointPreview preview) =>
      switch (preview) {
        CollectionEndpointPreview() => CollectionOpening(collectionId: id),
        CardEndpointPreview(:final collectionId) => CollectionOpening(
          collectionId: collectionId,
          focusCardId: id,
        ),
      };

  @override
  bool operator ==(Object other) =>
      other is CollectionOpening &&
      other.collectionId == collectionId &&
      other.focusCardId == focusCardId;

  @override
  int get hashCode => Object.hash(collectionId, focusCardId);
}
