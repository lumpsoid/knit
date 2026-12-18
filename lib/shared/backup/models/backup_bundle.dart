import 'package:knit/shared/backup/models/sealed_identity.dart';

/// A decoded backup bundle, ready to restore. [identity] is null for a bundle
/// made before backups carried the keypair (format v1).
final class BackupBundle {
  const BackupBundle({
    required this.author,
    required this.createdAtMs,
    required this.identity,
    required this.opLines,
    required this.blobs,
    this.mismatchedBlobs = const {},
  });

  /// The public key of the device that made the bundle.
  final String author;
  final int createdAtMs;
  final SealedIdentity? identity;

  /// One signed `change_log` row per line, verbatim.
  final List<String> opLines;

  /// `content_hash` -> a staged file holding the blob's bytes.
  final Map<String, String> blobs;

  /// Hashes in [blobs] whose staged bytes do not match their name.
  final Set<String> mismatchedBlobs;
}
