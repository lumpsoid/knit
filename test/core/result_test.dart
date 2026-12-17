import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/result.dart';

enum _Failure { offline }

String _describe(Result<int, _Failure> result) => switch (result) {
  Ok(:final value) => 'ok $value',
  Err(:final failure) => 'err ${failure.name}',
};

void main() {
  test('Ok carries its value through a switch', () {
    expect(_describe(const Ok(3)), 'ok 3');
  });

  test('Err carries its failure through a switch', () {
    expect(_describe(const Err(_Failure.offline)), 'err offline');
  });
}
