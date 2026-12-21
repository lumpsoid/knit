import 'dart:async';

import 'package:knit/core/files/domain/file_failure.dart';
import 'package:knit/core/files/domain/file_ports.dart';
import 'package:result_dart/result_dart.dart';

/// [FileSourcePort] that answers every pick with [path] (null: the user
/// cancelled), or fails when [fails]. While [hold] is set, a pick waits for
/// it to complete. Counts [picks].
final class FakeFileSource implements FileSourcePort {
  String? path;
  bool fails = false;
  Completer<void>? hold;
  int picks = 0;

  @override
  Future<Result<String?, FileFailure>> pick({List<String>? extensions}) async {
    picks++;
    await hold?.future;
    if (fails) return Failure(FileSourceFailure(StateError('picker broke')));
    return Ok<String?, FileFailure>(path);
  }
}
