import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:knit/core/files/domain/domain.dart';
import 'package:result_dart/result_dart.dart';

/// [FileSavePort] over `package:file_picker`, for desktop: opens a save-file
/// dialog, then copies the finished file to the chosen path. The picker writes
/// no bytes itself (empty `bytes`) and returns the path, or `null` when the
/// user cancels.
class FilePickerFileSavePort implements FileSavePort {
  const FilePickerFileSavePort();

  @override
  Future<Result<bool, FileFailure>> save(OutgoingFile file) async {
    try {
      final dest = await FilePicker.saveFile(
        fileName: file.fileName,
        bytes: Uint8List(0),
        type: FileType.custom,
        allowedExtensions: [file.extension],
      );
      if (dest != null) await File(file.path).copy(dest);
      return Ok(dest != null);
    } catch (e, st) {
      return Failure(FileSaveFailure(e, st));
    }
  }
}

/// [FileSourcePort] over `package:file_picker`. Returns the picked file's local
/// path, without reading it. A cancel returns `null`.
class FilePickerFileSourcePort implements FileSourcePort {
  const FilePickerFileSourcePort();

  @override
  Future<Result<String?, FileFailure>> pick({List<String>? extensions}) async {
    try {
      final result = await FilePicker.pickFiles(
        type: extensions == null ? FileType.any : FileType.custom,
        allowedExtensions: extensions,
      );
      if (result == null || result.files.isEmpty) {
        return const Ok<String?, FileFailure>(null);
      }
      final path = result.files.first.path;
      if (path == null) {
        return Failure(
          FileSourceFailure(StateError('the picked file has no local path')),
        );
      }
      return Ok(path);
    } catch (e, st) {
      return Failure(FileSourceFailure(e, st));
    }
  }
}
