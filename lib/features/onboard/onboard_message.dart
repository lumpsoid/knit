/// What onboarding tells the user; the view turns it into text
/// (`onboard_message_text.dart`).
enum OnboardMessage {
  /// Generate failed; Generate again retries.
  identityFailed,

  /// The picked file is not a Knit backup.
  restoreUnreadable,

  /// The backup carries no keypair, so it can't restore an identity.
  restoreNoIdentity,

  /// The passphrase doesn't open the backup's keypair.
  wrongPassphrase,

  /// The restore failed for another reason (the cause is logged).
  restoreFailed,
}
