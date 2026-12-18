import 'package:knit/app/startup/launch_destination.dart';

/// Where the app is in starting up.
sealed class StartupState {
  const StartupState();
}

/// The store is being brought up; nothing may read it yet.
final class StartupRunning extends StartupState {
  const StartupRunning();
}

/// Starting failed; [AppStartup.start] tries again.
final class StartupFailed extends StartupState {
  const StartupFailed();
}

/// The store is bound and the first page is known.
final class StartupReady extends StartupState {
  const StartupReady(this.destination);

  final LaunchDestination destination;
}
