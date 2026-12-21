import 'package:knit/shared/collections/models/collection_title.dart';

/// What the widget picker shows.
sealed class CollectionWidgetPickerState {
  const CollectionWidgetPickerState();
}

/// The collections are being read.
final class PickerLoading extends CollectionWidgetPickerState {
  const PickerLoading();
}

/// Reading the collections failed.
final class PickerLoadFailed extends CollectionWidgetPickerState {
  const PickerLoadFailed();
}

/// The collections to bind the widget to, narrowed by the typed [query];
/// [binding] while a bind runs.
final class PickerReady extends CollectionWidgetPickerState {
  const PickerReady(this.targets, {this.query = '', this.binding = false});

  final List<CollectionTitle> targets;
  final String query;
  final bool binding;

  /// The [targets] the filter keeps.
  List<CollectionTitle> get visible => [
    for (final t in targets)
      if (t.matches(query)) t,
  ];

  PickerReady withQuery(String query) =>
      PickerReady(targets, query: query, binding: binding);

  PickerReady withBinding(bool binding) =>
      PickerReady(targets, query: query, binding: binding);
}
