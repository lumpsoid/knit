import 'package:knit/features/collection_share/domain/collection_share_models.dart';

/// Collection share file names: recognizing a share file among incoming files
/// (by its mime, or — since most senders label an unknown type
/// `application/octet-stream` — by its `.knitc` name) and the file-name stem
/// every export derives from a collection title.
abstract final class CollectionShareFiles {
  static bool matches({required String name, required String? mime}) =>
      mime == kCollectionShareMime ||
      name.toLowerCase().endsWith('.$kCollectionShareExtension');

  /// Characters no file system takes in a name.
  static final RegExp _unsafeName = RegExp(r'[\\/:*?"<>|\x00-\x1f]');

  /// The longest file-name stem, in code points: a long title is cut to this.
  /// The stem is a real file name, and file systems cap a name at 255 bytes.
  /// A code point is up to 4 UTF-8 bytes, so 60 code points (240 bytes) plus
  /// the extension stays under the cap. 80 would let an emoji-heavy title (320
  /// bytes) fail the export.
  static const int _maxStemLength = 60;

  /// Trailing spaces and dots, which a cut-off stem must not keep.
  static final RegExp _trailingSpaceOrDot = RegExp(r'[ .]+$');

  /// The file-name stem for [title]: unsafe characters become spaces, the
  /// stem is cut to [_maxStemLength] code points (never mid-character), and
  /// trailing spaces and dots go. Empty, or only dots, falls back to
  /// `collection`.
  static String stemOf(String title) {
    final cleaned = title.replaceAll(_unsafeName, ' ').trim();
    final cut = String.fromCharCodes(cleaned.runes.take(_maxStemLength));
    final stem = cut.replaceAll(_trailingSpaceOrDot, '');
    return stem.isEmpty ? 'collection' : stem;
  }
}
