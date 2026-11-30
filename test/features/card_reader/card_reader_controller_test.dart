import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/card_reader/card_reader.dart';
import 'package:knit/features/collection/domain/collection_failure.dart';
import 'package:knit/features/collection/domain/link_launcher.dart';
import 'package:result_dart/result_dart.dart';

/// A read port that answers with one canned result and records the card id
/// it was asked for.
class _FakeRead implements CardReaderReadRepository {
  _FakeRead(this.answer);

  final Result<ReaderNote, CardReaderFailure> answer;
  String? readCardId;

  @override
  Future<Result<ReaderNote, CardReaderFailure>> read(String cardId) async {
    readCardId = cardId;
    return answer;
  }
}

/// A launcher that records every url it was asked to open, and succeeds.
class _FakeLauncher implements LinkLauncher {
  final List<String> opened = [];

  @override
  Future<Result<void, CollectionFailure>> open(String url) async {
    opened.add(url);
    return const Ok<void, CollectionFailure>(null);
  }
}

const _note = ReaderNote(
  cardId: 'card-1',
  text: 'one two three',
  plainText: true,
  settled: false,
  emphasized: false,
);

CardReaderController _controller({
  required CardReaderReadRepository read,
  String cardId = 'card-1',
  bool canEdit = true,
  LinkLauncher? links,
}) {
  final routeArgs = InMemoryCardReaderRouteArgsStore()
    ..open(cardId: cardId, canEdit: canEdit);
  return CardReaderController(
    readRepository: read,
    routeArgs: routeArgs,
    links: links ?? _FakeLauncher(),
  );
}

void main() {
  test('load shows the card with its word count', () async {
    final read = _FakeRead(const Ok(_note));
    final controller = _controller(read: read);

    await controller.load();

    expect(read.readCardId, 'card-1');
    expect(controller.state.status, CardReaderStatus.ready);
    expect(controller.state.note?.text, 'one two three');
    expect(controller.wordCount, 3);
    controller.dispose();
  });

  test('a missing card loads as gone', () async {
    final controller = _controller(
      read: _FakeRead(const Failure(CardReaderNotFound())),
    );

    await controller.load();

    expect(controller.state.status, CardReaderStatus.gone);
    expect(controller.state.note, isNull);
    controller.dispose();
  });

  test('a read failure loads as failed', () async {
    final controller = _controller(
      read: _FakeRead(Failure(CardReaderReadFailure(StateError('boom')))),
    );

    await controller.load();

    expect(controller.state.status, CardReaderStatus.failed);
    expect(controller.state.note, isNull);
    controller.dispose();
  });

  test('canEdit comes from the route args', () {
    final read = _FakeRead(const Ok(_note));
    final own = _controller(read: read, canEdit: true);
    final imported = _controller(read: read, canEdit: false);

    expect(own.canEdit, isTrue);
    expect(imported.canEdit, isFalse);
    own.dispose();
    imported.dispose();
  });

  test('openUrl hands the url to the launcher', () async {
    final links = _FakeLauncher();
    final controller = _controller(
      read: _FakeRead(const Ok(_note)),
      links: links,
    );

    expect(await controller.openUrl('https://example.com'), isTrue);
    expect(links.opened, ['https://example.com']);
    controller.dispose();
  });
}
