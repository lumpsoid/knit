import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:knit/core/attachments/domain/domain.dart';

const String _manifestEntry = 'manifest.json';
const String _logEntry = 'log.jsonl';
const String _blobsPrefix = 'blobs/';

/// One attachment blob to write: its [hash] (the entry is `blobs/<hash>`), the
/// file holding its bytes, and whether it is [stored] as-is (already-compressed
/// media) rather than deflated.
class LogArchiveBlob {
  const LogArchiveBlob({
    required this.hash,
    required this.path,
    this.stored = false,
  });

  final String hash;
  final String path;
  final bool stored;
}

/// A read archive: the small entries in memory, each blob staged as a file.
class LogArchiveContents {
  const LogArchiveContents({
    required this.manifest,
    required this.opLines,
    this.extras = const {},
    this.blobs = const {},
    this.mismatchedBlobs = const {},
  });

  final Map<String, Object?> manifest;
  final List<String> opLines;
  final Map<String, String> extras;

  /// `content_hash` -> the staged file holding its bytes.
  final Map<String, String> blobs;

  /// Hashes in [blobs] whose bytes do not hash to their name.
  final Set<String> mismatchedBlobs;
}

/// Zip (de)serialization of the signed-log archive both the backup bundle and
/// the collection share file use: `manifest.json` (the format header),
/// `log.jsonl` (one signed PersistedOp row per line, verbatim),
/// `blobs/<content_hash>` (raw attachment bytes) and any extra JSON text
/// entries by name (the backup's `identity.json`). It reads and writes files,
/// streaming each blob on its own, so callers run it on a background isolate
/// (`Isolate.run`). The callers check the manifest's format and version.
abstract final class LogArchive {
  static final _safeBlobName = RegExp(r'^[A-Za-z0-9._-]+$');

  /// Stream a zip to [zipPath]: the manifest, log and extras from memory, then
  /// each blob from its file, so one blob is open at a time. The entry names
  /// and order are those of [encode].
  static void write(
    String zipPath, {
    required Map<String, Object?> manifest,
    required List<String> opLines,
    Map<String, String> extras = const {},
    List<LogArchiveBlob> blobs = const [],
  }) {
    final output = OutputFileStream(zipPath);
    try {
      final encoder = ZipEncoder()..startEncode(output);
      encoder
        ..add(ArchiveFile.string(_manifestEntry, jsonEncode(manifest)))
        ..add(ArchiveFile.string(_logEntry, opLines.join('\n')));
      extras.forEach((name, text) {
        encoder.add(ArchiveFile.string(name, text));
      });
      for (final blob in blobs) {
        // `add` closes the blob's stream after writing it.
        final file =
            ArchiveFile.stream(
                '$_blobsPrefix${blob.hash}',
                InputFileStream(blob.path),
              )
              ..compression = blob.stored
                  ? CompressionType.none
                  : CompressionType.deflate;
        encoder.add(file);
      }
      encoder.endEncode();
    } finally {
      output.closeSync();
    }
  }

  /// Read a zip from [zipPath] without holding its blobs in memory. The small
  /// entries come back in [LogArchiveContents]; with a [blobDir] each
  /// `blobs/<hash>` is written there and staged. Throws [FormatException] for
  /// the same malformed input as [decode].
  static Future<LogArchiveContents> read(
    String zipPath, {
    Set<String> extras = const {},
    String? blobDir,
  }) async {
    // Opened outside the decode try: InputFileStream opens the file eagerly, so
    // a missing or unreadable file is a FileSystemException, not a bad archive.
    final input = InputFileStream(zipPath);
    try {
      final Archive archive;
      try {
        archive = ZipDecoder().decodeStream(input);
      } catch (e) {
        throw const FormatException('not a valid zip archive');
      }

      final manifestFile = archive.findFile(_manifestEntry);
      if (manifestFile == null) {
        throw const FormatException('missing manifest.json');
      }
      final Object? manifest;
      try {
        manifest = jsonDecode(utf8.decode(manifestFile.content));
      } on FormatException {
        throw const FormatException('malformed manifest.json');
      }
      if (manifest is! Map<String, Object?>) {
        throw const FormatException('malformed manifest.json');
      }

      final logFile = archive.findFile(_logEntry);
      final opLines = logFile == null
          ? const <String>[]
          : const LineSplitter()
                .convert(utf8.decode(logFile.content))
                .where((line) => line.trim().isNotEmpty)
                .toList(growable: false);

      final blobs = <String, String>{};
      final mismatched = <String>{};
      if (blobDir != null) {
        for (final file in archive.files) {
          if (!file.name.startsWith(_blobsPrefix)) continue;
          final hash = file.name.substring(_blobsPrefix.length);
          if (!_safeBlobName.hasMatch(hash) || hash == '.' || hash == '..') {
            continue;
          }
          final bytes = file.readBytes();
          // Drops the decoded copy only; closeSync would close the shared zip.
          file.clear();
          if (bytes == null) continue;
          final path = '$blobDir/$hash';
          File(path).writeAsBytesSync(bytes);
          if (await sha256Hex(bytes) != hash) mismatched.add(hash);
          blobs[hash] = path;
        }
      }

      return LogArchiveContents(
        manifest: manifest,
        opLines: opLines,
        extras: {
          for (final name in extras)
            if (archive.findFile(name) case final file?)
              name: utf8.decode(file.content),
        },
        blobs: blobs,
        mismatchedBlobs: mismatched,
      );
    } finally {
      input.closeSync();
    }
  }
}
