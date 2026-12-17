import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/shared/collections/models/collection_details.dart';

/// [CollectionsRepository.watchAll] as a [Listenable] with synchronous reads,
/// for the Timeline and Collection pages, which read headers inside their
/// builders and are not migrated yet. Delete it once both are (vc-arch
/// timeline and collection tasks).
///
/// It starts watching when its first listener subscribes, so it never reads
/// the store before App Launch has bound it. App-wide: never disposed.
final class CollectionHeadersMirror extends ChangeNotifier {
  CollectionHeadersMirror(CollectionsRepository collections)
    : _collections = collections;

  final CollectionsRepository _collections;
  StreamSubscription<Map<String, CollectionDetails>>? _watching;
  Map<String, CollectionDetails> _headers = const {};

  /// The header of [collectionId], or null before it was read or once it is
  /// gone.
  CollectionDetails? of(String collectionId) => _headers[collectionId];

  @override
  void addListener(VoidCallback listener) {
    _watching ??= _collections.watchAll().listen(
      (headers) {
        _headers = headers;
        notifyListeners();
      },
      // The repository logged it; the pages fall back to their own read.
      onError: (Object _) {},
    );
    super.addListener(listener);
  }
}
