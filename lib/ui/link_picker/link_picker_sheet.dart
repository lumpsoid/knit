import 'dart:async';

import 'package:flutter/material.dart';
import 'package:knit/core/recents/presentation/recent_targets_row.dart';
import 'package:knit/shared/links/links_repository.dart';
import 'package:knit/shared/links/models/link_pick.dart';
import 'package:knit/shared/links/models/link_picker_choice.dart';
import 'package:knit/shared/links/models/link_target.dart';
import 'package:knit/ui/link_picker/link_picker_controller.dart';
import 'package:knit/ui/link_picker/link_picker_state.dart';
import 'package:knit/shared/collections/models/collection_title.dart';
import 'package:knit/shared/collections/similar_collection_finder.dart';
import 'package:knit/ui/new_collection_bar.dart';
import 'package:knit/ui/new_collection_choice.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The one link picker (§4.4) the Collection screen and the Card Edit page both
/// open: browse the collections, link to one directly (the "Recent" row offers
/// the ones last linked to), or drill into one to pick a card in it. Renders
/// a session's [LinkPickerState]; drilling asks for a collection's cards
/// through [onOpenCollection]. A target the source card already links to shows
/// a ✓, and tapping it again picks its removal. Pops the [LinkPickerChoice]
/// (null when dismissed). With [onNewCollection], the collections level leads
/// with a "New collection" row: tapping it closes the sheet and reports the
/// row's global rect. Search's "Linked to…" chip opens it to pick filter
/// targets ([LinkFilterPick]): its ✓ marks the chosen ones.
class LinkPickerSheet extends StatefulWidget {
  const LinkPickerSheet({
    super.key,
    required this.state,
    required this.onOpenCollection,
    this.onSearch,
    this.onNewCollection,
  });

  final LinkPickerState state;
  final ValueChanged<String> onOpenCollection;
  final ValueChanged<String>? onSearch;
  final ValueChanged<Rect?>? onNewCollection;

  /// Open a picker session for [source] over [links] and return the choice: a
  /// target to link, a ✓ one to unlink, or — when the [source] offers it — a
  /// new collection: its row grows into the shared title line (§4.1), whose
  /// similar-title offer picks that existing collection instead.
  static Future<LinkPickerChoice?> show(
    BuildContext context, {
    required LinksRepository links,
    required LinkPick source,
  }) async {
    final picker = LinkPickerController(links: links, pick: source);
    unawaited(picker.load());
    var wantsNew = false;
    Rect? newFrom;
    try {
      final choice = await showModalBottomSheet<LinkPickerChoice>(
        context: context,
        isScrollControlled: true,
        builder: (_) => ListenableBuilder(
          listenable: picker,
          builder: (_, _) => LinkPickerSheet(
            state: picker.state,
            onOpenCollection: (id) => unawaited(picker.openCollection(id)),
            onSearch: (query) => unawaited(picker.search(query)),
            onNewCollection: source.offersNewCollection
                ? (origin) {
                    wantsNew = true;
                    newFrom = origin;
                  }
                : null,
          ),
        ),
      );
      if (!wantsNew || !context.mounted) return choice;
      return await newCollection(context, picker.state, newFrom);
    } finally {
      picker.dispose();
    }
  }

  /// The "New collection" line grown from [origin]: a title to create, or one
  /// of the collections [state] may link to when the title reads like it.
  static Future<LinkPickerChoice?> newCollection(
    BuildContext context,
    LinkPickerState state,
    Rect? origin,
  ) async {
    final offered = state.linkableCollections;
    final existing = [
      for (final c in offered)
        CollectionTitle(collectionId: c.id, title: c.label),
    ];
    final made = await showNewCollectionBar(
      context,
      origin: origin,
      originColor: Theme.of(context).colorScheme.surfaceContainerLow,
      originRadius: 0,
      similarTo: (typed) => SimilarCollectionFinder.find(typed, existing),
      existingActionLabel: AppLocalizations.of(context).linkPickerLinkThere,
    );
    return switch (made) {
      NewCollectionCreate(:final title) => LinkToNewCollection(title),
      // Picked, never toggled: a ✓ collection stays linked (§6.4).
      NewCollectionUseExisting(:final collectionId) => LinkTargetPicked(
        offered.firstWhere((c) => c.id == collectionId),
      ),
      null => null,
    };
  }

  @override
  State<LinkPickerSheet> createState() => _LinkPickerSheetState();
}

class _LinkPickerSheetState extends State<LinkPickerSheet> {
  @override
  Widget build(BuildContext context) {
    final onNew = widget.onNewCollection;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        child: LinkPickerView(
          state: widget.state,
          onOpenCollection: widget.onOpenCollection,
          onSearch: widget.onSearch,
          onChoice: (choice) => Navigator.of(context).pop(choice),
          onNewCollection: onNew == null
              ? null
              : (origin) {
                  onNew(origin);
                  Navigator.of(context).pop();
                },
        ),
      ),
    );
  }
}

