import 'dart:io';

import 'package:knit/app/app_config.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/app/composition.dart';
import 'package:knit/app/device_eraser.dart';
import 'package:knit/app/startup/app_startup.dart';
import 'package:knit/core/attachments/domain/attachment_read_repository.dart';
import 'package:knit/core/attachments/domain/attachment_write_repository.dart';
import 'package:knit/core/attachments/domain/image_picker_port.dart';
import 'package:knit/core/attachments/infra/image_picker_adapter.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_read_repository.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_write_repository.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/core/files/domain/domain.dart';
import 'package:knit/core/files/infra/infra.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/core/recents/infra/infra.dart';
import 'package:knit/features/card_reader/card_reader_repository.dart';
import 'package:knit/features/collection/presentation/collection_route_args.dart';
import 'package:knit/features/card_edit/infra/card_edit_target_repository.dart';
import 'package:knit/features/collection_present/platform_present_screen.dart';
import 'package:knit/features/collection_present/present_progress_store.dart';
import 'package:knit/features/collection_present/present_repository.dart';
import 'package:knit/features/collection_present/present_screen_hold.dart';
import 'package:knit/features/collection_present/shared_preferences_present_progress_store.dart';
import 'package:knit/features/search/search_repository.dart';
import 'package:knit/features/collection_widget/collection_widget_targets_repository.dart';
import 'package:knit/shared/identity/profile_repository.dart';
import 'package:knit/features/share_capture/share_capture_repository.dart';
import 'package:knit/features/timeline/infra/timeline_channel_notifier.dart';
import 'package:knit/shared/audio_playback/audio_playback.dart';
import 'package:knit/shared/audio_playback/audio_playback_mirror.dart';
import 'package:knit/shared/audio_playback/audioplayers_audio_player.dart';
import 'package:knit/shared/backup/argon2_identity_key_cipher.dart';
import 'package:knit/shared/cards/card_sharer.dart';
import 'package:knit/shared/cards/share_plus_card_sharer.dart';
import 'package:knit/shared/backup/backup_import_repository.dart';
import 'package:knit/shared/backup/identity_key_cipher.dart';
import 'package:knit/shared/collection_widgets/collection_widget_host.dart';
import 'package:knit/shared/collection_widgets/collection_widgets.dart';
import 'package:knit/shared/collection_widgets/method_channel_collection_widget_host.dart';
import 'package:knit/shared/collections/collection_headers_mirror.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/shared/incoming_share/incoming_share_source.dart';
import 'package:knit/shared/incoming_share/incoming_shares.dart';
import 'package:knit/shared/incoming_share/receive_sharing_intent_share_source.dart';
import 'package:knit/shared/links/links_repository.dart';
import 'package:knit/shared/media/collection_media_repository.dart';
import 'package:knit/shared/sync_status/sync_status_mirror.dart';
import 'package:knit/shared/sync_status/sync_status_repository.dart';
import 'package:knit/shared/url_opener/url_launcher_url_opener.dart';
import 'package:knit/shared/url_opener/url_opener.dart';
import 'package:path_provider/path_provider.dart';

/// Every app-scope shared module, built once in `main` and handed to the
/// router, which passes each page what it needs. Tests build it with fakes
/// behind the real modules.
///
/// Holds what migrated features use, and what `main` shares between them and
/// the features still wired through their static scopes.
final class Dependencies {
  Dependencies({
    required this.graph,
    required this.startup,
    required this.profiles,
    required this.scratch,
    required this.identityCipher,
    required this.backupImport,
    required this.backupSource,
    required this.collections,
    required this.collectionHeaders,
    required this.images,
    required this.attachments,
    required this.attachmentReads,
    required this.imagePicker,
    required this.collectionMedia,
    required this.cardSharer,
    required this.cardEditTargets,
    required this.presentations,
    required this.presentProgress,
    required this.presentScreen,
    required this.playback,
    required this.playbackState,
    required this.urls,
    required this.cardReader,
    required this.search,
    required this.syncStatus,
    required this.syncStatusState,
    required this.links,
    required this.incomingShares,
    required this.collectionWidgets,
    required this.shareCapture,
    required this.collectionWidgetTargets,
    required this.collectionRouteArgs,
    required this.timelineChannel,
  });

