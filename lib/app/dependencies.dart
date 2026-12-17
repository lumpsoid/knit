import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/domain/attachment_write_repository.dart';
import 'package:knit/core/attachments/domain/image_picker_port.dart';
import 'package:knit/core/attachments/infra/image_picker_adapter.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_read_repository.dart';
import 'package:knit/core/attachments/infra/sync_store_attachment_write_repository.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/core/ids/uuid_id_generator.dart';
import 'package:knit/features/collection_media/domain/collection_media_read_repository.dart';
import 'package:knit/features/collection_media/infra/sync_store_collection_media_read_repository.dart';
import 'package:knit/features/profile/profile_repository.dart';
import 'package:knit/shared/collections/collection_headers_mirror.dart';
import 'package:knit/shared/collections/collections_repository.dart';

/// Every app-scope shared module, built once in `main` and handed to the
/// router, which passes each page what it needs. Tests build it with fakes
/// behind the real modules.
///
/// Holds what migrated features use, and what `main` shares between them and
/// the features still wired through their static scopes.
final class Dependencies {
  Dependencies({
    required this.graph,
    required this.profiles,
    required this.collections,
    required this.collectionHeaders,
    required this.images,
    required this.attachments,
    required this.imagePicker,
    required this.collectionMedia,
  });

  /// The production graph. Which store backs it (in-memory or sqflite) is the
  /// `AppConfig`'s choice, made when App Launch initializes [graph].
  factory Dependencies.production() {
    final graph = AppGraph();
    final attachments = SyncStoreAttachmentWriteRepository(
      graph: graph,
      ids: const UuidIdGenerator(),
    );
    final collections = CollectionsRepository(
      graph: graph,
      attachments: attachments,
    );
    return Dependencies(
      graph: graph,
      profiles: ProfileRepository(graph: graph),
      collections: collections,
      collectionHeaders: CollectionHeadersMirror(collections),
      images: AttachmentImageCache(
        attachmentReadRepository: SyncStoreAttachmentReadRepository(
          graph: graph,
        ),
      ),
      attachments: attachments,
      imagePicker: ImagePickerAdapter(),
      collectionMedia: SyncStoreCollectionMediaReadRepository(graph: graph),
    );
  }

  /// The store cell App Launch fills; read it only after launch completes.
  final AppGraph graph;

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
}
