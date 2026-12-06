import 'dart:io';

import 'package:knit/core/files/domain/domain.dart';

/// A [ScratchSpace] on the file system: `<root>/knit-<purpose>`.
class DirectoryScratchSpace implements ScratchSpace {
  /// Under [root], e.g. `getTemporaryDirectory`.
  DirectoryScratchSpace(Future<Directory> Function() root) : _root = root;

  /// Under a private temp directory of its own, for tests and dev. The root
  /// is created on first use, so one instance never shares it with another.
  DirectoryScratchSpace.systemTemp()
    : _root = _memo(() => Directory.systemTemp.createTemp('knit-scratch-'));

  final Future<Directory> Function() _root;

  /// The one sweep of this instance, started by the first [sweep] call.
  Future<void>? _sweeping;

  @override
  Future<void> sweep() => _sweeping ??= _sweep();

  @override
  Future<String> fresh(String purpose) async {
    await _sweeping;
    final dir = Directory('${(await _root()).path}/knit-$purpose');
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    await dir.create(recursive: true);
    return dir.path;
  }

  /// Never throws: the sweep is best effort, and the next start sweeps again.
  Future<void> _sweep() async {
    final Directory root;
    try {
      root = await _root();
    } catch (_) {
      return;
    }
    if (!await root.exists()) return;
    try {
      // Links are not followed, so a link into elsewhere is never deleted.
      await for (final entity in root.list(followLinks: false)) {
        if (entity is! Directory || !_isKnitDir(entity.path)) continue;
        try {
          await entity.delete(recursive: true);
        } on FileSystemException {
          // Best effort: the next sweep tries again.
        }
      }
    } on FileSystemException {
      // The listing failed: best effort, the next sweep tries again.
    }
  }

  /// Whether the last segment of [path] is a `knit-*` name.
  static bool _isKnitDir(String path) =>
      path.split(Platform.pathSeparator).last.startsWith('knit-');

  /// Calls [make] once, on the first call of the returned function, and
  /// returns that same future from then on.
  static Future<Directory> Function() _memo(Future<Directory> Function() make) {
    Future<Directory>? made;
    return () => made ??= make();
  }
}
