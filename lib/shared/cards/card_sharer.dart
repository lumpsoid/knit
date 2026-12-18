import 'package:knit/core/result.dart';
import 'package:knit/shared/cards/card_share_failure.dart';
import 'package:knit/shared/cards/models/shareable_card.dart';

/// The platform share sheet, for one card (§4.2): its text and files go out
/// to another app. A boundary, because a test cannot open the sheet.
abstract interface class CardSharer {
  /// Hands [card] to the share sheet. Never throws.
  Future<Result<void, CardShareFailure>> share(ShareableCard card);
}
