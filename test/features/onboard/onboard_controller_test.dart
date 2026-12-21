import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/app/device_eraser.dart';
import 'package:knit/core/attachments/attachments.dart';
import 'package:knit/core/files/infra/infra.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/onboard/onboard_controller.dart';
import 'package:knit/features/onboard/onboard_message.dart';
import 'package:knit/features/onboard/onboard_state.dart';
import 'package:knit/shared/backup/argon2_identity_key_cipher.dart';
import 'package:knit/shared/backup/backup_export_repository.dart';
import 'package:knit/shared/backup/backup_import_repository.dart';
import 'package:knit/shared/backup/models/kdf_params.dart';
import 'package:knit/shared/identity/profile_repository.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

import '../../fakes/fake_file_source.dart';

/// Tiny Argon2id settings so a restore doesn't spend seconds deriving.
final _cipher = Argon2IdentityKeyCipher(
  params: const KdfParams(memoryKib: 8, iterations: 1, parallelism: 1),
);

const _passphrase = 'correct horse';

/// The controller over the real [ProfileRepository] and
/// [BackupImportRepository] on a fresh in-memory device, with a fake file
/// picker.
void main() {
  late Directory tmp;
  late AppGraph graph;
  late FakeFileSource picker;
  late OnboardController onboard;

  Future<AppGraph> device(String seed, {required bool provisioned}) async {
    final graph = AppGraph()
      ..bindStore(SyncStore.inMemory(signer: FakeSigner(identitySeed: seed)))
      ..bindBlobStore(InMemoryAttachmentBlobStore());
    await graph.store.open(provisionIdentity: provisioned);
    return graph;
  }

  /// A backup of another onboarded device called [nickname]; its path.
  Future<String> backupOf(String nickname) async {
    final other = await device('other', provisioned: true);
    final pubkey = await other.store.authorPubkey();
    await other.store.create(EntityType.profile, pubkey, {
      'nickname': nickname,
    });
    final export = await BackupExportRepository(
      graph: other,
      cipher: _cipher,
      scratch: DirectoryScratchSpace(() async => tmp),
    ).exportAll(_passphrase);
    return switch (export) {
      Ok(:final value) => value.path,
      Err(:final failure) => fail('export failed: $failure'),
    };
  }

  /// A picked file that is not a Knit backup.
  Future<String> notABackup() async {
    final file = File('${tmp.path}/notes.zip');
    await file.writeAsString('not a zip');
    return file.path;
  }

  Future<void> toExplain(String nickname) async {
    onboard
      ..getStarted()
      ..typeNickname(nickname)
      ..submitNickname();
  }

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('onboard-test-');
    graph = await device('me', provisioned: false);
    picker = FakeFileSource();
    onboard = OnboardController(
      profiles: ProfileRepository(graph: graph, logger: Logger('test')),
      backupSource: picker,
      backups: BackupImportRepository(
        graph: graph,
        eraser: DeviceEraser(graph: graph),
        cipher: _cipher,
        scratch: DirectoryScratchSpace(() async => tmp),
        logger: Logger('test'),
      ),
      logger: Logger('test'),
    );
  });

  tearDown(() async {
    onboard.dispose();
    await tmp.delete(recursive: true);
  });

  group('a new identity', () {
    test('a blank or too long nickname does not go on', () {
      onboard
        ..getStarted()
        ..typeNickname('   ');
      expect(onboard.state, isA<OnboardNaming>());
      expect((onboard.state as OnboardNaming).canContinue, isFalse);
      onboard.submitNickname();
      expect(onboard.state, isA<OnboardNaming>());

      onboard
        ..typeNickname('a' * 41)
        ..submitNickname();
      expect(onboard.state, isA<OnboardNaming>());
    });

    test(
      'Generate provisions the key and reveals the trimmed nickname',
      () async {
        await toExplain('  mira ');
        expect(
          onboard.state,
          isA<OnboardExplaining>().having(
            (s) => s.nickname.value,
            'nickname',
            'mira',
          ),
        );

        await onboard.generate();

        final pubkey = await graph.store.authorPubkey();
        expect(
          onboard.state,
          isA<OnboardRevealed>()
              .having((s) => s.restored, 'restored', isFalse)
              .having((s) => s.profile.nickname, 'nickname', 'mira')
              .having((s) => s.profile.publicKeyHex, 'key', pubkey),
        );
        final profile = await graph.store.get(EntityType.profile, pubkey);
        expect(profile?.content['nickname'], 'mira');
      },
    );

    test('a second Generate while one runs is refused', () async {
      await toExplain('mira');

      final first = onboard.generate();
      expect(onboard.state, isA<OnboardGenerating>());
      await onboard.generate();
      await first;

      expect(onboard.state, isA<OnboardRevealed>());
      final profiles = await graph.store.readAll(EntityType.profile);
      expect(profiles, hasLength(1));
    });

    test('a failed Generate returns to explain with the error', () async {
      // No store bound: every write fails.
      final unbound = OnboardController(
        profiles: ProfileRepository(graph: AppGraph(), logger: Logger('test')),
        backupSource: picker,
        backups: BackupImportRepository(
          graph: AppGraph(),
          eraser: DeviceEraser(graph: AppGraph()),
          cipher: _cipher,
        ),
        logger: Logger('test'),
      );
      addTearDown(unbound.dispose);
      unbound
        ..getStarted()
        ..typeNickname('mira')
        ..submitNickname();

      await unbound.generate();

      expect(
        unbound.state,
        isA<OnboardExplaining>()
            .having((s) => s.error, 'error', OnboardMessage.identityFailed)
            .having((s) => s.nickname.value, 'nickname', 'mira'),
      );
    });

    test('back steps keep what was typed', () async {
      await toExplain('mira');

      await onboard.back();
      expect(
        onboard.state,
        isA<OnboardNaming>().having((s) => s.typed, 'typed', 'mira'),
      );
      await onboard.back();
      expect(
        onboard.state,
        isA<OnboardWelcome>().having((s) => s.draft, 'draft', 'mira'),
      );
      onboard.getStarted();
      expect(
        onboard.state,
        isA<OnboardNaming>().having((s) => s.typed, 'typed', 'mira'),
      );
    });
  });

  group('restore from backup', () {
    test(
      'a picked backup restores its identity after the passphrase',
      () async {
        picker.path = await backupOf('mira');

        await onboard.pickBackup();
        expect(onboard.state, isA<OnboardPassphrase>());

        await onboard.restore(_passphrase);

        expect(
          onboard.state,
          isA<OnboardRevealed>()
              .having((s) => s.restored, 'restored', isTrue)
              .having((s) => s.profile.nickname, 'nickname', 'mira'),
        );
        expect(await graph.store.hasIdentity(), isTrue);
      },
    );

    test(
      'a wrong passphrase asks again, then the right one restores',
      () async {
        picker.path = await backupOf('mira');
        await onboard.pickBackup();

        await onboard.restore('wrong horse');
        expect(
          onboard.state,
          isA<OnboardPassphrase>().having(
            (s) => s.error,
            'error',
            OnboardMessage.wrongPassphrase,
          ),
        );

        await onboard.restore(_passphrase);
        expect(onboard.state, isA<OnboardRevealed>());
      },
    );

    test('an empty passphrase and a second submit are refused', () async {
      picker.path = await backupOf('mira');
      await onboard.pickBackup();

      await onboard.restore('');
      expect(onboard.state, isA<OnboardPassphrase>());

      final first = onboard.restore(_passphrase);
      expect(onboard.state, isA<OnboardRestoring>());
      await onboard.restore(_passphrase);
      await first;
      expect(onboard.state, isA<OnboardRevealed>());
    });

    test('a second pick while the picker is open is refused', () async {
      final hold = picker.hold = Completer<void>();

      final first = onboard.pickBackup();
      expect(
        onboard.state,
        isA<OnboardWelcome>().having((s) => s.picking, 'picking', isTrue),
      );
      await onboard.pickBackup();
      hold.complete();
      await first;

      expect(picker.picks, 1);
      expect(
        onboard.state,
        isA<OnboardWelcome>()
            .having((s) => s.picking, 'picking', isFalse)
            .having((s) => s.error, 'error', isNull),
      );
    });

    test('a file that is not a backup is reported on the welcome', () async {
      picker.path = await notABackup();

      await onboard.pickBackup();

      expect(
        onboard.state,
        isA<OnboardWelcome>().having(
          (s) => s.error,
          'error',
          OnboardMessage.restoreUnreadable,
        ),
      );
    });

    test('a broken picker is reported on the welcome', () async {
      picker.fails = true;

      await onboard.pickBackup();

      expect(
        onboard.state,
        isA<OnboardWelcome>().having(
          (s) => s.error,
          'error',
          OnboardMessage.restoreFailed,
        ),
      );
    });

    test('backing out of the passphrase drops the staged backup', () async {
      picker.path = await backupOf('mira');
      await onboard.pickBackup();
      final staging = Directory('${tmp.path}/knit-backup-import');
      expect(staging.existsSync(), isTrue);

      await onboard.back();

      expect(onboard.state, isA<OnboardWelcome>());
      expect(staging.existsSync(), isFalse);
    });
  });
}
