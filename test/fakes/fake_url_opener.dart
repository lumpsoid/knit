import 'package:knit/core/result.dart';
import 'package:knit/shared/url_opener/url_open_failure.dart';
import 'package:knit/shared/url_opener/url_opener.dart';

/// [UrlOpener] that records every URL and answers with [failure], or opens
/// when it is null.
final class FakeUrlOpener implements UrlOpener {
  final List<String> opened = [];
  UrlOpenFailure? failure;

  @override
  Future<Result<void, UrlOpenFailure>> open(String url) async {
    opened.add(url);
    final failure = this.failure;
    return failure == null ? const Ok(null) : Err(failure);
  }
}
