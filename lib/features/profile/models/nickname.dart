import 'package:knit/core/result.dart';

/// What a person is called (spec §5): a free display label, trimmed and never
/// blank. Uniqueness comes from the public key, not from the nickname.
final class Nickname {
  const Nickname._(this.value);

  final String value;

  /// Reads a typed [raw] nickname: surrounding whitespace is dropped.
  static Result<Nickname, NicknameError> parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const Err(NicknameError.blank);
    return Ok(Nickname._(trimmed));
  }
}

/// Why a typed nickname was refused.
enum NicknameError { blank }
