import 'package:flutter/foundation.dart';
import 'package:knit/features/collection_present/models/present_link.dart';
import 'package:knit/features/collection_present/models/present_link_kind.dart';
import 'package:knit/shared/cards/connection_card.dart';
import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';

/// One card of the presented collection, in feed order.
@immutable
class PresentCard {
  const PresentCard({
    required this.id,
    required this.kind,
    this.text,
    this.attachmentId,
    this.moreAttachmentIds = const [],
    this.fileName,
    this.settled = false,
    this.emphasized = false,
    this.links = const [],
  });

  final String id;
  final CardKind kind;

  /// A note's body, a link card's URL, or a media card's caption.
  final String? text;
  final String? attachmentId;

  /// An image card's further images after [attachmentId] (§4.2).
  final List<String> moreAttachmentIds;

  /// An image card's images, in order; empty for every other kind.
  List<String> get imageIds =>
      kind == CardKind.image ? [?attachmentId, ...moreAttachmentIds] : const [];

  /// An audio or file card's original file name.
  final String? fileName;
  final bool settled;
  final bool emphasized;
  final List<PresentLink> links;

  /// The link this card exists to point at — a Connection card (§4.2), by the
  /// feed's [ConnectionCard.targetOf] rule — or null for any other card.
  PresentLink? get connection {
    final out = [
      for (final l in links)
        if (l.outgoing) l,
    ];
    final target = ConnectionCard.targetOf(
      kind: kind,
      text: text,
      attachmentIds: [?attachmentId, ...moreAttachmentIds],
      linksOut: [
        for (final l in out) (targetKind: _entityKind(l.kind), targetId: l.id),
      ],
    );
    if (target == null) return null;
    return out.firstWhere((l) => l.id == target.targetId);
  }

  static ConnectedEntityKind _entityKind(PresentLinkKind kind) =>
      switch (kind) {
        PresentLinkKind.card => ConnectedEntityKind.card,
        PresentLinkKind.collection => ConnectedEntityKind.collection,
      };
}
