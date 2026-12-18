import 'package:knit/core/notes/notes.dart';
import 'package:knit/core/ownership/collection_ownership.dart';

/// One card as the full-screen reader shows it (§4.10): its text, its marks,
/// and whose collection it is in, which decides the actions offered.
final class ReaderNote {
  const ReaderNote({
    required this.cardId,
    required this.text,
    required this.plainText,
    required this.settled,
    required this.emphasized,
    required this.ownership,
  });

  /// The card's id (§6.1).
  final String cardId;

  /// The card's text; empty when the card carries none.
  final String text;

  /// A plain text card: `kind` text and no attachment.
  final bool plainText;

  /// The card is settled (§3.3).
  final bool settled;

  /// The card is emphasized (§3.3). The marks are exclusive, so a settled card
  /// is never emphasized.
  final bool emphasized;

  /// Whose the card's collection is.
  final CollectionOwnership ownership;

  /// The words in [text], for the app bar.
  int get wordCount => LongText.wordCount(text);

  /// Edit is offered: the card's collection is own, not imported.
  bool get canEdit => ownership.canEdit;

  /// Split is offered (§4.2): an own plain text card whose text splits into
  /// two cards or more.
  bool get canSplit => canEdit && plainText && NoteSplitter.canSplit(text);
}
