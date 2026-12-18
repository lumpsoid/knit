/// What the user chose in the new-collection bar.
sealed class NewCollectionChoice {
  const NewCollectionChoice();
}

/// Create a collection with this (trimmed, non-empty) [title].
final class NewCollectionCreate extends NewCollectionChoice {
  const NewCollectionCreate(this.title);

  final String title;
}

/// Use the existing collection the bar suggested instead.
final class NewCollectionUseExisting extends NewCollectionChoice {
  const NewCollectionUseExisting(this.collectionId);

  final String collectionId;
}
