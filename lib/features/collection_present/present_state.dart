import 'package:knit/features/collection_present/models/slide_deck.dart';

/// A presentation's state (§4.9).
sealed class PresentState {
  const PresentState();
}

/// The collection is being read.
final class PresentLoading extends PresentState {
  const PresentLoading();
}

/// The collection couldn't be read (or is gone).
final class PresentFailed extends PresentState {
  const PresentFailed();
}

/// The [deck] shows at slide [index].
final class PresentReady extends PresentState {
  const PresentReady({
    required this.deck,
    required this.index,
    this.resumeIndex,
    this.overlayVisible = true,
  });

  final SlideDeck deck;

  /// The slide on screen.
  final int index;

  /// The slide the last presentation was left on, offered on the title slide
  /// until the viewer moves on; null when there is nothing to continue.
  final int? resumeIndex;

  /// Whether the thin overlay (close, progress) shows over the slides.
  final bool overlayVisible;

  /// The viewer moved to [next]: moving off the title slide drops the resume
  /// offer and the overlay.
  PresentReady movedTo(int next) => next == 0
      ? PresentReady(
          deck: deck,
          index: next,
          resumeIndex: resumeIndex,
          overlayVisible: overlayVisible,
        )
      : PresentReady(deck: deck, index: next, overlayVisible: false);

  PresentReady withOverlayToggled() => PresentReady(
    deck: deck,
    index: index,
    resumeIndex: resumeIndex,
    overlayVisible: !overlayVisible,
  );
}