/// The link picker's two levels (§4.4) without a sheet around them, so the
/// attach sheet's Connection mode (§4.2) can embed them: the collections (a
/// "Recent" row, a "New collection" row with [onNewCollection], ✓ marks), and
/// one drilled collection's cards. A tap reports its [LinkPickerChoice] through
/// [onChoice]. [selectedId] highlights a target chosen but not yet used, and
/// [showHeader] off leaves the title to the host. With [onSearch], a search
/// field tops the collections level: typing lists the matching collections
/// and cards (from every collection) in place of it.
class LinkPickerView extends StatefulWidget {
  const LinkPickerView({
    super.key,
    required this.state,
    required this.onOpenCollection,
    required this.onChoice,
    this.onSearch,
    this.onNewCollection,
    this.selectedId,
    this.showHeader = true,
    this.shrinkWrap = true,
  });

  final LinkPickerState state;
  final ValueChanged<String> onOpenCollection;
  final ValueChanged<LinkPickerChoice> onChoice;
  final ValueChanged<String>? onSearch;
  final ValueChanged<Rect?>? onNewCollection;
  final String? selectedId;
  final bool showHeader;
  final bool shrinkWrap;

  @override
  State<LinkPickerView> createState() => _LinkPickerViewState();
}

class _LinkPickerViewState extends State<LinkPickerView> {
  /// The collection currently drilled into; null ⇒ the collections list.
  String? _drilledId;

  /// The search field's text; kept across a drill and back.
  late final TextEditingController _query = TextEditingController(
    text: widget.state.query,
  );

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _drill(LinkTarget collection) {
    setState(() => _drilledId = collection.id);
    widget.onOpenCollection(collection.id);
  }

  /// Report what tapping [target] means: link it, or unlink a ✓ one.
  void _choose(LinkTarget target) =>
      widget.onChoice(widget.state.choose(target));

