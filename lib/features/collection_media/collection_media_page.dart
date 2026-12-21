import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:knit/core/attachments/domain/attachment_read_repository.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/card_edit/presentation/card_edit_route.dart';
import 'package:knit/features/collection_media/collection_media_controller.dart';
import 'package:knit/features/collection_media/collection_media_message_text.dart';
import 'package:knit/features/collection_media/collection_media_outcomes.dart';
import 'package:knit/features/collection_media/collection_media_state.dart';
import 'package:knit/features/collection_media/models/media_month.dart';
import 'package:knit/features/collection_media/widgets/media_audio_row.dart';
import 'package:knit/features/collection_media/widgets/media_file_row.dart';
import 'package:knit/features/collection_media/widgets/media_link_row.dart';
import 'package:knit/features/collection_media/widgets/media_month_header.dart';
import 'package:knit/features/collection_media/widgets/media_photo_tile.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/audio_playback/audio_playback.dart';
import 'package:knit/shared/audio_playback/models/playback_phase.dart';
import 'package:knit/shared/audio_playback/models/playback_source.dart';
import 'package:knit/shared/audio_playback/models/playback_state.dart';
import 'package:knit/shared/audio_playback/playback_failure.dart';
import 'package:knit/shared/cards/card_sharer.dart';
import 'package:knit/shared/media/collection_media_repository.dart';
import 'package:knit/shared/media/models/media_item.dart';
import 'package:knit/shared/media/models/media_kind.dart';
import 'package:knit/shared/media/models/media_photo.dart';
import 'package:knit/shared/url_opener/url_opener.dart';
import 'package:knit/ui/audio_mini_player.dart';
import 'package:knit/ui/image_gallery_page.dart';
import 'package:knit/ui/playback_failure_text.dart';

/// The Collection Media page (§4.2): a read-only overview of a collection's
/// media cards, one tab per kind (photos · audio · files · links), newest first
/// under month headers. A tap opens the item (photo → zoom gallery, audio →
/// the app's player, file → share sheet, link → browser); a long-press opens
/// its card in Card Edit.
class CollectionMediaPage extends StatefulWidget {
  const CollectionMediaPage({
    super.key,
    required this.collectionId,
    required this.media,
    required this.attachments,
    required this.images,
    required this.sharer,
    required this.urls,
    required this.playback,
  });

  final String collectionId;
  final CollectionMediaRepository media;
  final AttachmentReadRepository attachments;
  final AttachmentImageCache images;
  final CardSharer sharer;
  final UrlOpener urls;

  /// The app's one player: a clip started here keeps playing in the
  /// Collection's bar.
  final AudioPlayback playback;

  @override
  State<CollectionMediaPage> createState() => _CollectionMediaPageState();
}

class _CollectionMediaPageState extends State<CollectionMediaPage> {
  late final CollectionMediaController _controller;
  late final Stream<PlaybackState> _playbackStates;

