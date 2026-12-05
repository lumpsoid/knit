import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/files/files.dart';

void main() {
  group('ArchiveCompression.stores', () {
    test('stores already-compressed images', () {
      for (final mime in [
        'image/jpeg',
        'image/png',
        'image/webp',
        'image/heic',
        'image/gif',
      ]) {
        expect(ArchiveCompression.stores(mime), isTrue, reason: mime);
      }
    });

    test('stores audio and video', () {
      for (final mime in ['audio/mp4', 'audio/mpeg', 'video/mp4']) {
        expect(ArchiveCompression.stores(mime), isTrue, reason: mime);
      }
    });

    test('stores zip-based containers', () {
      for (final mime in [
        'application/zip',
        'application/epub+zip',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/vnd.oasis.opendocument.text',
      ]) {
        expect(ArchiveCompression.stores(mime), isTrue, reason: mime);
      }
    });

    test('deflates text, pdf and unknown mimes', () {
      for (final mime in [
        'text/plain',
        'application/pdf',
        'image/svg+xml',
        'application/octet-stream',
        '',
      ]) {
        expect(ArchiveCompression.stores(mime), isFalse, reason: mime);
      }
      expect(ArchiveCompression.stores(null), isFalse);
    });

    test('ignores case and parameters', () {
      expect(ArchiveCompression.stores('IMAGE/JPEG; q=1'), isTrue);
      expect(ArchiveCompression.stores(' text/plain;charset=utf-8'), isFalse);
    });
  });
}
