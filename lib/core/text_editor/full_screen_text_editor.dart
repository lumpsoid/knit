import 'package:flutter/material.dart';

/// A full-screen page that edits a caller-owned [TextEditingController] in
/// place (§4.2/§4.3). The caller keeps the text when the page closes, so back
/// and the action button both leave it as typed; the action button pops `true`
/// (done), back pops `null`.
class FullScreenTextEditor extends StatelessWidget {
  const FullScreenTextEditor({
    required this.controller,
    required this.title,
    required this.actionIcon,
    required this.actionLabel,
    this.hint,
    super.key,
  });

  /// Opens the editor as a full-screen dialog route that pops `true` on done.
  static Route<bool> route({
    required TextEditingController controller,
    required String title,
    required IconData actionIcon,
    required String actionLabel,
    String? hint,
  }) {
    return MaterialPageRoute<bool>(
      fullscreenDialog: true,
      builder: (_) => FullScreenTextEditor(
        controller: controller,
        title: title,
        actionIcon: actionIcon,
        actionLabel: actionLabel,
        hint: hint,
      ),
    );
  }

  final TextEditingController controller;
  final String title;
  final IconData actionIcon;
  final String actionLabel;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            icon: Icon(actionIcon),
            tooltip: actionLabel,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: controller,
                autofocus: true,
                expands: true,
                maxLines: null,
                minLines: null,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                textAlignVertical: TextAlignVertical.top,
                decoration: InputDecoration.collapsed(hintText: hint),
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
