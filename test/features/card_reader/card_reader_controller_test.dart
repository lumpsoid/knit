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

/// Whether the reader offers Split once [note] is loaded.
Future<bool> _splitOffered(ReaderNote note, {bool canEdit = true}) async {
  final controller = _controller(read: _FakeRead(Ok(note)), canEdit: canEdit);
  await controller.load();
  final offered = controller.canSplit;
  controller.dispose();
  return offered;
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

  test('canSplit: own, plain, two or more paragraphs', () async {
    const twoParagraphs = ReaderNote(
      cardId: 'card-1',
      text: 'one\n\ntwo',
      plainText: true,
      settled: false,
      emphasized: false,
    );
    expect(await _splitOffered(twoParagraphs), isTrue);
  });

  test('canSplit is false when read-only', () async {
    const twoParagraphs = ReaderNote(
      cardId: 'card-1',
      text: 'one\n\ntwo',
      plainText: true,
      settled: false,
      emphasized: false,
    );
    expect(await _splitOffered(twoParagraphs, canEdit: false), isFalse);
  });

  test('canSplit is false when the card is not plain text', () async {
    const withAttachment = ReaderNote(
      cardId: 'card-1',
      text: 'one\n\ntwo',
      plainText: false,
      settled: false,
      emphasized: false,
    );
    expect(await _splitOffered(withAttachment), isFalse);
  });

  test('canSplit is false for one paragraph', () async {
    const oneParagraph = ReaderNote(
      cardId: 'card-1',
      text: 'one\ntwo',
      plainText: true,
      settled: false,
      emphasized: false,
    );
    expect(await _splitOffered(oneParagraph), isFalse);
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
