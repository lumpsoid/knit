import 'package:knit/shared/cards/models/shareable_image.dart';

/// A card's shareable payload — primitives only (widgets.md §1), never a sync
/// domain type. [text] is the card body / caption (null ⇒ no text); [files]
/// are its photos (or its one file), those whose bytes were available.
class ShareableCard {
  const ShareableCard({this.text, this.files = const []});

  final String? text;
  final List<ShareableImage> files;
}
