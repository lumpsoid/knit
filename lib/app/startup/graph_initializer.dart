import 'package:knit/app/startup/startup_failure.dart';
import 'package:knit/core/result.dart';

/// Brings the store up and binds it into the `AppGraph`: the boundary to the
/// database and the platform directories. One per `AppConfig` environment.
/// Never throws.
abstract interface class GraphInitializer {
  Future<Result<void, StartupFailure>> initialize();
}
