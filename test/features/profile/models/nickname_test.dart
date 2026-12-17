import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/profile/models/nickname.dart';

void main() {
  test('trims what was typed', () {
    final parsed = Nickname.parse('  mira \n');
    expect(parsed, isA<Ok<Nickname, NicknameError>>());
    if (parsed case Ok(:final value)) expect(value.value, 'mira');
  });

  test('refuses blank text', () {
    for (final raw in ['', '   ', '\t\n']) {
      expect(
        Nickname.parse(raw),
        isA<Err<Nickname, NicknameError>>().having(
          (e) => e.failure,
          'failure',
          NicknameError.blank,
        ),
      );
    }
  });
}
