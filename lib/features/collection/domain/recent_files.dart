import 'package:flutter/foundation.dart';

/// A file already stored in Knit (§4.2), offered again by the attach sheet's
/// File mode: its attachment, what the row shows (name, size, the collection
/// it was sent in), and its content hash.
@immutable
class RecentFile {
  const RecentFile({
    required this.attachmentId,
    required this.name,
    required this.size,
    required this.contentHash,
    required this.storedAt,
    this.collectionTitle,
  });

  final String attachmentId;
  final String name;
  final int size;
  final String contentHash;

  /// When it was stored, in ms since the epoch.
  final int storedAt;

  /// The live collection a live card holding it sits in; null when none does.
  final String? collectionTitle;
}

/// The "Already in Knit" list (§4.2): newest first, one row per file content
/// (the same file attached twice is offered once), at most [shown] rows.
abstract final class RecentFiles {
  static const int shown = 20;

  static List<RecentFile> pick(Iterable<RecentFile> stored) {
    final newestFirst = [...stored]
      ..sort((a, b) => b.storedAt.compareTo(a.storedAt));
    final seen = <String>{};
    return [
      for (final f in newestFirst)
        if (seen.add(f.contentHash)) f,
    ].take(shown).toList();
  }
}
