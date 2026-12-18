import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/links/models/link_pick.dart';
import 'package:knit/shared/links/models/link_picker_choice.dart';
import 'package:knit/ui/link_picker/link_picker_sheet.dart';
import 'package:knit/features/collection/presentation/collection_page.dart';
import 'package:knit/features/connections/domain/connections_filter.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/shared/links/models/collection_opening.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/connection_direction.dart';
import 'package:knit/shared/links/models/connection_item.dart';
import 'package:knit/shared/links/models/endpoint_preview.dart';
import 'package:knit/features/connections/domain/unlinked_mentions.dart';
import 'package:knit/features/connections/presentation/connections_action.dart';
import 'package:knit/features/connections/presentation/connections_controller.dart';
import 'package:knit/features/connections/presentation/connections_scope.dart';
import 'package:knit/features/connections/presentation/connections_state.dart';
import 'package:knit/features/connections/presentation/connections_ui_effect.dart';
import 'package:knit/features/connections/presentation/widgets/broken_connection_row.dart';
import 'package:knit/features/connections/presentation/widgets/connection_card_row.dart';
import 'package:knit/features/connections/presentation/widgets/connection_collection_row.dart';
import 'package:knit/features/connections/presentation/widgets/connection_row_sheet.dart';
import 'package:knit/features/connections/presentation/widgets/connections_breadcrumb.dart';
import 'package:knit/features/connections/presentation/widgets/connections_empty_view.dart';
import 'package:knit/features/connections/presentation/widgets/connections_error_view.dart';
import 'package:knit/features/connections/presentation/widgets/connections_filter_chips.dart';
import 'package:knit/features/connections/presentation/widgets/connections_focus_header.dart';
import 'package:knit/features/connections/presentation/widgets/connections_section_header.dart';
import 'package:knit/features/connections/presentation/widgets/connections_skeleton_row.dart';
import 'package:knit/features/connections/presentation/widgets/mention_row.dart';

/// The Connections view (§4.4) — a focus header naming the entity (with Open),
/// then its links-out + linked-from (backlinks) as rich rows. A row tap opens
/// the endpoint in its collection; its "⇄ N" pill jumps to the endpoint's own
/// connections (pushing a breadcrumb); a long-press or ⋮ opens the row sheet
/// (Open, Show its connections, and Remove for a link from one of the user's
/// own cards or collections, undoable from the snackbar). Each broken link is
/// a calm §8.6.1 row whose Clear acts at once, undoable from the snackbar. A collection focus
/// adds "Mentioned in" (§8.6.5): cards elsewhere that name it without linking,
/// each with a Link button. The first load shows the focus header (from the
/// route args) over placeholder rows; with nothing to show, an own card offers
/// "Make a link" through the shared link picker.
class ConnectionsPage extends StatefulWidget {
  const ConnectionsPage({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const ConnectionsPage());

  @override
  State<ConnectionsPage> createState() => _ConnectionsPageState();
}

class _ConnectionsPageState extends State<ConnectionsPage> {
  // One controller per page instance (fcis.md §4), built in [initState] and
  // disposed in [dispose] — so a Connections page stacked over another never
  // shares state with it.
  late final ConnectionsController _controller;

  @override
  void initState() {
    super.initState();
    final args = ConnectionsScope.routeArgs;
    _controller = ConnectionsScope.create()
      ..onAttach(_onUiEffect)
      ..dispatch(
        ViewAttached(
          kind: args.entityKind,
          id: args.entityId,
          title: args.entityTitle,
        ),
      );
  }

  @override
  void dispose() {
    // Tear down the page-owned controller (detaches the effect seam and disposes
    // the state-holder notifier).
    _controller
      ..dispatch(const DeactivateFeature())
      ..dispose();
    super.dispose();
  }

