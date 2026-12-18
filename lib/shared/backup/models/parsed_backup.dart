import 'package:knit/shared/backup/models/backup_bundle.dart';
import 'package:knit/shared/backup/models/backup_manifest.dart';
import 'package:knit/shared/backup/models/sealed_identity.dart';

/// The decoded contents of a bundle file, ready to replay/rehydrate.
final class ParsedBackup {
  const ParsedBackup({
    required this.manifest,
    required this.opLines,
    required this.blobs,
    this.identity,
    this.mismatchedBlobs = const {},
  });

  final BackupManifest manifest;
  final List<String> opLines;

  /// `content_hash` -> the staged file holding its bytes.
  final Map<String, String> blobs;

  /// The sealed keypair; null in a v1 bundle.
  final SealedIdentity? identity;

  /// Hashes in [blobs] whose bytes do not hash to their name.
  final Set<String> mismatchedBlobs;

  BackupBundle toBundle() => BackupBundle(
    author: manifest.author,
    createdAtMs: manifest.createdAtMs,
    identity: identity,
    opLines: opLines,
    blobs: blobs,
    mismatchedBlobs: mismatchedBlobs,
  );
}
