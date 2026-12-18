import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/shared/links/models/card_link_out.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';

/// A Connection card (§4.2): a card whose whole purpose is linking to one
/// collection or one card. The feed draws it as a rich tile, the Timeline
/// previews it as "→ target", a slide shows it as a link, and Card Edit lets
/// it keep a blank label. A read-time rule; nothing about it is stored.
abstract final class ConnectionCard {
  /// The longest card text that still reads as the tile's label, not a note.
  static const int maxLabelLength = 80;

  /// The node a card links to *as its whole purpose* — a collection or a card
  /// — or null when the card is anything more (§4.2). That card has no
  /// attachment and exactly one live link out, to a collection or a card
  /// (duplicates of one pair are one link, §6.4); its text is blank or one short line (a label, up to [maxLabelLength]
  /// characters). A link card qualifies only without text, since its text is
  /// the URL it opens. Whether the target is still live is the caller's to
  /// check: a broken one gets no tile.
  static CardLinkOut? targetOf({
    required CardKind kind,
    required String? text,
    required List<String> attachmentIds,
    required List<CardLinkOut> linksOut,
  }) {
    final distinct = linksOut.toSet();
    if (attachmentIds.isNotEmpty || distinct.length != 1) return null;
    final link = distinct.single;
    if (link.targetKind == ConnectedEntityKind.unknown) return null;
    final label = text?.trim() ?? '';
    final isLabel = switch (kind) {
      CardKind.text => label.length <= maxLabelLength && !label.contains('\n'),
      CardKind.link => label.isEmpty,
      _ => false,
    };
    return isLabel ? link : null;
  }
}
