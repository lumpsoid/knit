import 'package:knit/core/result.dart';
import 'package:knit/shared/url_opener/url_open_failure.dart';

/// Opens a URL in the platform's browser (§4.2: a link card, a URL in a
/// card's text). The boundary to the platform: it never throws.
abstract interface class UrlOpener {
  /// Opens [url], the raw text the user wrote; a bare host such as
  /// `example.com` is taken as `https://`.
  Future<Result<void, UrlOpenFailure>> open(String url);
}
