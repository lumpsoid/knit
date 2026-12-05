/// Where exports and imports put their temp files.
abstract interface class ScratchSpace {
  /// The path of an empty directory for [purpose] (`backup-export`,
  /// `share-import`, ...). Whatever an earlier call with the same [purpose]
  /// left there is deleted first.
  Future<String> fresh(String purpose);
}
