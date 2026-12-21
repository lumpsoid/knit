import 'package:flutter/material.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/collections/models/collection_title.dart';

/// A full-screen collection picker: a close button, a filter field and the
/// collections to pick from, with a progress bar while the pick is saved.
///
/// Plain values in, callbacks out. [titles] are the rows left after the
/// filter, null while loading; [loadFailed] shows Retry instead. [emptyText]
/// is shown when no row is left.
class CollectionPicker extends StatelessWidget {
  const CollectionPicker({
    super.key,
    required this.title,
    required this.titles,
    required this.loadFailed,
    required this.emptyText,
    required this.busy,
    required this.onQueryChanged,
    required this.onPick,
    required this.onRetry,
    this.header,
    this.leading,
  });

  final String title;
  final List<CollectionTitle>? titles;
  final bool loadFailed;
  final String emptyText;

  /// A pick is being saved: the bar shows progress and taps are ignored.
  final bool busy;

  final ValueChanged<String> onQueryChanged;
  final ValueChanged<CollectionTitle> onPick;
  final VoidCallback onRetry;

  /// Shown above the filter field.
  final Widget? header;

  /// A row between the filter field and the collections ("New collection").
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.actionCancel,
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(title),
        bottom: busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: AbsorbPointer(
        absorbing: busy,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?header,
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                onChanged: onQueryChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: l10n.collectionPickerSearchHint,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            ?leading,
            const Divider(height: 1),
            Expanded(child: _rows(l10n)),
          ],
        ),
      ),
    );
  }

  Widget _rows(AppLocalizations l10n) {
    if (loadFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.collectionPickerLoadError),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: Text(l10n.actionRetry)),
          ],
        ),
      );
    }
    final rows = titles;
    if (rows == null) return const Center(child: CircularProgressIndicator());
    if (rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(emptyText, textAlign: TextAlign.center),
        ),
      );
    }
    return ListView.builder(
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final row = rows[i];
        return ListTile(
          leading: const Icon(Icons.collections_bookmark_outlined),
          title: Text(row.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () => onPick(row),
        );
      },
    );
  }
}
