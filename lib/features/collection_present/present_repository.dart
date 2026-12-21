import 'package:knit/app/app_graph.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/collection_present/models/present_card.dart';
import 'package:knit/features/collection_present/models/present_link.dart';
import 'package:knit/features/collection_present/models/present_link_kind.dart';
import 'package:knit/features/collection_present/models/present_source.dart';
import 'package:knit/features/collection_present/present_load_failure.dart';
import 'package:knit/shared/cards/card_preview_text.dart';
import 'package:knit/shared/cards/models/card_kind.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

/// What a presentation is planned from, read from the graph's [SyncStore]:
/// the header, the whole live feed (§8.7), the audio/file names in one
/// batched read, and each linked card's live links both ways (§4.4) with
/// their far end's label, collection and picture. Broken links (§8.6.1), a
/// card in a deleted collection too, are left out.
final class PresentRepository {
  PresentRepository({required AppGraph graph, Logger? logger})
    : _graph = graph,
      _log = logger ?? Logger('knit.present');

  final AppGraph _graph;
  final Logger _log;

  /// How much of a card's text labels a "See also" chip.
  static const int _labelLength = 60;

  /// [collectionId]'s header and every live card in feed order, each with
  /// its live links. Never throws.
  Future<Result<PresentSource, PresentLoadFailure>> read(
    String collectionId,
  ) async {
    try {
      final store = _graph.store;
      final header = await store.get(EntityType.collection, collectionId);
      if (header == null || header.deleted) {
        return const Err(PresentLoadFailure.missing);
      }
      final rows = await store.feed(collectionId);

      final meta = {
        for (final att in await store.getMany(EntityType.attachment, {
          for (final card in rows)
            if (_needsMeta(card)) ?card.content['attachment_id'] as String?,
        }))
          if (!att.deleted) att.id: att,
      };

      // Only cards that take part in a link pay for the per-card link reads.
      final counts = await store.linkCounts([for (final c in rows) c.id]);
      final cards = <PresentCard>[];
      for (final row in rows) {
        final linked = (counts[row.id] ?? 0) > 0;
        cards.add(
          _card(
            row,
            meta[row.content['attachment_id']],
            linked ? await _links(store, row.id) : const [],
          ),
        );
      }

      return Ok(
        PresentSource(
          collectionId: collectionId,
          title: header.content['title'] as String? ?? '',
          description: header.content['description'] as String?,
          coverAttachmentId: header.content['cover_attachment_id'] as String?,
          cards: cards,
        ),
      );
    } catch (e, st) {
      _log.severe('present read failed', e, st);
      return const Err(PresentLoadFailure.storage);
    }
  }

  /// The live far ends of [cardId]'s links-out, then its backlinks, each once.
  Future<List<PresentLink>> _links(SyncStore store, String cardId) async {
    final links = <PresentLink>[];
    final seen = <String>{};
    Future<void> add(Snapshot link, {required bool outgoing}) async {
      final side = outgoing ? 'target' : 'source';
      final kind = _linkKind(link.content['${side}_type'] as String?);
      final id = link.content['${side}_id'] as String?;
      if (kind == null || id == null || !seen.add(id)) return;
      final other = await store.get(_entityType(kind), id);
      if (other == null || other.deleted) return;
      switch (kind) {
        case PresentLinkKind.collection:
          links.add(
            PresentLink(
              kind: kind,
              id: id,
              label: _label(other.content['title'] as String?),
              collectionId: id,
              outgoing: outgoing,
              imageAttachmentId:
                  other.content['cover_attachment_id'] as String?,
            ),
          );
        case PresentLinkKind.card:
          final collectionId = other.content['collection_id'] as String?;
          final home = collectionId == null
              ? null
              : await store.get(EntityType.collection, collectionId);
          if (collectionId == null || home == null || home.deleted) return;
          final cardKind = CardKind.fromTag(other.content['kind'] as String?);
          final attachmentId = other.content['attachment_id'] as String?;
          final named = attachmentId != null && _needsMeta(other)
              ? await store.get(EntityType.attachment, attachmentId)
              : null;
          links.add(
            PresentLink(
              kind: kind,
              id: id,
              label: _label(
                CardPreviewText.of(
                  cardKind,
                  other.content['text'] as String?,
                  named?.content[AttachmentSchema.colName] as String?,
                ),
              ),
              collectionId: collectionId,
              outgoing: outgoing,
              collectionTitle: home.content['title'] as String? ?? '',
              imageAttachmentId: cardKind == CardKind.image
                  ? attachmentId
                  : null,
            ),
          );
      }
    }

    for (final link in await store.linksOut(cardId)) {
      await add(link, outgoing: true);
    }
    for (final link in await store.backlinks(cardId)) {
      await add(link, outgoing: false);
    }
    return links;
  }

  static PresentCard _card(
    Snapshot row,
    Snapshot? att,
    List<PresentLink> links,
  ) {
    final withMeta = att != null && _needsMeta(row);
    return PresentCard(
      id: row.id,
      kind: CardKind.fromTag(row.content['kind'] as String?),
      text: row.content['text'] as String?,
      attachmentId: row.content['attachment_id'] as String?,
      moreAttachmentIds: CardSchema.decodeMoreAttachmentIds(
        row.content[CardSchema.colMoreAttachmentIds],
      ),
      fileName: withMeta
          ? att.content[AttachmentSchema.colName] as String?
          : null,
      settled: row.content[CardSchema.colSettledAt] != null,
      emphasized: row.content[CardSchema.colEmphasizedAt] != null,
      links: links,
    );
  }

  static bool _needsMeta(Snapshot card) {
    final kind = CardKind.fromTag(card.content['kind'] as String?);
    return kind == CardKind.file || kind == CardKind.audio;
  }

  static PresentLinkKind? _linkKind(String? tag) => switch (tag) {
    'card' => PresentLinkKind.card,
    'collection' => PresentLinkKind.collection,
    _ => null,
  };

  static EntityType _entityType(PresentLinkKind kind) => switch (kind) {
    PresentLinkKind.card => EntityType.card,
    PresentLinkKind.collection => EntityType.collection,
  };

  static String _label(String? raw) {
    final text = (raw ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    return text.length > _labelLength
        ? '${text.substring(0, _labelLength)}…'
        : text;
  }
}
