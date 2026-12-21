import 'dart:async';

import 'package:knit/core/result.dart';
import 'package:knit/shared/incoming_share/incoming_share_source.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';

/// The app's receiver of shares from other apps (§4.7), a long-lived process:
/// it holds the one share waiting to be handled, from launch on, until a page
/// [take]s it. A newer share replaces one nobody has taken yet.
final class IncomingShares {
  IncomingShares({required IncomingShareSource source}) : _source = source;

  final IncomingShareSource _source;

  List<SharedItem>? _pending;
  final StreamController<List<SharedItem>?> _changes =
      StreamController<List<SharedItem>?>.broadcast();
  StreamSubscription<List<SharedItem>>? _receiving;

  /// Listens for shares made while the app runs, then reads the one that
  /// launched it. A second call does nothing. Never throws.
  Future<void> start() async {
    if (_receiving != null) return;
    _receiving = _source.shares.listen(_offer);
    if (await _source.initial() case Ok(:final value)) _offer(value);
  }

  /// The pending share (null when there is none) first, then each change.
  Stream<List<SharedItem>?> watch() => Stream.multi((out) {
    out.add(_pending);
    final changes = _changes.stream.listen(out.add);
    out.onCancel = changes.cancel;
  });

  /// Hands out the pending share, or null, and marks it consumed on the
  /// platform side so a relaunch does not deliver it again. Never throws.
  List<SharedItem>? take() {
    final items = _pending;
    if (items == null) return null;
    _set(null);
    unawaited(_source.reset());
    return items;
  }

  void _offer(List<SharedItem> items) {
    if (items.isNotEmpty) _set(items);
  }

  void _set(List<SharedItem>? next) {
    _pending = next;
    _changes.add(next);
  }

  /// Stops listening. The app's instance is never closed; tests close theirs.
  Future<void> close() async {
    await _receiving?.cancel();
    await _changes.close();
  }
}
