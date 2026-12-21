import 'dart:async';

import 'package:knit/core/result.dart';
import 'package:knit/shared/incoming_share/incoming_share_failure.dart';
import 'package:knit/shared/incoming_share/incoming_share_source.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';

/// [IncomingShareSource] in memory: [launch] is the cold-start share,
/// [share] sends a warm one, [failLaunch] fails the launch read. Counts
/// [resets].
final class FakeIncomingShareSource implements IncomingShareSource {
  FakeIncomingShareSource({this.launch = const []});

  List<SharedItem> launch;
  bool failLaunch = false;
  int resets = 0;

  final StreamController<List<SharedItem>> _warm = StreamController();

  /// A share while the app runs.
  void share(List<SharedItem> items) => _warm.add(items);

  @override
  Future<Result<List<SharedItem>, IncomingShareFailure>> initial() async =>
      failLaunch ? const Err(IncomingShareFailure.platform) : Ok(launch);

  @override
  Stream<List<SharedItem>> get shares => _warm.stream;

  @override
  Future<Result<void, IncomingShareFailure>> reset() async {
    resets++;
    return const Ok(null);
  }
}
