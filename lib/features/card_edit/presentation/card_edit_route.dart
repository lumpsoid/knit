/// Where the Card Edit page lives in `router.dart`, for a card opened by id.
/// The Collection page still opens it through its carrier (vc-arch 17, 18).
abstract final class CardEditRoute {
  static const pattern = '/cards/:id/edit';

  static String path(String cardId) => '/cards/$cardId/edit';
}
