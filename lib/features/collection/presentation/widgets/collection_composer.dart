import 'package:flutter/material.dart';
import 'package:knit/core/text_editor/text_editor.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/features/collection/presentation/widgets/composer_previews.dart';

class CollectionComposer extends StatelessWidget {
  const CollectionComposer({
    super.key,
    required this.controller,
    this.focusNode,
    this.autofocus = false,
    required this.pendingImages,
    this.pendingImagesSize = 0,
    this.optimizeImage = false,
    this.optimizedImageSize,
    this.optimizingImage = false,
    this.imageAlreadySmall = false,
    this.onOptimizeImageChanged,
    required this.pendingFileName,
    required this.hasPendingAudio,
    required this.onSend,
    required this.onExpand,
    required this.onAttach,
    required this.onAddImages,
    required this.onRemoveImage,
    required this.onClearFile,
    required this.onClearAudio,
  });
  final TextEditingController controller;
  final FocusNode? focusNode;

  /// Focus the text field (keyboard up) as soon as the composer shows.
  final bool autofocus;

  /// The photos the user picked but hasn't sent yet; empty ⇒ no preview.
  final List<PendingImageThumb> pendingImages;

  /// Their total byte size as picked.
  final int pendingImagesSize;

  /// The staged photos' "Optimize size" state (see [PendingImagesPreview]);
  /// [onOptimizeImageChanged] is null when no format can be optimized.
  final bool optimizeImage;
  final int? optimizedImageSize;
  final bool optimizingImage;
  final bool imageAlreadySmall;
  final ValueChanged<bool>? onOptimizeImageChanged;

  /// Name of a file the user picked but hasn't sent yet; null ⇒ no preview.
  final String? pendingFileName;

  /// Whether a recorded-but-unsent audio clip is staged (shows its preview chip).
  final bool hasPendingAudio;
  final VoidCallback onSend;

  /// Opens the text in the full-screen editor; the ⤢ button shows once the
  /// text is long ([ExpandTextButton]).
  final VoidCallback onExpand;

  /// "+": opens the attach sheet.
  final VoidCallback onAttach;

  /// Pick more photos to join the staged ones (the "+" tile after them).
  final VoidCallback onAddImages;
  final ValueChanged<int> onRemoveImage;
  final VoidCallback onClearFile;
  final VoidCallback onClearAudio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (pendingImages.isNotEmpty)
              PendingImagesPreview(
                images: pendingImages,
                size: pendingImagesSize,
                onRemove: onRemoveImage,
                // The attach sheet opens again; what is picked joins these.
                onAdd: onAddImages,
                optimize: optimizeImage,
                optimizedSize: optimizedImageSize,
                optimizing: optimizingImage,
                alreadySmall: imageAlreadySmall,
                onOptimizeChanged: onOptimizeImageChanged,
              ),
            if (hasPendingAudio) PendingAudioPreview(onClear: onClearAudio),
            if (pendingFileName != null)
              PendingFilePreview(name: pendingFileName!, onClear: onClearFile),
            Row(
              children: [
                IconButton(
                  tooltip: l10n.collectionAttachTooltip,
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: onAttach,
                ),
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    autofocus: autofocus,
                    minLines: 1,
                    maxLines: 5,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    decoration: InputDecoration(
                      hintText: l10n.collectionComposerHint,
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                    ),
                  ),
                ),
                ExpandTextButton(controller: controller, onPressed: onExpand),
                // While the photo is being optimized the send waits; the
                // button says so instead of silently doing nothing.
                optimizingImage
                    ? IconButton(
                        tooltip: l10n.collectionImageOptimizing,
                        onPressed: null,
                        icon: const SizedBox.square(
                          dimension: 24,
                          child: Padding(
                            padding: EdgeInsets.all(2),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      )
                    : IconButton(
                        tooltip: l10n.collectionSendTooltip,
                        icon: const Icon(Icons.send),
                        onPressed: onSend,
                      ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
