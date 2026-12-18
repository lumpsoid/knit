/// What a backup or restore can report. The cause is logged where it was
/// caught; the caller only decides what to tell the user.
enum BackupFailure {
  /// The picked file is not a Knit backup (bad zip, missing or incompatible
  /// manifest, malformed sealed keypair).
  corrupt,

  /// The passphrase doesn't open the bundle's keypair (or the sealed key was
  /// tampered with — the two can't be told apart).
  wrongPassphrase,

  /// The bundle carries no keypair (made before backups had one), so it can't
  /// replace this device.
  missingIdentity,

  /// Reading or writing the store, the blobs or the file failed, or sealing
  /// the keypair did.
  storage,
}
