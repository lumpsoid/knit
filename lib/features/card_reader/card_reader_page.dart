import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:knit/core/emphasized/emphasized_palette.dart';
import 'package:knit/core/settled/settled_palette.dart';
import 'package:knit/features/card_reader/card_reader_controller.dart';
import 'package:knit/features/card_reader/card_reader_message_text.dart';
import 'package:knit/features/card_reader/card_reader_outcomes.dart';
import 'package:knit/features/card_reader/card_reader_repository.dart';
import 'package:knit/features/card_reader/card_reader_route.dart';
import 'package:knit/features/card_reader/card_reader_state.dart';
import 'package:knit/features/card_reader/models/reader_note.dart';
// Moves to `lib/ui/` with the card view pieces (vc-arch-07).
import 'package:knit/features/collection/presentation/widgets/card_selectable_text.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/url_opener/url_opener.dart';

/// Full-screen reader for one card (§4.10): the whole text, selectable, with
/// the links in it tappable. The app bar shows the word count and copies the
/// whole text; Edit pops with [CardReaderExit.edit] and Split with
/// [CardReaderExit.split], each where the note offers it.
final class CardReaderPage extends StatefulWidget {
  const CardReaderPage({
    super.key,
    required this.cardId,
    required this.cards,
    required this.urls,
  });

  final String cardId;
  final CardReaderRepository cards;
  final UrlOpener urls;

  @override
  State<CardReaderPage> createState() => _CardReaderPageState();
}

final class _CardReaderPageState extends State<CardReaderPage> {
  late final CardReaderController _reader;

  @override
  void initState() {
    super.initState();
    _reader = CardReaderController(
      cardId: widget.cardId,
      cards: widget.cards,
      urls: widget.urls,
    );
    unawaited(_reader.load());
  }

  @override
  void dispose() {
    _reader.dispose();
    super.dispose();
  }

  Future<void> _openUrl(String url) async {
    final outcome = await _reader.openUrl(url);
    if (!mounted) return;
    switch (outcome) {
      case UrlOpened():
        break;
      case UrlOpenFailed(:final message):
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message.text(context))));
    }
  }

  /// Puts [text] on the clipboard and confirms with [message].
  Future<void> _copy(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _reader,
      builder: (context, _) {
        final state = _reader.state;
        return Scaffold(
          appBar: _appBar(context, state),
          body: _body(context, state),
        );
      },
    );
  }

  PreferredSizeWidget _appBar(BuildContext context, CardReaderState state) {
    final l10n = AppLocalizations.of(context);
    if (state is! CardReaderLoaded) return AppBar();
    final note = state.note;
    return AppBar(
      title: Text(l10n.cardReaderWords(note.wordCount)),
      actions: [
        IconButton(
          icon: const Icon(Icons.copy),
          tooltip: l10n.cardReaderCopyAll,
          onPressed: () => _copy(note.text, l10n.collectionCopied),
        ),
        if (note.canEdit)
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: l10n.collectionActionEdit,
            onPressed: () => Navigator.of(context).pop(CardReaderExit.edit),
          ),
        if (note.canSplit)
          IconButton(
            icon: const Icon(Icons.call_split),
            tooltip: l10n.collectionActionSplit,
            onPressed: () => Navigator.of(context).pop(CardReaderExit.split),
          ),
      ],
    );
  }

  Widget _body(BuildContext context, CardReaderState state) {
    final l10n = AppLocalizations.of(context);
    return switch (state) {
      CardReaderLoading() => const Center(child: CircularProgressIndicator()),
      CardReaderGone() => Center(child: Text(l10n.cardReaderGone)),
      CardReaderFailed() => Center(child: Text(l10n.cardReaderFailed)),
      CardReaderLoaded(:final note) => _noteBody(context, note),
    };
  }

  Widget _noteBody(BuildContext context, ReaderNote note) {
    final theme = Theme.of(context);
    Widget text = CardSelectableText(
      note.text,
      style: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
      onOpenUrl: _openUrl,
      onCopyUrl: (url) =>
          _copy(url, AppLocalizations.of(context).collectionLinkCopied),
    );
    if (note.settled) {
      text = Opacity(opacity: 1 - SettledPalette.contentFade, child: text);
    }
    if (note.emphasized) {
      text = DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              width: 3,
              color: EmphasizedPalette.frame(theme.brightness),
            ),
          ),
        ),
        child: Padding(padding: const EdgeInsets.only(left: 16), child: text),
      );
    }
    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: text,
          ),
        ),
      ),
    );
  }
}
