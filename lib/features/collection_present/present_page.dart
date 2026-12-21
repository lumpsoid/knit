import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache_state.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/collection_present/collection_present_route.dart';
import 'package:knit/features/collection_present/models/present_card.dart';
import 'package:knit/features/collection_present/models/present_link.dart';
import 'package:knit/features/collection_present/models/slide.dart';
import 'package:knit/features/collection_present/present_controller.dart';
import 'package:knit/features/collection_present/present_follow.dart';
import 'package:knit/features/collection_present/present_message_text.dart';
import 'package:knit/features/collection_present/present_progress_store.dart';
import 'package:knit/features/collection_present/present_repository.dart';
import 'package:knit/features/collection_present/present_screen_hold.dart';
import 'package:knit/features/collection_present/present_state.dart';
import 'package:knit/features/collection_present/widgets/card_slide_view.dart';
import 'package:knit/features/collection_present/widgets/link_slide_view.dart';
import 'package:knit/features/collection_present/widgets/slide_photos.dart';
import 'package:knit/features/collection_present/widgets/title_slide_view.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/audio_playback/audio_playback.dart';
import 'package:knit/shared/url_opener/url_opener.dart';
import 'package:knit/ui/image_gallery_page.dart';
import 'package:knit/ui/playback_failure_text.dart';

/// Presents a collection full screen (§4.9): its slides one above the next,
/// swiped up and down, from the title slide on. A tap on a slide shows or
/// hides the thin overlay (close, position, previous / next); arrow keys,
/// Page Up / Down and Space turn slides too. The system bars stay hidden and
/// the screen stays on while it shows ([PresentScreenHold]).
///
/// A followed link to another collection presents it on top, by path; back
/// returns to the slide it was followed from. Going back to a presentation
/// further down closes the ones above it, each popping with the
/// [ReturnToPresentation] the one below either takes (turning to its card) or
/// passes on down.
class PresentPage extends StatefulWidget {
  const PresentPage({
    super.key,
    required this.collectionId,
    this.focusCardId,
    this.presentedBelow = const [],
    required this.presentations,
    required this.progress,
    required this.screen,
    required this.images,
    required this.playback,
    required this.urls,
  });

  final String collectionId;
  final String? focusCardId;
  final List<String> presentedBelow;
  final PresentRepository presentations;
  final PresentProgressStore progress;
  final PresentScreenHold screen;
  final AttachmentImageCache images;
  final AudioPlayback playback;
  final UrlOpener urls;

  @override
  State<PresentPage> createState() => _PresentPageState();
}

class _PresentPageState extends State<PresentPage> {
  static const Duration _turnDuration = Duration(milliseconds: 350);

  late final PresentController _controller;

  /// Made once the deck shows, at the slide it opens at.
  PageController? _pages;

  @override
  void initState() {
    super.initState();
    unawaited(widget.screen.hold());
    _controller = PresentController(
      collectionId: widget.collectionId,
      focusCardId: widget.focusCardId,
      presentedBelow: widget.presentedBelow,
      presentations: widget.presentations,
      progress: widget.progress,
      images: widget.images,
      playback: widget.playback,
      urls: widget.urls,
    );
    unawaited(_controller.load());
  }

  @override
  void dispose() {
    unawaited(widget.screen.release());
    _pages?.dispose();
    _controller.dispose();
    super.dispose();
  }

  // --- navigation ------------------------------------------------------------

  void _goTo(int index) {
    final ready = _controller.state;
    final pages = _pages;
    if (ready is! PresentReady || index < 0 || index >= ready.deck.length) {
      return;
    }
    if (pages == null || !pages.hasClients) return;
    unawaited(
      pages.animateToPage(
        index,
        duration: _turnDuration,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  int get _index => switch (_controller.state) {
    PresentReady(:final index) => index,
    PresentLoading() || PresentFailed() => 0,
  };

  void _next() => _goTo(_index + 1);
  void _previous() => _goTo(_index - 1);

  Future<void> _openLink(PresentLink link) async {
    switch (_controller.followLink(link)) {
      case JumpToSlide(:final index):
        _goTo(index);
      case PresentOnTop(
        :final collectionId,
        :final focusCardId,
        :final presentedBelow,
      ):
        final back = await context.push<ReturnToPresentation>(
          PresentRoute.path(
            collectionId,
            focusCardId: focusCardId,
            presentedBelow: presentedBelow,
          ),
        );
        if (back != null && mounted) _cameBack(back);
      case final ReturnToPresentation back:
        context.pop(back);
    }
  }

  /// A presentation above closed to go back to [back]: turn to its slide when
  /// it is this one, else close this one too.
  void _cameBack(ReturnToPresentation back) {
    final index = _controller.returnedTo(back);
    if (index == null) {
      context.pop(back);
    } else {
      _goTo(index);
    }
  }

  Future<void> _openUrl(String url) async {
    final opened = await _controller.openUrl(url);
    if (!mounted) return;
    if (opened case Err(failure: final message)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message.text(context))));
    }
  }

