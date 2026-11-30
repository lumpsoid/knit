import 'package:flutter/material.dart';
import 'package:knit/core/notes/notes.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The split sheet (§4.2): previews how a long text cuts into cards, with a
/// toggle between each two parts to merge them back together. Confirming pops
/// the card texts, [SplitPlan.pieces], which the Collection writes as cards.
class SplitCardSheet extends StatefulWidget {
  const SplitCardSheet({super.key, required this.text});

  /// The card's text to split.
  final String text;

  @override
  State<SplitCardSheet> createState() => _SplitCardSheetState();
}

class _SplitCardSheetState extends State<SplitCardSheet> {
  late SplitPlan _plan;

  @override
  void initState() {
    super.initState();
    _plan = SplitPlan.of(widget.text);
  }

  void _toggle(int gap) => setState(() => _plan = _plan.toggle(gap));

  /// Whether part [index] sits in a merged run, so it is drawn joined.
  bool _joined(int index) =>
      (index > 0 && _plan.isMerged(index - 1)) ||
      (index < _plan.parts.length - 1 && _plan.isMerged(index));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final parts = _plan.parts;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.splitSheetTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < parts.length; i++) ...[
                      _part(theme, parts[i], joined: _joined(i)),
                      if (i < parts.length - 1) _gapToggle(l10n, i),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _plan.splits
                  ? () => Navigator.of(context).pop(_plan.pieces)
                  : null,
              child: Text(l10n.splitSheetConfirm(_plan.pieces.length)),
            ),
          ],
        ),
      ),
    );
  }

  /// One part as a card, showing up to six lines of it.
  Widget _part(ThemeData theme, String text, {required bool joined}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(
          color: joined
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text, maxLines: 6, overflow: TextOverflow.ellipsis),
    );
  }

  /// The toggle between parts [gap] and gap + 1: Merge while apart, Keep apart
  /// once merged.
  Widget _gapToggle(AppLocalizations l10n, int gap) {
    final merged = _plan.isMerged(gap);
    return Center(
      child: TextButton.icon(
        onPressed: () => _toggle(gap),
        icon: Icon(merged ? Icons.call_split : Icons.merge),
        label: Text(merged ? l10n.splitSheetUnmerge : l10n.splitSheetMerge),
      ),
    );
  }
}
