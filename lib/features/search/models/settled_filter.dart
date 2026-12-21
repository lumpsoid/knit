/// The Settled choice (§3.3): every card, only live ones, or only settled ones.
enum SettledFilter {
  any,
  live,
  settled;

  /// The next choice the cycling chip moves to.
  SettledFilter get next => values[(index + 1) % values.length];
}
