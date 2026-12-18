/// What [GraphInitializer.initialize] and [AppStartup] can report.
enum StartupFailure {
  /// The store or a platform directory threw; the cause is logged where it
  /// was caught.
  storage,
}
