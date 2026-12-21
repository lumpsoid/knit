import 'package:knit/core/result.dart';
import 'package:knit/shared/incoming_share/incoming_share_failure.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';

/// Shares arriving from other apps (§4.7). The implementation owns the
/// platform plugin, catches its errors and logs them, so [IncomingShares]
/// only sees [SharedItem]s.
abstract interface class IncomingShareSource {
  /// The share that launched the app (cold start), or empty.
  Future<Result<List<SharedItem>, IncomingShareFailure>> initial();

  /// Shares that arrive while the app is running (warm start). Never emits
  /// an error.
  Stream<List<SharedItem>> get shares;

  /// Marks the current share consumed, so a relaunch does not deliver it
  /// again.
  Future<Result<void, IncomingShareFailure>> reset();
}

/// The source on platforms no other app can share into Knit from: nothing
/// ever arrives.
final class NoIncomingShareSource implements IncomingShareSource {
  const NoIncomingShareSource();

  @override
  Future<Result<List<SharedItem>, IncomingShareFailure>> initial() async =>
      const Ok([]);

  @override
  Stream<List<SharedItem>> get shares => const Stream.empty();

  @override
  Future<Result<void, IncomingShareFailure>> reset() async => const Ok(null);
}
