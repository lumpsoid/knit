import 'dart:typed_data';

import 'package:knit/core/attachments/domain/gallery_port.dart';
import 'package:knit/core/attachments/domain/picked_image.dart';

/// [GalleryPort] for a platform without a photo library (desktop): the attach
/// sheet's Gallery falls back to Camera and the system picker.
class NoGallery implements GalleryPort {
  const NoGallery();

  @override
  Future<GalleryAccess> requestAccess() async => GalleryAccess.unsupported;

  @override
  Future<List<GalleryPhoto>> recent({
    required int start,
    required int count,
  }) async => const [];

  @override
  Future<Uint8List?> thumbnail(String id, {int size = 256}) async => null;

  @override
  Future<PickedImage?> load(String id) async => null;

  @override
  Future<void> manageLimitedAccess() async {}

  @override
  Future<void> openSettings() async {}
}
