/// Where the Collection Edit page lives in `router.dart`.
abstract final class CollectionEditRoute {
  static const pattern = '/collections/:id/edit';

  static String path(String collectionId) => '/collections/$collectionId/edit';
}
