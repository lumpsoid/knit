import 'package:knit/features/search/models/search_document.dart';
import 'package:knit/features/search/models/search_filter.dart';
import 'package:knit/features/search/models/search_hit.dart';
import 'package:knit/features/search/models/search_scope.dart';

/// What the Search page shows (§3.2/§4.1). Every case carries the session's
/// [filter] and [scope] (the collection the search is narrowed to, §4.2, or
/// null for everything); the case says where the last query stands.
sealed class SearchState {
  const SearchState({required this.filter, required this.scope});

  final SearchFilter filter;
  final SearchScope? scope;

  /// Whether the result-type and archived chips apply: a scoped search has
  /// one collection and no collection hits.
  bool get offersCollectionFilters => scope == null;

  /// This state with another [filter] and [scope]; the query's case stays.
  SearchState withSession({
    required SearchFilter filter,
    required SearchScope? scope,
  }) => switch (this) {
    SearchIdle() => SearchIdle(filter: filter, scope: scope),
    SearchLoading(:final query) => SearchLoading(
      query,
      filter: filter,
      scope: scope,
    ),
    SearchFailed(:final query) => SearchFailed(
      query,
      filter: filter,
      scope: scope,
    ),
    SearchReady(:final query, :final documents, :final hits) => SearchReady(
      query,
      documents: documents,
      hits: hits,
      filter: filter,
      scope: scope,
    ),
  };
}

/// Nothing to show: no query yet, or a blank one with nothing to browse.
final class SearchIdle extends SearchState {
  const SearchIdle({required super.filter, required super.scope});
}

/// The documents for [query] are being read.
final class SearchLoading extends SearchState {
  const SearchLoading(
    this.query, {
    required super.filter,
    required super.scope,
  });

  /// The submitted query, as typed.
  final String query;
}

/// Reading the documents for [query] failed; a retry runs it again.
final class SearchFailed extends SearchState {
  const SearchFailed(this.query, {required super.filter, required super.scope});

  final String query;
}

/// The [hits] for [query], ranked and already narrowed by the filter and
/// scope. [documents] is what they were drawn from: a filter or scope change
/// re-ranks it without reading the store again.
final class SearchReady extends SearchState {
  const SearchReady(
    this.query, {
    required this.documents,
    required this.hits,
    required super.filter,
    required super.scope,
  });

  final String query;
  final List<SearchDocument> documents;
  final List<SearchHit> hits;

  /// A ready search with no query lists what links to the filter's targets.
  bool get isBrowse => query.trim().isEmpty;
}
