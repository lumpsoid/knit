import 'dart:async';

import 'package:knit/core/result.dart';
import 'package:knit/shared/cards/card_share_failure.dart';
import 'package:knit/shared/cards/card_sharer.dart';
import 'package:knit/shared/cards/models/shareable_card.dart';

/// [CardSharer] that records every card and answers with [failure], or
/// shares when it is null. Set [pending] to hold the sheet open until it
/// completes.
final class FakeCardSharer implements CardSharer {
  final List<ShareableCard> shared = [];
  CardShareFailure? failure;
  Completer<void>? pending;

  @override
  Future<Result<void, CardShareFailure>> share(ShareableCard card) async {
    shared.add(card);
    await pending?.future;
    final failure = this.failure;
    return failure == null ? const Ok(null) : Err(failure);
  }
}
