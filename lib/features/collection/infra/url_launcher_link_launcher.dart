import 'package:knit/core/result.dart' as core;
import 'package:knit/features/collection/domain/collection_failure.dart';
import 'package:knit/features/collection/domain/link_launcher.dart';
import 'package:knit/shared/url_opener/url_open_failure.dart';
import 'package:knit/shared/url_opener/url_opener.dart';
import 'package:result_dart/result_dart.dart';

/// [LinkLauncher] over the shared [UrlOpener], for the features that still
/// speak `result_dart`. Delete it once collection, collection_media and
/// collection_present take the [UrlOpener] themselves.
class UrlLauncherLinkLauncher implements LinkLauncher {
  const UrlLauncherLinkLauncher(this._urls);

  final UrlOpener _urls;

  @override
  Future<Result<void, CollectionFailure>> open(String url) async {
    switch (await _urls.open(url)) {
      case core.Ok():
        return const Ok<void, CollectionFailure>(null);
      case core.Err(:final failure):
        return Failure(CollectionLinkOpenFailure(_reason(failure, url)));
    }
  }

  static String _reason(UrlOpenFailure failure, String url) =>
      switch (failure) {
        UrlOpenFailure.unparseable => 'unparseable link: $url',
        UrlOpenFailure.declined => 'could not open $url',
      };
}
