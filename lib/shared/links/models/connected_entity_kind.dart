/// The kind of entity a connection touches (spec §4.4). Presentation-level
/// mirror of the sync-core `EntityType`, kept primitive so the UI never imports
/// the merge core. Only collections and cards participate as link endpoints in
/// the MVP; an unknown tag (a newer peer's endpoint kind) degrades rather than
/// throwing, exactly like a card `kind`.
enum ConnectedEntityKind {
  collection,
  card,
  unknown;

  /// The stored `*_type` tag on a link (spec §7.4 — the sync-core enum name).
  String get tag => this == ConnectedEntityKind.unknown ? 'collection' : name;

  static ConnectedEntityKind fromTag(String? tag) => switch (tag) {
    'collection' => ConnectedEntityKind.collection,
    'card' => ConnectedEntityKind.card,
    _ => ConnectedEntityKind.unknown,
  };
}
