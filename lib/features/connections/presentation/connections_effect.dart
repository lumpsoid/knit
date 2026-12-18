import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';

/// Async-work descriptors for the Connections view (fcis.md §6.4).
sealed class ConnectionsEffect {
  const ConnectionsEffect();
}

/// Read the links-out + backlinks (with endpoint liveness, §8.6.1) for one
/// entity.
class LoadConnectionsEffect extends ConnectionsEffect {
  const LoadConnectionsEffect({required this.kind, required this.id});
  final ConnectedEntityKind kind;
  final String id;
}

/// Clear (delete) the broken link [linkId] (spec §4.8 / §8.6.1); [ends] is
/// what an Undo re-links.
class ClearLinkEffect extends ConnectionsEffect {
  const ClearLinkEffect({required this.linkId, required this.ends});
  final String linkId;
  final LinkEnds ends;
}

/// Remove the link [linkId] and its pair's duplicates (§4.4/§6.4); [ends]
/// is what an Undo re-links.
class RemoveLinkEffect extends ConnectionsEffect {
  const RemoveLinkEffect({required this.linkId, required this.ends});
  final String linkId;
  final LinkEnds ends;
}

/// Re-create a removed or cleared link between [ends] (the snackbar's Undo).
class RestoreLinkEffect extends ConnectionsEffect {
  const RestoreLinkEffect(this.ends);
  final LinkEnds ends;
}

/// Find the unlinked mentions of the collection [collectionId] titled [title]
/// (§8.6.5) — a separate step, after its links have rendered.
class LoadMentionsEffect extends ConnectionsEffect {
  const LoadMentionsEffect({required this.collectionId, required this.title});
  final String collectionId;
  final String title;
}

/// Link the card [cardId] to the collection [collectionId] (a signed link
/// create, §4.4).
class LinkMentionEffect extends ConnectionsEffect {
  const LinkMentionEffect({required this.cardId, required this.collectionId});
  final String cardId;
  final String collectionId;
}

/// The page left: release the thumbnails the shared image cache holds for it.
class ReleaseImagesEffect extends ConnectionsEffect {
  const ReleaseImagesEffect();
}

/// Link the focused card [cardId] to the [targetKind] [targetId] (the empty
/// view's "Make a link", §4.4), then re-read.
class MakeLinkEffect extends ConnectionsEffect {
  const MakeLinkEffect({
    required this.cardId,
    required this.targetKind,
    required this.targetId,
  });
  final String cardId;
  final ConnectedEntityKind targetKind;
  final String targetId;
}

/// Create a collection titled [title] and link the focused card [cardId] to
/// it in one write, then re-read.
class MakeLinkToNewCollectionEffect extends ConnectionsEffect {
  const MakeLinkToNewCollectionEffect({
    required this.cardId,
    required this.title,
  });
  final String cardId;
  final String title;
}
