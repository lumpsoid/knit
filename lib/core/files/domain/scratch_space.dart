/// Where exports and imports put their temp files.
abstract interface class ScratchSpace {
  /// The path of an empty directory for [purpose] (`backup-export`,
  /// `share-import`, ...). Whatever an earlier call with the same [purpose]
  /// left there is deleted first.
  Future<String> fresh(String purpose);

  /// Deletes what earlier runs left behind: every `knit-*` directory in the
  /// scratch root. Call it once at app start; [fresh] waits for it.
  Future<void> sweep();
}
