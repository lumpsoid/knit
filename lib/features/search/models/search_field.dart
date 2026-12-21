/// Where in a document a piece of text lives. The declaration order *is* the
/// field tier of the ranking (title > card text > the rest): a lower [tier]
/// ranks higher. Description, link label, and file name share a tier.
enum SearchField {
  collectionTitle(0),
  cardText(1),
  description(2),
  linkLabel(2),
  fileName(2);

  const SearchField(this.tier);

  /// 0 is the strongest field; equal tiers rank equally.
  final int tier;
}
