import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:knit/core/attachments/presentation/attachment_image.dart';
import 'package:knit/core/emphasized/emphasized_palette.dart';
import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/features/collection/presentation/widgets/card_image_grid.dart';
import 'package:knit/ui/card_selectable_text.dart';
import 'package:knit/ui/card_text_selection.dart';
import 'package:knit/features/collection/presentation/widgets/collapsible_card_text.dart';
import 'package:knit/core/settled/settled_palette.dart';
import 'package:knit/features/collection/presentation/widgets/settled_roots.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/ui/audio_card_chip.dart';
import 'package:knit/ui/file_card_chip.dart';
import 'package:knit/shared/audio_playback/models/playback_source.dart';
import 'package:knit/shared/audio_playback/models/playback_state.dart';

/// The shared player's [state] and the [clip] an audio card plays.
typedef AudioChipPlayback = ({
  ValueListenable<PlaybackState> state,
  PlaybackSource clip,
});

/// A card's chat bubble in the feed: a note, a link, an image, an audio clip,
/// or a file, with its caption where it has one — or a Connection card's tile.
class CardBubble extends StatelessWidget {
  const CardBubble({
    super.key,
    required this.cardId,
    required this.kind,
    required this.text,
    required this.fileName,
    required this.fileSize,
    required this.images,
    required this.onTap,
    this.settled = false,
    this.emphasized = false,
    this.onImageTap,
    this.onFileTap,
    this.onLinkTap,
    this.onReadMore,
    this.playback,
    this.onToggleAudio,
    this.linkTile,
    this.textSelection,
    this.onOpenUrl,
    this.onCopyUrl,
  });
  final String cardId;
  final CardKind kind;

  /// The card's text: a note's body, a link's URL, or a media card's caption.
  final String? text;

  /// An audio or file card's attachment name and a file card's size.
  final String? fileName;
  final int? fileSize;

  /// An image card's images in order (§4.2), each decoded bytes or null while
  /// loading or missing; empty for every other kind.
  final List<Uint8List?> images;
  final VoidCallback onTap;

  /// Whether the card is settled (§3.3): drawn receded and greyed, with
  /// faint roots behind it. Flipping it animates the change.
  final bool settled;

  /// Whether the card is emphasized (§3.3): a bright warm frame with a faint
  /// halo. Flipping it animates the change.
  final bool emphasized;

  /// Opens the full-screen image preview on the tapped image (its index); a
  /// tap on an image that hasn't loaded yet falls through to [onTap], the
  /// card-actions sheet.
  final ValueChanged<int>? onImageTap;

  /// Shares a file card through the system sheet; null for every other kind (a
  /// tap then falls through to [onTap], the card-actions sheet).
  final VoidCallback? onFileTap;

  /// Opens a link card's URL in the browser; null for every other kind and for
  /// label-less link cards (a tap then falls through to [onTap], the
  /// card-actions sheet, so Delete stays reachable).
  final VoidCallback? onLinkTap;

  /// Opens the card's whole text in the reader (§4.10); a text longer than the
  /// feed shows (§4.2) is cut and offers it. Null never cuts.
  final VoidCallback? onReadMore;

  /// The shared player's state and this audio card's clip, so its chip flips
  /// to a now-playing state when the clip is the one in the player. Null for
  /// every other card kind (and audio cards with no attachment).
  final AudioChipPlayback? playback;

  /// Toggle this audio card's playback (play / pause / replay); null when not a
  /// playable audio card.
  final VoidCallback? onToggleAudio;

  /// The link tile (§4.2) drawn in place of the card's own content, for a
  /// card whose whole purpose is linking to a collection or a card; null for
  /// every other card.
  final Widget? linkTile;

  /// The feed's card-text selection, so a tap while one shows only clears it
  /// (§4.2); null outside the feed.
  final CardTextSelection? textSelection;

  /// Opens a URL tapped in the card's text (§4.2). With neither this nor
  /// [onCopyUrl], URLs in the text are drawn plain.
  final ValueChanged<String>? onOpenUrl;

