import 'dart:async';

import 'package:flutter/material.dart';
import 'package:knit/core/attachments/presentation/byte_size.dart';
import 'package:knit/features/collection/presentation/collection_composer_state.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The "+" attach sheet (§4.2), messenger-style: a [body] for the current
/// [mode] over a mode row (Gallery · File · Audio · Connection). Once the mode
/// has a selection, [captionBar] takes the mode row's place.
///
/// It opens at [_collapsedFraction] of the screen; tapping or dragging the
/// handle expands it to full height and back.
///
/// Focusing the caption ([captionFocus]) turns it into a full page, like a
/// messenger's: full height with a back bar, the body above the keyboard.
/// From the page, back with a selection asks to discard it; Discard calls
/// [onDiscard], which drops the selection and closes the sheet.
class AttachSheet extends StatefulWidget {
  const AttachSheet({
    super.key,
    required this.mode,
    required this.title,
    required this.body,
    required this.onModeSelected,
    this.locked = false,
    this.captionBar,
    this.captionFocus,
    this.onDiscard,
  });

  final AttachMode mode;
  final String title;
  final Widget body;
  final ValueChanged<AttachMode> onModeSelected;

  /// The mode row ignores taps (a recording is in flight).
  final bool locked;

  /// The caption + send bar; null ⇒ the mode row shows.
  final Widget? captionBar;

  /// The caption field's focus; gaining it turns the sheet into a page.
  final FocusNode? captionFocus;
  final VoidCallback? onDiscard;

  static const double _collapsedFraction = 0.62;

  @override
  State<AttachSheet> createState() => _AttachSheetState();
}

class _AttachSheetState extends State<AttachSheet> {
  bool _expanded = false;

  /// The caption was focused: the sheet is a page until it closes.
  bool _page = false;

  @override
  void initState() {
    super.initState();
    widget.captionFocus?.addListener(_onCaptionFocus);
  }

  @override
  void didUpdateWidget(AttachSheet old) {
    super.didUpdateWidget(old);
    if (old.captionFocus != widget.captionFocus) {
      old.captionFocus?.removeListener(_onCaptionFocus);
      widget.captionFocus?.addListener(_onCaptionFocus);
    }
  }

  @override
  void dispose() {
    widget.captionFocus?.removeListener(_onCaptionFocus);
    super.dispose();
  }

  void _onCaptionFocus() {
    if (!_page && (widget.captionFocus?.hasFocus ?? false)) {
      setState(() => _page = true);
    }
  }

  void _setExpanded(bool expanded) {
    if (expanded != _expanded) setState(() => _expanded = expanded);
  }

