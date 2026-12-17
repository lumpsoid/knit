import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:knit/core/attachments/domain/attachment_write_repository.dart';
import 'package:knit/core/attachments/domain/image_picker_port.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/collection_edit/collection_edit_message.dart';
import 'package:knit/features/collection_edit/collection_edit_outcomes.dart';
import 'package:knit/features/collection_edit/collection_edit_state.dart';
import 'package:knit/shared/collections/collections_repository.dart';
import 'package:knit/shared/collections/models/collection_details.dart';
import 'package:logging/logging.dart';
import 'package:result_dart/result_dart.dart' as rd;

/// The Collection Edit page's header: one collection's title, description
/// and cover (§4.2), and their writes.
final class CollectionEditController extends ChangeNotifier {
  CollectionEditController({
    required String collectionId,
    required CollectionsRepository collections,
    required AttachmentWriteRepository attachments,
    required ImagePickerPort picker,
    required AttachmentImageCache images,
    Logger? logger,
  }) : _collectionId = collectionId,
       _collections = collections,
       _attachments = attachments,
       _picker = picker,
       _images = images,
       _log = logger ?? Logger('knit.collection_edit');

  final String _collectionId;
  final CollectionsRepository _collections;
  final AttachmentWriteRepository _attachments;
  final ImagePickerPort _picker;
  final AttachmentImageCache _images;
  final Logger _log;
  StreamSubscription<CollectionDetails?>? _watching;
  bool _disposed = false;

  CollectionEditState _state = const CollectionEditLoading();
  CollectionEditState get state => _state;

  void _emit(CollectionEditState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Follows the collection's details into [state], and its cover into the
  /// image cache. A second call does nothing. Never throws.
  void start() {
    _watching ??= _collections
        .watch(_collectionId)
        .listen(
          _show,
          onError: (Object _) => _emit(
            const CollectionEditFailed(CollectionEditMessage.loadFailed),
          ),
        );
  }

  void _show(CollectionDetails? details) {
    if (details == null) {
      _emit(const CollectionEditFailed(CollectionEditMessage.collectionGone));
      return;
    }
    final current = _state;
    final work = current is CollectionEditReady ? current.work : null;
    _emit(CollectionEditReady(details, work: work));
    unawaited(_images.show(this, [?details.coverAttachmentId]));
  }

  /// Saves the typed [title] and [description], trimmed; a blank description
  /// clears it. Refuses a blank title, and while nothing is loaded or another
  /// write runs. Never throws.
  Future<SaveOutcome> save({
    required String title,
    required String description,
  }) async {
    final current = _state;
    if (current is! CollectionEditReady || current.work != null) {
      return const SaveRefused();
    }
    final name = title.trim();
    if (name.isEmpty) return const SaveRefused();
    final blurb = description.trim();
    final newDescription = blurb.isEmpty ? null : blurb;
    final details = current.details;
    if (name == details.title && newDescription == details.description) {
      return const Saved();
    }
    _emit(CollectionEditReady(details, work: CollectionEditWork.saving));

    final result = await _collections.saveDetails(
      _collectionId,
      title: name,
      description: newDescription,
    );
    _endWork();
    return switch (result) {
      Ok() => const Saved(),
      Err() => const SaveFailed(CollectionEditMessage.saveFailed),
    };
  }

  /// Lets the user pick a photo and makes it the cover; the cover it replaces
  /// is deleted. A cancelled pick changes nothing. On [CoverDone] the new
  /// cover reaches [state] through the repository. Refuses while nothing is
  /// loaded or another write runs. Throws only what the picker throws.
  Future<CoverOutcome> pickCover() async {
    if (!_beginCoverWork()) return const CoverRefused();
    try {
      final picked = await _picker.pickImage();
      if (picked == null) return const CoverDone();

      final created = await _attachments.createFromPicked(picked);
      final String attachmentId;
      switch (created) {
        case rd.Ok(:final value):
          attachmentId = value;
        case rd.Failure(:final error):
          _log.severe('Storing the picked cover failed: $error');
          return const CoverFailed(CollectionEditMessage.saveFailed);
      }
      // The bytes are in hand: no page needs to read them back.
      _images.put(attachmentId, picked.bytes);
      return switch (await _collections.setCover(_collectionId, attachmentId)) {
        Ok() => const CoverDone(),
        Err() => const CoverFailed(CollectionEditMessage.saveFailed),
      };
    } finally {
      // The picker boundary can still throw (it returns no Result yet).
      _endWork();
    }
  }

  /// Removes the cover and deletes its image. Refuses while nothing is
  /// loaded or another write runs. Never throws.
  Future<CoverOutcome> removeCover() async {
    if (!_beginCoverWork()) return const CoverRefused();
    final result = await _collections.removeCover(_collectionId);
    _endWork();
    return switch (result) {
      Ok() => const CoverDone(),
      Err() => const CoverFailed(CollectionEditMessage.saveFailed),
    };
  }

  /// Marks a cover change as running, before the first suspension point.
  bool _beginCoverWork() {
    final current = _state;
    if (current is! CollectionEditReady || current.work != null) return false;
    _emit(
      CollectionEditReady(
        current.details,
        work: CollectionEditWork.changingCover,
      ),
    );
    return true;
  }

  void _endWork() {
    final current = _state;
    if (current is CollectionEditReady) {
      _emit(CollectionEditReady(current.details));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_watching?.cancel());
    _images.release(this);
    super.dispose();
  }
}
