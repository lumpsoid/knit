import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/collection_present/models/present_card.dart';
import 'package:knit/features/collection_present/models/present_link.dart';
import 'package:knit/features/collection_present/present_follow.dart';
import 'package:knit/features/collection_present/present_message.dart';
import 'package:knit/features/collection_present/present_progress_store.dart';
import 'package:knit/features/collection_present/present_repository.dart';
import 'package:knit/features/collection_present/present_state.dart';
import 'package:knit/features/collection_present/slide_planner.dart';
import 'package:knit/shared/audio_playback/audio_playback.dart';
import 'package:knit/shared/audio_playback/models/playback_source.dart';
import 'package:knit/shared/audio_playback/playback_failure.dart';
import 'package:knit/shared/url_opener/url_opener.dart';

/// One presentation of [collectionId] (§4.9): reads it, plans it into slides
/// through the pure [SlidePlanner], and follows the viewer through them,
/// remembering the slide on the device and keeping the images near it
/// decoded. One per page; the page disposes it.
///
/// It sits over [presentedBelow], the collections already presented under
/// it (bottom first), so a followed link never presents one twice.
final class PresentController extends ChangeNotifier {
  PresentController({
    required this.collectionId,
    this.focusCardId,
    List<String> presentedBelow = const [],
    required PresentRepository presentations,
    required PresentProgressStore progress,
    required AttachmentImageCache images,
    required AudioPlayback playback,
    required UrlOpener urls,
    SlidePlanner planner = const SlidePlanner(),
  }) : _presented = [...presentedBelow, collectionId],
       _presentations = presentations,
       _progress = progress,
       _images = images,
       _playback = playback,
       _urls = urls,
       _planner = planner;

  final String collectionId;

  /// The card whose slide to open at (a followed card link); null opens at
  /// the title slide.
  final String? focusCardId;

  /// The presented collections, bottom first, ending with this one.
  final List<String> _presented;
  final PresentRepository _presentations;
  final PresentProgressStore _progress;
  final AttachmentImageCache _images;
  final AudioPlayback _playback;
  final UrlOpener _urls;
  final SlidePlanner _planner;

  /// How many slides either side of the current one keep their images loaded.
  static const int _imageReach = 1;

  bool _loadStarted = false;
  bool _disposed = false;

  /// The last clip this presentation played; stopped when it closes.
  PlaybackSource? _played;

  PresentState _state = const PresentLoading();
  PresentState get state => _state;

  void _emit(PresentState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Reads and plans the collection, at [focusCardId]'s slide when set, else
  /// at the title slide offering the slide it was left on. Landing on a
  /// linked slide leaves the remembered slide alone. Runs once; never throws.
  Future<void> load() async {
    if (_loadStarted) return;
    _loadStarted = true;

    final source = switch (await _presentations.read(collectionId)) {
      Ok(:final value) => value,
      Err() => null,
    };
    if (source == null) {
      _emit(const PresentFailed());
      return;
    }
    final deck = _planner.plan(source);
    final anchor = switch (await _progress.loadAnchor(collectionId)) {
      Ok(:final value) => value,
      Err() => null,
    };
    final focus = focusCardId;
    final start = focus == null ? 0 : deck.slideOfCard(focus);
    _emit(
      PresentReady(
        deck: deck,
        index: start,
        resumeIndex: start == 0 ? deck.resumeIndex(anchor) : null,
      ),
    );
    _showImagesNear(start);
  }

  /// The viewer moved to slide [index]: remembers it and loads the images
  /// near it. Ignored before the deck shows.
  void pageChanged(int index) {
    final ready = _state;
    if (ready is! PresentReady || index == ready.index) return;
    _emit(ready.movedTo(index));
    _showImagesNear(index);
    unawaited(_progress.saveAnchor(collectionId, ready.deck.anchorOf(index)));
  }

  /// Shows or hides the overlay. Ignored before the deck shows.
  void toggleOverlay() {
    final ready = _state;
    if (ready is PresentReady) _emit(ready.withOverlayToggled());
  }

  /// Where following [link] (a "See also" chip, a link slide's Open) goes, as
  /// the pure [PresentFollow] decides; the view navigates.
  PresentFollow followLink(PresentLink link) => switch (_state) {
    PresentReady(:final deck) => PresentFollow.of(
      link,
      presented: _presented,
      deck: deck,
    ),
    PresentReady() ||
    PresentLoading() ||
    PresentFailed() => const JumpToSlide(0),
  };

  /// A presentation above closed to go back to [back]: the slide to turn to
  /// when it is this one (its card's, else the slide it is on), or null when
  /// it is further down, and the view closes this one too.
  int? returnedTo(ReturnToPresentation back) {
    final ready = _state;
    if (back.collectionId != collectionId || ready is! PresentReady) {
      return null;
    }
    final focus = back.focusCardId;
    return focus == null ? ready.index : ready.deck.slideOfCard(focus);
  }

  /// Opens a link card's URL in the browser. Never throws.
  Future<Result<void, PresentMessage>> openUrl(String url) async =>
      switch (await _urls.open(url)) {
        Ok() => const Ok(null),
        Err() => const Err(PresentMessage.linkOpenFailed),
      };

  /// Plays, pauses or replays an audio card in the app's player. Never
  /// throws.
  Future<Result<void, PlaybackFailure>> toggleAudio(PresentCard card) async {
    final attachmentId = card.attachmentId;
    if (attachmentId == null) return const Ok(null);
    final clip = AttachmentClip(attachmentId);
    _played = clip;
    return _playback.toggle(clip);
  }

  void _showImagesNear(int index) {
    final ready = _state;
    if (ready is! PresentReady) return;
    unawaited(
      _images.show(this, ready.deck.imagesNear(index, reach: _imageReach)),
    );
  }

  /// Releases the images and stops this presentation's clip.
  @override
  void dispose() {
    _disposed = true;
    _images.release(this);
    final played = _played;
    if (played != null) unawaited(_playback.stop(played));
    super.dispose();
  }
}
