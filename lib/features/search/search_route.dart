/// Where the Search page lives in `router.dart`. A scoped search names the
/// collection it is narrowed to (`in`); "Find linked cards" names the
/// collection whose links it lists (`linked`). A hit in the scope collection
/// pops with the card to reveal (a `String`, null for none).
abstract final class SearchRoute {
  static const pattern = '/search';

  static String path({String? inCollection, String? linkedTo}) => Uri(
    path: pattern,
    queryParameters: {'in': ?inCollection, 'linked': ?linkedTo}.nullIfEmpty,
  ).toString();

  /// The collection a search at [query] is narrowed to.
  static String? scopeOf(Map<String, String> query) => query['in'];

  /// The collection a search at [query] lists the links to.
  static String? linkedToOf(Map<String, String> query) => query['linked'];
}

extension on Map<String, String> {
  Map<String, String>? get nullIfEmpty => isEmpty ? null : this;
}