  Future<void> _toggleAudio(PresentCard card) async {
    final played = await _controller.toggleAudio(card);
    if (!mounted) return;
    if (played case Err(:final failure)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failure.text(context))));
    }
  }

  void _openPhotos(List<SlidePhoto> photos, int index) {
    final images = <GalleryImage>[];
    var initialIndex = 0;
    for (var i = 0; i < photos.length; i++) {
      final bytes = photos[i].bytes;
      if (bytes == null) continue;
      if (i == index) initialIndex = images.length;
      images.add(
        GalleryImage(
          bytes: bytes,
          heroTag: presentImageHeroTag(photos[i].id),
          caption: photos[i].caption,
        ),
      );
    }
    if (images.isEmpty) return;
    Navigator.of(
      context,
    ).push(ImageGalleryPage.route(images: images, initialIndex: initialIndex));
  }

  // --- build -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): _next,
        const SingleActivator(LogicalKeyboardKey.arrowRight): _next,
        const SingleActivator(LogicalKeyboardKey.pageDown): _next,
        const SingleActivator(LogicalKeyboardKey.space): _next,
        const SingleActivator(LogicalKeyboardKey.arrowUp): _previous,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): _previous,
        const SingleActivator(LogicalKeyboardKey.pageUp): _previous,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: ListenableBuilder(
            listenable: Listenable.merge([_controller, widget.images.state]),
            builder: (context, _) => _body(_controller.state),
          ),
        ),
      ),
    );
  }

  Widget _body(PresentState state) {
    final l10n = AppLocalizations.of(context);
    return switch (state) {
      PresentLoading() => const Center(child: CircularProgressIndicator()),
      PresentFailed() => SafeArea(
        child: Stack(
          children: [
            Center(child: Text(l10n.presentLoadFailed)),
            _closeButton(l10n),
          ],
        ),
      ),
      PresentReady() => _deck(l10n, state),
    };
  }

  Widget _deck(AppLocalizations l10n, PresentReady state) {
    final deck = state.deck;
    return Stack(
      children: [
        Positioned.fill(
          child: PageView.builder(
            controller: _pages ??= PageController(initialPage: state.index),
            scrollDirection: Axis.vertical,
            itemCount: deck.length,
            onPageChanged: _controller.pageChanged,
            itemBuilder: (context, i) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _controller.toggleOverlay,
              child: SafeArea(child: _slide(deck.slides[i], state)),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !state.overlayVisible,
            child: AnimatedOpacity(
              opacity: state.overlayVisible ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: _overlay(l10n, index: state.index, count: deck.length),
            ),
          ),
        ),
      ],
    );
  }

  Widget _slide(Slide slide, PresentReady state) {
    final AttachmentImageCacheState images = widget.images.state;
    switch (slide) {
      case TitleSlide(
        :final title,
        :final description,
        :final coverAttachmentId,
      ):
        final cover = coverAttachmentId == null
            ? null
            : SlidePhoto(
                id: coverAttachmentId,
                bytes: images.of(coverAttachmentId),
              );
        final resume = state.resumeIndex;
        return TitleSlideView(
          title: title,
          description: description,
          cover: cover,
          resumeSlideNumber: resume == null ? null : resume + 1,
          hasSlides: state.deck.length > 1,
          onResume: () {
            if (resume != null) _goTo(resume);
          },
          onOpenCover: () {
            if (cover != null) _openPhotos([cover], 0);
          },
          onNext: _next,
          onPrevious: _previous,
        );
      case CardSlide(
        photos: final slideImages,
        :final notes,
        :final photoLinks,
      ):
        final photos = [
          for (final p in slideImages)
            SlidePhoto(
              id: p.key,
              bytes: images.of(p.attachmentId),
              caption: p.caption,
            ),
        ];
        return CardSlideView(
          photos: photos,
          notes: notes,
          photoLinks: photoLinks,
          playback: widget.playback,
          onOpenPhoto: (i) => _openPhotos(photos, i),
          onOpenUrl: (url) => unawaited(_openUrl(url)),
          onToggleAudio: (card) => unawaited(_toggleAudio(card)),
          onOpenLink: (link) => unawaited(_openLink(link)),
          onNext: _next,
          onPrevious: _previous,
        );
      case LinkSlide(:final target, :final caption, :final seeAlso):
        final image = target.imageAttachmentId;
        return LinkSlideView(
          target: target,
          caption: caption,
          picture: image == null
              ? null
              : SlidePhoto(id: 'link-${target.id}', bytes: images.of(image)),
          seeAlso: seeAlso,
          onOpen: () => unawaited(_openLink(target)),
          onOpenLink: (link) => unawaited(_openLink(link)),
          onNext: _next,
          onPrevious: _previous,
        );
    }
  }

  /// The thin overlay: close and position along the top with a progress bar,
  /// previous / next at the bottom right. A solid translucent band, no blur.
  Widget _overlay(
    AppLocalizations l10n, {
    required int index,
    required int count,
  }) {
    final theme = Theme.of(context);
    final band = theme.colorScheme.surface.withValues(alpha: 0.9);
    return Column(
      children: [
        ColoredBox(
          color: band,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: l10n.actionClose,
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Text(
                        l10n.presentSlideCount(index + 1, count),
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                  ],
                ),
                LinearProgressIndicator(value: (index + 1) / count),
              ],
            ),
          ),
        ),
        const Spacer(),
        SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.bottomRight,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: band,
                  shape: const StadiumBorder(),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.presentPreviousTooltip,
                      icon: const Icon(Icons.keyboard_arrow_up),
                      onPressed: index > 0 ? _previous : null,
                    ),
                    IconButton(
                      tooltip: l10n.presentNextTooltip,
                      icon: const Icon(Icons.keyboard_arrow_down),
                      onPressed: index < count - 1 ? _next : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _closeButton(AppLocalizations l10n) => Align(
    alignment: Alignment.topLeft,
    child: IconButton(
      tooltip: l10n.actionClose,
      icon: const Icon(Icons.close),
      onPressed: () => Navigator.of(context).maybePop(),
    ),
  );
}
