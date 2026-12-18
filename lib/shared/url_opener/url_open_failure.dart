/// What [UrlOpener.open] can report.
enum UrlOpenFailure {
  /// The text is not a URL.
  unparseable,

  /// The platform has no handler for it, or refused or failed to launch it.
  declined,
}
