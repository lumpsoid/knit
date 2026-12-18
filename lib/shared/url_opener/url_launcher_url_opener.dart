import 'package:knit/core/result.dart';
import 'package:knit/shared/url_opener/url_open_failure.dart';
import 'package:knit/shared/url_opener/url_opener.dart';
import 'package:logging/logging.dart';
import 'package:url_launcher/url_launcher.dart';

/// [UrlOpener] over `package:url_launcher`, the one place that package is
/// used. Logs what it catches.
final class UrlLauncherUrlOpener implements UrlOpener {
  UrlLauncherUrlOpener({Logger? logger})
    : _log = logger ?? Logger('knit.url_opener');

  final Logger _log;

  @override
  Future<Result<void, UrlOpenFailure>> open(String url) async {
    final uri = _resolve(url);
    if (uri == null) {
      _log.warning('Not a URL: $url');
      return const Err(UrlOpenFailure.unparseable);
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (opened) return const Ok(null);
      _log.warning('No handler for $uri');
      return const Err(UrlOpenFailure.declined);
    } catch (e, st) {
      _log.warning('Opening $uri failed', e, st);
      return const Err(UrlOpenFailure.declined);
    }
  }

  /// [raw] as a launchable URI, a scheme-less value taken as `https://`;
  /// null when it is not a URI at all.
  static Uri? _resolve(String raw) {
    final parsed = Uri.tryParse(raw);
    if (parsed == null) return null;
    if (parsed.hasScheme) return parsed;
    return Uri.tryParse('https://$raw');
  }
}