  /// The production graph. Which store backs it (in-memory or sqflite) is
  /// [config]'s choice, made when [startup] brings [graph] up.
  factory Dependencies.production(AppConfig config) {
    final graph = AppGraph();
    final attachments = SyncStoreAttachmentWriteRepository(
      graph: graph,
      ids: const UuidIdGenerator(),
    );
    final collections = CollectionsRepository(
      graph: graph,
      attachments: attachments,
    );
    final attachmentReads = SyncStoreAttachmentReadRepository(graph: graph);
    final playback = AudioPlayback(
      player: AudioPlayersAudioPlayer(),
      attachments: attachmentReads,
    );
    final syncStatus = SyncStatusRepository(graph: graph);
    final scratch = DirectoryScratchSpace(getTemporaryDirectory);
    final identityCipher = Argon2IdentityKeyCipher();
    const recents = SharedPreferencesRecentTargetsRepository();
    // Only Android has a share target and home-screen widgets (§4.7).
    final android = Platform.isAndroid;
    final CollectionWidgetHost widgetHost = android
        ? MethodChannelCollectionWidgetHost()
        : const NoCollectionWidgetHost();
    return Dependencies(
      graph: graph,
      startup: AppStartup(
        graph: graph,
        initializer: resolveGraphInitializer(config, graph),
      ),
      profiles: ProfileRepository(graph: graph),
      scratch: scratch,
      identityCipher: identityCipher,
      backupImport: BackupImportRepository(
        graph: graph,
        eraser: DeviceEraser(graph: graph),
        cipher: identityCipher,
        scratch: scratch,
      ),
      backupSource: const FilePickerFileSourcePort(),
      collections: collections,
      collectionHeaders: CollectionHeadersMirror(collections),
      images: AttachmentImageCache(attachmentReadRepository: attachmentReads),
      attachments: attachments,
      attachmentReads: attachmentReads,
      imagePicker: ImagePickerAdapter(),
      collectionMedia: CollectionMediaRepository(graph: graph),
      cardSharer: SharePlusCardSharer(),
      cardEditTargets: CardEditTargetRepository(graph: graph),
      presentations: PresentRepository(graph: graph),
      presentProgress: SharedPreferencesPresentProgressStore(),
      presentScreen: PresentScreenHold(PlatformPresentScreen()),
      playback: playback,
      playbackState: AudioPlaybackMirror(playback),
      urls: UrlLauncherUrlOpener(),
      cardReader: CardReaderRepository(graph: graph),
      search: SearchRepository(graph: graph),
      syncStatus: syncStatus,
      syncStatusState: SyncStatusMirror(syncStatus),
      links: LinksRepository(
        graph: graph,
        ids: const UuidIdGenerator(),
        recentsRead: recents,
        recentsWrite: recents,
      ),
      incomingShares: IncomingShares(
        source: android
            ? ReceiveSharingIntentShareSource()
            : const NoIncomingShareSource(),
      ),
      collectionWidgets: CollectionWidgets(
        host: widgetHost,
        graph: graph,
        collections: collections,
      ),
      shareCapture: ShareCaptureRepository(
        graph: graph,
        ids: const UuidIdGenerator(),
        attachments: attachments,
      ),
      collectionWidgetTargets: CollectionWidgetTargetsRepository(graph: graph),
      collectionRouteArgs: InMemoryCollectionRouteArgsStore(),
      timelineChannel: TimelineChannelNotifier(),
    );
  }

  /// The store cell [startup] fills; read it only once [startup] is ready.
  final AppGraph graph;

  /// Brings [graph] up and picks the first page; the router waits on it.
  final AppStartup startup;

  /// This device's identity and nickname.
  final ProfileRepository profiles;

  /// The temp dirs exports and restores stage files in.
  final ScratchSpace scratch;

  /// Seals the keypair in a backup and opens it again (§5).
  final IdentityKeyCipher identityCipher;

  /// Reads a picked backup and restores it.
  final BackupImportRepository backupImport;

  /// The platform file picker, for backups.
  final FileSourcePort backupSource;

  /// Every collection's header (title, description, cover) and its writes.
  final CollectionsRepository collections;

  /// [collections] for the Timeline and Collection pages, not migrated yet.
  final CollectionHeadersMirror collectionHeaders;

  /// The decoded attachment images every page shares.
  final AttachmentImageCache images;

  /// Stores picked images, audio and files as attachments.
  final AttachmentWriteRepository attachments;

  /// Reads an attachment's bytes back.
  final AttachmentReadRepository attachmentReads;

  /// The platform image picker.
  final ImagePickerPort imagePicker;

  /// A collection's media cards (the Media overview and its summary row).
  final CollectionMediaRepository collectionMedia;

  /// The platform share sheet, for a card and its files.
  final CardSharer cardSharer;

  /// Reads a card Card Edit opens by id, until Card Edit reads its own
  /// (vc-arch 17).
  final CardEditTargetRepository cardEditTargets;

  /// What a presentation is planned from (§4.9).
  final PresentRepository presentations;

  /// Where each presentation was left, on this device.
  final PresentProgressStore presentProgress;

  /// The screen while presentations show: kept on, bars hidden.
  final PresentScreenHold presentScreen;

  /// The app's one audio player.
  final AudioPlayback playback;

  /// [playback] for the Collection page, not migrated yet.
  final AudioPlaybackMirror playbackState;

  /// Opens URLs in the platform browser.
  final UrlOpener urls;

  /// One card for the full-screen reader.
  final CardReaderRepository cardReader;

  /// Every live collection and card as searchable documents (§3.2).
  final SearchRepository search;

  /// Whether this device's changes are shared (§6.6).
  final SyncStatusRepository syncStatus;

  /// [syncStatus] for the Timeline page, not migrated yet.
  final SyncStatusMirror syncStatusState;

  /// Card links (§4.4): every link write and the link picker's reads.
  final LinksRepository links;

  /// Shares from other apps waiting to be handled (§4.7).
  final IncomingShares incomingShares;

  /// The home-screen collection widgets: their taps and their tiles.
  final CollectionWidgets collectionWidgets;

  /// What share capture reads and writes.
  final ShareCaptureRepository shareCapture;

  /// The collections a home-screen widget can be bound to.
  final CollectionWidgetTargetsRepository collectionWidgetTargets;

  /// The Collection page's carrier, until it migrates (vc-arch 18).
  final InMemoryCollectionRouteArgsStore collectionRouteArgs;

  /// The Timeline's input channel, until it migrates (vc-arch 15).
  final TimelineChannelNotifier timelineChannel;
}
