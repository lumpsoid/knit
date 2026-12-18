import 'package:knit/app/app_config.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/app/composition.dart';
import 'package:knit/app/startup/app_startup.dart';
import 'package:knit/core/attachments/domain/attachment_write_repository.dart';
import 'package:knit/core/attachments/domain/image_picker_port.dart';
import 'package:knit/core/attachments/infra/image_picker_adapter.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_read_repository.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_write_repository.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/core/recents/infra/infra.dart';
import 'package:knit/features/card_reader/card_reader_repository.dart';
import 'package:knit/features/collection_media/domain/collection_media_read_repository.dart';
import 'package:knit/features/collection_media/infra/sync_store_collection_media_read_repository.dart';
import 'package:knit/features/profile/profile_repository.dart';
import 'package:knit/shared/audio_playback/audio_playback.dart';
import 'package:knit/shared/audio_playback/audio_playback_mirror.dart';
import 'package:knit/shared/audio_playback/audioplayers_audio_player.dart';
import 'package:knit/shared/collections/collection_headers_mirror.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/shared/links/links_repository.dart';
import 'package:knit/shared/sync_status/sync_status_mirror.dart';
import 'package:knit/shared/sync_status/sync_status_repository.dart';
import 'package:knit/shared/url_opener/url_launcher_url_opener.dart';
import 'package:knit/shared/url_opener/url_opener.dart';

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
    required this.collections,
    required this.collectionHeaders,
    required this.images,
    required this.attachments,
    required this.imagePicker,
    required this.collectionMedia,
    required this.playback,
    required this.playbackState,
    required this.urls,
    required this.cardReader,
    required this.syncStatus,
    required this.syncStatusState,
    required this.links,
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
    const recents = SharedPreferencesRecentTargetsRepository();
    return Dependencies(
      graph: graph,
      startup: AppStartup(
        graph: graph,
        initializer: resolveGraphInitializer(config, graph),
      ),
      profiles: ProfileRepository(graph: graph),
      collections: collections,
      collectionHeaders: CollectionHeadersMirror(collections),
      images: AttachmentImageCache(attachmentReadRepository: attachmentReads),
      attachments: attachments,
      imagePicker: ImagePickerAdapter(),
      collectionMedia: SyncStoreCollectionMediaReadRepository(graph: graph),
      playback: playback,
      playbackState: AudioPlaybackMirror(playback),
      urls: UrlLauncherUrlOpener(),
      cardReader: CardReaderRepository(graph: graph),
      syncStatus: syncStatus,
      syncStatusState: SyncStatusMirror(syncStatus),
      links: LinksRepository(
        graph: graph,
        ids: const UuidIdGenerator(),
        recentsRead: recents,
        recentsWrite: recents,
      ),
    );
  }

  /// The store cell [startup] fills; read it only once [startup] is ready.
  final AppGraph graph;

  /// Brings [graph] up and picks the first page; the router waits on it.
  final AppStartup startup;

  /// This device's identity and nickname.
  final ProfileRepository profiles;

  /// Every collection's header (title, description, cover) and its writes.
  final CollectionsRepository collections;

  /// [collections] for the Timeline and Collection pages, not migrated yet.
  final CollectionHeadersMirror collectionHeaders;

  /// The decoded attachment images every page shares.
  final AttachmentImageCache images;

  /// Stores picked images, audio and files as attachments.
  final AttachmentWriteRepository attachments;

  /// The platform image picker.
  final ImagePickerPort imagePicker;

  /// A collection's media cards (the Media overview and its summary row).
  final CollectionMediaReadRepository collectionMedia;

  /// The app's one audio player.
  final AudioPlayback playback;

  /// [playback] for the Collection, Media and Present pages, not migrated yet.
  final AudioPlaybackMirror playbackState;

  /// Opens URLs in the platform browser.
  final UrlOpener urls;

  /// One card for the full-screen reader.
  final CardReaderRepository cardReader;

  /// Whether this device's changes are shared (§6.6).
  final SyncStatusRepository syncStatus;

  /// [syncStatus] for the Timeline page, not migrated yet.
  final SyncStatusMirror syncStatusState;

  /// Card links (§4.4): every link write and the link picker's reads.
  final LinksRepository links;
}
