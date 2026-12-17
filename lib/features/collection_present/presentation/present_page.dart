import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:knit/features/collection/presentation/image_gallery_page.dart';
import 'package:knit/features/collection_present/domain/present_follow.dart';
import 'package:knit/features/collection_present/domain/present_models.dart';
import 'package:knit/features/collection_present/presentation/present_controller.dart';
import 'package:knit/features/collection_present/presentation/present_state.dart';
import 'package:knit/features/collection_present/presentation/widgets/card_slide_view.dart';
import 'package:knit/features/collection_present/presentation/widgets/link_slide_view.dart';
import 'package:knit/features/collection_present/presentation/widgets/slide_photos.dart';
import 'package:knit/features/collection_present/presentation/widgets/title_slide_view.dart';
import 'package:knit/core/result.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/ui/playback_failure_text.dart';

/// Presents a collection full screen (§4.9): its slides one above the next,
/// swiped up and down, from the title slide on. A tap on a slide shows or
/// hides the thin overlay (close, position, previous / next); arrow keys,
/// Page Up / Down and Space turn slides too. The system bars stay hidden and
/// the screen stays on while it shows.
///
/// A followed link to another collection presents it on top; back returns to
/// the slide it was followed from. Going back to a presentation further down
/// closes the ones above it, each popping with the [ReturnToPresentation] the
/// one below either takes (turning to its card) or passes on down.
class PresentPage extends StatefulWidget {
  const PresentPage({super.key, required this.controller});

  final PresentController controller;

  static Route<ReturnToPresentation> route(PresentController controller) =>
      MaterialPageRoute<ReturnToPresentation>(
        builder: (_) => PresentPage(controller: controller),
      );

  @override
  State<PresentPage> createState() => _PresentPageState();
}

class _PresentPageState extends State<PresentPage> {
  static const Duration _turnDuration = Duration(milliseconds: 350);

  /// How many presentations are open, stacked; the system bars come back only
  /// when the last one closes.
  static int _shown = 0;

  /// Made once the deck shows, at the slide it opens at.
  PageController? _pages;

  PresentController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _shown++;
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
    unawaited(_controller.load());
  }

  @override
  void dispose() {
    if (--_shown == 0) {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.manual,
          overlays: SystemUiOverlay.values,
        ),
      );
    }
    _pages?.dispose();
    _controller.dispose();
    super.dispose();
  }

  // --- navigation ------------------------------------------------------------

  void _goTo(int index) {
    final deck = _controller.state.deck;
    final pages = _pages;
    if (deck == null || index < 0 || index >= deck.length) return;
    if (pages == null || !pages.hasClients) return;
    unawaited(
      pages.animateToPage(
        index,
        duration: _turnDuration,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _next() => _goTo(_controller.state.index + 1);
  void _previous() => _goTo(_controller.state.index - 1);

  Future<void> _openLink(PresentLink link) async {
    switch (_controller.followLink(link)) {
      case JumpToSlide(:final index):
        _goTo(index);
      case PresentOnTop():
        final back = await Navigator.of(
          context,
        ).push(PresentPage.route(_controller.presentOnTop()));
        if (back != null && mounted) _cameBack(back);
      case final ReturnToPresentation back:
        Navigator.of(context).pop(back);
    }
  }

  /// A presentation above closed to go back to [back]: turn to its slide when
  /// it is this one, else close this one too.
  void _cameBack(ReturnToPresentation back) {
    final index = _controller.returnedTo(back);
    if (index == null) {
      Navigator.of(context).pop(back);
    } else {
      _goTo(index);
    }
  }

  Future<void> _openUrl(String url) async {
    final opened = await _controller.openUrl(url);
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).collectionLinkOpenFailed),
      ),
    );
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
            listenable: Listenable.merge([
              _controller.state,
              _controller.images,
            ]),
            builder: (context, _) => _body(_controller.state),
          ),
        ),
      ),
    );
  }

  Widget _body(PresentState state) {
    final l10n = AppLocalizations.of(context);
    final deck = state.deck;
    switch (state.status) {
      case PresentStatus.loading:
        return const Center(child: CircularProgressIndicator());
      case PresentStatus.failed:
        return SafeArea(
          child: Stack(
            children: [
              Center(child: Text(l10n.presentLoadFailed)),
              _closeButton(l10n),
            ],
          ),
        );
      case PresentStatus.ready:
        break;
    }
    return Stack(
      children: [
        Positioned.fill(
          child: PageView.builder(
            controller: _pages ??= PageController(initialPage: state.index),
            scrollDirection: Axis.vertical,
            itemCount: deck!.length,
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

  Widget _slide(Slide slide, PresentState state) {
    final images = _controller.images;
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
          hasSlides: (state.deck?.length ?? 0) > 1,
          onResume: () {
            if (resume != null) _goTo(resume);
          },
          onOpenCover: () {
            if (cover != null) _openPhotos([cover], 0);
          },
          onNext: _next,
          onPrevious: _previous,
        );
      case CardSlide(images: final imageCards, :final notes):
        // A card with several images (§4.2) gives the carousel each of them.
        final photos = [
          for (final c in imageCards)
            for (final (i, id) in c.imageIds.indexed)
              SlidePhoto(
                id: i == 0 ? c.id : '${c.id}-$i',
                bytes: images.of(id),
                caption: c.text,
              ),
        ];
        return CardSlideView(
          photos: photos,
          notes: notes,
          photoLinks: [for (final c in imageCards) ...c.links],
          playback: _controller.playback,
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
