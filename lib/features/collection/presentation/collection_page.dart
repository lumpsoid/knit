import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:knit/core/result.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/audio_playback/audio_playback.dart';
import 'package:knit/shared/audio_playback/models/playback_phase.dart';
import 'package:knit/shared/audio_playback/models/playback_source.dart';
import 'package:knit/shared/audio_playback/models/playback_state.dart';
import 'package:knit/shared/audio_playback/playback_failure.dart';
import 'package:knit/ui/audio_mini_player.dart';
import 'package:knit/ui/playback_failure_text.dart';
import 'package:knit/core/attachments/domain/image_picker_port.dart';
import 'package:knit/core/attachments/domain/gallery_port.dart';
import 'package:knit/core/previews/card_preview_label.dart';
import 'package:knit/core/text_editor/text_editor.dart';
import 'package:knit/features/card_edit/presentation/card_edit_page.dart';
import 'package:knit/shared/links/models/link_pick.dart';
import 'package:knit/shared/links/models/link_picker_choice.dart';
import 'package:knit/ui/link_picker/link_picker_controller.dart';
import 'package:knit/ui/link_picker/link_picker_sheet.dart';
import 'package:knit/features/card_reader/card_reader_route.dart';
import 'package:knit/features/collection/domain/collection_models.dart';
import 'package:knit/features/collection/domain/link_chip.dart';
import 'package:knit/features/collection/domain/link_tile.dart';
import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/features/collection_edit/collection_edit_route.dart';
import 'package:knit/features/collection/presentation/collection_action.dart';
import 'package:knit/features/collection/presentation/collection_composer_controller.dart';
import 'package:knit/features/collection/presentation/collection_controller.dart';
import 'package:knit/features/collection/presentation/collection_scope.dart';
import 'package:knit/features/collection/presentation/collection_state.dart';
import 'package:knit/features/collection/presentation/collection_ui_effect.dart';
import 'package:knit/ui/image_gallery_page.dart';
import 'package:knit/features/collection/presentation/collection_composer_state.dart';
import 'package:knit/features/collection/presentation/widgets/attach_audio_panel.dart';
import 'package:knit/features/collection/presentation/widgets/attach_gallery_grid.dart';
import 'package:knit/features/collection/presentation/widgets/attach_sheet.dart';
import 'package:knit/features/collection/presentation/widgets/card_actions_sheet.dart';
import 'package:knit/features/collection/presentation/widgets/card_bubble.dart';
import 'package:knit/features/collection/presentation/widgets/card_image_grid.dart';
import 'package:knit/features/collection/presentation/widgets/card_backlinks_badge.dart';
import 'package:knit/features/collection/presentation/widgets/card_link_chips.dart';
import 'package:knit/features/collection/presentation/widgets/card_reorder_row.dart';
import 'package:knit/ui/card_text_selection.dart';
import 'package:knit/features/collection/presentation/widgets/collection_composer.dart';
import 'package:knit/features/collection/presentation/widgets/composer_previews.dart';
import 'package:knit/features/collection/presentation/widgets/collection_error_view.dart';
import 'package:knit/features/collection/presentation/widgets/collection_feed.dart';
import 'package:knit/features/collection/presentation/widgets/collection_header_bar.dart';
import 'package:knit/features/collection/presentation/widgets/card_link_tile_view.dart';
import 'package:knit/features/collection/presentation/widgets/collection_link_tile_view.dart';
import 'package:knit/features/collection/presentation/widgets/collection_menu_sheet.dart';
import 'package:knit/features/collection/presentation/widgets/collection_outline_sheet.dart';
import 'package:knit/features/search/domain/search_filter.dart';
import 'package:knit/features/search/domain/search_models.dart';
import 'package:knit/features/search/presentation/search_page.dart';
import 'package:knit/features/collection/presentation/widgets/read_only_footer.dart';
import 'package:knit/features/collection/presentation/widgets/collection_title_card.dart';
import 'package:knit/features/collection/presentation/widgets/move_target_sheet.dart';
import 'package:knit/features/collection/presentation/widgets/selectable_card_row.dart';
import 'package:knit/features/collection/presentation/widgets/selection_action_bar.dart';
import 'package:knit/features/collection/presentation/widgets/split_card_sheet.dart';
import 'package:knit/features/collection/presentation/widgets/title_morph.dart';
import 'package:knit/features/collection_present/presentation/present_page.dart';
import 'package:knit/features/collection_share/presentation/collection_share_export_controller.dart';
import 'package:knit/features/collection_share/presentation/collection_share_export_sheet.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/features/connections/presentation/connections_page.dart';
import 'package:knit/shared/collections/models/collection_title.dart';
import 'package:knit/shared/collections/similar_collection_finder.dart';
import 'package:knit/ui/new_collection_bar.dart';
import 'package:knit/ui/new_collection_choice.dart';

/// The Collection screen (§4.2) — a chat-style card feed (oldest at top), a
/// bottom composer, a "+" add-block sheet, per-card actions, and drag-to-reorder
/// as a *mode* of this screen. The feed's own view state (animated list,
/// scrolling, paging, focus reveal) lives in [CollectionFeed].
class CollectionPage extends StatefulWidget {
  const CollectionPage({super.key});

  /// Completes with true when a quick-input page closed itself after its card
  /// was saved; null for any other way out.
  static Route<bool> route() =>
      MaterialPageRoute<bool>(builder: (_) => const CollectionPage());

  @override
  State<CollectionPage> createState() => _CollectionPageState();
}

class _CollectionPageState extends State<CollectionPage> {
  // One controller per page instance (fcis.md §4), built in [initState] and
  // disposed in [dispose] — so a Collection page stacked over another (e.g.
  // pushed from Connections) never shares state with it. The audio player stays
  // an app-wide singleton.
  late final CollectionController _controller;
  CollectionComposerController get _composerInput => _controller.composer;
  AudioPlayback get _playback => CollectionScope.playback;

  /// The attach sheet's Connection picker (§4.2): a fresh session each time
  /// the mode is chosen, disposed with the page.
  LinkPickerController? _connectionPicker;

  LinkPickerController _startConnectionPicker() {
    _connectionPicker?.dispose();
    final picker = LinkPickerController(
      links: CollectionScope.cardLinks,
      pick: NewConnection(
        collectionId: _controller.stateHolder.value.collectionId,
      ),
    );
    unawaited(picker.load());
    return _connectionPicker = picker;
  }

  ValueListenable<PlaybackState> get _playbackState =>
      CollectionScope.playbackState;
  final TextEditingController _composer = TextEditingController();
  final FocusNode _composerFocus = FocusNode();

  /// The attach sheet's caption field: focusing it makes the sheet a page.
  final FocusNode _captionFocus = FocusNode();

  /// Opened from a widget's quick input: the composer takes focus on entry.
  late final bool _quickInput = CollectionScope.routeArgs.quickInput;

  /// Carries the collection name from the title card into the app bar as the
  /// card scrolls under it.
  final TitleMorphLink _titleMorph = TitleMorphLink();

  /// The feed's one showing card-text selection: a card tap while it shows
  /// only clears it (§4.2).
  final CardTextSelection _textSelection = CardTextSelection();

  /// [onTap], unless the tap only clears a showing text selection (§4.2).
  VoidCallback _admitted(VoidCallback onTap) => () {
    if (_textSelection.admitTap()) onTap();
  };

