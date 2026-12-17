import 'dart:typed_data';

/// What to play: a stored attachment, or a clip not stored yet. Two sources
/// are equal when they name the same clip, so a second tap on it pauses
/// instead of starting over.
sealed class PlaybackSource {
  const PlaybackSource();
}

/// A stored audio attachment, read through the attachment store.
final class AttachmentClip extends PlaybackSource {
  const AttachmentClip(this.attachmentId);

  final String attachmentId;

  @override
  bool operator ==(Object other) =>
      other is AttachmentClip && other.attachmentId == attachmentId;

  @override
  int get hashCode => attachmentId.hashCode;
}

/// Clip bytes held in memory and not stored (a fresh recording). The same
/// clip is the same [bytes] object: re-recorded bytes are another clip.
final class UnsavedClip extends PlaybackSource {
  const UnsavedClip(this.bytes, {required this.mime});

  final Uint8List bytes;
  final String mime;

  @override
  bool operator ==(Object other) =>
      other is UnsavedClip && identical(other.bytes, bytes);

  @override
  int get hashCode => identityHashCode(bytes);
}
