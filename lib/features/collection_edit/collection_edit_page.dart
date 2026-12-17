import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:knit/core/attachments/domain/attachment_write_repository.dart';
import 'package:knit/core/attachments/domain/image_picker_port.dart';
import 'package:knit/core/attachments/presentation/attachment_image.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/features/collection_edit/collection_edit_controller.dart';
import 'package:knit/features/collection_edit/collection_edit_message_text.dart';
import 'package:knit/features/collection_edit/collection_edit_outcomes.dart';
import 'package:knit/features/collection_edit/collection_edit_state.dart';
import 'package:knit/features/collection_edit/media_summary_controller.dart';
import 'package:knit/features/collection_edit/media_summary_state.dart';
import 'package:knit/features/collection_media/domain/collection_media_models.dart';
import 'package:knit/features/collection_media/domain/collection_media_read_repository.dart';
import 'package:knit/features/collection_media/presentation/collection_media_route.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/collections/collections_repository.dart';

/// The Collection Edit page (§4.2/§4.3): a collection's title, description
/// and cover, with a Media row that opens the collection's media overview.
/// Save pops the page; cover changes apply at once.
final class CollectionEditPage extends StatefulWidget {
  const CollectionEditPage({
    super.key,
    required this.collectionId,
    required this.collections,
    required this.attachments,
    required this.picker,
    required this.images,
    required this.media,
  });

  final String collectionId;
  final CollectionsRepository collections;
  final AttachmentWriteRepository attachments;
  final ImagePickerPort picker;
  final AttachmentImageCache images;
  final CollectionMediaReadRepository media;

  @override
  State<CollectionEditPage> createState() => _CollectionEditPageState();
}

final class _CollectionEditPageState extends State<CollectionEditPage> {
  late final CollectionEditController _edit;
  late final MediaSummaryController _summary;
  final TextEditingController _title = TextEditingController();
  final TextEditingController _description = TextEditingController();

  /// The fields take the details the first time they arrive, then belong to
  /// the user.
  bool _fieldsFilled = false;

  @override
  void initState() {
    super.initState();
    _edit = CollectionEditController(
      collectionId: widget.collectionId,
      collections: widget.collections,
      attachments: widget.attachments,
      picker: widget.picker,
      images: widget.images,
    )..addListener(_fillFields);
    _edit.start();
    _summary = MediaSummaryController(
      collectionId: widget.collectionId,
      media: widget.media,
      images: widget.images,
    )..load();
  }

  @override
  void dispose() {
    _edit.dispose();
    _summary.dispose();
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _fillFields() {
    if (_fieldsFilled) return;
    if (_edit.state case CollectionEditReady(:final details)) {
      _fieldsFilled = true;
      _title.text = details.title;
      _description.text = details.description ?? '';
    }
  }

  Future<void> _save() async {
    final outcome = await _edit.save(
      title: _title.text,
      description: _description.text,
    );
    if (!mounted) return;
    switch (outcome) {
      case Saved():
        context.pop();
      case SaveRefused():
        break;
      case SaveFailed(:final message):
        _showMessage(message.text(context));
    }
  }

  Future<void> _changeCover(Future<CoverOutcome> Function() change) async {
    final outcome = await change();
    if (!mounted) return;
    switch (outcome) {
      case CoverDone() || CoverRefused():
        break;
      case CoverFailed(:final message):
        _showMessage(message.text(context));
    }
  }

  void _showMessage(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// Opens the media overview; on return the summary is read again, since a
  /// card edit there may have changed it.
  Future<void> _openMedia() async {
    await context.push(CollectionMediaRoute.path(widget.collectionId));
    if (mounted) await _summary.load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _edit,
      builder: (context, _) {
        final state = _edit.state;
        final saving =
            state is CollectionEditReady &&
            state.work == CollectionEditWork.saving;
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.collectionEditTitle),
            actions: [
              if (saving)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else
                TextButton(
                  onPressed: state is CollectionEditReady && state.work == null
                      ? _save
                      : null,
                  child: Text(l10n.actionSave),
                ),
            ],
          ),
          body: switch (state) {
            CollectionEditLoading() => const Center(
              child: CircularProgressIndicator(),
            ),
            CollectionEditFailed(:final message) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(message.text(context), textAlign: TextAlign.center),
              ),
            ),
            CollectionEditReady() => _form(state, saving: saving),
          },
        );
      },
    );
  }

  Widget _form(CollectionEditReady state, {required bool saving}) {
    final l10n = AppLocalizations.of(context);
    final coverId = state.details.coverAttachmentId;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListenableBuilder(
          listenable: widget.images.state,
          builder: (context, _) => _CoverSection(
            hasCover: coverId != null,
            coverBytes: coverId == null
                ? null
                : widget.images.state.of(coverId),
            busy: state.work == CollectionEditWork.changingCover,
            onPick: state.work == null
                ? () => _changeCover(_edit.pickCover)
                : null,
            onRemove: state.work == null
                ? () => _changeCover(_edit.removeCover)
                : null,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _title,
          autofocus: true,
          enabled: !saving,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.collectionEditTitleHint,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _description,
          enabled: !saving,
          minLines: 3,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.collectionEditDescriptionHint,
            alignLabelWithHint: true,
            border: const OutlineInputBorder(),
          ),
        ),
        ListenableBuilder(
          listenable: Listenable.merge([_summary, widget.images.state]),
          builder: (context, _) => switch (_summary.state) {
            MediaSummaryHidden() => const SizedBox.shrink(),
            MediaSummaryLoaded(:final counts, :final previewIds) &&
                final summary =>
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: _MediaSummaryRow(
                  counts: counts,
                  // A photo whose blob is missing on this device can't show.
                  previews: [
                    for (final id in previewIds)
                      if (!widget.images.state.isMissing(id))
                        widget.images.state.of(id),
                  ],
                  onTap: summary.canOpen ? _openMedia : null,
                ),
              ),
          },
        ),
      ],
    );
  }
}

