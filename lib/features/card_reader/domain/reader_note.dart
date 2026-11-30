/// One card as the full-screen reader shows it (spec §4.10, long notes): its
/// text plus the flags that decide which actions the reader offers. Primitives
/// only, so the presentation never sees a sync type.
final class ReaderNote {
  const ReaderNote({
    required this.cardId,
    required this.text,
    required this.plainText,
    required this.settled,
    required this.emphasized,
  });

  /// The card's id (§6.1).
  final String cardId;

  /// The card's text; empty when the card carries none.
  final String text;

  /// True for a plain text card: `kind` text and no attachment. Only these
  /// can be split into cards (§4.2).
  final bool plainText;

  /// True when the card is settled (§3.3).
  final bool settled;

  /// True when the card is emphasized (§3.3) and not settled. The two marks
  /// are exclusive, so a settled card is never emphasized.
  final bool emphasized;
}
