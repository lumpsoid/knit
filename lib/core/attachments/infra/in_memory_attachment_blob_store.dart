import 'dart:io';
import 'dart:typed_data';

import 'package:knit/core/attachments/domain/attachment_blob_store.dart';

/// In-memory [AttachmentBlobStore] for dev mode and tests — bytes held in a map
/// keyed by `content_hash`. [pathOf] is the one place that touches disk: it
/// writes a blob into a private temp directory so another isolate can read it.
class InMemoryAttachmentBlobStore implements AttachmentBlobStore {
  final Map<String, Uint8List> _blobs = {};
  Future<Directory>? _pathDir;

  @override
  Future<void> put(String contentHash, Uint8List bytes) async =>
      _blobs[contentHash] = bytes;

  @override
  Future<Uint8List?> readBytes(String contentHash) async => _blobs[contentHash];

  @override
  Future<bool> exists(String contentHash) async =>
      _blobs.containsKey(contentHash);

  @override
  Future<void> delete(String contentHash) async => _blobs.remove(contentHash);

  @override
  Future<int?> sizeOf(String contentHash) async => _blobs[contentHash]?.length;

  @override
  Future<String?> pathOf(String contentHash) async {
    final bytes = _blobs[contentHash];
    if (bytes == null) return null;
    final dir = await (_pathDir ??= Directory.systemTemp.createTemp(
      'knit-blobs-',
    ));
    final file = File('${dir.path}/$contentHash');
    if (!await file.exists()) await file.writeAsBytes(bytes);
    return file.path;
  }

  @override
  Future<void> putFile(String contentHash, String path) async {
    final file = File(path);
    final bytes = await file.readAsBytes();
    _blobs.putIfAbsent(contentHash, () => bytes);
    await file.delete();
  }
}
