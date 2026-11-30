import 'package:flutter/material.dart';
import 'package:knit/core/notes/notes.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The "open full screen" affordance for a text field (§4.2/§4.3). It shows
/// only once the text is long enough for the full-screen editor
/// ([LongText.wantsEditor]) and hides itself otherwise.
class ExpandTextButton extends StatelessWidget {
  const ExpandTextButton({
    required this.controller,
    required this.onPressed,
    super.key,
  });

  final TextEditingController controller;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!LongText.wantsEditor(controller.text)) {
          return const SizedBox.shrink();
        }
        return IconButton(
          icon: const Icon(Icons.open_in_full),
          tooltip: AppLocalizations.of(context).textEditorExpand,
          onPressed: onPressed,
        );
      },
    );
  }
}
