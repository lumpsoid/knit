import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:logging/logging.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/app/device_eraser.dart';
import 'package:knit/core/files/domain/domain.dart';
import 'package:knit/core/files/infra/infra.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/backup/backup_archive_codec.dart';
import 'package:knit/shared/backup/backup_failure.dart';
import 'package:knit/shared/backup/identity_key_cipher.dart';
import 'package:knit/shared/backup/models/backup_bundle.dart';
import 'package:knit/shared/backup/models/import_summary.dart';
import 'package:knit/shared/backup/models/parsed_backup.dart';
import 'package:knit/shared/backup/models/staged_backup.dart';
import 'package:knit/sync/sync.dart';

/// Restores a backup bundle into the graph's [SyncStore] + blob store.
///
/// Restore = **replay**: each signed op runs back through
/// [SyncStore.applyRemote], which dedups by `op_id`, **re-verifies the signature
/// over the payload bytes**, skew-guards, and merges in one transaction (§8.5) —
/// so a restore inherits the full integrity chain and is order-independent
/// (§8.9). Blobs are content-addressed: each is re-hashed and only written when
/// the bytes match their `content_hash` (tamper/corruption check).
///
/// A bundle from another identity replaces the device: the keypair is unsealed
/// first (a wrong passphrase stops here, nothing erased), then the device is
/// erased, the keypair adopted, and the ops replayed.
///
/// Note (§6.6): `applyRemote` records every op as `origin: remote, acked: true`,
/// so after restoring your own backup the pending-sync count reads zero — correct
/// for a restore (typically onto a fresh device).
///
/// The zip is read on a background isolate, each blob staged as a file in the
/// [ScratchSpace], so a restore never holds the media in memory. The replay
/// moves each staged file into the blob store.
final class BackupImportRepository {
  BackupImportRepository({
    required AppGraph graph,
    required DeviceEraser eraser,
    required IdentityKeyCipher cipher,
    ScratchSpace? scratch,
    BackupArchiveCodec codec = const BackupArchiveCodec(),
    DateTime Function() now = DateTime.now,
    Logger? logger,
  }) : _graph = graph,
       _eraser = eraser,
       _cipher = cipher,
       _scratch = scratch ?? DirectoryScratchSpace.systemTemp(),
       _codec = codec,
       _now = now,
       _log = logger ?? Logger('knit.backup');

  final AppGraph _graph;
  final DeviceEraser _eraser;
  final IdentityKeyCipher _cipher;
  final ScratchSpace _scratch;
  final BackupArchiveCodec _codec;
  final DateTime Function() _now;
  final Logger _log;

  /// Reads the bundle at [path] (a picked backup file) and stages its blobs,
  /// with this device's identity alongside so the [StagedBackup] knows how it
  /// restores. On failure nothing stays staged. Never throws.
  Future<Result<StagedBackup, BackupFailure>> stage(String path) async {
    String? dir;
    try {
      dir = await _scratch.fresh('backup-import');
      final bundle = (await _readBackup(_codec, path, dir)).toBundle();
      final store = _graph.store;
      final deviceAuthor = await store.hasIdentity()
          ? await store.authorPubkey()
          : null;
      return Ok(
        StagedBackup(
          bundle: bundle,
          deviceAuthor: deviceAuthor,
          directory: dir,
        ),
      );
    } on FormatException catch (e) {
      _log.info('Not a Knit backup: $path', e);
      await _dropDirectory(dir);
      return const Err(BackupFailure.corrupt);
    } catch (e, st) {
      _log.severe('Reading the backup failed', e, st);
      await _dropDirectory(dir);
      return const Err(BackupFailure.storage);
    }
  }

  /// Replays [staged] onto the current identity (`RestoreKind.merge`), then
  /// drops its staged files. Never throws.
  Future<Result<ImportSummary, BackupFailure>> merge(
    StagedBackup staged,
  ) async {
    try {
      return Ok(await _replay(staged.bundle));
    } catch (e, st) {
      _log.severe('Merging the backup failed', e, st);
      return const Err(BackupFailure.storage);
    } finally {
      await discard(staged);
    }
  }

  /// Unseals [staged]'s keypair with [passphrase], erases this device, adopts
  /// the keypair, then replays the bundle (`RestoreKind.replaceDevice`).
  /// A wrong passphrase or a missing keypair fails before anything is erased
  /// and keeps the staged files for a retry; any other outcome drops them.
  /// Never throws.
  Future<Result<ImportSummary, BackupFailure>> replaceDevice(
    StagedBackup staged,
    String passphrase,
  ) async {
    final sealed = staged.bundle.identity;
    if (sealed == null) return const Err(BackupFailure.missingIdentity);
    final Keypair keypair;
    switch (await _cipher.open(sealed, passphrase)) {
      case Ok(:final value):
        keypair = value;
      case Err(failure: BackupFailure.wrongPassphrase):
        return const Err(BackupFailure.wrongPassphrase);
      case Err(:final failure):
        await discard(staged);
        return Err(failure);
    }

    try {
      await _eraser.resetDevice();
      await _graph.store.adoptIdentity(keypair);
      return Ok(await _replay(staged.bundle));
    } catch (e, st) {
      _log.severe('Replacing the device failed', e, st);
      return const Err(BackupFailure.storage);
    } finally {
      await discard(staged);
    }
  }

  /// Deletes [staged]'s files when it is dropped without being restored.
  /// A restore already deletes them; then this does nothing. Best effort.
  Future<void> discard(StagedBackup staged) => _dropDirectory(staged.directory);

  Future<ImportSummary> _replay(BackupBundle bundle) async {
    // Blobs first so an attachment op's bytes are present once it applies.
    // A mismatched blob stays in the staging dir, which goes with it.
    var blobsRestored = 0;
    var blobsMismatched = 0;
    for (final entry in bundle.blobs.entries) {
      if (bundle.mismatchedBlobs.contains(entry.key)) {
        blobsMismatched++;
        continue;
      }
      await _graph.blobStore.putFile(entry.key, entry.value);
      blobsRestored++;
    }

    var opsApplied = 0;
    var opsDeduped = 0;
    var opsQuarantined = 0;
    for (final line in bundle.opLines) {
      final op = PersistedOp.fromDb(jsonDecode(line) as Map<String, Object?>);
      final outcome = await _graph.store.applyRemote(
        op,
        _now().millisecondsSinceEpoch,
      );
      switch (outcome) {
        case ApplyOutcome.applied:
          opsApplied++;
        case ApplyOutcome.deduped:
          opsDeduped++;
        case ApplyOutcome.quarantinedBadSig:
        case ApplyOutcome.quarantinedSkew:
          opsQuarantined++;
      }
    }

    return ImportSummary(
      opsApplied: opsApplied,
      opsDeduped: opsDeduped,
      opsQuarantined: opsQuarantined,
      blobsRestored: blobsRestored,
      blobsMismatched: blobsMismatched,
    );
  }

  /// Deletes a staging directory. Best effort: the scratch space is swept at
  /// the next start anyway.
  static Future<void> _dropDirectory(String? dir) async {
    if (dir == null) return;
    try {
      await Directory(dir).delete(recursive: true);
    } on FileSystemException {
      // Already gone, or left for the sweep.
    }
  }
}

/// Reads the bundle at [path] on a background isolate, its blobs staged in
/// [blobDir]. Top-level, so the closure captures only these parameters, never
/// the repository or graph.
Future<ParsedBackup> _readBackup(
  BackupArchiveCodec codec,
  String path,
  String blobDir,
) => Isolate.run(() => codec.read(path, blobDir: blobDir));