  @override
  void initState() {
    super.initState();
    _controller = CollectionMediaController(
      collectionId: widget.collectionId,
      media: widget.media,
      attachments: widget.attachments,
      images: widget.images,
      sharer: widget.sharer,
      urls: widget.urls,
    );
    unawaited(_controller.load());
    _playbackStates = widget.playback.watch();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// Runs a player call and tells the user when the clip didn't play.
  Future<void> _play(Future<Result<void, PlaybackFailure>> call) async {
    final played = await call;
    if (!mounted) return;
    if (played case Err(:final failure)) _say(failure.text(context));
  }

  /// Runs a file or link open and tells the user when it failed.
  Future<void> _open(Future<MediaOpenOutcome> call) async {
    final outcome = await call;
    if (!mounted) return;
    switch (outcome) {
      case MediaOpened() || MediaOpenSkipped():
        break;
      case MediaOpenFailed(:final message):
        _say(message.text(context));
    }
  }

  /// Opens the item's card in Card Edit (§4.3); on return, re-reads: the edit
  /// may have changed or removed the media.
  Future<void> _openCard(MediaItem item) async {
    await context.push<void>(CardEditRoute.path(item.cardId));
    if (mounted) unawaited(_controller.load());
  }

  /// Opens the swipeable zoom gallery at [start], over every photo whose image
  /// is already loaded (newest card first).
  void _openGallery(CollectionMediaReady state, MediaPhoto start) {
    final cache = widget.images.state;
    final images = <GalleryImage>[];
    var initialIndex = 0;
    for (final photo in state.photos) {
      final bytes = cache.of(photo.attachmentId);
      if (bytes == null) continue;
      if (photo.attachmentId == start.attachmentId) {
        initialIndex = images.length;
      }
      images.add(
        GalleryImage(
          bytes: bytes,
          heroTag: _photoHeroTag(photo),
          caption: photo.item.caption,
        ),
      );
    }
    if (images.isEmpty) return;
    Navigator.of(
      context,
    ).push(ImageGalleryPage.route(images: images, initialIndex: initialIndex));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DefaultTabController(
      length: MediaKind.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.collectionMediaTitle),
          bottom: TabBar(
            tabs: [
              for (final kind in MediaKind.values)
                Tab(text: _tabLabel(l10n, kind)),
            ],
          ),
        ),
        body: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => _body(_controller.state),
        ),
        bottomNavigationBar: StreamBuilder<PlaybackState>(
          stream: _playbackStates,
          builder: (context, snapshot) => switch (snapshot.data) {
            null || PlaybackIdle() => const SizedBox.shrink(),
            PlaybackActive(
              :final source,
              :final phase,
              :final position,
              :final duration,
            ) =>
              SafeArea(
                child: AudioMiniPlayer(
                  phase: phase,
                  position: position,
                  duration: duration,
                  onPlayPause: () =>
                      unawaited(_play(widget.playback.toggle(source))),
                  onSeek: (d) => unawaited(_play(widget.playback.seek(d))),
                  onClose: () => unawaited(widget.playback.close()),
                ),
              ),
          },
        ),
      ),
    );
  }

  Widget _body(CollectionMediaState state) => switch (state) {
    CollectionMediaLoading() => const Center(
      child: CircularProgressIndicator(),
    ),
    CollectionMediaFailed() => _LoadFailed(
      onRetry: () => unawaited(_controller.load()),
    ),
    CollectionMediaReady() => TabBarView(
      children: [for (final kind in MediaKind.values) _tab(state, kind)],
    ),
  };

  Widget _tab(CollectionMediaReady state, MediaKind kind) {
    final months = state.monthsOf(kind);
    if (months.isEmpty) return const _EmptyTab();
    final locale = Localizations.localeOf(context).toLanguageTag();
    final monthFormat = DateFormat.yMMMM(locale);
    final dayFormat = DateFormat.yMMMd(locale);
    return CustomScrollView(
      key: PageStorageKey<MediaKind>(kind),
      slivers: [
        for (final month in months) ...[
          SliverToBoxAdapter(
            child: MediaMonthHeader(label: monthFormat.format(month.month)),
          ),
          if (kind == MediaKind.photo)
            _photoGrid(state, month)
          else
            SliverList.builder(
              itemCount: month.items.length,
              itemBuilder: (context, i) => _row(month.items[i], dayFormat),
            ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    );
  }

  Widget _photoGrid(CollectionMediaReady state, MediaMonth month) {
    final photos = month.photos;
    final cache = widget.images.state;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      sliver: SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 2,
          crossAxisSpacing: 2,
        ),
        itemCount: photos.length,
        // Each tile follows the shared image cache, so its thumbnail appears
        // as its bytes land.
        itemBuilder: (context, i) => ListenableBuilder(
          listenable: cache,
          builder: (context, _) {
            final photo = photos[i];
            final bytes = cache.of(photo.attachmentId);
            return MediaPhotoTile(
              heroTag: _photoHeroTag(photo),
              bytes: bytes,
              missing: cache.isMissing(photo.attachmentId),
              onTap: bytes == null ? null : () => _openGallery(state, photo),
              onLongPress: () => unawaited(_openCard(photo.item)),
            );
          },
        ),
      ),
    );
  }

  Widget _row(MediaItem item, DateFormat dayFormat) {
    final date = dayFormat.format(item.capturedAt);
    void openCard() => unawaited(_openCard(item));
    return switch (item.kind) {
      MediaKind.audio => switch (item.attachmentId) {
        final id? => _ClipPhase(
          key: ValueKey(id),
          playback: widget.playback,
          clip: AttachmentClip(id),
          builder: (phase) => MediaAudioRow(
            title: item.fileName,
            caption: item.caption,
            date: date,
            phase: phase,
            onPlay: () =>
                unawaited(_play(widget.playback.toggle(AttachmentClip(id)))),
            onLongPress: openCard,
          ),
        ),
        null => MediaAudioRow(
          title: item.fileName,
          caption: item.caption,
          date: date,
          phase: null,
          onPlay: null,
          onLongPress: openCard,
        ),
      },
      MediaKind.file => MediaFileRow(
        name: item.fileName,
        size: item.fileSize,
        caption: item.caption,
        date: date,
        onTap: () => unawaited(_open(_controller.shareFile(item.cardId))),
        onLongPress: openCard,
      ),
      MediaKind.link => MediaLinkRow(
        url: item.url ?? '',
        date: date,
        onTap: () => unawaited(_open(_controller.openLink(item.cardId))),
        onLongPress: openCard,
      ),
      // Photos render in the grid, never as a row.
      MediaKind.photo => const SizedBox.shrink(),
    };
  }

  static String _tabLabel(AppLocalizations l10n, MediaKind kind) =>
      switch (kind) {
        MediaKind.photo => l10n.collectionMediaTabPhotos,
        MediaKind.audio => l10n.collectionMediaTabAudio,
        MediaKind.file => l10n.collectionMediaTabFiles,
        MediaKind.link => l10n.collectionMediaTabLinks,
      };
}

/// Hero tag shared by a photo tile and its gallery page. Distinct from the
/// Collection feed's tags so the two routes never collide.
Object _photoHeroTag(MediaPhoto photo) =>
    'media-photo-${photo.item.cardId}-${photo.index}';

/// Builds with [clip]'s phase in the player, rebuilding only when it changes
/// (not on every position tick).
class _ClipPhase extends StatefulWidget {
  const _ClipPhase({
    super.key,
    required this.playback,
    required this.clip,
    required this.builder,
  });

  final AudioPlayback playback;
  final PlaybackSource clip;
  final Widget Function(PlaybackPhase? phase) builder;

  @override
  State<_ClipPhase> createState() => _ClipPhaseState();
}

class _ClipPhaseState extends State<_ClipPhase> {
  late final Stream<PlaybackPhase?> _phases = widget.playback
      .watch()
      .map((state) => state.phaseOf(widget.clip))
      .distinct();

  @override
  Widget build(BuildContext context) => StreamBuilder<PlaybackPhase?>(
    stream: _phases,
    builder: (context, snapshot) => widget.builder(snapshot.data),
  );
}

class _EmptyTab extends StatelessWidget {
  const _EmptyTab();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Text(
        AppLocalizations.of(context).collectionMediaEmptyTab,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _LoadFailed extends StatelessWidget {
  const _LoadFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.collectionMediaLoadFailed),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: Text(l10n.actionRetry)),
        ],
      ),
    );
  }
}
