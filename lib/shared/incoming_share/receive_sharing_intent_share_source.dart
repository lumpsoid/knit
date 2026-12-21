import 'dart:io';

import 'package:knit/core/attachments/domain/mime_types.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/incoming_share/incoming_share_failure.dart';
import 'package:knit/shared/incoming_share/incoming_share_source.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';
import 'package:logging/logging.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

/// [IncomingShareSource] over `package:receive_sharing_intent` (Android
/// `ACTION_SEND` / `ACTION_SEND_MULTIPLE`, and `ACTION_VIEW` for an opened
/// `.knitc` collection file). The plugin copies every shared
/// stream into the app cache and reports its path; shared text arrives in the
/// same `path` field, so an entry is a file only when that path is an existing
/// local file.
final class ReceiveSharingIntentShareSource implements IncomingShareSource {
  ReceiveSharingIntentShareSource({
    ReceiveSharingIntent? plugin,
    Logger? logger,
  }) : _plugin = plugin ?? ReceiveSharingIntent.instance,
       _log = logger ?? Logger('knit.incoming_share');

  final ReceiveSharingIntent _plugin;
  final Logger _log;

  @override
  Future<Result<List<SharedItem>, IncomingShareFailure>> initial() async {
    try {
      return Ok(_toItems(await _plugin.getInitialMedia()));
    } catch (e, st) {
      _log.severe('Reading the launch share failed', e, st);
      return const Err(IncomingShareFailure.platform);
    }
  }

  @override
  Stream<List<SharedItem>> get shares => _plugin
      .getMediaStream()
      .map(_toItems)
      .handleError(
        (Object e, StackTrace st) =>
            _log.severe('Receiving a share failed', e, st),
      );

  @override
  Future<Result<void, IncomingShareFailure>> reset() async {
    try {
      await _plugin.reset();
      return const Ok(null);
    } catch (e, st) {
      _log.severe('Resetting the share failed', e, st);
      return const Err(IncomingShareFailure.platform);
    }
  }

  static List<SharedItem> _toItems(List<SharedMediaFile> media) => [
    for (final m in media) ?_toItem(m),
  ];

  static SharedItem? _toItem(SharedMediaFile media) {
    final value = media.path;
    if (value.isEmpty) return null;
    if (_isLocalFile(value)) {
      final name = value.split(Platform.pathSeparator).last;
      return SharedFile(
        path: value,
        mime: media.mimeType ?? MimeTypes.forFileName(name),
        name: name,
      );
    }
    return SharedText(value);
  }

  static bool _isLocalFile(String value) =>
      value.startsWith('/') && File(value).existsSync();
}
