import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/identity/models/nickname.dart';

void main() {
  Matcher refused(NicknameError error) => isA<Err<Nickname, NicknameError>>()
      .having((e) => e.failure, 'failure', error);

  test('trims what was typed', () {
    final parsed = Nickname.parse('  mira \n');
    expect(parsed, isA<Ok<Nickname, NicknameError>>());
    if (parsed case Ok(:final value)) expect(value.value, 'mira');
  });

  test('refuses blank text', () {
    for (final raw in ['', '   ', '\t\n']) {
      expect(Nickname.parse(raw), refused(NicknameError.blank));
    }
  });

  test('takes up to 40 characters, counted as the user sees them', () {
    expect(Nickname.parse('a' * 40), isA<Ok<Nickname, NicknameError>>());
    // One family emoji is one character but several code points.
    expect(Nickname.parse('👨‍👩‍👧' * 40), isA<Ok<Nickname, NicknameError>>());
    expect(Nickname.parse(' ${'a' * 40} '), isA<Ok<Nickname, NicknameError>>());
  });

  test('refuses more than 40 characters', () {
    expect(Nickname.parse('a' * 41), refused(NicknameError.tooLong));
  });
}
