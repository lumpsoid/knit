import 'dart:typed_data';

import 'package:knit/core/attachments/domain/picked_image.dart';

/// How much of the device's photo library the app may read (§4.2).
enum GalleryAccess {
  /// Every photo.
  full,

  /// Only the photos the user allowed (Android 14+, iOS); "Manage" changes
  /// which.
  limited,

  /// The user said no; the system picker still works.
  denied,

  /// No photo library on this platform (desktop).
  unsupported;

  /// Whether the inline grid can list photos.
  bool get canList => this == full || this == limited;
}

/// One photo in the device's library, by its library id.
class GalleryPhoto {
  const GalleryPhoto(this.id);

  final String id;
}

/// Narrow port over the device's photo library, for the attach sheet's inline
/// grid (§4.2): ask for access, list recent photos newest first, a thumbnail
/// per photo, and a photo's original bytes once it is picked. Kept abstract so
/// the composer depends on the intent, not on `package:photo_manager`.
abstract class GalleryPort {
  /// Ask for access (a system dialog the first time) and report what was
  /// granted.
  Future<GalleryAccess> requestAccess();

  /// Up to [count] photos from [start], newest first.
  Future<List<GalleryPhoto>> recent({required int start, required int count});

  /// A square-ish JPEG thumbnail of about [size] pixels; null when the photo
  /// is gone.
  Future<Uint8List?> thumbnail(String id, {int size = 256});

  /// The photo's original bytes; null when it is gone.
  Future<PickedImage?> load(String id);

  /// Let the user change which photos limited access covers.
  Future<void> manageLimitedAccess();

  /// The app's system settings, where a denied access can be granted.
  Future<void> openSettings();
}
