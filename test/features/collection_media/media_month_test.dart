import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/collection_media/models/media_month.dart';
import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/shared/media/models/media_item.dart';

void main() {
  MediaItem photo(String id, DateTime at, {List<String> more = const []}) =>
      MediaItem.fromCard(
        cardId: id,
        cardKind: CardKind.image,
        capturedAt: at,
        attachmentId: '$id-0',
        moreAttachmentIds: more,
      )!;

  test('groups under month headers, newest month first', () {
    final months = MediaMonth.of([
      photo('e', DateTime(2026, 5, 9)),
      photo('c', DateTime(2026, 5, 1)),
      photo('a', DateTime(2026, 3, 2)),
    ]);

    expect(months.map((m) => m.month), [DateTime(2026, 5), DateTime(2026, 3)]);
    expect(months.first.items.map((i) => i.cardId), ['e', 'c']);
    expect(months.last.items.map((i) => i.cardId), ['a']);
  });

  test("a month lists each of its cards' images, in order", () {
    final months = MediaMonth.of([
      photo('m', DateTime(2026, 6, 2), more: const ['m-1']),
      photo('n', DateTime(2026, 6, 1)),
    ]);

    expect(months.single.photos.map((p) => (p.attachmentId, p.index)), [
      ('m-0', 0),
      ('m-1', 1),
      ('n-0', 0),
    ]);
  });

  test('no items, no months', () {
    expect(MediaMonth.of(const []), isEmpty);
  });
}
