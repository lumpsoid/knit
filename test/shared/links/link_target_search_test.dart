import 'package:flutter_test/flutter_test.dart';
import 'package:knit/shared/links/models/card_in_collection.dart';
import 'package:knit/shared/links/models/link_target.dart';
import 'package:knit/shared/links/link_target_search.dart';
import 'package:knit/shared/links/models/connected_entity_kind.dart';

LinkTarget _col(String label) =>
    LinkTarget(kind: ConnectedEntityKind.collection, id: label, label: label);

CardInCollection _card(String label) => CardInCollection(
  card: LinkTarget(kind: ConnectedEntityKind.card, id: label, label: label),
  collectionId: 'col',
);

void main() {
  test('every typed word must start a word of the label', () {
    final all = [_col('Coffee recipes'), _col('Tea'), _col('Recipe ideas')];
    expect(LinkTargetSearch.collections('rec', all).map((c) => c.id), [
      'Coffee recipes',
      'Recipe ideas',
    ]);
    expect(LinkTargetSearch.collections('rec cof', all).map((c) => c.id), [
      'Coffee recipes',
    ]);
    expect(LinkTargetSearch.collections('ecipe', all), isEmpty);
  });

  test('folds case and accents', () {
    expect(LinkTargetSearch.collections('CAFE', [_col('Café notes')]), [
      isA<LinkTarget>(),
    ]);
  });

  test('a blank query matches nothing', () {
    expect(LinkTargetSearch.collections('  ', [_col('Tea')]), isEmpty);
  });

  test('cards keep list order and are capped', () {
    final all = [
      for (var i = 0; i < LinkTargetSearch.maxCards + 5; i++) _card('note $i'),
    ];
    final hits = LinkTargetSearch.cards('note', all);
    expect(hits, hasLength(LinkTargetSearch.maxCards));
    expect(hits.first.card.id, 'note 0');
  });
}