  void _onUiEffect(ConnectionsUiEffect effect) {
    if (!mounted) return;
    switch (effect) {
      case ConnectionsShowMessageUiEffect(:final message):
        final text = switch (message) {
          ConnectionsMessage.clearFailed => AppLocalizations.of(
            context,
          ).connectionsClearFailed,
          ConnectionsMessage.linkFailed => AppLocalizations.of(
            context,
          ).connectionsLinkFailed,
          ConnectionsMessage.removeFailed => AppLocalizations.of(
            context,
          ).connectionsRemoveFailed,
        };
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(text)));
      case ConnectionsLinkRemovedUiEffect(:final ends):
        _showUndo(AppLocalizations.of(context).connectionsLinkRemoved, ends);
      case ConnectionsLinkClearedUiEffect(:final ends):
        _showUndo(AppLocalizations.of(context).connectionsLinkCleared, ends);
    }
  }

  /// A snackbar saying [text] whose Undo links [ends] again.
  void _showUndo(String text, LinkEnds ends) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        action: SnackBarAction(
          label: AppLocalizations.of(context).actionUndo,
          onPressed: () => _controller.dispatch(UndoRemoveLinkRequested(ends)),
        ),
      ),
    );
  }

  /// A live row's long-press or ⋮ (§4.4): Open in collection, Show its
  /// connections, and — a removable row only — Remove, which deletes the link
  /// (every duplicate of the pair); the snackbar then offers Undo.
  Future<void> _openRowSheet(ConnectionItem item) async {
    final preview = item.preview;
    if (preview == null) return;
    final choice = await ConnectionRowSheet.show(
      context,
      title: preview.label,
      imageBytes: _bytes(preview.thumbnailId),
      isCollection: preview is CollectionEndpointPreview,
      outgoing: item.direction == ConnectionDirection.outgoing,
      removable: item.removable,
    );
    if (!mounted) return;
    switch (choice) {
      case ConnectionRowChoice.open:
        _openInCollection(item.opening);
      case ConnectionRowChoice.drill:
        _controller.dispatch(ConnectionTapped(item));
      case ConnectionRowChoice.remove:
        _controller.dispatch(RemoveLinkRequested(item));
      case null:
        break;
    }
  }

  /// Open an endpoint inside its collection (§4.2): hand the collection — and
  /// for a card, the card to scroll to — to the Collection carrier
  /// (cross_feature.md §2), then push the Collection page. Each Collection page
  /// owns its controller (fcis.md §4), so stacking one over this view is safe —
  /// Back returns here, to the connections the user came from.
  void _openInCollection(CollectionOpening? opening) {
    if (opening == null || opening.collectionId.isEmpty) return;
    ConnectionsScope.collectionRouteArgsWriter.open(
      opening.collectionId,
      focusCardId: opening.focusCardId,
    );
    Navigator.of(context).push(CollectionPage.route());
  }

  /// The empty view's "Make a link" (an own card focus, §4.4): pick a target
  /// in the shared link picker; the write and the re-read run in the shell.
  Future<void> _makeLink(String cardId, String collectionId) async {
    final picked = await LinkPickerSheet.show(
      context,
      links: ConnectionsScope.cardLinks,
      source: LinkSource(cardId: cardId, collectionId: collectionId),
    );
    if (!mounted) return;
    switch (picked) {
      case LinkTargetPicked(:final target):
        _controller.dispatch(
          MakeLinkRequested(targetKind: target.kind, targetId: target.id),
        );
      case LinkToNewCollection(:final title):
        _controller.dispatch(MakeLinkToNewCollectionRequested(title));
      // A card with no links has no ✓ to tap again.
      case LinkTargetUnpicked() || null:
        break;
    }
  }

  /// Open a mention's card inside its collection, scrolled to and highlighted
  /// (the Collection carrier's `focusCardId`, §4.2).
  void _openMention(UnlinkedMention mention) {
    ConnectionsScope.collectionRouteArgsWriter.open(
      mention.collectionId,
      focusCardId: mention.cardId,
    );
    Navigator.of(context).push(CollectionPage.route());
  }

  /// The decoded bytes of the thumbnail [id] from the shared image cache; null
  /// when there is none or it hasn't loaded.
  Uint8List? _bytes(String? id) =>
      id == null ? null : ConnectionsScope.images.of(id);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ConnectionsState>(
      valueListenable: _controller.stateHolder,
      builder: (context, state, _) {
        return PopScope(
          // At the root, let the route pop (leave the feature); deeper in, the
          // back gesture pops one breadcrumb hop instead (§4.4).
          canPop: state.atRoot,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _controller.dispatch(const BackRequested());
          },
          child: Scaffold(
            appBar: AppBar(
              // The focus header names what is shown; the bar names the view.
              title: Text(AppLocalizations.of(context).connectionsTitle),
              bottom: state.breadcrumb.length > 1
                  ? ConnectionsBreadcrumb(
                      titles: [for (final c in state.breadcrumb) c.title],
                      kinds: [for (final c in state.breadcrumb) c.kind],
                      onTap: (i) => _controller.dispatch(CrumbTapped(i)),
                    )
                  : null,
            ),
            body: _body(state),
          ),
        );
      },
    );
  }

  Widget _body(ConnectionsState state) {
    switch (state.status) {
      case ConnectionsStatus.loading:
        if (state.data == null) return _skeleton(state);
        return _list(state);
      case ConnectionsStatus.failed:
        return ConnectionsErrorView(
          message: AppLocalizations.of(context).connectionsLoadError,
          onRetry: () => _controller.dispatch(const ReloadRequested()),
        );
      case ConnectionsStatus.ready:
        return _list(state);
    }
  }

  /// A new focus loading (the first, or a drill, crumb or back): the focus
  /// header from its crumb, over placeholder rows (no spinner). A reload of the
  /// same focus keeps its rows instead.
  Widget _skeleton(ConnectionsState state) {
    final focus = state.breadcrumb.isEmpty ? null : state.breadcrumb.last;
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 4, bottom: 16),
      children: [
        if (focus != null)
          ConnectionsFocusHeader.pending(
            isCard: focus.kind == ConnectedEntityKind.card,
            title: focus.title,
          ),
        const SizedBox(height: 28),
        for (var i = 0; i < 4; i++) const ConnectionsSkeletonRow(),
      ],
    );
  }

  Widget _list(ConnectionsState state) {
    final data = state.data!;
    final mentions = state.mentions;
    final filter = state.filter;
    final counts = state.counts;
    final l10n = AppLocalizations.of(context);
    // The just-linked card's row is drawn flashing in this frame; clear it
    // after, so no later rebuild or reload flashes it again.
    if (data.incoming.any(state.flashes)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.dispatch(const JustLinkedFlashShown());
      });
    }
    return RefreshIndicator(
      onRefresh: () async => _controller.dispatch(const ReloadRequested()),
      // Thumbnails fill in as the shared cache loads them.
      child: ListenableBuilder(
        listenable: ConnectionsScope.images,
        builder: (context, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: 4, bottom: 16),
          children: [
            _focusHeader(data),
            if (state.status == ConnectionsStatus.ready && state.isEmpty)
              _emptyView(data),
            if (counts.all > 0)
              ConnectionsFilterChips(
                counts: counts,
                selected: filter,
                onChosen: (f) => _controller.dispatch(FilterChosen(f)),
              ),
            if (filter.shows(ConnectionsSection.linksOut) &&
                data.outgoing.isNotEmpty) ...[
              ConnectionsSectionHeader(l10n.connectionsLinksOut),
              for (final item in data.outgoing) _row(item),
            ],
            if (filter.shows(ConnectionsSection.linkedFrom) &&
                data.incoming.isNotEmpty) ...[
              ConnectionsSectionHeader(l10n.connectionsLinkedFrom),
              for (final item in data.incoming)
                _row(item, flash: state.flashes(item)),
            ],
            if (filter.shows(ConnectionsSection.mentions) &&
                state.mentionsPending) ...[
              ConnectionsSectionHeader(l10n.connectionsMentionedIn),
              const ConnectionsSkeletonRow(small: true),
            ],
            if (filter.shows(ConnectionsSection.mentions) &&
                mentions != null &&
                !mentions.isEmpty) ...[
              ConnectionsSectionHeader(l10n.connectionsMentionedIn),
              for (final mention in mentions.items)
                MentionRow(
                  preview: mention.preview,
                  matchStart: mention.matchStart,
                  matchEnd: mention.matchEnd,
                  collectionTitle: mention.collectionTitle,
                  onOpen: () => _openMention(mention),
                  onLink: () => _controller.dispatch(
                    LinkMentionRequested(mention.cardId),
                  ),
                ),
              if (mentions.more > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    l10n.connectionsMentionsMore(mentions.more),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  /// Nothing to show: the copy for the focus's kind, and "Make a link" for a
  /// card the user may link from.
  Widget _emptyView(ConnectionsData data) {
    final collectionId = data.linkableCardCollectionId;
    return ConnectionsEmptyView(
      cardFocus: data.focusKind == ConnectedEntityKind.card,
      onMakeLink: collectionId == null
          ? null
          : () => _makeLink(data.focusId, collectionId),
    );
  }

  /// What the view is looking at; its Open shows it in its collection (a card
  /// scrolled to and highlighted).
  Widget _focusHeader(ConnectionsData data) {
    void open() => _openInCollection(data.focusOpening);
    return switch (data.focus) {
      CollectionEndpointPreview(
        :final title,
        :final cardCount,
        :final coverId,
      ) =>
        ConnectionsFocusHeader.collection(
          title: title,
          cardCount: cardCount,
          coverBytes: _bytes(coverId),
          onOpen: open,
        ),
      CardEndpointPreview(
        :final text,
        :final collectionTitle,
        :final imageId,
      ) =>
        ConnectionsFocusHeader.card(
          text: text,
          collectionTitle: collectionTitle,
          imageBytes: _bytes(imageId),
          hasImage: imageId != null,
          onOpen: open,
        ),
    };
  }

  /// One connection: a live card or collection row (a tap opens it in its
  /// collection, the pill drills in, long-press or ⋮ opens the row sheet), or
  /// the §8.6.1 broken row with Clear.
  Widget _row(ConnectionItem item, {bool flash = false}) {
    void open() => _openInCollection(item.opening);
    void drill() => _controller.dispatch(ConnectionTapped(item));
    void more() => _openRowSheet(item);
    return switch (item.preview) {
      null => BrokenConnectionRow(
        kind: item.otherKind,
        outgoing: item.direction == ConnectionDirection.outgoing,
        onClear: () => _controller.dispatch(ClearLinkRequested(item)),
      ),
      CardEndpointPreview(
        :final text,
        :final collectionTitle,
        :final imageId,
        :final settled,
        :final importedFrom,
      ) =>
        ConnectionCardRow(
          text: text,
          collectionTitle: collectionTitle,
          imageBytes: _bytes(imageId),
          linkCount: item.linkCount,
          settled: settled,
          importedFrom: importedFrom,
          flash: flash,
          onOpen: open,
          onDrill: drill,
          onMore: more,
        ),
      CollectionEndpointPreview(
        :final title,
        :final cardCount,
        :final coverId,
        :final archived,
        :final importedFrom,
      ) =>
        ConnectionCollectionRow(
          title: title,
          cardCount: cardCount,
          coverBytes: _bytes(coverId),
          linkCount: item.linkCount,
          archived: archived,
          importedFrom: importedFrom,
          onOpen: open,
          onDrill: drill,
          onMore: more,
        ),
    };
  }
}