/// The collection's cover-image manager (§4.2). With no cover it offers a single
/// add (a photo); with one it shows the image over Replace + Remove. A collection
/// has no audio/file media (spec §3.1), so the cover is image-only.
class _CoverSection extends StatelessWidget {
  const _CoverSection({
    required this.hasCover,
    required this.coverBytes,
    required this.busy,
    required this.onPick,
    required this.onRemove,
  });

  final bool hasCover;
  final Uint8List? coverBytes;
  final bool busy;
  final VoidCallback? onPick;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (busy) {
      return const SizedBox(
        height: 160,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (!hasCover) {
      return OutlinedButton.icon(
        onPressed: onPick,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: Text(l10n.collectionEditAddCover),
      );
    }
    final error = Theme.of(context).colorScheme.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AttachmentImage(
            bytes: coverBytes,
            height: 220,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            TextButton.icon(
              onPressed: onPick,
              icon: const Icon(Icons.swap_horiz),
              label: Text(l10n.collectionEditReplaceCover),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: onRemove,
              icon: Icon(Icons.delete_outline, color: error),
              label: Text(
                l10n.collectionEditRemoveCover,
                style: TextStyle(color: error),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The collection's Media summary (§4.2): the newest photo thumbnails over the
/// per-kind counts. Tapping opens the full overview; with no media it is inert
/// ([onTap] null) and says so.
class _MediaSummaryRow extends StatelessWidget {
  const _MediaSummaryRow({
    required this.counts,
    required this.previews,
    required this.onTap,
  });

  static const double _thumbSize = 56;

  final MediaCounts counts;

  /// The thumbnails' bytes, newest first; null while one is still loading.
  final List<Uint8List?> previews;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final summary = counts.isEmpty
        ? l10n.collectionEditMediaEmpty
        : [
            if (counts.photos > 0)
              l10n.collectionMediaPhotoCount(counts.photos),
            if (counts.audio > 0) l10n.collectionMediaAudioCount(counts.audio),
            if (counts.files > 0) l10n.collectionMediaFileCount(counts.files),
            if (counts.links > 0) l10n.collectionMediaLinkCount(counts.links),
          ].join(' · ');
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.perm_media_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.collectionEditMedia,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          summary,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onTap != null) const Icon(Icons.chevron_right),
                ],
              ),
              if (previews.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final bytes in previews)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: AttachmentImage(
                            bytes: bytes,
                            width: _thumbSize,
                            height: _thumbSize,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
