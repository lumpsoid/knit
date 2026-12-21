/// A card kind the Kind chips filter on (§3.1). [tag] is the card's `kind`.
enum SearchCardKind {
  text('text'),
  image('image'),
  link('link'),
  file('file'),
  audio('audio');

  const SearchCardKind(this.tag);

  final String tag;

  /// The kind a card's `kind` tag names; an unknown or missing tag reads as
  /// text (the plain bubble the feed draws for it).
  static SearchCardKind fromTag(String? tag) {
    for (final kind in values) {
      if (kind.tag == tag) return kind;
    }
    return text;
  }
}
