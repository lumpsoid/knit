import 'package:knit/features/card_reader/domain/card_reader_failure.dart';
import 'package:knit/features/card_reader/domain/reader_note.dart';
import 'package:result_dart/result_dart.dart';

/// Narrow read port for the full-screen card reader (business_logic.md §5):
/// one card, as [ReaderNote]. A missing or deleted card is a
/// [CardReaderNotFound] failure, not an empty note.
abstract interface class CardReaderReadRepository {
  Future<Result<ReaderNote, CardReaderFailure>> read(String cardId);
}
