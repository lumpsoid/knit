import 'package:knit/core/files/domain/domain.dart';
import 'package:knit/features/collection_share/domain/collection_markdown.dart';
import 'package:knit/features/collection_share/domain/collection_share_failure.dart';
import 'package:result_dart/result_dart.dart';

const String kMarkdownExtension = 'md';
const String kMarkdownMime = 'text/markdown';
const String kMarkdownZipExtension = 'zip';
const String kMarkdownZipMime = 'application/zip';

/// Writes a collection as a readable Markdown file (docs/collection_share.md
/// "Markdown"): a `.md`, or a `.zip` with the `.md` and its media.
abstract interface class CollectionMarkdownExportRepository {
  /// [labels] are the words written into the file, in the app language.
  Future<Result<OutgoingFile, CollectionShareFailure>> export(
    String collectionId, {
    required bool includeMedia,
    required MarkdownLabels labels,
  });

  /// Deletes an exported file. Best effort.
  Future<void> discard(OutgoingFile file);
}
