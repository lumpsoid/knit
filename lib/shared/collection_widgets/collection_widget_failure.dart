/// What the collection widgets module can report; the cause is logged where it
/// was caught.
enum CollectionWidgetFailure {
  /// The platform widget host failed.
  host,

  /// Reading the bound collections from the store failed.
  storage,
}
