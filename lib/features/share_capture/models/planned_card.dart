import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';

/// One card the capture will write, with its pre-computed [position] (§8.7).
/// [text] is set for text/link cards; [file] for image/audio/file cards.
final class PlannedCard {
  const PlannedCard({
    required this.kind,
    required this.position,
    this.text,
    this.file,
  });

  final CardKind kind;
  final String position;
  final String? text;
  final SharedFile? file;
}