  @override
  Widget build(BuildContext context) {
    final drilledId = _drilledId;
    if (drilledId != null) return _cardsList(drilledId);
    final onSearch = widget.onSearch;
    if (onSearch == null) return _collectionsList();
    // One column, so the field keeps its focus while the list below swaps.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showHeader) _header(),
        _SearchField(controller: _query, onChanged: onSearch),
        Flexible(
          child: widget.state.searching
              ? _searchResults()
              : _collectionsList(withHeader: false),
        ),
      ],
    );
  }

  Widget _header() {
    final l10n = AppLocalizations.of(context);
    return _SheetHeader(switch (widget.state.source) {
      LinkFromMine() => l10n.collectionLinkFromMineTitle,
      NewConnection() => l10n.collectionConnectionPickerTitle,
      LinkSelection(:final cardIds) => l10n.collectionLinkSelectedTitle(
        cardIds.length,
      ),
      LinkFilterPick() => l10n.searchLinkedTo,
      _ => l10n.collectionLinkFinderTitle,
    });
  }

  /// The collections and cards the typed search matches.
  Widget _searchResults() {
    final l10n = AppLocalizations.of(context);
    final state = widget.state;
    final collections = state.matchingCollections;
    final cards = state.matchingCards;
    if (collections.isEmpty && cards != null && cards.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(l10n.linkPickerNoMatches),
      );
    }
    return ListView(
      shrinkWrap: widget.shrinkWrap,
      children: [
        if (collections.isNotEmpty) ...[
          _SheetHeader(l10n.linkPickerSearchCollections),
          for (final c in collections) _collectionRow(c),
        ],
        if (cards == null)
          const _SheetSpinner()
        else if (cards.isNotEmpty) ...[
          _SheetHeader(l10n.linkPickerSearchCards),
          for (final c in cards)
            _cardRow(
              c.card,
              collectionTitle: switch (state.collection(c.collectionId)) {
                final col? => _collectionLabel(l10n, col),
                null => null,
              },
            ),
        ],
      ],
    );
  }

  Widget _collectionsList({bool withHeader = true}) {
    final l10n = AppLocalizations.of(context);
    final state = widget.state;
    final collections = state.collections;
    if (collections == null) return const _SheetSpinner();
    final recents = state.recentCollections;
    final onNew = widget.onNewCollection;
    final nothingToLink = Padding(
      padding: const EdgeInsets.all(24),
      child: Text(l10n.collectionNothingToLink),
    );
    // With nothing to link to yet, a new collection is still offered.
    if (collections.isEmpty && onNew == null) return nothingToLink;
    final selectedId = widget.selectedId;
    return ListView(
      shrinkWrap: widget.shrinkWrap,
      children: [
        if (withHeader && widget.showHeader) _header(),
        RecentTargetsRow(
          labels: [for (final c in recents) _collectionLabel(l10n, c)],
          checked: {
            for (var i = 0; i < recents.length; i++)
              if (state.isLinked(recents[i]) || recents[i].id == selectedId) i,
          },
          onSelected: (i) => _choose(recents[i]),
        ),
        if (onNew != null)
          Builder(
            builder: (rowContext) => ListTile(
              leading: const Icon(Icons.add),
              title: Text(l10n.linkPickerNewCollection),
              onTap: () {
                final box = rowContext.findRenderObject() as RenderBox?;
                onNew(
                  box == null || !box.hasSize
                      ? null
                      : box.localToGlobal(Offset.zero) & box.size,
                );
              },
            ),
          ),
        if (collections.isEmpty) nothingToLink,
        for (final c in collections) _collectionRow(c),
      ],
    );
  }

  Widget _collectionRow(LinkTarget c) {
    final l10n = AppLocalizations.of(context);
    final state = widget.state;
    final filtering = state.source is LinkFilterPick;
    return ListTile(
      selected: c.id == widget.selectedId,
      leading: const Icon(Icons.workspaces_outline),
      title: Text(
        _collectionLabel(l10n, c),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (state.isLinked(c))
            TextButton.icon(
              onPressed: () => _choose(c),
              icon: const Icon(Icons.check),
              label: Text(
                filtering ? l10n.linkPickerChosen : l10n.linkPickerLinked,
              ),
            )
          else if (state.canLinkToCollection(c.id))
            TextButton(
              onPressed: () => _choose(c),
              child: Text(filtering ? l10n.linkPickerChoose : l10n.actionLink),
            ),
          IconButton(
            tooltip: l10n.actionOpen,
            icon: const Icon(Icons.chevron_right),
            onPressed: () => _drill(c),
          ),
        ],
      ),
      onTap: () => _drill(c),
    );
  }

  Widget _cardsList(String collectionId) {
    final l10n = AppLocalizations.of(context);
    final state = widget.state;
    final collection = state.collection(collectionId);
    final cards = state.cardsIn(collectionId);
    final selectedId = widget.selectedId;
    return ListView(
      shrinkWrap: widget.shrinkWrap,
      children: [
        ListTile(
          leading: const Icon(Icons.arrow_back),
          title: Text(l10n.collectionBackToCollections),
          onTap: () => setState(() => _drilledId = null),
        ),
        const Divider(height: 1),
        if (collection != null && state.canLinkToCollection(collectionId))
          ListTile(
            selected: collectionId == selectedId,
            leading: const Icon(Icons.workspaces_outline),
            title: Text(
              (state.source is LinkFilterPick
                  ? l10n.linkPickerChooseCollection
                  : l10n.collectionLinkToCollection)(
                _collectionLabel(l10n, collection),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: state.isLinked(collection)
                ? Icon(Icons.check, semanticLabel: l10n.linkPickerLinked)
                : null,
            onTap: () => _choose(collection),
          ),
        if (cards == null)
          const _SheetSpinner()
        else if (cards.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(l10n.collectionNoCardsToLink),
          )
        else ...[
          _SheetHeader(l10n.collectionOrACardInIt),
          for (final card in cards) _cardRow(card),
        ],
      ],
    );
  }

  /// A card to pick; a search result names its [collectionTitle].
  Widget _cardRow(LinkTarget card, {String? collectionTitle}) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      selected: card.id == widget.selectedId,
      leading: const Icon(Icons.sticky_note_2_outlined),
      title: Text(
        card.label.trim().isEmpty ? l10n.labelEmptyNote : card.label.trim(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: collectionTitle == null
          ? null
          : Text(collectionTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: widget.state.isLinked(card)
          ? Icon(Icons.check, semanticLabel: l10n.linkPickerLinked)
          : null,
      onTap: () => _choose(card),
    );
  }

  static String _collectionLabel(AppLocalizations l10n, LinkTarget c) =>
      c.label.trim().isEmpty ? l10n.labelUntitled : c.label.trim();
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Text(label, style: Theme.of(context).textTheme.titleSmall),
  );
}

/// The picker's search field (§4.4), shaped like the attach sheet's mockup.
class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
    child: TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: AppLocalizations.of(context).searchHint,
        prefixIcon: const Icon(Icons.search),
        filled: true,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );
}

class _SheetSpinner extends StatelessWidget {
  const _SheetSpinner();

  // heightFactor: 1 hugs the indicator's height (still centred horizontally) so
  // the sheet doesn't balloon to the ConstrainedBox max while a level loads —
  // and stays valid inside the drilled-cards ListView (unbounded height).
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(24),
    child: Center(heightFactor: 1, child: CircularProgressIndicator()),
  );
}
