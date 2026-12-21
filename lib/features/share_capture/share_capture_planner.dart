import 'package:knit/core/ordering/fractional_index.dart';
import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/features/share_capture/models/planned_card.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';

/// Decides which cards a share becomes (§4.7) — pure. One card per item, in
/// the order shared, appended after the target's last card (§8.7):
/// - text that is a bare http(s) URL → a link card; any other text → a text
///   card ([CardKind.forText]); blank text is dropped;
/// - a file → an image / audio / file card by its mime ([CardKind.forFileMime],
///   the same rule as a file picked in the Collection).
abstract final class ShareCapturePlanner {
  /// Plan [items] as cards placed after [lastPosition] (null for an empty
  /// collection).
  static List<PlannedCard> plan(
    List<SharedItem> items, {
    String? lastPosition,
  }) {
    final cards = <PlannedCard>[];
    var previous = lastPosition;
    String nextPosition() => previous = previous == null
        ? FractionalIndex.first()
        : FractionalIndex.keyAfter(previous!);

    for (final item in items) {
      switch (item) {
        case SharedText(:final text):
          final trimmed = text.trim();
          if (trimmed.isEmpty) continue;
          cards.add(
            PlannedCard(
              kind: CardKind.forText(trimmed),
              position: nextPosition(),
              text: trimmed,
            ),
          );
        case SharedFile(:final mime):
          cards.add(
            PlannedCard(
              kind: CardKind.forFileMime(mime),
              position: nextPosition(),
              file: item,
            ),
          );
      }
    }
    return cards;
  }
}