  /// Back from the page with a selection: ask before dropping it.
  Future<void> _confirmDiscard() async {
    final l10n = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.collectionAttachDiscardTitle),
        content: Text(l10n.collectionAttachDiscardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.collectionAttachDiscard),
          ),
        ],
      ),
    );
    if (discard == true && mounted) widget.onDiscard?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final full = media.size.height - media.padding.top;
    final height = _expanded || _page
        ? full
        : media.size.height * AttachSheet._collapsedFraction;
    final captionBar = widget.captionBar;
    final title = Text(widget.title, style: theme.textTheme.titleMedium);
    return PopScope(
      canPop: !_page || captionBar == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmDiscard());
      },
      child: Padding(
        // The caption field brings up the keyboard; the sheet rides above it.
        padding: EdgeInsets.only(bottom: keyboard),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          height: (height - keyboard).clamp(240.0, full),
          child: Column(
            children: [
              if (_page)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 20, 4),
                  child: Row(
                    children: [
                      const BackButton(),
                      const SizedBox(width: 4),
                      Expanded(child: title),
                    ],
                  ),
                )
              else ...[
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _setExpanded(!_expanded),
                  onVerticalDragEnd: (details) {
                    final v = details.primaryVelocity ?? 0;
                    if (v < 0) _setExpanded(true);
                    if (v > 0 && _expanded) _setExpanded(false);
                    if (v > 0 && !_expanded) Navigator.of(context).maybePop();
                  },
                  child: const _Handle(),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: title,
                  ),
                ),
              ],
              Expanded(child: widget.body),
              const Divider(height: 1),
              SafeArea(
                top: false,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child:
                      captionBar ??
                      AttachModeRow(
                        selected: widget.mode,
                        locked: widget.locked,
                        onSelected: widget.onModeSelected,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 24,
    child: Center(
      child: Container(
        width: 32,
        height: 4,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.outlineVariant,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    ),
  );
}

/// The attach sheet's mode row: one coloured disc per mode, the [selected] one
/// ringed. [locked] greys the others out and ignores taps.
class AttachModeRow extends StatelessWidget {
  const AttachModeRow({
    super.key,
    required this.selected,
    required this.onSelected,
    this.locked = false,
  });

  final AttachMode selected;
  final ValueChanged<AttachMode> onSelected;
  final bool locked;

  /// Each mode's disc colour, fixed across themes like a messenger's.
  static const Map<AttachMode, Color> modeColors = {
    AttachMode.gallery: Color(0xFF4C8DF6),
    AttachMode.file: Color(0xFF3BA3B5),
    AttachMode.audio: Color(0xFFE2574C),
    AttachMode.connection: Color(0xFF8E6BE8),
  };

  static const Map<AttachMode, IconData> modeIcons = {
    AttachMode.gallery: Icons.photo_outlined,
    AttachMode.file: Icons.insert_drive_file_outlined,
    AttachMode.audio: Icons.mic_none,
    AttachMode.connection: Icons.hub_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = {
      AttachMode.gallery: l10n.collectionPhotoSourceGallery,
      AttachMode.file: l10n.collectionBlockFile,
      AttachMode.audio: l10n.collectionBlockAudio,
      AttachMode.connection: l10n.collectionBlockConnection,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (final mode in AttachMode.values)
            _ModeButton(
              label: labels[mode]!,
              icon: modeIcons[mode]!,
              color: modeColors[mode]!,
              selected: mode == selected,
              enabled: !locked || mode == selected,
              onTap: () => onSelected(mode),
            ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surface = theme.colorScheme.surfaceContainerLow;
    return Opacity(
      opacity: enabled ? 1 : 0.38,
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 76,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: selected
                        ? [
                            BoxShadow(color: surface, spreadRadius: 3),
                            BoxShadow(color: color, spreadRadius: 5),
                          ]
                        : null,
                  ),
                  child: Icon(icon, color: Colors.white, size: 26),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: selected ? FontWeight.w600 : null,
                    color: selected
                        ? theme.colorScheme.onSurface
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The bar that replaces the mode row once something is selected: the
/// selection's [preview] (thumbnails, file or clip, with their options), the
/// caption field over the composer's own [captionController], and send with
/// the [count] of photos as a badge (0 ⇒ none). [busy] shows a spinner in
/// place of send (a photo is being optimized).
class AttachCaptionBar extends StatelessWidget {
  const AttachCaptionBar({
    super.key,
    required this.preview,
    required this.captionController,
    required this.onSend,
    this.captionFocus,
    this.count = 0,
    this.busy = false,
    this.hint,
  });

  final Widget preview;
  final FocusNode? captionFocus;

  /// The caption field's hint; null ⇒ "Add a caption…".
  final String? hint;
  final TextEditingController captionController;
  final VoidCallback onSend;
  final int count;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 8, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          preview,
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: captionController,
                  focusNode: captionFocus,
                  minLines: 1,
                  maxLines: 4,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: hint ?? l10n.collectionAttachCaptionHint,
                    filled: true,
                    fillColor: scheme.surfaceContainerHighest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Badge(
                isLabelVisible: count > 0,
                label: Text('$count'),
                child: FloatingActionButton.small(
                  heroTag: null,
                  elevation: 0,
                  tooltip: busy
                      ? l10n.collectionImageOptimizing
                      : l10n.collectionSendTooltip,
                  onPressed: busy ? null : onSend,
                  child: busy
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Gallery's body without an inline photo grid: a Camera tile and a "Choose
/// from gallery" tile (the system picker). With [onAllowAccess] (access was
/// denied) an "Allow access" offer follows.
class AttachGalleryTiles extends StatelessWidget {
  const AttachGalleryTiles({
    super.key,
    required this.onCamera,
    required this.onGallery,
    this.onAllowAccess,
  });

  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback? onAllowAccess;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        Row(
          children: [
            Expanded(
              child: _Tile(
                icon: Icons.photo_camera_outlined,
                label: l10n.collectionPhotoSourceCamera,
                dark: true,
                onTap: onCamera,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Tile(
                icon: Icons.photo_library_outlined,
                label: l10n.collectionAttachChooseFromGallery,
                onTap: onGallery,
              ),
            ),
          ],
        ),
        if (onAllowAccess case final allow?) ...[
          const SizedBox(height: 24),
          Text(
            l10n.collectionAttachAllowHint,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: FilledButton.tonal(
              onPressed: allow,
              child: Text(l10n.collectionAttachAllowAccess),
            ),
          ),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.dark = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// The camera's tile: a dark "viewfinder".
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = dark ? Colors.white : theme.colorScheme.onSurfaceVariant;
    return AspectRatio(
      aspectRatio: 1,
      child: Material(
        color: dark
            ? const Color(0xFF1F2328)
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 34, color: fg),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge?.copyWith(color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One "Already in Knit" row — a widget-owned view-model (widgets.md §1).
@immutable
class StoredFileRow {
  const StoredFileRow({
    required this.name,
    required this.size,
    this.collectionTitle,
    this.selected = false,
    this.loading = false,
  });

  final String name;

  /// Bytes, shown as a size.
  final int size;

  /// The collection it was sent in, when one still holds it.
  final String? collectionTitle;
  final bool selected;
  final bool loading;
}

/// File's body: "Browse device" opens the system file picker, "Photo as file"
/// picks a photo to send as a file card, and "Already in Knit" lists files
/// stored here before ([storedFiles]; null while they load, a hint while there
/// are none), a tap on one picking it again ([onPickStored]).
class AttachFileOptions extends StatelessWidget {
  const AttachFileOptions({
    super.key,
    required this.onBrowse,
    required this.onPhotoAsFile,
    this.storedFiles = const [],
    this.onPickStored,
  });

  final VoidCallback onBrowse;
  final VoidCallback onPhotoAsFile;
  final List<StoredFileRow>? storedFiles;
  final ValueChanged<int>? onPickStored;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final stored = storedFiles;
    return ListView(
      children: [
        ListTile(
          leading: CircleAvatar(
            backgroundColor: theme.colorScheme.primaryContainer,
            foregroundColor: theme.colorScheme.onPrimaryContainer,
            child: const Icon(Icons.folder_outlined),
          ),
          title: Text(l10n.collectionAttachBrowseDevice),
          subtitle: Text(l10n.collectionAttachBrowseDeviceSubtitle),
          onTap: onBrowse,
        ),
        ListTile(
          leading: CircleAvatar(
            backgroundColor: theme.colorScheme.secondaryContainer,
            foregroundColor: theme.colorScheme.onSecondaryContainer,
            child: const Icon(Icons.image_outlined),
          ),
          title: Text(l10n.collectionAttachPhotoAsFile),
          subtitle: Text(l10n.collectionAttachPhotoAsFileSubtitle),
          onTap: onPhotoAsFile,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(
            l10n.collectionAttachAlreadyInKnit,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        if (stored == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (stored.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Text(
              l10n.collectionAttachStoredFilesEmpty,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else ...[
          for (var i = 0; i < stored.length; i++)
            ListTile(
              selected: stored[i].selected,
              leading: const Icon(Icons.insert_drive_file_outlined),
              title: Text(
                stored[i].name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                switch (stored[i].collectionTitle) {
                  final title? => l10n.collectionAttachStoredFileIn(
                    formatByteSize(stored[i].size),
                    title.trim().isEmpty ? l10n.labelUntitled : title.trim(),
                  ),
                  null => formatByteSize(stored[i].size),
                },
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: stored[i].loading
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : stored[i].selected
                  ? const Icon(Icons.check)
                  : null,
              onTap: onPickStored == null ? null : () => onPickStored!(i),
            ),
        ],
      ],
    );
  }
}
