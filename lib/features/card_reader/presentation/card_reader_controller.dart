import 'package:knit/core/notes/notes.dart';
import 'package:knit/features/card_reader/domain/domain.dart';
import 'package:knit/features/card_reader/presentation/card_reader_route_args.dart';
import 'package:knit/features/card_reader/presentation/card_reader_state.dart';
import 'package:knit/features/collection/domain/link_launcher.dart';
import 'package:logging/logging.dart';

/// What the reader hands back to its origin when it closes (§4.10): Edit
/// opens Card Edit on the card, Split opens the split sheet (§4.2).
enum CardReaderExit { edit, split }

/// The card reader's input object (§4.10): loads the card the Collection
/// carrier named, through the [CardReaderReadRepository], and keeps the result
/// in [state]. Opens links through the injected [LinkLauncher]. One per page
/// instance — the page disposes it.
class CardReaderController {
  CardReaderController({
    required CardReaderReadRepository readRepository,
    required CardReaderRouteArgs routeArgs,
    required LinkLauncher links,
    Logger? logger,
  }) : _read = readRepository,
       _links = links,
       _cardId = routeArgs.cardId,
       _canEdit = routeArgs.canEdit,
       _log = logger ?? Logger('knit.card_reader');

  final CardReaderReadRepository _read;
  final LinkLauncher _links;
  final String _cardId;
  final bool _canEdit;
  final Logger _log;

  final CardReaderState state = CardReaderState();

  /// Whether the reader offers Edit (the card's collection is own).
  bool get canEdit => _canEdit;

  /// The words in the card's text, for the app bar.
  int get wordCount => LongText.wordCount(state.note?.text ?? '');

  /// Whether the reader offers Split (§4.2): the card is own, a plain text
  /// card, and its text splits into at least two cards.
  bool get canSplit {
    final note = state.note;
    return _canEdit &&
        note != null &&
        note.plainText &&
        NoteSplitter.canSplit(note.text);
  }

  /// Read the card. A missing or deleted card shows as gone; any other read
  /// failure is logged and shows as failed.
  Future<void> load() async {
    final result = await _read.read(_cardId);
    result.fold((note) => state.showNote(note), (failure) {
      switch (failure) {
        case CardReaderNotFound():
          state.showGone();
        case CardReaderReadFailure():
          _log.severe(
            'card reader load failed',
            failure.error,
            failure.stackTrace,
          );
          state.showFailed();
      }
    });
  }

  /// Open a link's [url] in the browser; false when it couldn't be opened.
  Future<bool> openUrl(String url) async =>
      (await _links.open(url)).fold((_) => true, (failure) {
        _log.warning('card reader link open failed', failure);
        return false;
      });

  void dispose() => state.dispose();
}
