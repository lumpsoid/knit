import 'package:knit/features/collection_share/domain/collection_share_files.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';

/// Which feature takes a share from another app (§4.7), pure.
sealed class IncomingSharePlan {
  const IncomingSharePlan();

  /// A shared (or opened) collection file goes to the collection import when
  /// imports are wired ([canImport]); anything else is captured as cards.
  static IncomingSharePlan of(
    List<SharedItem> items, {
    required bool canImport,
  }) {
    if (canImport) {
      for (final item in items) {
        if (item case SharedFile(
          :final path,
          :final name,
          :final mime,
        ) when CollectionShareFiles.matches(name: name, mime: mime)) {
          return ImportCollectionFile(path);
        }
      }
    }
    return CaptureSharedItems(items);
  }
}

/// Save [items] as cards in a picked collection (share capture).
final class CaptureSharedItems extends IncomingSharePlan {
  const CaptureSharedItems(this.items);

  final List<SharedItem> items;
}

/// Preview and import the collection file at [path] (collection share).
final class ImportCollectionFile extends IncomingSharePlan {
  const ImportCollectionFile(this.path);

  final String path;
}
