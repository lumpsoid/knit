import 'package:flutter/foundation.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/share_capture/share_capture_message.dart';
import 'package:knit/features/share_capture/share_capture_outcomes.dart';
import 'package:knit/features/share_capture/share_capture_planner.dart';
import 'package:knit/features/share_capture/share_capture_repository.dart';
import 'package:knit/features/share_capture/share_capture_state.dart';
import 'package:knit/shared/collections/models/collection_title.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';

/// The capture screen (§4.7): the collections to save the shared [items]
/// into, and the save, into an existing collection or a new one, as cards
/// planned by the pure [ShareCapturePlanner].
final class ShareCaptureController extends ChangeNotifier {
  ShareCaptureController({
    required List<SharedItem> items,
    required ShareCaptureRepository repository,
  }) : _items = items,
       _repository = repository;

  final List<SharedItem> _items;
  final ShareCaptureRepository _repository;
  bool _disposed = false;

  ShareCaptureState _state = const ShareCaptureLoading();
  ShareCaptureState get state => _state;

  void _emit(ShareCaptureState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Reads the collections into [state]: ready, or failed. Never throws.
  Future<void> load() async {
    _emit(const ShareCaptureLoading());
    switch (await _repository.targets()) {
      case Ok(:final value):
        _emit(ShareCaptureReady(value));
      case Err():
        _emit(const ShareCaptureLoadFailed());
    }
  }

  /// Narrows the collections shown to those matching [query].
  void filter(String query) {
    final current = _state;
    if (current is ShareCaptureReady && current.query != query) {
      _emit(current.withQuery(query));
    }
  }

  /// Appends the shared items to [target]. Refuses while nothing is loaded or
  /// a save runs. Never throws.
  Future<SaveOutcome> saveTo(CollectionTitle target) async {
    if (!_beginSaving()) return const SaveRefused();
    switch (await _repository.lastCardPosition(target.collectionId)) {
      case Ok(:final value):
        return _save(target, value);
      case Err():
        return _failed();
    }
  }

  /// Creates a collection titled [title], trimmed, and saves the shared items
  /// into it. Refuses a blank title, and while nothing is loaded or a save
  /// runs. Never throws.
  Future<SaveOutcome> saveToNew(String title) async {
    final name = title.trim();
    if (name.isEmpty || !_beginSaving()) return const SaveRefused();
    switch (await _repository.createCollection(name)) {
      case Ok(:final value):
        return _save(CollectionTitle(collectionId: value, title: name), null);
      case Err():
        return _failed();
    }
  }

  /// Marks a save as running, before the first suspension point.
  bool _beginSaving() {
    final current = _state;
    if (current is! ShareCaptureReady || current.saving) return false;
    _emit(current.withSaving(true));
    return true;
  }

  Future<SaveOutcome> _save(
    CollectionTitle target,
    String? lastPosition,
  ) async {
    final cards = ShareCapturePlanner.plan(_items, lastPosition: lastPosition);
    switch (await _repository.saveCards(target.collectionId, cards)) {
      case Ok(:final value):
        _endSaving();
        return SharedItemsSaved(
          collectionId: target.collectionId,
          title: target.title,
          cardCount: value,
        );
      case Err():
        return _failed();
    }
  }

  SaveOutcome _failed() {
    _endSaving();
    return const SaveFailed(ShareCaptureMessage.saveFailed);
  }

  void _endSaving() {
    final current = _state;
    if (current is ShareCaptureReady) _emit(current.withSaving(false));
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
