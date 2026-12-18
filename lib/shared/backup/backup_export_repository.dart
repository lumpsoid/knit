import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:logging/logging.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/files/domain/domain.dart';
import 'package:knit/core/files/infra/infra.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/backup/backup_archive_codec.dart';
import 'package:knit/shared/backup/backup_failure.dart';
import 'package:knit/shared/backup/identity_key_cipher.dart';
import 'package:knit/shared/backup/models/backup_manifest.dart';
import 'package:knit/shared/backup/models/sealed_identity.dart';
import 'package:knit/sync/sync.dart';

/// Builds a backup bundle of everything on this device, over the graph's
/// [SyncStore] + blob store.
///
/// The bundle is the **signed `change_log`** (the durable truth, §8.9) — each op
/// serialized verbatim via [PersistedOp.toDb] so the canonical signed `payload`
/// survives byte-for-byte (no re-canonicalization) — plus the content-addressed
/// attachment **bytes** pulled from the blob store by `content_hash`. A missing
/// blob is skipped, not fatal: the metadata op still ships, and import surfaces
/// the gap. The keypair rides along, its secret sealed under the user's
/// passphrase by the [IdentityKeyCipher] (§5), so the bundle restores *you* as
/// well as your data.
///
/// The zip is written to the [ScratchSpace] on a background isolate, each blob
/// streamed from its file, so the export never holds the media in memory.
final class BackupExportRepository {
  BackupExportRepository({
    required AppGraph graph,
    required IdentityKeyCipher cipher,
    ScratchSpace? scratch,
    BackupArchiveCodec codec = const BackupArchiveCodec(),
    DateTime Function() now = DateTime.now,
    Logger? logger,
  }) : _graph = graph,
       _cipher = cipher,
       _scratch = scratch ?? DirectoryScratchSpace.systemTemp(),
       _codec = codec,
       _now = now,
       _log = logger ?? Logger('knit.backup');

  final AppGraph _graph;
  final IdentityKeyCipher _cipher;
  final ScratchSpace _scratch;
  final BackupArchiveCodec _codec;
  final DateTime Function() _now;
  final Logger _log;

  /// Writes the bundle, its keypair sealed under [passphrase], to a `.zip`
  /// named `knit-backup-<author8>-<ms>.zip` in the scratch space. Never throws.
  Future<Result<OutgoingFile, BackupFailure>> exportAll(
    String passphrase,
  ) async {
    final Keypair keypair;
    try {
      keypair = await _graph.store.exportKeypair();
    } catch (e, st) {
      _log.severe('Reading the keypair failed', e, st);
      return const Err(BackupFailure.storage);
    }
    switch (await _cipher.seal(keypair, passphrase)) {
      case Ok(value: final identity):
        return _write(keypair.publicKeyHex, identity);
      case Err(:final failure):
        return Err(failure);
    }
  }

  Future<Result<OutgoingFile, BackupFailure>> _write(
    String author,
    SealedIdentity identity,
  ) async {
    try {
      final store = _graph.store;

      final ops = await store.changeLog.readOrdered();
      final opLines = ops
          .map((op) => jsonEncode(op.toDb()))
          .toList(growable: false);

      // A soft-deleted attachment's blob is not shipped: replay never checks
      // blob presence, so restore does not need it.
      final blobs = <LogArchiveBlob>[];
      final seen = <String>{};
      for (final attachment in await store.readAll(EntityType.attachment)) {
        final hash =
            attachment.content[AttachmentSchema.colContentHash] as String?;
        if (attachment.deleted || hash == null || hash.isEmpty) continue;
        if (!seen.add(hash)) continue;
        final path = await _graph.blobStore.pathOf(hash);
        if (path == null) continue;
        blobs.add(
          LogArchiveBlob(
            hash: hash,
            path: path,
            stored: ArchiveCompression.stores(
              attachment.content[AttachmentSchema.colMime] as String?,
            ),
          ),
        );
      }

      final stampMs = _now().millisecondsSinceEpoch;
      final manifest = BackupManifest(
        createdAtMs: stampMs,
        author: author,
        opCount: opLines.length,
        blobCount: blobs.length,
      );

      final shortAuthor = author.length >= 8 ? author.substring(0, 8) : author;
      final fileName = 'knit-backup-$shortAuthor-$stampMs.zip';
      final dir = await _scratch.fresh('backup-export');
      final zipPath = '$dir/$fileName';
      await _writeBackup(_codec, zipPath, manifest, opLines, blobs, identity);
      return Ok(
        OutgoingFile(
          path: zipPath,
          fileName: fileName,
          mimeType: 'application/zip',
          extension: 'zip',
        ),
      );
    } catch (e, st) {
      _log.severe('Writing the backup failed', e, st);
      return const Err(BackupFailure.storage);
    }
  }

  /// Deletes [file], made by an earlier export, once it has been handed on.
  /// Best effort: a file left behind is swept with the scratch space.
  Future<void> discard(OutgoingFile file) async {
    try {
      await File(file.path).delete();
    } on FileSystemException {
      // Left in the scratch space; the next sweep clears it.
    }
  }
}

/// Writes the bundle on a background isolate. Top-level, so the closure
/// captures only these parameters, never the repository, graph or store.
Future<void> _writeBackup(
  BackupArchiveCodec codec,
  String zipPath,
  BackupManifest manifest,
  List<String> opLines,
  List<LogArchiveBlob> blobs,
  SealedIdentity identity,
) => Isolate.run(
  () => codec.write(
    zipPath,
    manifest: manifest,
    opLines: opLines,
    blobs: blobs,
    identity: identity,
  ),
);
