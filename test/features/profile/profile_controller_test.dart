import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/profile/models/profile.dart';
import 'package:knit/features/profile/profile_controller.dart';
import 'package:knit/features/profile/profile_message.dart';
import 'package:knit/features/profile/profile_outcomes.dart';
import 'package:knit/features/profile/profile_repository.dart';
import 'package:knit/features/profile/profile_state.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// The controller over the real [ProfileRepository] over an in-memory
/// [SyncStore]: the device pubkey is the `profile` record id (§7.4.7), so a
/// rename is one signed `profile` edit.
void main() {
  late SyncStore store;
  late AppGraph graph;
  late ProfileController controller;

  /// What onboarding writes: the keypair, then the signed profile record.
  Future<String> onboard(String nickname) async {
    final pubkey = await store.provisionIdentity();
    await store.create(EntityType.profile, pubkey, {'nickname': nickname});
    return pubkey;
  }

  Profile loaded() => switch (controller.state) {
    ProfileLoaded(:final profile) => profile,
    final other => fail('expected ProfileLoaded, got $other'),
  };

  setUp(() async {
    store = SyncStore.inMemory();
    await store.open(provisionIdentity: false);
    graph = AppGraph()..bindStore(store);
    controller = ProfileController(
      profiles: ProfileRepository(graph: graph, logger: Logger('test')),
    );
  });

  tearDown(() => controller.dispose());

  group('load', () {
    test('shows the onboarded identity', () async {
      final pubkey = await onboard('mira');

      await controller.load();

      final profile = loaded();
      expect(profile.nickname, 'mira');
      expect(profile.publicKeyHex, pubkey);
      expect(profile.fingerprint, await store.signer.fingerprintOf(pubkey));
      expect(profile.handle, 'mira#${profile.fingerprint}');
    });

    test('fails without a profile record', () async {
      await store.provisionIdentity();

      await controller.load();

      expect(
        controller.state,
        isA<ProfileFailed>().having(
          (s) => s.message,
          'message',
          ProfileMessage.loadFailed,
        ),
      );
    });

    test('fails, without throwing, before the store is bound', () async {
      final unbound = ProfileController(
        profiles: ProfileRepository(graph: AppGraph(), logger: Logger('test')),
      );
      addTearDown(unbound.dispose);

      await unbound.load();

      expect(unbound.state, isA<ProfileFailed>());
    });

    test('a second call while one runs joins it', () async {
      await onboard('mira');
      var notified = 0;
      controller.addListener(() => notified++);

      await Future.wait([controller.load(), controller.load()]);

      expect(loaded().nickname, 'mira');
      // Loading, then Loaded: one read, not two.
      expect(notified, 2);
    });

    test('a reload keeps the shown profile until it lands', () async {
      await onboard('mira');
      await controller.load();
      final seen = <ProfileState>[];
      controller.addListener(() => seen.add(controller.state));

      await controller.load();

      expect(seen, [isA<ProfileLoaded>()]);
    });
  });

  group('rename', () {
    setUp(() async {
      await onboard('mira');
      await controller.load();
    });

    test('writes one signed profile edit and shows it', () async {
      final outcome = await controller.rename('  nova ');

      expect(outcome, isA<Renamed>());
      expect(loaded().nickname, 'nova');
      expect(await store.pendingCount(), 2); // the create, then this edit
      final reread = await ProfileRepository(graph: graph).load();
      expect(
        reread,
        isA<Object>().having(
          (r) => switch (r) {
            Ok(:final value) => value.nickname,
            _ => null,
          },
          'nickname',
          'nova',
        ),
      );
    });

    test('refuses a second call while the first is writing', () async {
      final first = controller.rename('nova');
      expect(
        controller.state,
        isA<ProfileLoaded>().having((s) => s.renaming, 'renaming', isTrue),
      );

      final second = await controller.rename('lyra');

      expect(second, isA<RenameRefused>());
      expect(await first, isA<Renamed>());
      expect(loaded().nickname, 'nova');
      expect(await store.pendingCount(), 2);
    });

    test('refuses before a profile is loaded', () async {
      final fresh = ProfileController(
        profiles: ProfileRepository(graph: graph),
      );
      addTearDown(fresh.dispose);

      expect(await fresh.rename('nova'), isA<RenameRefused>());
    });

    test('writes nothing for the current nickname', () async {
      expect(await controller.rename(' mira '), isA<RenameUnchanged>());
      expect(await store.pendingCount(), 1);
    });

    test('writes nothing for a blank nickname', () async {
      final outcome = await controller.rename('   ');

      expect(
        outcome,
        isA<RenameInvalid>().having(
          (o) => o.message,
          'message',
          ProfileMessage.nicknameBlank,
        ),
      );
      expect(loaded().nickname, 'mira');
      expect(await store.pendingCount(), 1);
    });

    test('keeps the old nickname when the write fails', () async {
      // The keypair and the profile record are gone: the edit has nothing to
      // edit, and the store throws.
      await store.resetDevice();

      final outcome = await controller.rename('nova');

      expect(
        outcome,
        isA<RenameFailed>().having(
          (o) => o.message,
          'message',
          ProfileMessage.renameFailed,
        ),
      );
      expect(
        controller.state,
        isA<ProfileLoaded>().having((s) => s.renaming, 'renaming', isFalse),
      );
      expect(loaded().nickname, 'mira');
    });
  });
}
