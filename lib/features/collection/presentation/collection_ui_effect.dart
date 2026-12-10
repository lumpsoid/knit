/// One-shot UI effects for the Collection screen (fcis.md §6.4), pushed by the
/// shell only.
sealed class CollectionUiEffect {
  const CollectionUiEffect();
}

/// A semantic, locale-independent message the shell can raise without reaching
/// for `BuildContext` — the View maps it to localized text (l10n).
enum CollectionMessage {
  saveFailed,
  deleteFailed,
  micPermissionDenied,
  linkOpenFailed,
  fileUnavailable,
}

/// Show a transient message (e.g. a write failed) — a snackbar. Carries a
/// semantic [CollectionMessage] key, not display text; the View localizes it.
class CollectionShowMessageUiEffect extends CollectionUiEffect {
  const CollectionShowMessageUiEffect(this.message);
  final CollectionMessage message;
}

/// Cards were moved into another collection: a snackbar naming [count] and
/// [targetTitle], offering to open [targetCollectionId].
class CollectionCardsMovedUiEffect extends CollectionUiEffect {
  const CollectionCardsMovedUiEffect({
    required this.count,
    required this.targetCollectionId,
    required this.targetTitle,
  });
  final int count;
  final String targetCollectionId;
  final String targetTitle;
}

/// The selection's cards were linked (§4.2): a snackbar naming [count] (the
/// links written; zero when every pair was already linked) and
/// [targetTitle].
class CollectionCardsLinkedUiEffect extends CollectionUiEffect {
  const CollectionCardsLinkedUiEffect({
    required this.count,
    required this.targetTitle,
  });
  final int count;
  final String targetTitle;
}

/// A text card was split into [count] cards (§4.2 long notes): a snackbar
/// naming the count.
class CollectionCardSplitUiEffect extends CollectionUiEffect {
  const CollectionCardSplitUiEffect({required this.count});
  final int count;
}

/// The composer's [text] became a saved Connection card's label (§4.2):
/// clear the input, if it still holds that text.
class CollectionComposerTextUsedUiEffect extends CollectionUiEffect {
  const CollectionComposerTextUsedUiEffect(this.text);
  final String text;
}

/// The collection was deleted: leave its page.
class CollectionDeletedUiEffect extends CollectionUiEffect {
  const CollectionDeletedUiEffect();
}

/// The quick input's card was saved: leave the page (and the app, back to the
/// home screen the widget lives on).
class CollectionQuickInputSentUiEffect extends CollectionUiEffect {
  const CollectionQuickInputSentUiEffect();
}