  /// Copies a URL long-pressed in the card's text (§4.2), instead of selecting
  /// words there.
  final ValueChanged<String>? onCopyUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final scheme = theme.colorScheme;
    final base = scheme.surfaceContainerHighest;
    final bubble = Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 64, 4),
        child: _emphasisFrame(theme, _settledBubble(scheme, base, l10n, theme)),
      ),
    );
    // Always wrapped, so settling keeps the subtree (and runs the animation).
    return Semantics(
      label: settled
          ? l10n.collectionCardSettled
          : emphasized
          ? l10n.collectionCardEmphasized
          : null,
      child: bubble,
    );
  }

  /// Emphasis lights a warm frame and halo around [bubble]; a card that is
  /// already emphasized when it appears starts there.
  Widget _emphasisFrame(ThemeData theme, Widget bubble) {
    final frame = EmphasizedPalette.frame(theme.brightness);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: emphasized ? 1 : 0),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
      child: bubble,
      // Always wrapped, so a flip keeps the bubble's subtree (and its settle
      // animation); a live card paints no frame and no halo.
      builder: (context, e, bubble) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: e == 0
              ? null
              : Border.all(
                  color: frame.withValues(alpha: e),
                  width: EmphasizedPalette.frameWidth,
                ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: e == 0
                ? null
                : EmphasizedPalette.halo(theme.brightness, e),
          ),
          child: bubble,
        ),
      ),
    );
  }

  Widget _settledBubble(
    ColorScheme scheme,
    Color base,
    AppLocalizations l10n,
    ThemeData theme,
  ) =>
      // Settling recedes, greys and fades the card and grows its roots; a
      // card that is already settled when it appears starts there.
      TweenAnimationBuilder<double>(
        tween: Tween(end: settled ? 1 : 0),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: _content(theme, l10n),
        ),
        builder: (context, t, content) => Material(
          color: Color.lerp(base, SettledPalette.background(scheme, base), t),
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: CustomPaint(
            painter: t == 0
                ? null
                : SettledRootsPainter(
                    seed: cardId,
                    progress: t,
                    color: SettledPalette.roots(scheme),
                  ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Opacity(
                opacity: 1 - SettledPalette.contentFade * t,
                // No filter layer at all for a live card.
                child: t == 0
                    ? content
                    : ColorFiltered(
                        colorFilter: SettledPalette.desaturate(t),
                        child: content,
                      ),
              ),
            ),
          ),
        ),
      );

  Widget _content(ThemeData theme, AppLocalizations l10n) {
    if (linkTile case final tile?) return tile;
    switch (kind) {
      case CardKind.link:
        // The label is selectable and its tap opens the link
        // (CardSelectableText.onTap, which wins over the bubble's InkWell). A
        // label-less link has no [onLinkTap], so its tap falls through to
        // [onTap].
        final onLinkTap = this.onLinkTap;
        final hasLabel = text?.trim().isNotEmpty == true;
        final linkStyle = TextStyle(
          color: theme.colorScheme.primary,
          decoration: TextDecoration.underline,
        );
        final link = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.link, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Flexible(
              child: onLinkTap != null && hasLabel
                  ? CardSelectableText(
                      text!.trim(),
                      onTap: onLinkTap,
                      style: linkStyle,
                      selection: textSelection,
                    )
                  : Text(
                      hasLabel ? text!.trim() : l10n.collectionCardLink,
                      style: linkStyle,
                    ),
            ),
          ],
        );
        // A link with a tap but a blank label shows the placeholder as plain
        // Text, so the gesture wrapper keeps its tap opening the link.
        if (onLinkTap == null || hasLabel) return link;
        return GestureDetector(onTap: onLinkTap, child: link);
      case CardKind.image:
        final caption = text?.trim();
        final onImageTap = this.onImageTap;
        Widget image;
        if (images.length > 1) {
          image = CardImageGrid(
            cardId: cardId,
            images: images,
            onImageTap: onImageTap,
          );
        } else {
          final bytes = images.firstOrNull;
          image = ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: AttachmentImage(
              bytes: bytes,
              width: 220,
              height: 220,
              placeholder: _placeholder(
                theme,
                Icons.image_outlined,
                l10n.collectionCardPhoto,
              ),
            ),
          );
          // Tap the image itself to view it full-screen; the Hero ties this
          // thumbnail to the preview so the transition flies between them.
          if (onImageTap != null && bytes != null) {
            image = GestureDetector(
              onTap: () => onImageTap(0),
              child: Hero(tag: imageHeroTag(cardId), child: image),
            );
          }
        }
        if (caption == null || caption.isEmpty) return image;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            image,
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: CollapsibleCardText(
                text: caption,
                onReadMore: onReadMore,
                child: CardSelectableText(
                  caption,
                  onTap: onTap,
                  selection: textSelection,
                  onOpenUrl: onOpenUrl,
                  onCopyUrl: onCopyUrl,
                ),
              ),
            ),
          ],
        );
      case CardKind.audio:
        final audioCaption = text?.trim();
        final playback = this.playback;
        final chip = playback == null
            ? AudioCardChip(
                name: fileName?.trim(),
                phase: null,
                onToggle: onToggleAudio,
              )
            : ValueListenableBuilder<PlaybackState>(
                valueListenable: playback.state,
                builder: (context, state, _) => AudioCardChip(
                  name: fileName?.trim(),
                  phase: state.phaseOf(playback.clip),
                  onToggle: onToggleAudio,
                ),
              );
        if (audioCaption == null || audioCaption.isEmpty) return chip;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            chip,
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: CollapsibleCardText(
                text: audioCaption,
                onReadMore: onReadMore,
                child: CardSelectableText(
                  audioCaption,
                  onTap: onTap,
                  selection: textSelection,
                  onOpenUrl: onOpenUrl,
                  onCopyUrl: onCopyUrl,
                ),
              ),
            ),
          ],
        );
      case CardKind.file:
        final fileCaption = text?.trim();
        final chip = FileCardChip(
          name: fileName,
          size: fileSize,
          onTap: onFileTap,
        );
        if (fileCaption == null || fileCaption.isEmpty) return chip;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            chip,
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: CollapsibleCardText(
                text: fileCaption,
                onReadMore: onReadMore,
                child: CardSelectableText(
                  fileCaption,
                  onTap: onTap,
                  selection: textSelection,
                  onOpenUrl: onOpenUrl,
                  onCopyUrl: onCopyUrl,
                ),
              ),
            ),
          ],
        );
      case CardKind.text:
      case CardKind.unknown:
        if (text?.trim().isNotEmpty != true) {
          return Text(l10n.labelEmptyNote);
        }
        // The content text is selectable in place; onTap forwards a tap to the
        // actions sheet, since the text's own gesture detector wins over the
        // bubble's InkWell.
        return CollapsibleCardText(
          text: text!.trim(),
          onReadMore: onReadMore,
          child: CardSelectableText(
            text!.trim(),
            onTap: onTap,
            selection: textSelection,
            onOpenUrl: onOpenUrl,
            onCopyUrl: onCopyUrl,
          ),
        );
    }
  }

  Widget _placeholder(ThemeData theme, IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
      const SizedBox(width: 8),
      Text(label),
    ],
  );
}
