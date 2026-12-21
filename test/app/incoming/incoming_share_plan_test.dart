import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/incoming/incoming_share_plan.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';

void main() {
  const note = SharedText('a note');
  const knitc = SharedFile(
    path: '/c/trip.knitc',
    mime: 'application/octet-stream',
    name: 'trip.knitc',
  );
  const byMime = SharedFile(
    path: '/c/x',
    mime: 'application/vnd.knit.collection+zip',
    name: 'x',
  );
  const photo = SharedFile(path: '/c/p.jpg', mime: 'image/jpeg', name: 'p.jpg');

  test('a collection file goes to the import, by name or by mime', () {
    expect(
      IncomingSharePlan.of(const [note, knitc], canImport: true),
      isA<ImportCollectionFile>().having(
        (p) => p.path,
        'path',
        '/c/trip.knitc',
      ),
    );
    expect(
      IncomingSharePlan.of(const [byMime], canImport: true),
      isA<ImportCollectionFile>().having((p) => p.path, 'path', '/c/x'),
    );
  });

  test('anything else is captured as cards, all of it', () {
    expect(
      IncomingSharePlan.of(const [note, photo], canImport: true),
      isA<CaptureSharedItems>().having((p) => p.items, 'items', [note, photo]),
    );
  });

  test('without the import wired, a collection file is captured too', () {
    expect(
      IncomingSharePlan.of(const [knitc], canImport: false),
      isA<CaptureSharedItems>(),
    );
  });
}
