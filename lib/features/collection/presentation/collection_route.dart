/// Where the Collection page lives in `router.dart`, for pages that open a
/// collection by path. `card` names a card to reveal on entry.
abstract final class CollectionRoute {
  static const pattern = '/collections/:id';

  static String path(String collectionId, {String? focusCardId}) => Uri(
    path: '/collections/$collectionId',
    queryParameters: focusCardId == null ? null : {'card': focusCardId},
  ).toString();

  /// The card to reveal for a Collection page at [query].
  static String? focusCardOf(Map<String, String> query) => query['card'];
}
