/// Where a collection is presented (§4.9): `/collections/:id/present`,
/// optionally at a card's slide (`card`) and over the collections already
/// presented below it (`below`, bottom first, comma-separated).
abstract final class PresentRoute {
  static const String pattern = '/collections/:id/present';

  static String path(
    String collectionId, {
    String? focusCardId,
    List<String> presentedBelow = const [],
  }) {
    final query = {
      'card': ?focusCardId,
      if (presentedBelow.isNotEmpty) 'below': presentedBelow.join(','),
    };
    return Uri(
      path: '/collections/$collectionId/present',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

  /// The card [path] opens at, from its query; null for the title slide.
  static String? focusCardOf(Map<String, String> query) => query['card'];

  /// The collections [path] is presented over, from its query.
  static List<String> presentedBelowOf(Map<String, String> query) => [
    for (final id in (query['below'] ?? '').split(','))
      if (id.isNotEmpty) id,
  ];
}
