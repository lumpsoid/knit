import 'package:flutter/material.dart';
import 'package:knit/features/share_capture/share_capture_controller.dart';
import 'package:knit/features/share_capture/share_capture_message_text.dart';
import 'package:knit/features/share_capture/share_capture_outcomes.dart';
import 'package:knit/features/share_capture/share_capture_repository.dart';
import 'package:knit/features/share_capture/share_capture_state.dart';
import 'package:knit/features/share_capture/widgets/shared_preview.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/collections/models/collection_title.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';
import 'package:knit/ui/collection_picker.dart';
import 'package:knit/ui/new_collection_bar.dart';
import 'package:knit/ui/new_collection_choice.dart';

/// The share-sheet capture screen (§4.7): previews what another app shared and
/// lets the user pick a collection, or create one, to save it into. Pops
/// with [SharedItemsSaved], or null when dismissed.
class ShareCapturePage extends StatefulWidget {
  const ShareCapturePage({
    super.key,
    required this.items,
    required this.repository,
  });

  final List<SharedItem> items;
  final ShareCaptureRepository repository;

  static Route<SharedItemsSaved> route({
    required List<SharedItem> items,
    required ShareCaptureRepository repository,
  }) => MaterialPageRoute<SharedItemsSaved>(
    fullscreenDialog: true,
    builder: (_) => ShareCapturePage(items: items, repository: repository),
  );

  @override
  State<ShareCapturePage> createState() => _ShareCapturePageState();
}

class _ShareCapturePageState extends State<ShareCapturePage> {
  late final ShareCaptureController _controller;

  /// The "New collection" row the title line grows out of.
  final _newRowKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _controller = ShareCaptureController(
      items: widget.items,
      repository: widget.repository,
    )..load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _saveTo(CollectionTitle target) =>
      _finish(_controller.saveTo(target));

  /// The "New collection" row grows into the title line (§4.1). A title that
  /// reads like an existing collection offers to save there instead.
  Future<void> _saveToNew() async {
    final ready = _controller.state;
    if (ready is! ShareCaptureReady) return;
    final box = _newRowKey.currentContext?.findRenderObject();
    final choice = await showNewCollectionBar(
      context,
      origin: box is RenderBox
          ? box.localToGlobal(Offset.zero) & box.size
          : null,
      originColor: Theme.of(context).colorScheme.surface,
      originRadius: 0,
      similarTo: ready.similarTo,
      existingActionLabel: AppLocalizations.of(context).newCollectionSaveThere,
    );
    if (!mounted) return;
    switch (choice) {
      case NewCollectionCreate(:final title):
        await _finish(_controller.saveToNew(title));
      case NewCollectionUseExisting(:final collectionId):
        if (ready.target(collectionId) case final target?) {
          await _saveTo(target);
        }
      case null:
        break;
    }
  }

  Future<void> _finish(Future<SaveOutcome> save) async {
    final outcome = await save;
    if (!mounted) return;
    switch (outcome) {
      case SharedItemsSaved():
        Navigator.of(context).pop(outcome);
      case SaveRefused():
        break;
      case SaveFailed(:final message):
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message.text(context))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final state = _controller.state;
        return CollectionPicker(
          title: l10n.shareCaptureTitle,
          titles: switch (state) {
            ShareCaptureReady() => state.visible,
            ShareCaptureLoading() || ShareCaptureLoadFailed() => null,
          },
          loadFailed: state is ShareCaptureLoadFailed,
          emptyText: switch (state) {
            ShareCaptureReady(:final targets) when targets.isNotEmpty =>
              l10n.collectionPickerNoMatches,
            _ => l10n.shareCaptureEmpty,
          },
          busy: state is ShareCaptureReady && state.saving,
          onQueryChanged: _controller.filter,
          onPick: _saveTo,
          onRetry: _controller.load,
          header: SharedPreview(items: widget.items),
          leading: ListTile(
            key: _newRowKey,
            leading: const Icon(Icons.add),
            title: Text(l10n.shareCaptureNewCollection),
            onTap: _saveToNew,
          ),
        );
      },
    );
  }
}
