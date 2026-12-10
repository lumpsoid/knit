import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/collection/domain/recent_files.dart';

/// "Already in Knit" (§4.2): newest first, one row per file content, capped.
void main() {
  RecentFile file(String id, {required int at, String? hash}) => RecentFile(
    attachmentId: id,
    name: id,
    size: 1,
    contentHash: hash ?? id,
    storedAt: at,
  );

  test('newest first', () {
    final picked = RecentFiles.pick([file('a', at: 1), file('b', at: 2)]);
    expect(picked.map((f) => f.attachmentId), ['b', 'a']);
  });

  test('the same content is offered once, its newest copy', () {
    final picked = RecentFiles.pick([
      file('first', at: 1, hash: 'h'),
      file('second', at: 2, hash: 'h'),
    ]);
    expect(picked.map((f) => f.attachmentId), ['second']);
  });

  test('at most the shown count', () {
    final picked = RecentFiles.pick([
      for (var i = 0; i < RecentFiles.shown + 5; i++) file('f$i', at: i),
    ]);
    expect(picked, hasLength(RecentFiles.shown));
  });
}
