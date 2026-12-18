import 'package:flutter/foundation.dart';
import 'package:knit/core/recents/domain/recent_targets.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/links/links_repository.dart';
import 'package:knit/shared/links/models/link_pick.dart';
import 'package:knit/shared/links/models/linked_targets.dart';
import 'package:knit/ui/link_picker/link_picker_state.dart';

/// One link picker session (§4.4): built when a picker opens, disposed when
/// it closes, so nothing carries over from an earlier one. Reads one level at
/// a time through [LinksRepository]; the picker only chooses, and the host
/// writes the link it is given back.
///
/// A failed read shows an empty level; failed recents show no "Recent" row,
/// failed links no ✓. The repository logs the cause.
final class LinkPickerController extends ChangeNotifier {
  LinkPickerController({required LinksRepository links, required LinkPick pick})
    : _links = links,
      _state = LinkPickerState.start(pick);

  final LinksRepository _links;
  bool _disposed = false;

  /// Set once the search's cards are asked for; they are read once.
  bool _allCardsRequested = false;

  LinkPickerState _state;
  LinkPickerState get state => _state;

  void _emit(LinkPickerState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Loads the collections level, the recently linked ones, and the targets
  /// already linked: the source card's links out, or the pick's preset ✓.
  /// Never throws.
  Future<void> load() async {
    final source = _state.source;
    final recents = await _links.recentCollections();
    final linkedFrom = source.linkedFrom;
    final linked = linkedFrom == null
        ? source.checked
        : switch (await _links.linkedFrom(linkedFrom)) {
            Ok(:final value) => value,
            Err() => const LinkedTargets(),
          };
    final collections = await _links.collections();
    _emit(
      _state.withCollections(
        switch (collections) {
          Ok(:final value) => value,
          Err() => const [],
        },
        recents: switch (recents) {
          Ok(:final value) => value,
          Err() => const RecentTargets(),
        },
        linked: linked,
      ),
    );
  }

  /// Drills into [collectionId]: its cards are read once. Never throws.
  Future<void> openCollection(String collectionId) async {
    if (_state.hasCardsOf(collectionId)) return;
    final cards = await _links.cardsIn(collectionId);
    _emit(
      _state.withCards(collectionId, switch (cards) {
        Ok(:final value) => value,
        Err() => const [],
      }),
    );
  }

  /// Shows what [query] matches. Every card is read once, on the first
  /// query. Never throws.
  Future<void> search(String query) async {
    _emit(_state.withQuery(query));
    if (!_state.searching || _allCardsRequested) return;
    _allCardsRequested = true;
    final cards = await _links.allCards();
    _emit(
      _state.withAllCards(switch (cards) {
        Ok(:final value) => value,
        Err() => const [],
      }),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
