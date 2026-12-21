import 'package:flutter/services.dart';
import 'package:knit/features/collection_present/present_screen_port.dart';
import 'package:logging/logging.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// [PresentScreenPort] over `package:wakelock_plus` and [SystemChrome]: the
/// one place the wakelock dependency lives.
final class PlatformPresentScreen implements PresentScreenPort {
  PlatformPresentScreen({Logger? logger})
    : _log = logger ?? Logger('knit.present');

  final Logger _log;

  @override
  Future<void> enter() async {
    await _run('hide system bars', () async {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    });
    await _run('keep screen on', () => WakelockPlus.toggle(enable: true));
  }

  @override
  Future<void> leave() async {
    await _run('show system bars', () async {
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );
    });
    await _run('let screen sleep', () => WakelockPlus.toggle(enable: false));
  }

  Future<void> _run(String what, Future<void> Function() call) async {
    try {
      await call();
    } catch (e, st) {
      _log.warning('$what failed', e, st);
    }
  }
}
