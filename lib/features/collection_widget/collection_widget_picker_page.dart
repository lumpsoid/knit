import 'package:flutter/material.dart';
import 'package:knit/features/collection_widget/collection_widget_message_text.dart';
import 'package:knit/features/collection_widget/collection_widget_picker_controller.dart';
import 'package:knit/features/collection_widget/collection_widget_picker_outcomes.dart';
import 'package:knit/features/collection_widget/collection_widget_picker_state.dart';
import 'package:knit/features/collection_widget/collection_widget_targets_repository.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/collection_widgets/collection_widgets.dart';
import 'package:knit/shared/collections/models/collection_title.dart';
import 'package:knit/ui/collection_picker.dart';

/// Picks the collection home-screen widget [widgetId] opens. Pops with true
/// once the widget is bound, or null when dismissed.
class CollectionWidgetPickerPage extends StatefulWidget {
  const CollectionWidgetPickerPage({
    super.key,
    required this.widgetId,
    required this.targets,
    required this.widgets,
  });

  final int widgetId;
  final CollectionWidgetTargetsRepository targets;
  final CollectionWidgets widgets;

  static Route<bool> route({
    required int widgetId,
    required CollectionWidgetTargetsRepository targets,
    required CollectionWidgets widgets,
  }) => MaterialPageRoute<bool>(
    fullscreenDialog: true,
    builder: (_) => CollectionWidgetPickerPage(
      widgetId: widgetId,
      targets: targets,
      widgets: widgets,
    ),
  );

  @override
  State<CollectionWidgetPickerPage> createState() =>
      _CollectionWidgetPickerPageState();
}

class _CollectionWidgetPickerPageState
    extends State<CollectionWidgetPickerPage> {
  late final CollectionWidgetPickerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = CollectionWidgetPickerController(
      widgetId: widget.widgetId,
      targets: widget.targets,
      widgets: widget.widgets,
    )..load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _choose(CollectionTitle target) async {
    final outcome = await _controller.choose(target);
    if (!mounted) return;
    switch (outcome) {
      case WidgetBound():
        Navigator.of(context).pop(true);
      case BindRefused():
        break;
      case BindFailed(:final message):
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
          title: l10n.collectionWidgetPickTitle,
          titles: switch (state) {
            PickerReady() => state.visible,
            PickerLoading() || PickerLoadFailed() => null,
          },
          loadFailed: state is PickerLoadFailed,
          emptyText: switch (state) {
            PickerReady(:final targets) when targets.isNotEmpty =>
              l10n.collectionPickerNoMatches,
            _ => l10n.collectionWidgetEmpty,
          },
          busy: state is PickerReady && state.binding,
          onQueryChanged: _controller.filter,
          onPick: _choose,
          onRetry: _controller.load,
        );
      },
    );
  }
}
