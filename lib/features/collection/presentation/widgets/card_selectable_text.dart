import 'package:flutter/material.dart';
import 'package:knit/features/collection/presentation/widgets/card_text_selection.dart';

/// A card's content text, selectable in place. It reports its selection to
/// [selection] so the feed can apply the tap rule (§4.2).
class CardSelectableText extends StatefulWidget {
  const CardSelectableText(
    this.text, {
    super.key,
    this.style,
    this.onTap,
    this.selection,
  });

  final String text;
  final TextStyle? style;
  final VoidCallback? onTap;
  final CardTextSelection? selection;

  @override
  State<CardSelectableText> createState() => _CardSelectableTextState();
}

class _CardSelectableTextState extends State<CardSelectableText> {
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(CardSelectableText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selection != widget.selection) {
      oldWidget.selection?.hidden(this);
    }
  }

  @override
  void dispose() {
    widget.selection?.hidden(this);
    _focus.removeListener(_focusChanged);
    _focus.dispose();
    super.dispose();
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
    if (selection.isCollapsed) {
      widget.selection?.hidden(this);
    } else {
      widget.selection?.showing(this, _focus.unfocus);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SelectableText(
      widget.text,
      focusNode: _focus,
      style: widget.style,
      onTap: widget.onTap,
      onSelectionChanged: _selectionChanged,
    );
  }
}
