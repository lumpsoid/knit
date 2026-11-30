import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:knit/core/emphasized/emphasized_palette.dart';
import 'package:knit/core/settled/settled_palette.dart';
import 'package:knit/features/card_reader/domain/domain.dart';
import 'package:knit/features/card_reader/presentation/card_reader_controller.dart';
import 'package:knit/features/card_reader/presentation/card_reader_state.dart';
import 'package:knit/features/collection/presentation/widgets/card_selectable_text.dart';
import 'package:knit/l10n/app_localizations.dart';

/// Full-screen reader for one card (§4.10): the whole text, selectable, with
/// the links in it tappable. The app bar shows the word count and copies the
/// whole text; Edit (own collections only) pops with [CardReaderExit.edit],
/// and Split (where [CardReaderController.canSplit]) with
/// [CardReaderExit.split]. Takes ownership of [controller] and disposes it
/// with the page.
class CardReaderPage extends StatefulWidget {
  const CardReaderPage({super.key, required this.controller});

  final CardReaderController controller;

  /// Pops with [CardReaderExit.edit] or [CardReaderExit.split] when chosen;
  /// Back pops with null.
  static Route<CardReaderExit> route(CardReaderController controller) =>
      MaterialPageRoute<CardReaderExit>(
        builder: (_) => CardReaderPage(controller: controller),
      );

  @override
  State<CardReaderPage> createState() => _CardReaderPageState();
}

class _CardReaderPageState extends State<CardReaderPage> {
  CardReaderController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    unawaited(_controller.load());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Open a link's [url]; a failure shows a snackbar.
  Future<void> _openUrl(String url) async {
    final opened = await _controller.openUrl(url);
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).collectionLinkOpenFailed),
      ),
    );
  }

  /// Put [text] on the clipboard and confirm with [message].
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
      listenable: _controller.state,
      builder: (context, _) => Scaffold(
        appBar: _appBar(context, _controller.state),
        body: _body(context, _controller.state),
      ),
    );
  }

  PreferredSizeWidget _appBar(BuildContext context, CardReaderState state) {
    final l10n = AppLocalizations.of(context);
    final note = state.note;
    return AppBar(
      title: note == null
          ? null
          : Text(l10n.cardReaderWords(_controller.wordCount)),
      actions: [
        if (note != null) ...[
          IconButton(
            icon: const Icon(Icons.copy),
            tooltip: l10n.cardReaderCopyAll,
            onPressed: () => _copy(note.text, l10n.collectionCopied),
          ),
          if (_controller.canEdit)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: l10n.collectionActionEdit,
              onPressed: () => Navigator.of(context).pop(CardReaderExit.edit),
            ),
          if (_controller.canSplit)
            IconButton(
              icon: const Icon(Icons.call_split),
              tooltip: l10n.collectionActionSplit,
              onPressed: () => Navigator.of(context).pop(CardReaderExit.split),
            ),
        ],
      ],
    );
  }

  Widget _body(BuildContext context, CardReaderState state) {
    final l10n = AppLocalizations.of(context);
    final note = state.note;
    switch (state.status) {
      case CardReaderStatus.loading:
        return const Center(child: CircularProgressIndicator());
      case CardReaderStatus.gone:
        return Center(child: Text(l10n.cardReaderGone));
      case CardReaderStatus.failed:
        return Center(child: Text(l10n.cardReaderFailed));
      case CardReaderStatus.ready:
        return note == null
            ? const SizedBox.shrink()
            : _noteBody(context, note);
    }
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
