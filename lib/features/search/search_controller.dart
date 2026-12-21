import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/search/models/search_document.dart';
import 'package:knit/features/search/models/search_card_kind.dart';
import 'package:knit/features/search/models/search_filter.dart';
import 'package:knit/features/search/models/search_hit.dart';
import 'package:knit/features/search/models/search_link_target.dart';
import 'package:knit/features/search/models/search_result_type.dart';
import 'package:knit/features/search/models/search_scope.dart';
import 'package:knit/features/search/search_destination.dart';
import 'package:knit/features/search/search_ranker.dart';
import 'package:knit/features/search/search_repository.dart';
import 'package:knit/features/search/search_state.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/shared/collections/models/collection_details.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/link_picker_choice.dart';

/// The Search page (§3.2/§4.1): runs a submitted query over the documents
/// through the pure [SearchFilter] and [SearchRanker]. Opened from a
/// collection (§4.2) it is narrowed to that collection's cards until the scope
/// is cleared, and that collection stays the origin a hit inside it returns
/// to. Opened with a "Linked to…" collection ("Find linked cards"), it lists
/// what links to it with no query.
final class SearchController extends ChangeNotifier {
  SearchController({
    required SearchRepository search,
    required CollectionsRepository collections,
    String? scopeCollectionId,
    String? linkedCollectionId,
    SearchRanker ranker = const SearchRanker(),
  }) : _search = search,
       _collections = collections,
       _ranker = ranker,
       _origin = scopeCollectionId == null
           ? null
           : SearchScope(collectionId: scopeCollectionId),
       _state = SearchIdle(
         filter: SearchFilter(
           linkedTo: {
             if (linkedCollectionId != null)
               SearchLinkTarget(
                 kind: ConnectedEntityKind.collection,
                 id: linkedCollectionId,
               ),
           },
         ),
         scope: scopeCollectionId == null
             ? null
             : SearchScope(collectionId: scopeCollectionId),
       );

  final SearchRepository _search;
  final CollectionsRepository _collections;
  final SearchRanker _ranker;

  /// The collection the search was opened from; clearing the scope keeps it.
  final SearchScope? _origin;

  StreamSubscription<Map<String, CollectionDetails>>? _titles;

  /// Guards against an older, slower search overwriting a newer one.
  int _requestToken = 0;
  bool _disposed = false;

  SearchState _state;
  SearchState get state => _state;

