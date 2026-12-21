import 'package:knit/app/app_graph.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/card_edit/domain/card_edit_target_failure.dart';
import 'package:knit/features/card_edit/presentation/card_edit_route_args.dart';
import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// Reads the card the Card Edit page opens by id ([CardEditRoute]) into the
/// same input the Collection page writes to the carrier. Never throws: a store
/// error is logged here and returned as [CardEditTargetFailure.storage].
final class CardEditTargetRepository {
  CardEditTargetRepository({required AppGraph graph, Logger? logger})
    : _graph = graph,
      _log = logger ?? Logger('knit.card_edit');

  /// Read lazily: the store is bound by App Launch, after this is built.
  final AppGraph _graph;
  final Logger _log;

  /// Reads the live card [cardId].
  Future<Result<CardEditRouteArgs, CardEditTargetFailure>> read(
    String cardId,
  ) async {
    try {
      final store = _graph.store;
      final card = await store.get(EntityType.card, cardId);
      if (card == null || card.deleted) {
        return const Err(CardEditTargetFailure.missing);
      }
      final content = card.content;
      final kind = CardKind.fromTag(content[CardSchema.colKind] as String?);
      final attachmentId = content[CardSchema.colAttachmentId] as String?;
      String? fileName;
      int? fileSize;
      if (kind.namedByFile && attachmentId != null) {
        final att = await store.get(EntityType.attachment, attachmentId);
        if (att != null && !att.deleted) {
          fileName = att.content[AttachmentSchema.colName] as String?;
          fileSize = att.content[AttachmentSchema.colSize] as int?;
        }
      }
      return Ok(
        InMemoryCardEditRouteArgsStore()..open(
          cardId: cardId,
          collectionId: (content[CardSchema.colCollectionId] as String?) ?? '',
          initialText: (content[CardSchema.colText] as String?) ?? '',
          initialKind: kind,
          initialAttachmentId: attachmentId,
          initialMoreAttachmentIds: CardSchema.decodeMoreAttachmentIds(
            content[CardSchema.colMoreAttachmentIds],
          ),
          initialAttachmentKind: attachmentId == null ? null : kind,
          initialFileName: fileName,
          initialFileSize: fileSize,
          initialSettled: content[CardSchema.colSettledAt] != null,
          initialEmphasized: content[CardSchema.colEmphasizedAt] != null,
        ),
      );
    } catch (e, st) {
      _log.severe('Card edit target read failed', e, st);
      return const Err(CardEditTargetFailure.storage);
    }
  }
}
