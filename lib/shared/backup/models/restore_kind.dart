/// How a bundle restores onto this device — decided by `RestorePolicy`.
enum RestoreKind {
  /// Replay the ops onto the current identity: the bundle is this device's
  /// own, or an old bundle without a keypair.
  merge,

  /// Erase this device, adopt the bundle's keypair (after the passphrase
  /// unseals it), then replay its ops.
  replaceDevice,

  /// The device has no identity and the bundle carries none either, so there
  /// is no key to restore (onboarding with a v1 bundle).
  missingIdentity,
}
