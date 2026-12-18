import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/connections/domain/connections_filter.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';
import 'package:knit/shared/links/models/connection_direction.dart';
import 'package:knit/shared/links/models/connection_item.dart';
import 'package:knit/shared/links/models/endpoint_preview.dart';
import 'package:knit/features/connections/domain/unlinked_mentions.dart';

void main() {
  ConnectionItem item(String id, ConnectionDirection direction) =>
      ConnectionItem(
        linkId: id,
        direction: direction,
        otherKind: ConnectedEntityKind.collection,
        otherId: 'other-$id',
        preview: const CollectionEndpointPreview(title: 'Other', cardCount: 0),
      );

  ConnectionsData data({int out = 0, int inc = 0}) => ConnectionsData(
    focusKind: ConnectedEntityKind.collection,
    focusId: 'root',
    focus: const CollectionEndpointPreview(title: 'Root', cardCount: 0),
    outgoing: [
      for (var i = 0; i < out; i++) item('o$i', ConnectionDirection.outgoing),
    ],
    incoming: [
      for (var i = 0; i < inc; i++) item('i$i', ConnectionDirection.incoming),
    ],
  );

  UnlinkedMentions mentions(int shown, {int more = 0}) => UnlinkedMentions(
    items: [
      for (var i = 0; i < shown; i++)
        UnlinkedMention(
          cardId: 'm$i',
          collectionId: 'c',
          collectionTitle: 'C',
          preview: 'root',
          matchStart: 0,
          matchEnd: 4,
        ),
    ],
    more: more,
  );

  group('ConnectionsFilterCounts', () {
    test('counts each list; All is their sum', () {
      final counts = ConnectionsFilterCounts.of(
        data(out: 2, inc: 3),
        mentions(1),
      );
      expect(counts.linksOut, 2);
      expect(counts.linkedFrom, 3);
      expect(counts.mentions, 1);
      expect(counts.all, 6);
      expect(counts.countOf(ConnectionsFilter.all), 6);
    });

    test('mentions count every match, the "+N more" too', () {
      final counts = ConnectionsFilterCounts.of(data(), mentions(2, more: 5));
      expect(counts.mentions, 7);
      expect(counts.all, 7);
    });

    test('nothing loaded counts nothing', () {
      final counts = ConnectionsFilterCounts.of(null, null);
      expect(counts.all, 0);
      expect(counts.visible, isEmpty);
    });

    test('every chip shows when every list has rows, All first', () {
      final counts = ConnectionsFilterCounts.of(
        data(out: 1, inc: 1),
        mentions(1),
      );
      expect(counts.visible, [
        ConnectionsFilter.all,
        ConnectionsFilter.linksOut,
        ConnectionsFilter.linkedFrom,
        ConnectionsFilter.mentions,
      ]);
    });

    test('a chip at count 0 is hidden', () {
      expect(ConnectionsFilterCounts.of(data(inc: 2), null).visible, [
        ConnectionsFilter.all,
        ConnectionsFilter.linkedFrom,
      ]);
      expect(
        ConnectionsFilterCounts.of(data(out: 1), UnlinkedMentions.none).visible,
        [ConnectionsFilter.all, ConnectionsFilter.linksOut],
      );
      expect(ConnectionsFilterCounts.of(data(), mentions(1)).visible, [
        ConnectionsFilter.all,
        ConnectionsFilter.mentions,
      ]);
    });

    test('settle keeps a list with rows, else falls back to All', () {
      final counts = ConnectionsFilterCounts.of(data(out: 1), null);
      expect(
        counts.settle(ConnectionsFilter.linksOut),
        ConnectionsFilter.linksOut,
      );
      expect(
        counts.settle(ConnectionsFilter.linkedFrom),
        ConnectionsFilter.all,
      );
      expect(counts.settle(ConnectionsFilter.mentions), ConnectionsFilter.all);
      expect(counts.settle(ConnectionsFilter.all), ConnectionsFilter.all);
      expect(
        const ConnectionsFilterCounts().settle(ConnectionsFilter.all),
        ConnectionsFilter.all,
      );
    });
  });

  group('ConnectionsFilter.shows', () {
    test('All shows every list; the others their own', () {
      for (final section in ConnectionsSection.values) {
        expect(ConnectionsFilter.all.shows(section), isTrue);
      }
      expect(
        ConnectionsSection.values.where(ConnectionsFilter.linksOut.shows),
        [ConnectionsSection.linksOut],
      );
      expect(
        ConnectionsSection.values.where(ConnectionsFilter.linkedFrom.shows),
        [ConnectionsSection.linkedFrom],
      );
      expect(
        ConnectionsSection.values.where(ConnectionsFilter.mentions.shows),
        [ConnectionsSection.mentions],
      );
    });
  });
}
