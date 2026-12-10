import 'dart:typed_data';

import 'package:knit/core/attachments/domain/gallery_port.dart';
import 'package:knit/core/attachments/domain/mime_types.dart';
import 'package:knit/core/attachments/domain/picked_image.dart';
import 'package:photo_manager/photo_manager.dart';

/// [GalleryPort] over `package:photo_manager` (Android, iOS). Images only.
///
/// Access asks for media location too: without it Android strips the GPS
/// tags from what it hands over, and a photo keeps its metadata unless the
/// user turned that off (§4.2 Optimize size).
class PhotoManagerGallery implements GalleryPort {
  const PhotoManagerGallery();

  static const PermissionRequestOption _permission = PermissionRequestOption(
    androidPermission: AndroidPermission(
      type: RequestType.image,
      mediaLocation: true,
    ),
  );

  @override
  Future<GalleryAccess> requestAccess() async {
    final state = await PhotoManager.requestPermissionExtend(
      requestOption: _permission,
    );
    return switch (state) {
      PermissionState.authorized => GalleryAccess.full,
      PermissionState.limited => GalleryAccess.limited,
      PermissionState.notDetermined ||
      PermissionState.restricted ||
      PermissionState.denied => GalleryAccess.denied,
    };
  }

  @override
  Future<List<GalleryPhoto>> recent({
    required int start,
    required int count,
  }) async {
    if (count <= 0) return const [];
    final assets = await PhotoManager.getAssetListRange(
      start: start,
      end: start + count,
      type: RequestType.image,
    );
    return [for (final a in assets) GalleryPhoto(a.id)];
  }

  @override
  Future<Uint8List?> thumbnail(String id, {int size = 256}) async {
    final asset = await AssetEntity.fromId(id);
    return asset?.thumbnailDataWithSize(ThumbnailSize.square(size));
  }

  @override
  Future<PickedImage?> load(String id) async {
    final asset = await AssetEntity.fromId(id);
    if (asset == null) return null;
    final file = await asset.originFile;
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final mime =
        asset.mimeType ??
        await asset.mimeTypeAsync ??
        MimeTypes.forFileName(await asset.titleAsync);
    return PickedImage(bytes: bytes, mime: mime);
  }

  @override
  Future<void> manageLimitedAccess() =>
      PhotoManager.presentLimited(type: RequestType.image);

  @override
  Future<void> openSettings() => PhotoManager.openSetting();

  /// Drop the copies the library made of picked originals (Android caches
  /// them for scoped storage). Call at app start.
  static Future<void> sweepCache() => PhotoManager.clearFileCache();
}
