import 'package:knit/core/result.dart';
import 'package:knit/features/collection_present/present_progress_store.dart';
import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// [PresentProgressStore] over `shared_preferences`: device-local, like pins,
/// kept out of the synced store. One key per collection.
final class SharedPreferencesPresentProgressStore
    implements PresentProgressStore {
  SharedPreferencesPresentProgressStore({Logger? logger})
    : _log = logger ?? Logger('knit.present');

  final Logger _log;

  static const _keyPrefix = 'present.anchor.';

  @override
  Future<Result<String?, PresentProgressFailure>> loadAnchor(
    String collectionId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return Ok(prefs.getString('$_keyPrefix$collectionId'));
    } catch (e, st) {
      _log.warning('present progress read failed', e, st);
      return const Err(PresentProgressFailure.storage);
    }
  }

  @override
  Future<Result<void, PresentProgressFailure>> saveAnchor(
    String collectionId,
    String? anchorCardId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '$_keyPrefix$collectionId';
      if (anchorCardId == null) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, anchorCardId);
      }
      return const Ok(null);
    } catch (e, st) {
      _log.warning('present progress save failed', e, st);
      return const Err(PresentProgressFailure.storage);
    }
  }
}
