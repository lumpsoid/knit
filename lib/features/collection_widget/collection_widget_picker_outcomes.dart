import 'package:knit/features/collection_widget/collection_widget_message.dart';

/// What [CollectionWidgetPickerController.choose] did.
sealed class BindOutcome {
  const BindOutcome();
}

/// The widget is bound and redrawn.
final class WidgetBound extends BindOutcome {
  const WidgetBound();
}

/// Not started: nothing is loaded, or a bind is running.
final class BindRefused extends BindOutcome {
  const BindRefused();
}

final class BindFailed extends BindOutcome {
  const BindFailed(this.message);

  final CollectionWidgetMessage message;
}
