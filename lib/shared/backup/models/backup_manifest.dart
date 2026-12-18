/// The backup bundle's format name, written to and checked in the manifest.
const String kBackupFormat = 'knit-backup';

/// The newest bundle version this build writes and reads.
const int kBackupVersion = 2;

/// The bundle header. Self-describing so a future reader can refuse an
/// incompatible bundle instead of mis-parsing it.
final class BackupManifest {
  const BackupManifest({
    required this.createdAtMs,
    required this.author,
    required this.opCount,
    required this.blobCount,
    this.format = kBackupFormat,
    this.version = kBackupVersion,
  });

  factory BackupManifest.fromJson(Map<String, Object?> json) => BackupManifest(
    format: json['format'] as String? ?? '',
    version: (json['version'] as num?)?.toInt() ?? 0,
    createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
    author: json['author'] as String? ?? '',
    opCount: (json['opCount'] as num?)?.toInt() ?? 0,
    blobCount: (json['blobCount'] as num?)?.toInt() ?? 0,
  );

  final String format;
  final int version;
  final int createdAtMs;
  final String author;
  final int opCount;
  final int blobCount;

  Map<String, Object?> toJson() => {
    'format': format,
    'version': version,
    'createdAtMs': createdAtMs,
    'author': author,
    'opCount': opCount,
    'blobCount': blobCount,
  };
}
