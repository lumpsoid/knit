import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:knit/features/collection/domain/text_links.dart';
import 'package:knit/features/collection/presentation/widgets/card_text_selection.dart';

/// A card's content text, selectable in place. It reports its selection to
/// [selection] so the feed can apply the tap rule (§4.2). Its http(s) URLs
/// render as links: a tap opens one through [onOpenUrl], and a long-press
/// copies one through [onCopyUrl] in place of selecting words.
class CardSelectableText extends StatefulWidget {
  const CardSelectableText(
    this.text, {
    super.key,
    this.style,
    this.onTap,
    this.selection,
    this.onOpenUrl,
    this.onCopyUrl,
  });

  final String text;
  final TextStyle? style;
  final VoidCallback? onTap;
  final CardTextSelection? selection;

  /// A tap on a URL in [text] (§4.2).
  final ValueChanged<String>? onOpenUrl;

  /// A long-press on a URL in [text] (§4.2).
  final ValueChanged<String>? onCopyUrl;

  @override
  State<CardSelectableText> createState() => _CardSelectableTextState();
}

/// One run of the text, where it starts, and for a URL the recognizer that
/// opens it.
final class _Span {
  const _Span(this.run, this.start, this.tap);

  final TextRun run;
  final int start;
  final TapGestureRecognizer? tap;
}

class _CardSelectableTextState extends State<CardSelectableText> {
  final FocusNode _focus = FocusNode();
  late List<_Span> _spans;

  /// Set once a press copies a URL, so the long-press moves of that same press
  /// copy nothing more. Cleared on the next pointer-down.
  bool _urlCopiedThisPress = false;

  /// Bumped to rebuild a fresh SelectableText after a URL copy (see [build]).
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
    _spans = _spansOf(widget.text);
  }

  @override
  void didUpdateWidget(CardSelectableText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selection != widget.selection) {
      oldWidget.selection?.hidden(this);
    }
    if (oldWidget.text != widget.text) {
      _disposeSpans();
      _spans = _spansOf(widget.text);
    }
  }

  @override
  void dispose() {
    widget.selection?.hidden(this);
    _focus.removeListener(_focusChanged);
    _focus.dispose();
    _disposeSpans();
    super.dispose();
  }

  void _disposeSpans() {
    for (final span in _spans) {
      span.tap?.dispose();
    }
  }

  /// The runs of [text] with their start offsets. A URL's recognizer reads
  /// [CardSelectableText.onOpenUrl] when it fires, so a rebuilt parent needs
  /// no new spans.
  List<_Span> _spansOf(String text) {
    final spans = <_Span>[];
    var start = 0;
    for (final run in TextLinks.split(text)) {
      final url = run.text;
      final tap = run is UrlTextRun
          ? (TapGestureRecognizer()..onTap = () => widget.onOpenUrl?.call(url))
          : null;
      spans.add(_Span(run, start, tap));
      start += run.text.length;
    }
    return spans;
  }

  /// The URL whose run covers [offset], or null when none does.
  String? _urlAt(int offset) {
    for (final span in _spans) {
      final run = span.run;
      if (run is UrlTextRun &&
          offset >= span.start &&
          offset < span.start + run.text.length) {
        return run.text;
      }
    }
    return null;
  }

  // Losing focus clears SelectableText's own selection without telling us,
  // so the feed's record is dropped here.
  void _focusChanged() {
    if (!_focus.hasFocus) widget.selection?.hidden(this);
  }

  void _selectionChanged(
    TextSelection selection,
    SelectionChangedCause? cause,
  ) {
    final onCopyUrl = widget.onCopyUrl;
    if (cause == SelectionChangedCause.longPress && onCopyUrl != null) {
      // Flutter reports a long-press again on every move of the same press.
      if (_urlCopiedThisPress) {
        widget.selection?.hidden(this);
        _focus.unfocus();
        return;
      }
      final url = _urlAt(selection.baseOffset);
      if (url != null) {
        _urlCopiedThisPress = true;
        widget.selection?.hidden(this);
        _focus.unfocus();
        onCopyUrl(url);
        return;
      }
    }
    if (selection.isCollapsed) {
      widget.selection?.hidden(this);
    } else {
      widget.selection?.showing(this, _focus.unfocus);
    }
  }

  @override
  Widget build(BuildContext context) {
    final linked =
        (widget.onOpenUrl != null || widget.onCopyUrl != null) &&
        TextLinks.hasLinks(widget.text);
    // SelectableText keeps the copied URL selected, and a rekey clears it.
    final Widget text;
    if (!linked) {
      text = SelectableText(
        key: ValueKey(_generation),
        widget.text,
        focusNode: _focus,
        style: widget.style,
        onTap: widget.onTap,
        onSelectionChanged: _selectionChanged,
        contextMenuBuilder: _contextMenu,
      );
    } else {
      final linkStyle = TextStyle(
        color: Theme.of(context).colorScheme.primary,
        decoration: TextDecoration.underline,
      );
      text = SelectableText.rich(
        key: ValueKey(_generation),
        TextSpan(
          children: [
            for (final span in _spans)
              TextSpan(
                text: span.run.text,
                style: span.tap == null ? null : linkStyle,
                recognizer: span.tap,
              ),
          ],
        ),
        focusNode: _focus,
        style: widget.style,
        onTap: widget.onTap,
        onSelectionChanged: _selectionChanged,
        contextMenuBuilder: _contextMenu,
      );
    }
    return Listener(
      onPointerDown: (_) => _urlCopiedThisPress = false,
      onPointerUp: (_) => _rekeyAfterUrlCopy(),
      onPointerCancel: (_) => _rekeyAfterUrlCopy(),
      child: text,
    );
  }

  /// Rebuilds the SelectableText once the press that copied a URL ends, so the
  /// next press starts from no selection. Not done mid-press, so the gesture
  /// in progress is not torn down.
  void _rekeyAfterUrlCopy() {
    if (mounted && _urlCopiedThisPress) {
      setState(() => _generation++);
    }
  }

  /// SelectableText's default toolbar, except that a press which copied a URL
  /// shows none.
  Widget _contextMenu(
    BuildContext context,
    EditableTextState editableTextState,
  ) => _urlCopiedThisPress
      ? const SizedBox.shrink()
      : AdaptiveTextSelectionToolbar.editableText(
          editableTextState: editableTextState,
        );
}
