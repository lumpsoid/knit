/// Where the Collection Media page lives in `router.dart`.
abstract final class CollectionMediaRoute {
  static const pattern = '/collections/:id/media';

  static String path(String collectionId) => '/collections/$collectionId/media';
}
