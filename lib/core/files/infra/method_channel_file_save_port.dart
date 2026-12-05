import 'package:flutter/services.dart';
import 'package:knit/core/files/domain/domain.dart';
import 'package:result_dart/result_dart.dart';

/// [FileSavePort] over the `knit/file_save` method channel (`FileSaveChannel.kt`),
/// for Android: the system save dialog, then a chunked copy of the file on a
/// background thread - the file is never loaded into memory.
class MethodChannelFileSavePort implements FileSavePort {
  MethodChannelFileSavePort({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'knit/file_save';

  final MethodChannel _channel;

  @override
  Future<Result<bool, FileFailure>> save(OutgoingFile file) async {
    try {
      final saved = await _channel.invokeMethod<bool>('save', {
        'path': file.path,
        'fileName': file.fileName,
        'mimeType': file.mimeType,
      });
      return Ok(saved == true);
    } catch (e, st) {
      return Failure(FileSaveFailure(e, st));
    }
  }
}
