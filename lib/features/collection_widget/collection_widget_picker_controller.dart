import 'package:flutter/foundation.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/collection_widget/collection_widget_message.dart';
import 'package:knit/features/collection_widget/collection_widget_picker_outcomes.dart';
import 'package:knit/features/collection_widget/collection_widget_picker_state.dart';
import 'package:knit/features/collection_widget/collection_widget_targets_repository.dart';
import 'package:knit/shared/collection_widgets/collection_widgets.dart';
import 'package:knit/shared/collections/models/collection_title.dart';

/// The widget picker: the collections a placed home-screen widget can open,
/// and binding widget [_widgetId] to the chosen one.
final class CollectionWidgetPickerController extends ChangeNotifier {
  CollectionWidgetPickerController({
    required int widgetId,
    required CollectionWidgetTargetsRepository targets,
    required CollectionWidgets widgets,
  }) : _widgetId = widgetId,
       _targets = targets,
       _widgets = widgets;

  final int _widgetId;
  final CollectionWidgetTargetsRepository _targets;
  final CollectionWidgets _widgets;
  bool _disposed = false;

  CollectionWidgetPickerState _state = const PickerLoading();
  CollectionWidgetPickerState get state => _state;

  void _emit(CollectionWidgetPickerState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Reads the collections into [state]: ready, or failed. Never throws.
  Future<void> load() async {
    _emit(const PickerLoading());
    switch (await _targets.targets()) {
      case Ok(:final value):
        _emit(PickerReady(value));
      case Err():
        _emit(const PickerLoadFailed());
    }
  }

  /// Narrows the collections shown to those matching [query].
  void filter(String query) {
    final current = _state;
    if (current is PickerReady && current.query != query) {
      _emit(current.withQuery(query));
    }
  }

  /// Binds the widget to [target]. Refuses while nothing is loaded or a bind
  /// runs. Never throws.
  Future<BindOutcome> choose(CollectionTitle target) async {
    final current = _state;
    if (current is! PickerReady || current.binding) return const BindRefused();
    _emit(current.withBinding(true));

    final result = await _widgets.bind(
      _widgetId,
      collectionId: target.collectionId,
      title: target.title,
    );
    final after = _state;
    if (after is PickerReady) _emit(after.withBinding(false));
    return switch (result) {
      Ok() => const WidgetBound(),
      Err() => const BindFailed(CollectionWidgetMessage.bindFailed),
    };
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
