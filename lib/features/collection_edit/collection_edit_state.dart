import 'package:knit/features/collection_edit/collection_edit_message.dart';
import 'package:knit/shared/collections/models/collection_details.dart';

/// The Collection Edit page's header area: the collection's details and the
/// write in progress, if any.
sealed class CollectionEditState {
  const CollectionEditState();
}

final class CollectionEditLoading extends CollectionEditState {
  const CollectionEditLoading();
}

/// The details could not be read, or the collection is gone.
final class CollectionEditFailed extends CollectionEditState {
  const CollectionEditFailed(this.message);

  final CollectionEditMessage message;
}

final class CollectionEditReady extends CollectionEditState {
  const CollectionEditReady(this.details, {this.work});

  final CollectionDetails details;

  /// The write running now; null when none is.
  final CollectionEditWork? work;
}

/// One write at a time: a second is refused until the first ends.
enum CollectionEditWork { saving, changingCover }