  @override
  void initState() {
    super.initState();
    _controller = CollectionScope.create()
      ..onAttach(_onUiEffect)
      ..dispatch(
        ViewAttached(
          CollectionScope.routeArgs.collectionId,
          focusCardId: CollectionScope.routeArgs.focusCardId,
          quickInput: _quickInput,
        ),
      );
  }

  @override
  void dispose() {
    _connectionPicker?.dispose();
    // Leaving the collection stops playback so audio doesn't trail the user out
    // (the player itself is an app-wide singleton — only the clip is released).
    unawaited(_playback.close());
    // Cancel any in-flight recording, then tear down the page-owned controller
    // (detaches the effect seam and disposes the state-holder notifier).
    _controller
      ..dispatch(const DeactivateFeature())
      ..dispose();
    _composerFocus.dispose();
    _captionFocus.dispose();
    _composer.dispose();
    _titleMorph.dispose();
    super.dispose();
  }

  void _onUiEffect(CollectionUiEffect effect) {
    if (!mounted) return;
    switch (effect) {
      case CollectionShowMessageUiEffect(:final message):
        final l10n = AppLocalizations.of(context);
        final text = switch (message) {
          CollectionMessage.saveFailed => l10n.collectionSaveFailed,
          CollectionMessage.deleteFailed => l10n.timelineDeleteFailed,
          CollectionMessage.micPermissionDenied =>
            l10n.collectionAudioPermissionDenied,
          CollectionMessage.linkOpenFailed => l10n.collectionLinkOpenFailed,
          CollectionMessage.fileUnavailable =>
            l10n.collectionAttachFileUnavailable,
        };
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(text)));
      case CollectionCardsMovedUiEffect(
        :final count,
        :final targetCollectionId,
        :final targetTitle,
      ):
        final l10n = AppLocalizations.of(context);
        // The snackbar outlives the page if the user leaves first; only a
        // still-mounted page opens the target (in its place on the stack).
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.collectionCardsMoved(count, targetTitle)),
            action: SnackBarAction(
              label: l10n.collectionCardsMovedOpen,
              onPressed: () => _openMovedTarget(targetCollectionId),
            ),
          ),
        );
      case CollectionCardsLinkedUiEffect(:final count, :final targetTitle):
        final l10n = AppLocalizations.of(context);
        // A card target is named by its first line.
        final name = targetTitle.trim().split('\n').first.trim();
        final title = name.isEmpty ? l10n.labelUntitled : name;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              count == 0
                  ? l10n.collectionCardsAlreadyLinked(title)
                  : l10n.collectionCardsLinked(count, title),
            ),
          ),
        );
      case CollectionCardSplitUiEffect(:final count):
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.collectionCardSplit(count))),
        );
      case CollectionComposerTextUsedUiEffect(:final text):
        // Typed on meanwhile: the input is the user's again, so it stays.
        if (_composer.text.trim() == text) _composer.clear();
      case CollectionQuickInputSentUiEffect():
        Navigator.of(context).pop(true);
      case CollectionDeletedUiEffect():
        Navigator.of(context).pop();
    }
  }

  /// Open the collection the cards just moved into, replacing this page.
  void _openMovedTarget(String collectionId) {
    if (!mounted) return;
    CollectionScope.collectionRouteArgsWriter.open(collectionId);
    Navigator.of(context).pushReplacement(CollectionPage.route());
  }

  // --- intents ---------------------------------------------------------------

  void _submitComposer() {
    // A send that doesn't go through (e.g. mid-recording) keeps the typed text.
    if (_composerInput.submit(_composer.text)) _composer.clear();
  }

  /// The composer's text in the full-screen editor; its send button sends it
  /// from here, and back keeps the typed text in the composer.
  Future<void> _expandComposer() async {
    final l10n = AppLocalizations.of(context);
    final sent = await Navigator.of(context).push<bool>(
      FullScreenTextEditor.route(
        controller: _composer,
        title: l10n.textEditorNewCardTitle,
        actionIcon: Icons.send,
        actionLabel: l10n.collectionSendTooltip,
        hint: l10n.collectionComposerHint,
      ),
    );
    if (sent == true && mounted) _submitComposer();
  }

  /// "+" (§4.2): the attach sheet over the composer's state. Its caption field
  /// is the composer's own text, so typed text carries in and back out. A
  /// selection discarded from the attach page leaves the composer focused.
  Future<void> _openAttachSheet() async {
    final input = _composerInput;
    input.openAttach();
    FocusScope.of(context).unfocus();
    final discarded = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      // The sheet reaches under the status bar itself when it becomes the
      // attach page, so the route neither insets it nor paints it: the sheet
      // draws its own background and corners.
      useSafeArea: false,
      showDragHandle: false,
      // The sheet's own handle drags it; the built-in drag would close the
      // attach page without asking to discard.
      enableDrag: false,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (sheetContext) => ListenableBuilder(
        listenable: input.state,
        builder: (sheetContext, _) => _attachSheet(sheetContext, input.state),
      ),
    );
    // Dismissed mid-recording: the recording goes with the sheet.
    if (input.state.isRecordingAudio) unawaited(input.cancelRecording());
    _stopStagedClip();
    if (discarded == true && mounted) _composerFocus.requestFocus();
  }

  /// The staged recording last previewed, so closing the sheet or
  /// discarding it can stop it.
  UnsavedClip? _stagedClip;

  void _playStagedClip(UnsavedClip clip) {
    _stagedClip = clip;
    unawaited(_play(_playback.toggle(clip)));
  }

  /// Stop the staged recording's preview, if that is what plays.
  void _stopStagedClip() {
    final clip = _stagedClip;
    if (clip != null) unawaited(_playback.stop(clip));
  }

  /// Runs a player call and tells the user when the clip didn't play.
  Future<void> _play(Future<Result<void, PlaybackFailure>> call) async {
    final played = await call;
    if (!mounted) return;
    if (played case Err(:final failure)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failure.text(context))));
    }
  }

  Widget _attachSheet(
    BuildContext sheetContext,
    CollectionComposerState composer,
  ) {
    final l10n = AppLocalizations.of(context);
    final input = _composerInput;
    void send() {
      // A Connection's caption is its label; the input clears once the card
      // is saved (CollectionComposerTextUsedUiEffect).
      final target = composer.attachMode == AttachMode.connection
          ? input.takeConnection()
          : null;
      if (target != null) {
        _connect(LinkTargetPicked(target));
      } else {
        if (!input.submit(_composer.text)) return;
        _composer.clear();
      }
      Navigator.of(sheetContext).pop();
    }

    return AttachSheet(
      mode: composer.attachMode,
      locked: composer.attachModeLocked,
      captionFocus: _captionFocus,
      onDiscard: () {
        input.discardAttachSelection();
        Navigator.of(sheetContext).pop(true);
      },
      title: switch (composer.attachMode) {
        AttachMode.file => l10n.collectionAttachTitleFiles,
        AttachMode.audio => l10n.collectionAttachTitleAudio,
        AttachMode.connection => l10n.collectionConnectionPickerTitle,
        AttachMode.gallery =>
          composer.galleryAccess?.canList ?? false
              ? l10n.collectionAttachTitleRecent
              : l10n.collectionAttachTitlePhotos,
      },
      onModeSelected: (mode) {
        switch (mode) {
          case AttachMode.connection when composer.attachMode != mode:
            input.setAttachMode(mode);
            _startConnectionPicker();
          case _:
            input.setAttachMode(mode);
        }
      },
      body: switch (composer.attachMode) {
        AttachMode.audio => ValueListenableBuilder(
          valueListenable: _playbackState,
          builder: (context, playing, _) => AttachAudioPanel(
            phase: composer.recordingPhase,
            hasClip: composer.pendingAudio != null,
            levels: input.recordingLevels,
            onStart: () => unawaited(input.startRecording()),
            onPause: () => unawaited(input.pauseRecording()),
            onResume: () => unawaited(input.resumeRecording()),
            onStop: () => unawaited(input.stopRecording()),
            onDiscard: () {
              _stopStagedClip();
              input.clearAudio();
            },
            onPlayClip: switch (composer.pendingAudio) {
              final clip? => () => _playStagedClip(
                UnsavedClip(clip.bytes, mime: clip.mime),
              ),
              null => null,
            },
            clipPlaying: switch (composer.pendingAudio) {
              final clip? =>
                playing.phaseOf(UnsavedClip(clip.bytes, mime: clip.mime)) ==
                    PlaybackPhase.playing,
              null => false,
            },
          ),
        ),
        AttachMode.connection => switch (_connectionPicker ??
            _startConnectionPicker()) {
          final picker => ListenableBuilder(
            listenable: picker,
            builder: (_, _) => LinkPickerView(
              state: picker.state,
              showHeader: false,
              shrinkWrap: false,
              selectedId: composer.connectionTarget?.id,
              onOpenCollection: (id) => unawaited(picker.openCollection(id)),
              onSearch: (query) => unawaited(picker.search(query)),
              onChoice: (choice) {
                // A new card has no links yet, so nothing is ever unpicked.
                if (choice case LinkTargetPicked(:final target)) {
                  input.chooseConnection(target);
                }
              },
              // The new-collection line grows over the page, not the sheet.
              onNewCollection: (origin) {
                Navigator.of(sheetContext).pop();
                unawaited(_connectToNewCollection(origin));
              },
            ),
          ),
        },
        AttachMode.file => AttachFileOptions(
          onBrowse: () => unawaited(input.pickFile()),
          onPhotoAsFile: () => unawaited(input.pickPhotoAsFile()),
          storedFiles: composer.recentFiles == null
              ? null
              : [
                  for (final f in composer.recentFiles!)
                    StoredFileRow(
                      name: f.name,
                      size: f.size,
                      collectionTitle: f.collectionTitle,
                      selected: composer.pendingFileFrom == f.attachmentId,
                      loading: composer.loadingRecentFile == f.attachmentId,
                    ),
                ],
          onPickStored: (i) =>
              unawaited(input.pickRecentFile(composer.recentFiles![i])),
        ),
        AttachMode.gallery => _galleryBody(composer),
      },
      captionBar: composer.hasAttachSelection
          ? AttachCaptionBar(
              captionController: _composer,
              captionFocus: _captionFocus,
              count: composer.pendingImages.length,
              busy: composer.optimizingImage,
              onSend: send,
              hint: composer.attachMode == AttachMode.connection
                  ? l10n.collectionAttachLabelHint
                  : null,
              preview: _attachPreview(composer),
            )
          : null,
    );
  }

  /// Gallery's body: the library's recent photos when it may be read, else
  /// Camera and the system picker (with "Allow access" once denied).
  Widget _galleryBody(CollectionComposerState composer) {
    final input = _composerInput;
    void camera() => unawaited(input.pickImage(ImagePickerSource.camera));
    void browse() => unawaited(input.pickImage(ImagePickerSource.gallery));
    final access = composer.galleryAccess;
    if (access != null && access.canList) {
      return AttachGalleryGrid(
        photoIds: [for (final p in composer.galleryPhotos) p.id],
        pickNumberOf: composer.galleryPickNumber,
        isLoading: composer.isLoadingGalleryPhoto,
        thumbnail: input.galleryThumbnail,
        readThumbnail: input.readGalleryThumbnail,
        onToggle: (id) => unawaited(input.toggleGalleryPhoto(id)),
        onCamera: camera,
        onBrowse: browse,
        onNearEnd: () => unawaited(input.loadMoreGallery()),
        limited: access == GalleryAccess.limited,
        onManage: () => unawaited(input.manageGalleryAccess()),
      );
    }
    return AttachGalleryTiles(
      onCamera: camera,
      onGallery: browse,
      onAllowAccess: access == GalleryAccess.denied
          ? () => unawaited(input.allowGalleryAccess())
          : null,
    );
  }

  /// The selection above the caption: the photos' pills (with Optimize size;
  /// thumbnails only for those the grid can't show), the file, or the
  /// Connection's target.
  Widget _attachPreview(CollectionComposerState composer) {
    final input = _composerInput;
    if (composer.hasPendingImages) {
      final unseen = [
        for (final image in composer.pendingImages)
          if (image.galleryId == null) image,
      ];
      return AttachPhotosBar(
        count: composer.pendingImages.length,
        unseen: [
          for (final image in unseen)
            PendingImageThumb(
              bytes: image.original.bytes,
              optimizing: composer.isOptimizing(image),
            ),
        ],
        size: composer.pendingImagesSize,
        onRemove: (index) => input.removeImage(unseen[index]),
        optimize: composer.optimizeImages,
        optimizedSize: composer.optimizedImagesSize,
        optimizing: composer.optimizingImage,
        alreadySmall: composer.imagesAlreadySmall,
        onOptimizeChanged: composer.canOptimizePendingImages
            ? (optimize) => unawaited(input.setOptimizeImages(optimize))
            : null,
      );
    }
    final file = composer.pendingFile;
    if (file != null) {
      return PendingFilePreview(name: file.name, onClear: input.clearFile);
    }
    final target = composer.connectionTarget;
    if (target != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
        child: Text(
          AppLocalizations.of(context).collectionAttachConnectionTo(
            target.label.trim().isEmpty
                ? AppLocalizations.of(context).labelUntitled
                : target.label.trim(),
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    // The clip shows in the Audio body itself.
    return const SizedBox.shrink();
  }

  /// The attach sheet's "New collection" row (§4.2): the shared title line,
  /// grown from [origin], then a Connection card to what it gives.
  Future<void> _connectToNewCollection(Rect? origin) async {
    final picker = _connectionPicker;
    if (picker == null) return;
    final choice = await LinkPickerSheet.newCollection(
      context,
      picker.state,
      origin,
    );
    if (mounted) _connect(choice);
  }

  /// Append a Connection card (§4.2) for [choice]: to a collection or card, or
  /// to a new collection. The composer text becomes its label, and the input
  /// clears once the card is saved.
  void _connect(LinkPickerChoice? choice) {
    final composerText = _composer.text;
    switch (choice) {
      case LinkTargetPicked(:final target):
        _controller.dispatch(
          ConnectionCardRequested(
            target.kind,
            target.id,
            composerText: composerText,
          ),
        );
      case LinkToNewCollection(:final title):
        _controller.dispatch(
          ConnectionToNewCollectionRequested(title, composerText: composerText),
        );
      // A new card has no links yet, so nothing is ever unpicked.
      case LinkTargetUnpicked() || null:
        break;
    }
  }

  Future<void> _openCardActions(FeedCard card) async {
    final copyText = card.text?.trim() ?? '';
    final action = await showModalBottomSheet<CardAction>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      builder: (_) => CardActionsSheet(
        canCopy: copyText.isNotEmpty,
        canRead: card.readable,
        canSplit: _controller.stateHolder.value.canEdit && card.splittable,
        settled: card.settled,
        emphasized: card.emphasized,
        readOnly: !_controller.stateHolder.value.canEdit,
      ),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case CardAction.edit:
        await _openCardEdit(card);
      case CardAction.read:
        await _openReader(card);
      case CardAction.split:
        await _openSplit(card);
      case CardAction.delete:
        _controller.dispatch(CardDeleteRequested(card.id));
      case CardAction.link:
        await _openLinkFinder(card);
      case CardAction.copy:
        await Clipboard.setData(ClipboardData(text: copyText));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).collectionCopied),
          ),
        );
      case CardAction.share:
        _controller.dispatch(CardShareRequested(card.id));
      case CardAction.move:
        await _pickMoveTarget(CardMoveRequested(card.id));
      case CardAction.select:
        _controller.dispatch(CardSelectionToggled(card.id));
      case CardAction.settle:
        _controller.dispatch(CardSettleToggled(card.id));
      case CardAction.emphasize:
        _controller.dispatch(CardEmphasisToggled(card.id));
      case CardAction.connections:
        await _openConnections(
          kind: ConnectedEntityKind.card,
          id: card.id,
          title: _cardLabel(AppLocalizations.of(context), card),
        );
      case CardAction.linkFromMine:
        await _linkFromMine(card);
    }
  }

  /// The app bar's ⋮ sheet: search in the collection, find what links to it,
  /// present it (§4.9), open
  /// its outline, reorder or delete it.
  Future<void> _openMenu(CollectionState state) async {
    final action = await showModalBottomSheet<CollectionMenuAction>(
      context: context,
      builder: (_) => CollectionMenuSheet(
        canPresent: state.cards.isNotEmpty,
        canReorder: state.canReorder,
        canEdit: state.canEdit,
      ),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case CollectionMenuAction.search:
        await _openSearch(state.collectionId);
      case CollectionMenuAction.findLinked:
        await _openFindLinked(state.collectionId);
      case CollectionMenuAction.present:
        await _openPresent(state.collectionId);
      case CollectionMenuAction.outline:
        await _openOutline();
      case CollectionMenuAction.reorder:
        _controller.dispatch(const StartReorder());
      case CollectionMenuAction.shareFile:
        await _openShareFile(state.collectionId);
      case CollectionMenuAction.delete:
        await _confirmDeleteCollection(state.collectionId);
      case CollectionMenuAction.saveCopy:
        await _saveCopy(state.collectionId);
      case CollectionMenuAction.remove:
        await _confirmRemove(state.collectionId);
    }
  }

  /// The Outline (§4.2): load the collection's headings, let the user pick
  /// one, then reveal it in the feed.
  Future<void> _openOutline() async {
    _controller.dispatch(const OutlineRequested());
    final cardId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ValueListenableBuilder<CollectionState>(
        valueListenable: _controller.stateHolder,
        builder: (context, state, _) => CollectionOutlineSheet(
          status: state.outlineStatus,
          entries: state.outline,
        ),
      ),
    );
    if (cardId == null || !mounted) return;
    _controller.dispatch(CardRevealRequested(cardId));
  }

  /// Search this collection's cards (§4.2). A hit in it pops back here with
  /// the card to reveal; a hit elsewhere (once the scope is widened) opens its
  /// own collection from the Search page.
  Future<void> _openSearch(String collectionId) async {
    final scope = SearchScope(
      collectionId: collectionId,
      title: CollectionScope.collectionDetails.of(collectionId)?.title ?? '',
    );
    final cardId = await Navigator.of(
      context,
    ).push(SearchPage.route(CollectionScope.createSearch(scope: scope)));
    if (cardId == null || !mounted) return;
    _controller.dispatch(CardRevealRequested(cardId));
  }

  /// "Find linked cards" (§4.1): everything that links to this collection —
  /// the members of a collection used as a tag — listed at once, newest
  /// first, in a global search whose "Linked to…" filter names it. A query
  /// or more targets narrow it there; a hit opens its own collection.
  Future<void> _openFindLinked(String collectionId) async {
    final filter = SearchFilter(
      linkedTo: {
        SearchLinkTarget(
          kind: SearchHitKind.collection,
          id: collectionId,
          label:
              CollectionScope.collectionDetails.of(collectionId)?.title ?? '',
        ),
      },
    );
    await Navigator.of(
      context,
    ).push(SearchPage.route(CollectionScope.createSearch(filter: filter)));
  }

  /// "Save a copy" of an imported collection (§10.5 fork): the copy opens in
  /// place of this page; the imported one stays.
  Future<void> _saveCopy(String collectionId) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    final copyId = await CollectionScope.importedActions.saveCopy(collectionId);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          copyId == null ? l10n.collectionCopyFailed : l10n.collectionCopySaved,
        ),
      ),
    );
    if (copyId == null || !mounted) return;
    await navigator.pushReplacement(CollectionPage.route());
  }

  /// Ask before removing an imported collection from this device, then purge
  /// it and leave the page.
  Future<void> _confirmRemove(String collectionId) async {
    final l10n = AppLocalizations.of(context);
    final title = _displayTitle(
      CollectionScope.collectionDetails.of(collectionId)?.title,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.collectionRemoveTitle),
        content: Text(l10n.collectionRemoveBody(title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.collectionRemoveAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    if (await CollectionScope.importedActions.remove(collectionId)) {
      navigator.pop();
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.collectionRemoveFailed)),
      );
    }
  }

  /// The "Share as file" sheet (docs/collection_share.md "Export"); a saved
  /// file is confirmed, a sent one speaks for itself.
  Future<void> _openShareFile(String collectionId) async {
    final outcome = await CollectionShareExportSheet.show(
      context,
      CollectionScope.createShareExport(collectionId),
    );
    if (outcome != ShareExportOutcome.saved || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).shareExportSaved)),
    );
  }

  /// Ask before deleting this collection, then delete it (the page closes).
  Future<void> _confirmDeleteCollection(String collectionId) async {
    final l10n = AppLocalizations.of(context);
    final title = _displayTitle(
      CollectionScope.collectionDetails.of(collectionId)?.title,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.timelineDeleteTitle),
        content: Text(l10n.timelineDeleteBody(title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.actionDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _controller.dispatch(const CollectionDeleteRequested());
  }

  /// Hand the collection to the presentation carrier (cross_feature.md §2),
  /// then present it full screen from its start (§4.9).
  Future<void> _openPresent(String collectionId) async {
    CollectionScope.presentRouteArgsWriter.open(collectionId);
    await Navigator.of(
      context,
    ).push(PresentPage.route(CollectionScope.createPresent()));
  }

  /// Put the selection's [text] on the clipboard, leave selection mode and
  /// confirm with a snackbar.
  Future<void> _copySelection(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _controller.dispatch(const SelectionCleared());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).collectionCopied)),
    );
  }

  /// Put a link [url] from a card's text on the clipboard and confirm with a
  /// snackbar (§4.2). Unlike [_copySelection] it leaves no selection to clear.
  Future<void> _copyUrl(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).collectionLinkCopied),
      ),
    );
  }

  /// Ask before deleting the [count] selected cards, then delete them.
  Future<void> _confirmDeleteSelection(int count) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.collectionDeleteSelectedTitle(count)),
        content: Text(l10n.collectionDeleteSelectedBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.actionCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.actionDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _controller.dispatch(const SelectionDeleteRequested());
  }

  /// Open the move picker over the selection: load the targets, let the user
  /// choose one (or make a new one), then move the selected cards there.
  Future<void> _openMovePicker() =>
      _pickMoveTarget(const MoveTargetsRequested());

  /// Open the move picker with [request] (the selection's, or one card's):
  /// the same picker and move either way.
  Future<void> _pickMoveTarget(CollectionAction request) async {
    _controller.dispatch(request);
    final choice = await showModalBottomSheet<MoveSheetChoice>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ValueListenableBuilder<CollectionState>(
        valueListenable: _controller.stateHolder,
        builder: (context, state, _) => MoveTargetSheet(
          status: state.moveTargetsStatus,
          targets: state.moveTargets,
          recents: state.moveRecents,
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case MoveSheetTarget(:final target):
        _controller.dispatch(MoveTargetChosen(target));
      case MoveSheetNewCollection(:final origin):
        await _moveToNewCollection(origin);
      case null:
        break;
    }
  }

  /// The picker's "New collection" row grows into the title line (§4.1); a
  /// title that reads like one of the targets offers to move there instead.
  Future<void> _moveToNewCollection(Rect? origin) async {
    final targets = _controller.stateHolder.value.moveTargets;
    final existing = [
      for (final t in targets)
        CollectionTitle(collectionId: t.collectionId, title: t.title),
    ];
    final choice = await showNewCollectionBar(
      context,
      origin: origin,
      originColor: Theme.of(context).colorScheme.surfaceContainerLow,
      originRadius: 0,
      similarTo: (typed) => SimilarCollectionFinder.find(typed, existing),
      existingActionLabel: AppLocalizations.of(context).collectionMoveThere,
    );
    if (!mounted) return;
    switch (choice) {
      case NewCollectionCreate(:final title):
        _controller.dispatch(MoveToNewCollectionChosen(title));
      case NewCollectionUseExisting(:final collectionId):
        _controller.dispatch(
          MoveTargetChosen(
            targets.firstWhere((t) => t.collectionId == collectionId),
          ),
        );
      case null:
        break;
    }
  }

  /// Hand the card to the Card Edit carrier (cross_feature.md §2), then navigate
  /// to the dedicated edit page (§4.3). On return, resync from the projection so
  /// the saved change shows in the feed (projection-is-truth — no push needed).
  Future<void> _openCardEdit(FeedCard card) async {
    CollectionScope.cardEditRouteArgsWriter.open(
      cardId: card.id,
      collectionId: _controller.stateHolder.value.collectionId,
      initialText: card.text ?? '',
      initialKind: card.kind,
      initialAttachmentId: card.attachmentId,
      initialMoreAttachmentIds: card.moreAttachmentIds,
      initialAttachmentKind: card.attachmentId == null ? null : card.kind,
      initialFileName: card.fileName,
      initialFileSize: card.fileSize,
      initialSettled: card.settled,
      initialEmphasized: card.emphasized,
    );
    await Navigator.of(context).push(CardEditPage.route());
    if (mounted) _controller.dispatch(const ReloadRequested());
  }

  /// Open the card in the full-screen reader (§4.10). Edit from the reader
  /// comes back here and opens Card Edit on the same card; Split opens the
  /// split sheet on it.
  Future<void> _openReader(FeedCard card) async {
    final exit = await context.push<CardReaderExit>(
      CardReaderRoute.path(card.id),
    );
    if (!mounted) return;
    switch (exit) {
      case CardReaderExit.edit:
        await _openCardEdit(card);
      case CardReaderExit.split:
        await _openSplit(card);
      case null:
        break;
    }
  }

  /// Open the split sheet (§4.2) on [card]'s text and, once confirmed, write
  /// its parts as cards in place of it.
  Future<void> _openSplit(FeedCard card) async {
    final pieces = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SplitCardSheet(text: card.text ?? ''),
    );
    if (pieces == null || !mounted) return;
    _controller.dispatch(CardSplitRequested(card.id, pieces));
  }

  /// Open one of a card's images full-screen in the swipeable zoom gallery
  /// (§4.2), over every loaded image of the feed in order and starting at
  /// [card]'s image [index]. Each feed thumbnail shares a [Hero] with its
  /// gallery page, so the open/close animates.
  void _openImagePreview(FeedCard card, int index) {
    final state = _controller.stateHolder.value;
    final images = <GalleryImage>[];
    var initialIndex = 0;
    for (final c in state.cards) {
      for (final (i, id) in c.imageIds.indexed) {
        final bytes = CollectionScope.images.of(id);
        if (bytes == null) continue;
        if (c.id == card.id && i == index) initialIndex = images.length;
        images.add(
          GalleryImage(
            bytes: bytes,
            heroTag: imageHeroTag(c.id, i),
            caption: c.text,
          ),
        );
      }
    }
    if (images.isEmpty) return;
    Navigator.of(
      context,
    ).push(ImageGalleryPage.route(images: images, initialIndex: initialIndex));
  }

  /// Open the collection's cover full-screen for zoom viewing — the same viewer
  /// as a card image (a single page), with the banner as its [Hero] source.
  void _openCoverPreview(String collectionId, Uint8List bytes) {
    Navigator.of(context).push(
      ImageGalleryPage.route(
        images: [
          GalleryImage(bytes: bytes, heroTag: coverHeroTag(collectionId)),
        ],
      ),
    );
  }

  /// Hand the focused entity to the Connections carrier (cross_feature.md §2),
  /// then navigate (§4.4). The carrier is the payload — navigation stays empty.
  /// On return, resync: a link cleared there changes the connection badges.
  Future<void> _openConnections({
    required ConnectedEntityKind kind,
    required String id,
    required String title,
  }) async {
    CollectionScope.connectionsRouteArgsWriter.open(
      kind: kind,
      id: id,
      title: title,
    );
    await Navigator.of(context).push(ConnectionsPage.route());
    if (mounted) _controller.dispatch(const ReloadRequested());
  }

  /// A short label for a card, used to seed the Connections breadcrumb.
  static String _cardLabel(AppLocalizations l10n, FeedCard card) {
    final text = card.text?.trim();
    if (text != null && text.isNotEmpty) return text;
    return switch (card.kind) {
      CardKind.image => l10n.collectionCardPhoto,
      CardKind.audio => card.fileName ?? l10n.collectionCardAudio,
      CardKind.file => card.fileName ?? l10n.collectionCardFile,
      CardKind.link => l10n.collectionCardLink,
      CardKind.text || CardKind.unknown => l10n.labelEmptyNote,
    };
  }

  /// Open the shared link picker for [card]: link directly to a collection or
  /// drill in to pick any card (§4.4); each level loads lazily. A ✓ target
  /// tapped again unlinks it.
  /// "Link from my card…" on an imported card: pick one of the user's own
  /// cards and link it to [card] — the link is their own signed op.
  Future<void> _linkFromMine(FeedCard card) async {
    final picked = await LinkPickerSheet.show(
      context,
      links: CollectionScope.cardLinks,
      source: LinkFromMine(targetCardId: card.id),
    );
    if (picked is! LinkTargetPicked || !mounted) return;
    _controller.dispatch(
      LinkRequested(
        cardId: picked.target.id,
        targetKind: ConnectedEntityKind.card,
        targetId: card.id,
      ),
    );
  }

  Future<void> _openLinkFinder(FeedCard card) async {
    final picked = await LinkPickerSheet.show(
      context,
      links: CollectionScope.cardLinks,
      source: LinkSource(
        cardId: card.id,
        collectionId: _controller.stateHolder.value.collectionId,
      ),
    );
    if (picked == null || !mounted) return;
    _controller.dispatch(switch (picked) {
      LinkTargetPicked(:final target) => LinkRequested(
        cardId: card.id,
        targetKind: target.kind,
        targetId: target.id,
      ),
      LinkTargetUnpicked(:final linkId) => UnlinkRequested(linkId),
      LinkToNewCollection(:final title) => LinkToNewCollectionRequested(
        cardId: card.id,
        title: title,
      ),
    });
  }

  /// The selection's "Link to…" (§4.2): pick one target — a collection, a
  /// card, or a new collection — and link every selected card to it. No ✓:
  /// a mixed selection has no single linked state.
  Future<void> _openSelectionLinkPicker() async {
    final picked = await LinkPickerSheet.show(
      context,
      links: CollectionScope.cardLinks,
      source: _controller.stateHolder.value.linkSelection,
    );
    if (!mounted) return;
    switch (picked) {
      case LinkTargetPicked(:final target):
        _controller.dispatch(
          SelectionLinkRequested(
            targetKind: target.kind,
            targetId: target.id,
            targetTitle: target.label,
          ),
        );
      case LinkToNewCollection(:final title):
        _controller.dispatch(SelectionLinkToNewCollectionRequested(title));
      // No ✓ to tap again here.
      case LinkTargetUnpicked() || null:
        break;
    }
  }

  /// Open the dedicated edit page (§4.2) — title, description, cover. The
  /// title card follows the shared collection details as they change; on
  /// return, resync from the projection so a new cover's bytes load.
  Future<void> _openCollectionEdit(String collectionId) async {
    await context.push(CollectionEditRoute.path(collectionId));
    if (mounted) _controller.dispatch(const ReloadRequested());
  }

  // --- build -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The feed also follows the shared image cache, so thumbnails appear as
    // their bytes land.
    return ListenableBuilder(
      listenable: Listenable.merge([
        _controller.stateHolder,
        CollectionScope.images,
      ]),
      builder: (context, _) {
        final state = _controller.stateHolder.value;
        // System back leaves selection mode before it leaves the page.
        return PopScope(
          canPop: !state.selecting,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _controller.dispatch(const SelectionCleared());
          },
          child: Stack(
            children: [
              _scaffold(state, l10n),
              // Over the whole page, so the name can fly out of the feed and
              // across the bar's edge.
              // The selection bar has no slot for the name: nothing flies.
              if (!state.selecting)
                Positioned.fill(child: _titleFlight(state.collectionId)),
            ],
          ),
        );
      },
    );
  }

  Widget _scaffold(CollectionState state, AppLocalizations l10n) => Scaffold(
    appBar: state.selecting
        ? _selectionAppBar(l10n, selectedCount: state.selectedCardIds.length)
        : _headerBar(
            state,
            actions: [
              if (state.status == CollectionStatus.ready)
                state.reordering
                    ? TextButton(
                        onPressed: () =>
                            _controller.dispatch(const EndReorder()),
                        child: Text(l10n.actionDone),
                      )
                    : IconButton(
                        tooltip: l10n.collectionMoreTooltip,
                        icon: const Icon(Icons.more_vert),
                        onPressed: () => unawaited(_openMenu(state)),
                      ),
            ],
          ),
    body: Column(
      children: [
        Expanded(child: _body(state)),
        // The persistent player sits between the feed and the composer so
        // it stays on screen as the feed scrolls — shown in reorder mode
        // too, so the user never loses what's playing.
        ValueListenableBuilder<PlaybackState>(
          valueListenable: _playbackState,
          builder: (context, playback, _) => switch (playback) {
            PlaybackIdle() => const SizedBox.shrink(),
            PlaybackActive(
              :final source,
              :final phase,
              :final position,
              :final duration,
            ) =>
              AudioMiniPlayer(
                phase: phase,
                position: position,
                duration: duration,
                onPlayPause: () => unawaited(_play(_playback.toggle(source))),
                onSeek: (d) => unawaited(_play(_playback.seek(d))),
                onClose: () => unawaited(_playback.close()),
              ),
          },
        ),
        // Selection swaps the composer for its actions at the same
        // height, so the feed doesn't jump.
        if (state.selecting)
          SelectionActionBar(
            canSelectAll: state.canSelectAll,
            onSelectAll: () => _controller.dispatch(const AllCardsSelected()),
            onUnselectAll: () => _controller.dispatch(const SelectionCleared()),
            allSettled: state.selectionAllSettled,
            onSettle: () =>
                _controller.dispatch(const SelectionSettleRequested()),
            allEmphasized: state.selectionAllEmphasized,
            onEmphasize: () =>
                _controller.dispatch(const SelectionEmphasisRequested()),
            onCopy: state.selectionCopyText.isEmpty
                ? null
                : () => unawaited(_copySelection(state.selectionCopyText)),
            onLink: () => unawaited(_openSelectionLinkPicker()),
            onMove: _openMovePicker,
            onDelete: () => unawaited(
              _confirmDeleteSelection(state.selectedCardIds.length),
            ),
          )
        else if (!state.reordering && state.canEdit)
          _composerPanel()
        else if (!state.canEdit)
          ReadOnlyFooter(
            label: l10n.collectionReadOnlyFrom(state.ownerHandle ?? ''),
          ),
      ],
    ),
  );

  /// The bottom composer over the composer state; it rebuilds on its own as
  /// attachments are staged and the recording moves on.
  Widget _composerPanel() {
    final input = _composerInput;
    return ListenableBuilder(
      listenable: input.state,
      builder: (context, _) {
        final composer = input.state;
        return CollectionComposer(
          controller: _composer,
          focusNode: _composerFocus,
          autofocus: _quickInput,
          pendingImages: [
            for (final image in composer.pendingImages)
              PendingImageThumb(
                bytes: image.original.bytes,
                optimizing: composer.isOptimizing(image),
              ),
          ],
          pendingImagesSize: composer.pendingImagesSize,
          optimizeImage: composer.optimizeImages,
          optimizedImageSize: composer.optimizedImagesSize,
          optimizingImage: composer.optimizingImage,
          imageAlreadySmall: composer.imagesAlreadySmall,
          onOptimizeImageChanged: composer.canOptimizePendingImages
              ? (optimize) => unawaited(input.setOptimizeImages(optimize))
              : null,
          pendingFileName: composer.pendingFile?.name,
          hasPendingAudio: composer.pendingAudio != null,
          onSend: _submitComposer,
          onExpand: () => unawaited(_expandComposer()),
          onAttach: () => unawaited(_openAttachSheet()),
          onAddImages: () => unawaited(_openAttachSheet()),
          onRemoveImage: (index) =>
              input.removeImage(composer.pendingImages[index]),
          onClearFile: input.clearFile,
          onClearAudio: input.clearAudio,
        );
      },
    );
  }

  /// The app bar while cards are selected: a "✕" to leave and the count. The
  /// bulk actions live in the bottom [SelectionActionBar].
  AppBar _selectionAppBar(
    AppLocalizations l10n, {
    required int selectedCount,
  }) => AppBar(
    leading: IconButton(
      tooltip: l10n.collectionClearSelectionTooltip,
      icon: const Icon(Icons.close),
      onPressed: () => _controller.dispatch(const SelectionCleared()),
    ),
    title: Text(l10n.collectionSelectedCount(selectedCount)),
  );

  /// The app bar: the title card, docked — the shared collection details give
  /// its name and cover (it rebuilds when they change).
  PreferredSizeWidget _headerBar(
    CollectionState state, {
    required List<Widget> actions,
  }) {
    final collectionId = state.collectionId;
    final details = CollectionScope.collectionDetails;
    return PreferredSize(
      preferredSize: const Size.fromHeight(kToolbarHeight),
      child: ListenableBuilder(
        listenable: Listenable.merge([details, CollectionScope.images]),
        builder: (context, _) {
          final header = details.of(collectionId);
          final coverId = header?.coverAttachmentId;
          return CollectionHeaderBar(
            titleMorph: _titleMorph,
            title: _displayTitle(header?.title),
            hasCover: coverId != null,
            coverBytes: coverId == null
                ? null
                : CollectionScope.images.of(coverId),
            connectionCount: state.connectionCount,
            onTitleTap: state.canEdit
                ? () => _openCollectionEdit(collectionId)
                : null,
            onConnectionsTap: () => _openConnections(
              kind: ConnectedEntityKind.collection,
              id: collectionId,
              title: header?.title ?? '',
            ),
            actions: actions,
          );
        },
      ),
    );
  }

  /// The collection's name in flight between the title card and the bar.
  Widget _titleFlight(String collectionId) {
    final details = CollectionScope.collectionDetails;
    return ListenableBuilder(
      listenable: details,
      builder: (context, _) {
        final theme = Theme.of(context);
        return TitleMorphFlight(
          link: _titleMorph,
          title: _displayTitle(details.of(collectionId)?.title),
          sourceStyle: CollectionTitleCard.nameStyle(theme),
          targetStyle: CollectionHeaderBar.titleStyle(theme),
        );
      },
    );
  }

  /// A collection title as shown: trimmed, or "Untitled" when blank.
  String _displayTitle(String? title) {
    final trimmed = title?.trim() ?? '';
    return trimmed.isEmpty
        ? AppLocalizations.of(context).labelUntitled
        : trimmed;
  }

  Widget _body(CollectionState state) {
    switch (state.status) {
      case CollectionStatus.loading:
        if (state.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        return _feed(state);
      case CollectionStatus.failed:
        return CollectionErrorView(
          message: AppLocalizations.of(context).collectionLoadError,
          onRetry: () => _controller.dispatch(const ReloadRequested()),
        );
      case CollectionStatus.ready:
        // The title card heads the feed even when there are no cards yet, so a
        // brand-new collection can still be opened to edit its title/cover.
        return _feed(state);
    }
  }

  Widget _feed(CollectionState state) => Listener(
    // Before any card gesture resolves: was a text selection showing?
    onPointerDown: (_) => _textSelection.pointerDown(),
    child: NotificationListener<ScrollStartNotification>(
      // A user drag of the feed clears the selection; programmatic scrolls
      // (older pages, focus reveal) don't.
      onNotification: (n) {
        if (n.dragDetails != null) _textSelection.clear();
        return false;
      },
      child: CollectionFeed(
        cards: state.cards,
        hasOlder: state.hasOlder,
        loadingOlder: state.loadingOlder,
        reordering: state.reordering,
        focus: state.focus,
        header: _titleCard(
          collectionId: state.collectionId,
          connectionCount: state.connectionCount,
          canEdit: state.canEdit,
        ),
        cardBuilder: (card) => _cardRow(card, selection: state.selectedCardIds),
        reorderRowBuilder: (card, index) => CardReorderRow(
          key: ValueKey(card.id),
          kind: card.kind,
          text: card.text,
          fileName: card.fileName,
          index: index,
          imageBytes: _bytesFor(card),
        ),
        onLoadOlder: () => _controller.dispatch(const OlderCardsRequested()),
        onRefresh: () => _controller.dispatch(const ReloadRequested()),
        onReorder: (oldIndex, newIndex) =>
            _controller.dispatch(CardMoved(oldIndex, newIndex)),
        onHeaderMoved: _titleMorph.markMoved,
      ),
    ),
  );

  /// The title card heading the feed: the collection's header from the shared
  /// collection details (it rebuilds when they change), plus this screen's
  /// connection count and decoded cover.
  Widget _titleCard({
    required String collectionId,
    required int connectionCount,
    required bool canEdit,
  }) {
    final details = CollectionScope.collectionDetails;
    return ListenableBuilder(
      listenable: Listenable.merge([details, CollectionScope.images]),
      builder: (context, _) {
        final header = details.of(collectionId);
        final title = header?.title ?? '';
        final coverId = header?.coverAttachmentId;
        final coverBytes = coverId == null
            ? null
            : CollectionScope.images.of(coverId);
        return CollectionTitleCard(
          titleMorph: _titleMorph,
          title: title,
          description: header?.description,
          hasCover: coverId != null,
          coverBytes: coverBytes,
          coverHeroTag: coverHeroTag(collectionId),
          connectionCount: connectionCount,
          onTap: canEdit ? () => _openCollectionEdit(collectionId) : null,
          onCoverTap: coverBytes == null
              ? null
              : () => _openCoverPreview(collectionId, coverBytes),
          onConnectionsTap: () => _openConnections(
            kind: ConnectedEntityKind.collection,
            id: collectionId,
            title: title,
          ),
        );
      },
    );
  }

  /// The tile of [card] when it links to a collection or a card as its whole
  /// purpose (§4.2): the target's image from the shared image cache, its
  /// summary, and a tap that opens it.
  Widget? _linkTile(FeedCard card) {
    final link = card.linkTile;
    if (link == null) return null;
    final l10n = AppLocalizations.of(context);
    final imageId = link.imageAttachmentId;
    final image = imageId == null ? null : CollectionScope.images.of(imageId);
    final onTap = _admitted(() => _followLink(link.openFrom(_hereId), card));
    return switch (link) {
      CollectionLinkTile() => CollectionLinkTileView(
        title: link.title,
        cardCount: link.cardCount,
        preview: CardPreviewLabel.of(
          l10n,
          kind: link.lastCardKind,
          text: link.lastCardText,
        ),
        previewSettled: link.lastCardSettled,
        coverBytes: image,
        caption: link.caption,
        archived: link.archived,
        onTap: onTap,
      ),
      CardLinkTile() => CardLinkTileView(
        preview: link.preview ?? CardPreviewLabel.of(l10n, kind: link.cardKind),
        collectionTitle: link.collectionTitle,
        settled: link.settled,
        thumbnailBytes: image,
        caption: link.caption,
        archived: link.archived,
        onTap: onTap,
      ),
    };
  }

  String get _hereId => _controller.stateHolder.value.collectionId;

  /// The chips for [card]'s links out (§4.2), at most [LinkChipRow.maxShown]
  /// then a "+N", each labelled and wired to where it goes.
  List<LinkChipView> _linkChips(AppLocalizations l10n, FeedCard card) {
    final row = LinkChipRow.of(card.linkChips);
    LinkChipView view(LinkChip chip) {
      final onTap = _admitted(() => _followLink(chip.openFrom(_hereId), card));
      return switch (chip) {
        CollectionLinkChip(:final title, :final archived) => _chipView(
          l10n,
          CardPreviewLabel.linkTo(l10n, name: title),
          archived: archived,
          onTap: onTap,
        ),
        CardLinkChip(:final cardKind, :final preview, :final archived) =>
          _chipView(
            l10n,
            CardPreviewLabel.linkTo(l10n, cardKind: cardKind, name: preview),
            archived: archived,
            onTap: onTap,
          ),
        BrokenLinkChip() => LinkChipView(
          label: l10n.linkChipUnavailable,
          muted: true,
          onTap: onTap,
        ),
      };
    }

    return [
      for (final chip in row.shown) view(chip),
      if (row.more > 0)
        LinkChipView(
          label: l10n.linkChipMore(row.more),
          semanticLabel: l10n.linkChipMoreLabel(row.more),
          onTap: _admitted(() => _followLink(LinkChipRow.moreOpen, card)),
        ),
    ];
  }

  static LinkChipView _chipView(
    AppLocalizations l10n,
    String label, {
    required bool archived,
    required VoidCallback onTap,
  }) => LinkChipView(
    label: label,
    archived: archived,
    semanticLabel: archived ? '$label, ${l10n.linkArchived}' : null,
    onTap: onTap,
  );

  /// Follow a tapped tile or chip of [card]: a card in this feed is revealed
  /// in place; a collection or a card elsewhere opens over this one (back
  /// returns here), focused on its card; the rest open [card]'s Connections.
  void _followLink(LinkTileOpen open, FeedCard card) {
    switch (open) {
      case RevealCardHere(:final cardId):
        _controller.dispatch(CardRevealRequested(cardId));
      case OpenLinkedCollection(:final collectionId, :final focusCardId):
        CollectionScope.collectionRouteArgsWriter.open(
          collectionId,
          focusCardId: focusCardId,
        );
        Navigator.of(context).push(CollectionPage.route());
      case ShowCardConnections():
        _openCardConnections(card);
    }
  }

  void _openCardConnections(FeedCard card) => _openConnections(
    kind: ConnectedEntityKind.card,
    id: card.id,
    title: _cardLabel(AppLocalizations.of(context), card),
  );

  /// One feed row for [card]: its bubble, plus a connections badge when linked.
  /// A non-empty [selection] (the selected card ids) puts the row in
  /// multi-select mode.
  Widget _cardRow(FeedCard card, {required Set<String> selection}) {
    final audioId = card.kind == CardKind.audio ? card.attachmentId : null;
    final bubble = CardBubble(
      cardId: card.id,
      kind: card.kind,
      text: card.text,
      fileName: card.fileName,
      fileSize: card.fileSize,
      images: [for (final id in card.imageIds) CollectionScope.images.of(id)],
      settled: card.settled,
      emphasized: card.emphasized,
      onTap: _admitted(() => _openCardActions(card)),
      onImageTap: (index) {
        if (_textSelection.admitTap()) _openImagePreview(card, index);
      },
      textSelection: _textSelection,
      // Tapping a captioned file card shares it through the system sheet
      // (which offers "Open with…"); the same path the actions-sheet Share
      // uses. A caption-less file card has no other tap target, so leave it
      // null: the tap falls through to the bubble's actions sheet (which
      // already carries Share) — otherwise the user could never reach
      // Delete to remove the card.
      onFileTap:
          card.kind == CardKind.file && (card.text?.trim().isNotEmpty ?? false)
          ? _admitted(() => _controller.dispatch(CardShareRequested(card.id)))
          : null,
      // Tapping a link card opens its URL in the browser (dispatched as an
      // intent — the launch itself lives behind the LinkLauncher port). A
      // label-less link has no URL to open, so it falls through to the
      // bubble's actions sheet (where Delete still lives).
      onLinkTap:
          card.kind == CardKind.link && (card.text?.trim().isNotEmpty ?? false)
          ? _admitted(() => _controller.dispatch(LinkCardOpened(card.id)))
          : null,
      onReadMore: card.readable
          ? _admitted(() => unawaited(_openReader(card)))
          : null,
      // A URL inside the card's text opens in the browser, under the same tap
      // rule as the rest of the bubble. A long-press on it copies the URL: the
      // showing text selection (if any) is dismissed first, since the copy
      // replaces word selection there (§4.2). Read-only collections get both:
      // opening and copying write nothing.
      onOpenUrl: (url) {
        if (_textSelection.admitTap()) {
          _controller.dispatch(CardUrlOpened(url));
        }
      },
      onCopyUrl: (url) {
        _textSelection.clear();
        unawaited(_copyUrl(url));
      },
      // A playable audio card gets the shared player snapshot (to flip when
      // it's the one playing) and a tap-to-toggle on its play button.
      playback: audioId == null
          ? null
          : (state: _playbackState, clip: AttachmentClip(audioId)),
      onToggleAudio: audioId == null
          ? null
          : _admitted(
              () => unawaited(_play(_playback.toggle(AttachmentClip(audioId)))),
            ),
      linkTile: _linkTile(card),
    );
    // Under the bubble (§4.2): a chip per link out (the tile stands for a
    // Connection card's), then a "←" badge counting the links into the card;
    // the badge opens the Connections page focused on that card — the same
    // destination as the actions sheet's "Connections".
    final chips = _linkChips(AppLocalizations.of(context), card);
    final item = chips.isEmpty && card.backlinkCount == 0
        ? bubble
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              bubble,
              CardLinkChips(
                chips: chips,
                trailing: card.backlinkCount == 0
                    ? null
                    : CardBacklinksBadge(
                        count: card.backlinkCount,
                        onTap: _admitted(() => _openCardConnections(card)),
                      ),
              ),
            ],
          );
    // A long-press anywhere on the row starts (or extends) multi-select.
    void toggle() => _controller.dispatch(CardSelectionToggled(card.id));
    if (selection.isNotEmpty) {
      // While selecting, a tap anywhere on the row toggles it: the inner tap
      // targets (bubble, image, link, badge) are switched off.
      return SelectableCardRow(
        selected: selection.contains(card.id),
        onTap: toggle,
        child: IgnorePointer(child: item),
      );
    }
    // The whole feed row — not just the bubble — opens the card-actions
    // sheet: a tap on the empty space beside a short bubble lands here.
    // Inner tap targets (bubble, image, link, badge) still win the arena.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _admitted(() => _openCardActions(card)),
      // An imported collection has no multi-select: every bulk action writes.
      // Entering multi-select dismisses a showing text selection: its text
      // goes inert under the IgnorePointer.
      onLongPress: _controller.stateHolder.value.canEdit
          ? () {
              _textSelection.clear();
              toggle();
            }
          : null,
      child: item,
    );
  }

  /// The cached decoded bytes for a card's image, if any (null ⇒ placeholder).
  static Uint8List? _bytesFor(FeedCard card) {
    final id = card.attachmentId;
    return id == null ? null : CollectionScope.images.of(id);
  }
}
