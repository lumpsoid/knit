/// What a row (or the focus header) shows of a live endpoint (§4.4): a card's
/// excerpt and where it lives, or a collection's cover and size. Only a live
/// endpoint has one — a broken item carries none — so a preview never has to
/// say "missing".
sealed class EndpointPreview {
  const EndpointPreview({this.importedFrom});

  /// The `nickname#fingerprint` of the endpoint's collection's creator when
  /// that collection is someone else's (imported, read-only); null when own.
  final String? importedFrom;

  /// The one-line name of the endpoint: a collection's title, or a card's text
  /// (falling back to a kind-based summary).
  String get label;

  /// The image a row or the focus header shows for the endpoint: a card's
  /// first image, or a collection's cover; null when it has none.
  String? get thumbnailId;
}

/// A live card endpoint.
class CardEndpointPreview extends EndpointPreview {
  const CardEndpointPreview({
    required this.text,
    required this.collectionId,
    required this.collectionTitle,
    this.imageId,
    this.settled = false,
    super.importedFrom,
  });

  /// The card's text, trimmed; a kind-based summary when it has none.
  final String text;

  /// The collection that holds the card, and its title.
  final String collectionId;
  final String collectionTitle;

  /// The card's first image attachment (image cards only); null otherwise.
  final String? imageId;

  /// The card is settled (§3.3).
  final bool settled;

  @override
  String get label => text;

  @override
  String? get thumbnailId => imageId;
}

/// A live collection endpoint.
class CollectionEndpointPreview extends EndpointPreview {
  const CollectionEndpointPreview({
    required this.title,
    required this.cardCount,
    this.coverId,
    this.archived = false,
    super.importedFrom,
  });

  final String title;

  /// Live card count.
  final int cardCount;

  /// The cover image attachment; null when unset.
  final String? coverId;

  /// The collection is archived (§3.4).
  final bool archived;

  @override
  String get label => title;

  @override
  String? get thumbnailId => coverId;
}
