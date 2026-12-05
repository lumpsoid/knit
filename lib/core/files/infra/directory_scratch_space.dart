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

  @override
  Future<String> fresh(String purpose) async {
    final dir = Directory('${(await _root()).path}/knit-$purpose');
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    await dir.create(recursive: true);
    return dir.path;
  }

  /// Calls [make] once, on the first call of the returned function, and
  /// returns that same future from then on.
  static Future<Directory> Function() _memo(Future<Directory> Function() make) {
    Future<Directory>? made;
    return () => made ??= make();
  }
}
