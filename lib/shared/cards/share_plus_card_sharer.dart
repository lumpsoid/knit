import 'package:knit/core/result.dart';
import 'package:knit/shared/cards/card_share_failure.dart';
import 'package:knit/shared/cards/card_sharer.dart';
import 'package:knit/shared/cards/models/shareable_card.dart';
import 'package:logging/logging.dart';
import 'package:share_plus/share_plus.dart';

/// [CardSharer] over `package:share_plus`, the one place the system share
/// sheet is reached for a card. A text-only card shares its text; one with
/// files shares them (under their given names) plus its text. Logs what it
/// catches.
final class SharePlusCardSharer implements CardSharer {
  SharePlusCardSharer({Logger? logger})
    : _log = logger ?? Logger('knit.card_share');

  final Logger _log;

  @override
  Future<Result<void, CardShareFailure>> share(ShareableCard card) async {
    try {
      final files = card.files;
      final params = files.isEmpty
          ? ShareParams(text: card.text)
          : ShareParams(
              text: card.text,
              files: [
                for (final file in files)
                  XFile.fromData(
                    file.bytes,
                    mimeType: file.mime,
                    name: file.fileName,
                  ),
              ],
              // Some platforms ignore XFile.name for in-memory data; the
              // override guarantees the date-stamped name reaches the sheet.
              fileNameOverrides: [for (final file in files) file.fileName],
            );
      await SharePlus.instance.share(params);
      return const Ok(null);
    } catch (e, st) {
      _log.severe('Share card failed', e, st);
      return const Err(CardShareFailure.failed);
    }
  }
}
