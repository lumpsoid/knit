/// Which attachment bytes go into a zip as they are (stored, method 0)
/// rather than deflated: media and containers that are compressed already,
/// where deflate costs seconds and saves almost nothing.
abstract final class ArchiveCompression {
  /// Exact, lowercase mimes that are stored uncompressed.
  static const Set<String> _storedMimes = {
    'image/jpeg',
    'image/png',
    'image/webp',
    'image/heic',
    'image/heif',
    'image/gif',
    'image/avif',
    'application/zip',
    'application/x-zip-compressed',
    'application/epub+zip',
    'application/java-archive',
    'application/vnd.android.package-archive',
    'application/gzip',
    'application/x-gzip',
    'application/x-7z-compressed',
    'application/x-rar-compressed',
    'application/vnd.rar',
    'application/x-bzip2',
    'application/x-xz',
    'application/zstd',
  };

  /// Lowercase prefixes whose every mime is stored uncompressed.
  static const List<String> _storedPrefixes = [
    'audio/',
    'video/',
    'application/vnd.openxmlformats-officedocument.',
    'application/vnd.oasis.opendocument.',
  ];

  /// Whether an entry of [mime] is stored uncompressed. Null or unknown
  /// mimes are deflated. Case and parameters (`; q=1`) are ignored.
  static bool stores(String? mime) {
    if (mime == null) return false;
    final bare = mime.split(';').first.trim().toLowerCase();
    return _storedMimes.contains(bare) || _storedPrefixes.any(bare.startsWith);
  }
}
