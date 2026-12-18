import 'dart:typed_data';

/// A file of a [ShareableCard]: the decoded [bytes], the [mime] the blob store
/// recorded, and the [fileName] the share sheet should present.
class ShareableImage {
  const ShareableImage({
    required this.bytes,
    required this.mime,
    required this.fileName,
  });

  /// Build the share file from [baseName] (e.g. `2026-06-16-knit`), deriving the
  /// extension from [mime] so the saved/shared photo keeps a sensible name.
  factory ShareableImage.named({
    required Uint8List bytes,
    required String mime,
    required String baseName,
  }) => ShareableImage(
    bytes: bytes,
    mime: mime,
    fileName: '$baseName.${_extensionFor(mime)}',
  );

  final Uint8List bytes;
  final String mime;
  final String fileName;

  static String _extensionFor(String mime) => switch (mime) {
    'image/png' => 'png',
    'image/gif' => 'gif',
    'image/webp' => 'webp',
    'image/heic' => 'heic',
    'image/heif' => 'heif',
    _ => 'jpg',
  };
}
