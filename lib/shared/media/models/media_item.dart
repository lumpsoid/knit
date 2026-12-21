import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/shared/media/models/media_kind.dart';

/// One media card of a collection.
final class MediaItem {
  const MediaItem._({
    required this.cardId,
    required this.kind,
    required this.capturedAt,
    this.text,
    this.attachmentId,
    this.moreAttachmentIds = const [],
    this.fileName,
    this.fileSize,
  });

  /// Classify a card as a media item, or null when it isn't one: a text note, an
  /// attachment kind whose attachment is gone, or a link with no URL to open.
  static MediaItem? fromCard({
    required String cardId,
    required CardKind cardKind,
    required DateTime capturedAt,
    String? text,
    String? attachmentId,
    List<String> moreAttachmentIds = const [],
    String? fileName,
    int? fileSize,
  }) {
    final kind = MediaKind.fromCardKind(cardKind);
    if (kind == null) return null;
    if (kind.hasAttachment && attachmentId == null) return null;
    if (kind == MediaKind.link && (text?.trim().isEmpty ?? true)) return null;
    return MediaItem._(
      cardId: cardId,
      kind: kind,
      capturedAt: capturedAt,
      text: text,
      attachmentId: kind.hasAttachment ? attachmentId : null,
      moreAttachmentIds: kind == MediaKind.photo ? moreAttachmentIds : const [],
      fileName: fileName,
      fileSize: fileSize,
    );
  }

  final String cardId;
  final MediaKind kind;

  /// When the card was captured (its immutable `created_at`, §6.2): the sort
  /// key.
  final DateTime capturedAt;

  /// The card body: a caption for photo/audio/file, the URL for a link.
  final String? text;

  /// `attachment_id` for photo/audio/file; null for a link. A photo card's
  /// first image.
  final String? attachmentId;

  /// A photo card's further images after [attachmentId] (§4.2).
  final List<String> moreAttachmentIds;

  /// A photo card's images, in order; empty for every other kind.
  List<String> get photoIds => kind == MediaKind.photo
      ? [?attachmentId, ...moreAttachmentIds]
      : const [];

  /// For audio/file, the attachment's original name and byte size (§7.4.8);
  /// null for an in-app recording and for photos/links.
  final String? fileName;
  final int? fileSize;

  /// The trimmed caption, or null when blank.
  String? get caption {
    final t = text?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  /// A link's URL to open (its trimmed body); null for every other kind.
  String? get url => kind == MediaKind.link ? caption : null;
}
