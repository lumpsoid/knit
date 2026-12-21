import 'package:flutter_test/flutter_test.dart';
import 'package:knit/shared/incoming_share/incoming_shares.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';

import '../../fakes/fake_incoming_share_source.dart';

void main() {
  test('the launch share is pending; take hands it out once and resets the '
      'platform', () async {
    final source = FakeIncomingShareSource(launch: const [SharedText('hi')]);
    final shares = IncomingShares(source: source);
    await shares.start();

    final taken = shares.take();
    expect((taken?.single as SharedText?)?.text, 'hi');
    expect(shares.take(), isNull);
    expect(source.resets, 1);
    await shares.close();
  });

  test('a warm share replaces one nobody took; watch shows each', () async {
    final source = FakeIncomingShareSource();
    final shares = IncomingShares(source: source);
    await shares.start();
    final seen = <List<SharedItem>?>[];
    final watching = shares.watch().listen(seen.add);

    source.share(const [SharedText('one')]);
    source.share(const [SharedText('two')]);
    await pumpEventQueue();

    expect(seen.first, isNull);
    expect(seen, hasLength(3));
    expect((shares.take()?.single as SharedText?)?.text, 'two');
    await pumpEventQueue();
    expect(seen.last, isNull);
    await watching.cancel();
    await shares.close();
  });

  test('an empty share is ignored, and a failed launch read leaves nothing '
      'pending', () async {
    final source = FakeIncomingShareSource()..failLaunch = true;
    final shares = IncomingShares(source: source);
    await shares.start();
    source.share(const []);
    await pumpEventQueue();

    expect(shares.take(), isNull);
    expect(source.resets, 0);
    await shares.close();
  });
}