  void _emit(SearchState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Follows the collection titles the scope chip and "Linked to…" chips
  /// show, and lists what links to an opening "Linked to…" target. A second
  /// call does nothing. Never throws.
  Future<void> start() async {
    if (_titles != null) return;
    _titles = _collections.watchAll().listen(
      _showTitles,
      // Unread titles leave the chips with their fallback label.
      onError: (Object _) {},
    );
    if (_state.filter.browsesWithoutQuery) await submit('');
  }

  /// Searches for [query]. A blank query goes back to idle, unless a
  /// "Linked to…" target is set: then it lists every match, newest first
  /// (§4.1). A newer submit wins over an older one still reading. Never
  /// throws.
  Future<void> submit(String query) async {
    final token = ++_requestToken;
    final filter = _state.filter;
    final scope = _state.scope;
    if (query.trim().isEmpty && !filter.browsesWithoutQuery) {
      _emit(SearchIdle(filter: filter, scope: scope));
      return;
    }
    _emit(SearchLoading(query, filter: filter, scope: scope));
    final result = await _search.loadDocuments();
    if (token != _requestToken) return;
    // The filter and scope may have changed while it read: rank with today's.
    final now = _state;
    switch (result) {
      case Ok(:final value):
        _emit(_ranked(query, value, now));
      case Err():
        _emit(SearchFailed(query, filter: now.filter, scope: now.scope));
    }
  }

  /// Runs a failed query again (the error view's retry). Does nothing in any
  /// other state. Never throws.
  Future<void> retry() async {
    if (_state case SearchFailed(:final query)) await submit(query);
  }

  /// Shows only [type] results. Never throws.
  Future<void> setResultType(SearchResultType type) =>
      _refilter(_state.filter.copyWith(type: type));

  /// Turns the [kind] chip on, or off when it is on. Never throws.
  Future<void> toggleKind(SearchCardKind kind) =>
      _refilter(_state.filter.toggleKind(kind));

  /// Moves the Settled chip to its next choice. Never throws.
  Future<void> cycleSettled() =>
      _refilter(_state.filter.copyWith(settled: _state.filter.settled.next));

  /// Includes archived collections and their cards, or leaves them out.
  /// Never throws.
  Future<void> setIncludeArchived(bool include) =>
      _refilter(_state.filter.copyWith(includeArchived: include));

  /// Applies the link picker's [choice]: a picked or unpicked target is
  /// added to the "Linked to…" filter, or removed when it is there. Anything
  /// else (a dismissed picker) changes nothing. Never throws.
  Future<void> toggleLinkedTo(LinkPickerChoice? choice) async {
    final target = switch (choice) {
      LinkTargetPicked(:final target) => target,
      LinkTargetUnpicked(:final target) => target,
      LinkToNewCollection() || null => null,
    };
    if (target == null) return;
    await _refilter(_state.filter.toggleLinkedTo(SearchLinkTarget.of(target)));
  }

  /// Drops [target] from the "Linked to…" filter (its chip's ✕). Never
  /// throws.
  Future<void> removeLinkedTo(SearchLinkTarget target) async {
    if (!_state.filter.linkedTo.contains(target)) return;
    await _refilter(_state.filter.toggleLinkedTo(target));
  }

  /// Widens a scoped search to everything (the scope chip's ✕). Never throws.
  Future<void> clearScope() async {
    if (_state.scope == null) return;
    await _rerun(_state.withSession(filter: _state.filter, scope: null));
  }

  /// Where [hit] leads: back to the collection the search was opened from
  /// for a hit inside it, else its own collection.
  SearchDestination open(SearchHit hit) =>
      SearchDestination.of(hit, origin: _origin);

  Future<void> _refilter(SearchFilter filter) =>
      _rerun(_state.withSession(filter: filter, scope: _state.scope));

  /// Shows [next] (a changed filter or scope) and applies it to the last
  /// query: re-ranks the documents already read, or reads them again after a
  /// failure. A read in flight ranks with it when it lands. With no query,
  /// adding the first "Linked to…" target starts browsing, and dropping the
  /// last one goes back to idle.
  Future<void> _rerun(SearchState next) async {
    final query = switch (next) {
      SearchIdle() => '',
      SearchLoading(:final query) ||
      SearchFailed(:final query) ||
      SearchReady(:final query) => query,
    };
    if (query.trim().isEmpty && !next.filter.browsesWithoutQuery) {
      _requestToken++;
      _emit(SearchIdle(filter: next.filter, scope: next.scope));
      return;
    }
    _emit(next);
    switch (next) {
      case SearchReady(:final documents):
        _emit(_ranked(query, documents, next));
      case SearchIdle() || SearchFailed():
        await submit(query);
      case SearchLoading():
        break;
    }
  }

  /// [documents] the filter and scope of [session] keep, ranked against
  /// [query], or with no query listed newest first (a "Linked to…" browse).
  SearchReady _ranked(
    String query,
    List<SearchDocument> documents,
    SearchState session,
  ) {
    final kept = session.filter.narrow(documents, scope: session.scope);
    return SearchReady(
      query,
      documents: documents,
      hits: query.trim().isEmpty
          ? _ranker.browse(kept)
          : _ranker.rank(query, kept),
      filter: session.filter,
      scope: session.scope,
    );
  }

  void _showTitles(Map<String, CollectionDetails> all) {
    final titles = {for (final d in all.values) d.collectionId: d.title};
    final scope = _state.scope;
    _emit(
      _state.withSession(
        filter: _state.filter.withCollectionTitles(titles),
        scope: scope?.withTitle(titles[scope.collectionId] ?? scope.title),
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _requestToken++;
    unawaited(_titles?.cancel());
    super.dispose();
  }
}
