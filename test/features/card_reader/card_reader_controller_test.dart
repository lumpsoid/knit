import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/ownership/collection_ownership.dart';
import 'package:knit/features/card_reader/card_reader_controller.dart';
import 'package:knit/features/card_reader/card_reader_message.dart';
import 'package:knit/features/card_reader/card_reader_outcomes.dart';
import 'package:knit/features/card_reader/card_reader_repository.dart';
import 'package:knit/features/card_reader/card_reader_state.dart';
import 'package:knit/features/card_reader/models/reader_note.dart';
import 'package:knit/shared/url_opener/url_open_failure.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

import '../../fakes/fake_url_opener.dart';

/// The reader over the real [CardReaderRepository] over an in-memory
/// [SyncStore]: one card's text and marks, and whose its collection is.
void main() {
  late SyncStore store;
  late FakeUrlOpener urls;
  final controllers = <CardReaderController>[];

  Future<SyncStore> device(String seed) async {
    final device = SyncStore.inMemory(signer: FakeSigner(identitySeed: seed));
    await device.open();
    return device;
  }

  Future<void> addCard(
    SyncStore on,
    String id,
    String text, {
    String kind = 'text',
    String? attachmentId,
  }) => on.create(
    EntityType.card,
    id,
    {
      'collection_id': 'col',
      'kind': kind,
      'text': text,
      'attachment_id': attachmentId,
    },
    position: 'a$id',
    physicalNowMs: 1000,
  );

  CardReaderController reader(String cardId, {SyncStore? on}) {
    final controller = CardReaderController(
      cardId: cardId,
      cards: CardReaderRepository(
        graph: AppGraph()..bindStore(on ?? store),
        logger: Logger('test'),
      ),
      urls: urls,
    );
    controllers.add(controller);
    return controller;
  }

  Future<ReaderNote> loaded(String cardId, {SyncStore? on}) async {
    final controller = reader(cardId, on: on);
    await controller.load();
    return switch (controller.state) {
      CardReaderLoaded(:final note) => note,
      final other => fail('expected CardReaderLoaded, got $other'),
    };
  }

  setUp(() async {
    urls = FakeUrlOpener();
    store = await device('mira');
    await store.create(EntityType.collection, 'col', {
      'title': 'C',
    }, physicalNowMs: 1000);
    await addCard(store, '1', 'one two three');
  });

  tearDown(() {
    for (final controller in controllers) {
      controller.dispose();
    }
    controllers.clear();
  });

  group('load', () {
    test('shows an own card with its word count, editable', () async {
      final note = await loaded('1');

      expect(note.text, 'one two three');
      expect(note.wordCount, 3);
      expect(note.ownership, CollectionOwnership.own);
      expect(note.canEdit, isTrue);
      expect(note.settled, isFalse);
      expect(note.emphasized, isFalse);
    });

    test('a settled card reads settled and not emphasized', () async {
      await store.setCardsSettled(['1'], settled: true, physicalNowMs: 2000);

      final note = await loaded('1');

      expect(note.settled, isTrue);
      expect(note.emphasized, isFalse);
    });

    test('an emphasized card reads emphasized', () async {
      await store.setCardsEmphasized(
        ['1'],
        emphasized: true,
        physicalNowMs: 2000,
      );

      expect((await loaded('1')).emphasized, isTrue);
    });

    test('an unknown card is gone', () async {
      final controller = reader('nope');

      await controller.load();

      expect(controller.state, isA<CardReaderGone>());
    });

    test('a deleted card is gone', () async {
      await store.deleteCards(['1'], physicalNowMs: 2000);
      final controller = reader('1');

      await controller.load();

      expect(controller.state, isA<CardReaderGone>());
    });

    test('a card in an imported collection is read-only', () async {
      final recipient = await device('kai');
      for (final op in (await store.shareSet('col')).ops) {
        await recipient.applyRemote(op, 5000);
      }

      final note = await loaded('1', on: recipient);

      expect(note.ownership, CollectionOwnership.imported);
      expect(note.canEdit, isFalse);
    });

    test('an unbound store fails', () async {
      final controller = CardReaderController(
        cardId: '1',
        cards: CardReaderRepository(graph: AppGraph(), logger: Logger('test')),
        urls: urls,
      );
      controllers.add(controller);

      await controller.load();

      expect(controller.state, isA<CardReaderFailed>());
    });
  });

  group('canSplit', () {
    test('an own plain card of two paragraphs splits', () async {
      await addCard(store, '2', 'one\n\ntwo');

      expect((await loaded('2')).canSplit, isTrue);
    });

    test('one paragraph does not split', () async {
      await addCard(store, '2', 'one\ntwo');

      expect((await loaded('2')).canSplit, isFalse);
    });

    test('a card with an attachment does not split', () async {
      await addCard(
        store,
        '2',
        'one\n\ntwo',
        kind: 'image',
        attachmentId: 'blob',
      );

      expect((await loaded('2')).canSplit, isFalse);
    });

    test('an imported card does not split', () async {
      await addCard(store, '2', 'one\n\ntwo');
      final recipient = await device('kai');
      for (final op in (await store.shareSet('col')).ops) {
        await recipient.applyRemote(op, 5000);
      }

      expect((await loaded('2', on: recipient)).canSplit, isFalse);
    });
  });

  group('openUrl', () {
    test('hands the url to the opener', () async {
      final outcome = await reader('1').openUrl('https://example.com');

      expect(outcome, isA<UrlOpened>());
      expect(urls.opened, ['https://example.com']);
    });

    test('a failed open is a message to show', () async {
      urls.failure = UrlOpenFailure.declined;

      final outcome = await reader('1').openUrl('https://example.com');

      expect(
        outcome,
        isA<UrlOpenFailed>().having(
          (o) => o.message,
          'message',
          CardReaderMessage.linkOpenFailed,
        ),
      );
    });
  });
}
