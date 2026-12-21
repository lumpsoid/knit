import 'package:knit/app/app_graph.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/identity/models/nickname.dart';
import 'package:knit/shared/identity/models/profile.dart';
import 'package:knit/shared/identity/profile_failure.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// This device's [Profile], over the graph's [SyncStore]. The profile record's
/// id is the device public key (§7.4.7). Never throws: a store error is logged
/// here and returned as [ProfileFailure.storage].
final class ProfileRepository {
  ProfileRepository({required AppGraph graph, Logger? logger})
    : _graph = graph,
      _log = logger ?? Logger('knit.identity');

  /// Read lazily: the store is bound by App Launch, after this is built.
  final AppGraph _graph;
  final Logger _log;

  /// Reads the device's profile.
  Future<Result<Profile, ProfileFailure>> load() async {
    try {
      final store = _graph.store;
      final pubkey = await store.authorPubkey();
      final snapshot = await store.get(EntityType.profile, pubkey);
      if (snapshot == null || snapshot.deleted) {
        _log.severe('Profile record missing for this device');
        return const Err(ProfileFailure.missing);
      }
      return Ok(
        Profile(
          nickname: (snapshot.content['nickname'] as String?) ?? '',
          publicKeyHex: pubkey,
          fingerprint: await store.signer.fingerprintOf(pubkey),
        ),
      );
    } catch (e, st) {
      _log.severe('Profile load failed', e, st);
      return const Err(ProfileFailure.storage);
    }
  }

  /// Gives this device its identity (§5/§6.5): provisions the keypair, then
  /// publishes the signed `profile` record carrying [nickname] (§7.4.7).
  /// Safe to rerun after a failure: an existing keypair is kept.
  Future<Result<Profile, ProfileFailure>> create(Nickname nickname) async {
    try {
      final store = _graph.store;
      final pubkey = await store.provisionIdentity();
      await store.create(EntityType.profile, pubkey, {
        'nickname': nickname.value,
      });
      return Ok(
        Profile(
          nickname: nickname.value,
          publicKeyHex: pubkey,
          fingerprint: await store.signer.fingerprintOf(pubkey),
        ),
      );
    } catch (e, st) {
      _log.severe('Identity creation failed', e, st);
      return const Err(ProfileFailure.storage);
    }
  }

  /// Publishes [nickname] as one signed `profile` edit (§6.8; the key and
  /// `created_by` stay) and returns the renamed profile.
  Future<Result<Profile, ProfileFailure>> rename(Nickname nickname) async {
    try {
      final store = _graph.store;
      final pubkey = await store.authorPubkey();
      await store.edit(EntityType.profile, pubkey, {
        'nickname': nickname.value,
      });
      return Ok(
        Profile(
          nickname: nickname.value,
          publicKeyHex: pubkey,
          fingerprint: await store.signer.fingerprintOf(pubkey),
        ),
      );
    } catch (e, st) {
      _log.severe('Profile rename failed', e, st);
      return const Err(ProfileFailure.storage);
    }
  }
}
