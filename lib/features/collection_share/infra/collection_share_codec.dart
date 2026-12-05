import 'dart:convert';

import 'package:knit/core/files/infra/log_archive.dart';
import 'package:knit/features/collection_share/domain/collection_share_models.dart';
import 'package:knit/sync/sync.dart';

/// Thrown by [CollectionShareCodec.read] for a file made by a newer Knit.
class NewerShareVersionException implements Exception {
  const NewerShareVersionException(this.version);

  final int version;

  @override
  String toString() => 'NewerShareVersionException(version $version)';
}

/// Zip (de)serialization of the `.knitc` share file, over the shared
/// [LogArchive] layout (the backup bundle's shape, its own format tag). It
/// reads and writes files, so it runs on a background isolate.
class CollectionShareCodec {
  const CollectionShareCodec();

  /// Stream the share to [zipPath], blobs from their files (see
  /// [LogArchive.write]).
  void write(
    String zipPath, {
    required CollectionShareManifest manifest,
    required List<PersistedOp> ops,
    required List<LogArchiveBlob> blobs,
  }) => LogArchive.write(
    zipPath,
    manifest: manifest.toJson(),
    opLines: [for (final op in ops) jsonEncode(op.toDb())],
    blobs: blobs,
  );

  /// Read the share file at [zipPath], its blobs staged as files in [blobDir]
  /// (see [LogArchive.read]). Throws [NewerShareVersionException] for a newer
  /// version and [FormatException] when the file is not a Knit collection
  /// file or an op line does not parse.
  Future<CollectionShareBundle> read(
    String zipPath, {
    required String blobDir,
  }) async {
    final contents = await LogArchive.read(zipPath, blobDir: blobDir);
    final manifest = CollectionShareManifest.fromJson(contents.manifest);
    if (manifest.format != kCollectionShareFormat) {
      throw FormatException('not a Knit collection: "${manifest.format}"');
    }
    if (manifest.version > kCollectionShareVersion) {
      throw NewerShareVersionException(manifest.version);
    }
    final ops = <PersistedOp>[];
    for (final line in contents.opLines) {
      try {
        final op = PersistedOp.fromDb(jsonDecode(line) as Map<String, Object?>);
        op.toSnapshot(); // the payload must parse too
        ops.add(op);
      } on Object {
        throw const FormatException('unreadable op line');
      }
    }
    return CollectionShareBundle(
      manifest: manifest,
      ops: ops,
      blobs: contents.blobs,
      mismatchedBlobs: contents.mismatchedBlobs,
    );
  }
}
