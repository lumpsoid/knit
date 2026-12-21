import 'dart:async';

import 'package:flutter/material.dart' hide SearchController;
import 'package:go_router/go_router.dart';
import 'package:knit/features/collection/presentation/collection_route.dart';
import 'package:knit/features/search/models/search_hit.dart';
import 'package:knit/features/search/search_controller.dart';
import 'package:knit/features/search/search_destination.dart';
import 'package:knit/features/search/search_repository.dart';
import 'package:knit/features/search/search_state.dart';
import 'package:knit/features/search/widgets/search_filter_bar.dart';
import 'package:knit/features/search/widgets/search_hit_tile.dart';
import 'package:knit/features/search/widgets/search_linked_to_bar.dart';
import 'package:knit/features/search/widgets/search_message.dart';
import 'package:knit/features/search/widgets/search_scope_chip.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/shared/links/links_repository.dart';
import 'package:knit/ui/link_picker/link_picker_sheet.dart';

/// Full-screen search (§3.2/§4.1): type a query, submit it from the keyboard,
/// and get every matching collection and card ranked most relevant first,
/// narrowed by the filter chips (kind, settled, archived, linked to). Opened
/// from a collection ([scopeCollectionId], §4.2) it searches only that
/// collection's cards, under an "In: <title>" chip whose ✕ widens it to
/// everything. Opened with [linkedCollectionId] ("Find linked cards"), it
/// lists everything linked to that collection at once, newest first.
///
/// Tapping a hit opens its collection (scrolled to the card for a card hit);
/// Back returns here with the results intact. A hit inside the collection the
/// search was opened from pops back to it instead, with the card to reveal.
final class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    this.scopeCollectionId,
    this.linkedCollectionId,
    required this.search,
    required this.collections,
    required this.links,
  });

  final String? scopeCollectionId;
  final String? linkedCollectionId;
  final SearchRepository search;
  final CollectionsRepository collections;
  final LinksRepository links;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

final class _SearchPageState extends State<SearchPage> {
  final TextEditingController _field = TextEditingController();
  late final SearchController _search;

  @override
  void initState() {
    super.initState();
    _search = SearchController(
      search: widget.search,
      collections: widget.collections,
      scopeCollectionId: widget.scopeCollectionId,
      linkedCollectionId: widget.linkedCollectionId,
    );
    unawaited(_search.start());
  }

  @override
  void dispose() {
    _field.dispose();
    _search.dispose();
    super.dispose();
  }

  void _clear() {
    _field.clear();
    unawaited(_search.submit(''));
  }

  void _open(SearchHit hit) {
    switch (_search.open(hit)) {
      case ReturnToOrigin(:final focusCardId):
        context.pop(focusCardId);
      case OpenCollection(:final collectionId, :final focusCardId):
        unawaited(
          context.push(
            CollectionRoute.path(collectionId, focusCardId: focusCardId),
          ),
        );
    }
  }

  /// The "Linked to…" chip: pick a collection or a card in the shared link
  /// picker, the chosen ones checked; a tap toggles it in the filter.
  Future<void> _pickLinkedTo() async {
    final choice = await LinkPickerSheet.show(
      context,
      links: widget.links,
      source: _search.state.filter.linkPick,
    );
    if (!mounted) return;
    await _search.toggleLinkedTo(choice);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _search,
      builder: (context, _) {
        final state = _search.state;
        final scope = state.scope;
        return Scaffold(
          appBar: AppBar(
            title: TextField(
              controller: _field,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: _search.submit,
              decoration: InputDecoration(
                hintText: scope == null
                    ? l10n.searchHint
                    : l10n.searchHintScoped,
                border: InputBorder.none,
              ),
            ),
            actions: [
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _field,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: l10n.actionClear,
                        icon: const Icon(Icons.close),
                        onPressed: _clear,
                      ),
              ),
            ],
            bottom: scope == null
                ? null
                : SearchScopeChip(
                    title: scope.title,
                    onClear: _search.clearScope,
                  ),
          ),
          body: Column(
            children: [
              SearchFilterBar(
                filter: state.filter,
                offersCollectionFilters: state.offersCollectionFilters,
                onResultType: _search.setResultType,
                onKind: _search.toggleKind,
                onSettled: _search.cycleSettled,
                onArchived: _search.setIncludeArchived,
              ),
              SearchLinkedToBar(
                targets: state.filter.linkedTo.toList(),
                onPick: _pickLinkedTo,
                onRemove: _search.removeLinkedTo,
              ),
              Expanded(child: _results(l10n, state)),
            ],
          ),
        );
      },
    );
  }

  Widget _results(AppLocalizations l10n, SearchState state) => switch (state) {
    SearchIdle() => SearchMessage(icon: Icons.search, text: l10n.searchIdle),
    SearchLoading() => const Center(child: CircularProgressIndicator()),
    SearchFailed() => SearchMessage(
      icon: Icons.error_outline,
      text: l10n.searchFailed,
      action: TextButton(
        onPressed: _search.retry,
        child: Text(l10n.actionRetry),
      ),
    ),
    SearchReady(hits: [], :final isBrowse, :final query) => SearchMessage(
      icon: Icons.search_off,
      text: isBrowse ? l10n.searchNothingLinked : l10n.searchNoResults(query),
    ),
    SearchReady(:final hits) => ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: hits.length,
      itemBuilder: (context, i) =>
          SearchHitTile(hit: hits[i], onTap: () => _open(hits[i])),
    ),
  };
}
