import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:knit/app/app_graph.dart';
import 'package:knit/core/files/domain/domain.dart';
import 'package:knit/core/files/infra/infra.dart';
import 'package:knit/features/collection_share/domain/collection_share_failure.dart';
import 'package:knit/features/collection_share/domain/collection_share_import_policy.dart';
import 'package:knit/features/collection_share/domain/collection_share_import_repository.dart';
import 'package:knit/features/collection_share/domain/collection_share_models.dart';
import 'package:knit/features/collection_share/infra/collection_share_codec.dart';
import 'package:knit/sync/sync.dart';
import 'package:result_dart/result_dart.dart';

/// [CollectionShareImportRepository] over the graph's [SyncStore] and blob
/// store. Every op goes through [SyncStore.applyRemote] (dedup → verify →
/// skew → one-txn merge), recorded `remote/acked`, so the sync indicator
/// never counts an import. The file is read on a background isolate, its
/// blobs staged as files in the [ScratchSpace]; a blob is stored only when
/// its bytes match its name.
class SyncStoreCollectionShareImportRepository
    implements CollectionShareImportRepository {
  SyncStoreCollectionShareImportRepository({
    required AppGraph graph,
    CollectionShareCodec codec = const CollectionShareCodec(),
    CollectionShareImportPolicy policy = const CollectionShareImportPolicy(),
    DateTime Function() now = DateTime.now,
    ScratchSpace? scratch,
  }) : _graph = graph,
       _codec = codec,
       _policy = policy,
       _now = now,
       _scratch = scratch ?? DirectoryScratchSpace.systemTemp();

  final AppGraph _graph;
  final CollectionShareCodec _codec;
  final CollectionShareImportPolicy _policy;
  final DateTime Function() _now;
  final ScratchSpace _scratch;

  /// The staging dir of the last plan that succeeded, until it is applied or
  /// discarded.
  String? _staged;

  @override
  Future<Result<CollectionShareImportPlan, CollectionShareFailure>> plan(
    String path,
  ) async {
    // Our own temp space failing is not a fault in the file.
    final String dir;
    try {
      dir = await _scratch.fresh('share-import');
    } catch (e, st) {
      return Failure(CollectionShareImportFailure(e, st));
    }

    final CollectionShareBundle bundle;
    try {
      bundle = await _readShare(_codec, path, dir);
    } on NewerShareVersionException catch (e, st) {
      await _dropStaged(dir);
      return Failure(CollectionShareNewerVersionFailure(e, st));
    } catch (e, st) {
      // Any error reading the file makes it unusable, whatever its type: not
      // a Knit collection (a FormatException), missing, or a disk error.
      await _dropStaged(dir);
      return Failure(CollectionShareCorruptFailure(e, st));
    }

    try {
      final store = _graph.store;
      final snapshots = [for (final op in bundle.ops) op.toSnapshot()];

      final badSignatures = <String>{};
      for (final (i, op) in bundle.ops.indexed) {
        final ok = await store.signer.verify(
          snapshots[i].author,
          utf8.encode(op.payload),
          op.sig,
        );
        if (!ok) badSignatures.add(op.opId);
      }

      final localCreatedBy = <String, String>{};
      for (final type in EntityType.values) {
        final ids = {
          for (final s in snapshots)
            if (s.type == type) s.id,
        };
        if (ids.isEmpty) continue;
        for (final row in await store.getMany(type, ids)) {
          localCreatedBy[row.id] = row.createdBy;
        }
      }

      final rejection = _policy.check(
        bundle,
        badSignatures: badSignatures,
        localCreatedBy: localCreatedBy,
      );
      if (rejection != null) {
        await _dropStaged(dir);
        return Failure(
          CollectionShareRejectedFailure(
            rejection,
            'share file refused: ${rejection.name}',
          ),
        );
      }

      // The preview reads the verified ops: the projection they will merge
      // into, not the manifest.
      final preview = Projection()..replay(snapshots);
      final owner = bundle.manifest.owner;
      final collectionId = bundle.manifest.collectionId;
      final collection = preview[collectionId]!;
      final me = await store.hasIdentity() ? await store.authorPubkey() : null;
      _staged = dir;
      return Ok(
        CollectionShareImportPlan(
          bundle: bundle,
          title:
              (collection.content[CollectionSchema.colTitle] as String?)
                  ?.trim() ??
              '',
          cardCount: preview.feed(collectionId).length,
          ownerNickname:
              preview[owner]?.content[ProfileSchema.colNickname] as String?,
          ownerFingerprint: await store.signer.fingerprintOf(owner),
          isUpdate: localCreatedBy.containsKey(collectionId),
          isOwn: owner == me,
        ),
      );
    } catch (e, st) {
      await _dropStaged(dir);
      return Failure(CollectionShareImportFailure(e, st));
    }
  }

  @override
  Future<Result<CollectionShareImportResult, CollectionShareFailure>> apply(
    CollectionShareImportPlan plan,
  ) async {
    try {
      // Blobs first, so a card's bytes are there once its op lands.
      var blobsRestored = 0;
      for (final MapEntry(key: hash, value: path)
          in plan.bundle.blobs.entries) {
        if (plan.bundle.mismatchedBlobs.contains(hash)) {
          await _discard(path);
          continue;
        }
        await _graph.blobStore.putFile(hash, path);
        blobsRestored++;
      }

      var applied = 0;
      var deduped = 0;
      for (final op in plan.bundle.ops) {
        switch (await _graph.store.applyRemote(
          op,
          _now().millisecondsSinceEpoch,
        )) {
          case ApplyOutcome.applied:
            applied++;
          case ApplyOutcome.deduped:
            deduped++;
          case ApplyOutcome.quarantinedBadSig:
          case ApplyOutcome.quarantinedSkew:
            break; // kept in quarantine; the rest of the file still lands
        }
      }
      return Ok(
        CollectionShareImportResult(
          collectionId: plan.collectionId,
          opsApplied: applied,
          opsDeduped: deduped,
          blobsRestored: blobsRestored,
        ),
      );
    } catch (e, st) {
      return Failure(CollectionShareImportFailure(e, st));
    } finally {
      await discard();
    }
  }

  @override
  Future<void> discard() async {
    final dir = _staged;
    _staged = null;
    if (dir != null) await _dropStaged(dir);
  }

  /// Drops a staged file the import will not use. Best effort: the next
  /// import clears the scratch space anyway.
  static Future<void> _discard(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // Left in the scratch space; the next import clears it.
    }
  }

  /// Deletes the staging directory of a file that was refused or failed to
  /// plan, so its blobs do not linger until the next import. Best effort.
  static Future<void> _dropStaged(String dir) async {
    try {
      await Directory(dir).delete(recursive: true);
    } on FileSystemException {
      // Left in the scratch space; the next import clears it.
    }
  }
}

/// Reads the share at [path] on a background isolate, its blobs staged in
/// [blobDir]. Top-level, so the closure captures only these parameters, never
/// the repository or graph.
Future<CollectionShareBundle> _readShare(
  CollectionShareCodec codec,
  String path,
  String blobDir,
) => Isolate.run(() => codec.read(path, blobDir: blobDir));
