import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:result_dart/result_dart.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/app/device_eraser.dart';
import 'package:knit/core/files/domain/domain.dart';
import 'package:knit/core/files/infra/infra.dart';
import 'package:knit/features/backup/domain/backup_failure.dart';
import 'package:knit/features/backup/domain/backup_import_repository.dart';
import 'package:knit/features/backup/domain/backup_models.dart';
import 'package:knit/features/backup/domain/identity_key_cipher.dart';
import 'package:knit/features/backup/domain/restore_policy.dart';
import 'package:knit/features/backup/infra/backup_archive_codec.dart';
import 'package:knit/sync/sync.dart';

/// [BackupImportRepository] over the graph's [SyncStore] + blob store.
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
class SyncStoreBackupImportRepository implements BackupImportRepository {
  SyncStoreBackupImportRepository({
    required AppGraph graph,
    required IdentityKeyCipher cipher,
    BackupArchiveCodec codec = const BackupArchiveCodec(),
    RestorePolicy policy = const RestorePolicy(),
    DateTime Function() now = DateTime.now,
    ScratchSpace? scratch,
  }) : _graph = graph,
       _eraser = DeviceEraser(graph: graph),
       _cipher = cipher,
       _codec = codec,
       _policy = policy,
       _now = now,
       _scratch = scratch ?? DirectoryScratchSpace.systemTemp();

  final AppGraph _graph;
  final DeviceEraser _eraser;
  final IdentityKeyCipher _cipher;
  final BackupArchiveCodec _codec;
  final RestorePolicy _policy;
  final DateTime Function() _now;
  final ScratchSpace _scratch;

  /// The staging dir of the last plan that succeeded, until it is merged,
  /// replayed or discarded.
  String? _staged;

  @override
  Future<Result<RestorePlan, BackupFailure>> plan(String path) async {
    String? dir;
    final BackupBundle bundle;
    try {
      dir = await _scratch.fresh('backup-import');
      bundle = (await _readBackup(_codec, path, dir)).toBundle();
    } on FormatException catch (e, st) {
      await _dropStaged(dir);
      return Failure(BackupCorruptArchiveFailure(e, st));
    } catch (e, st) {
      await _dropStaged(dir);
      return Failure(BackupImportFailure(e, st));
    }
    try {
      final store = _graph.store;
      final deviceAuthor = await store.hasIdentity()
          ? await store.authorPubkey()
          : null;
      _staged = dir;
      return Ok(
        RestorePlan(
          bundle: bundle,
          kind: _policy.decide(deviceAuthor: deviceAuthor, bundle: bundle),
        ),
      );
    } catch (e, st) {
      await _dropStaged(dir);
      return Failure(BackupImportFailure(e, st));
    }
  }

  @override
  Future<Result<ImportSummary, BackupFailure>> merge(
    BackupBundle bundle,
  ) async {
    try {
      return Ok(await _replay(bundle));
    } catch (e, st) {
      return Failure(BackupImportFailure(e, st));
    }
  }

  @override
  Future<Result<ImportSummary, BackupFailure>> replaceDevice(
    BackupBundle bundle,
    String passphrase,
  ) async {
    final sealed = bundle.identity;
    if (sealed == null) {
      return Failure(
        BackupMissingIdentityFailure('bundle ${bundle.author} has no keypair'),
      );
    }
    final opened = await _cipher.open(sealed, passphrase);
    final Keypair keypair;
    switch (opened) {
      case Ok(:final value):
        keypair = value;
      case Failure(:final error):
        return Failure(error);
    }

    try {
      await _eraser.resetDevice();
      await _graph.store.adoptIdentity(keypair);
      return Ok(await _replay(bundle));
    } catch (e, st) {
      return Failure(BackupImportFailure(e, st));
    }
  }

  Future<ImportSummary> _replay(BackupBundle bundle) async {
    try {
      // Blobs first so an attachment op's bytes are present once it applies.
      var blobsRestored = 0;
      var blobsMismatched = 0;
      for (final entry in bundle.blobs.entries) {
        if (bundle.mismatchedBlobs.contains(entry.key)) {
          blobsMismatched++;
          await _discard(entry.value);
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
    } finally {
      await discard();
    }
  }

  @override
  Future<void> discard() async {
    final dir = _staged;
    _staged = null;
    await _dropStaged(dir);
  }

  /// Drops a staged file the replay will not use. Best effort: the next import
  /// clears the scratch space anyway.
  static Future<void> _discard(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // Left in the scratch space; the next import clears it.
    }
  }

  /// Deletes the staging directory of a bundle that failed to plan, so its
  /// blobs do not linger until the next import. Best effort.
  static Future<void> _dropStaged(String? dir) async {
    if (dir == null) return;
    try {
      await Directory(dir).delete(recursive: true);
    } on FileSystemException {
      // Left in the scratch space; the next import clears it.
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
