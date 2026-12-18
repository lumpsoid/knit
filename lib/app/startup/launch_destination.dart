/// The first page after launch.
enum LaunchDestination {
  /// The identity ceremony.
  onboarding,

  /// The collections timeline (§4.1).
  timeline;

  /// A device is onboarded once it has an identity and its published
  /// `profile` record: the ceremony writes both, so a half-finished one
  /// resumes at onboarding.
  static LaunchDestination of({
    required bool hasIdentity,
    required bool hasProfile,
  }) => hasIdentity && hasProfile ? timeline : onboarding;
}
