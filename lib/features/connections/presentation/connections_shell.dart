import 'dart:async';

import 'package:effect_emitter/effect_emitter.dart';
import 'package:fcis_core/fcis_core.dart';
import 'package:logging/logging.dart';
import 'package:result_dart/result_dart.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/features/card_links/domain/card_links_failure.dart';
import 'package:knit/features/card_links/presentation/card_links_controller.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/features/connections/domain/connections_read_repository.dart';
import 'package:knit/features/connections/domain/mention_read_repository.dart';
import 'package:knit/features/connections/domain/unlinked_mentions.dart';
import 'package:knit/features/connections/presentation/connections_action.dart';
import 'package:knit/features/connections/presentation/connections_effect.dart';
import 'package:knit/features/connections/presentation/connections_ui_effect.dart';

/// Imperative shell for the Connections view (fcis.md §6.6). Unwraps each
/// repository [Result] at the seam (result.md §9.3) into a success/failure
/// Action; the updater never sees a Result. Linking an unlinked mention goes
/// through the shared card links, then re-reads the focus (via
/// [ReloadRequested]) so the projection — not an optimistic guess — is the
/// source of truth; the mentions themselves are the pure
/// [UnlinkedMentionFinder]'s pick over the read corpus. Removing a link,
/// clearing a broken one, and their Undo write the same way, then re-read; a
/// removal raises the "Link removed" snackbar and a clear the "Broken link
/// cleared" one, each carrying the Undo. The empty view's "Make a link" writes
/// through the card links too, then re-reads.
/// Each load tells the shared [AttachmentImageCache] which thumbnails the page
/// shows (the focus header's and the rows'); leaving releases them.
class ConnectionsShell extends Shell<ConnectionsEffect, ConnectionsAction> {
  ConnectionsShell({
    required ConnectionsReadRepository readRepository,
    required MentionReadRepository mentionRepository,
    required CardLinksController cardLinks,
    required AttachmentImageCache imageCache,
    required EffectEmitter<ConnectionsUiEffect> effectEmitter,
    required Logger logger,
  }) : _read = readRepository,
       _mentions = mentionRepository,
       _cardLinks = cardLinks,
       _images = imageCache,
       _effectEmitter = effectEmitter,
       _log = logger;

  final ConnectionsReadRepository _read;
  final MentionReadRepository _mentions;
  final CardLinksController _cardLinks;
  final AttachmentImageCache _images;
  final EffectEmitter<ConnectionsUiEffect> _effectEmitter;
  final Logger _log;

  /// This page's owner token in the shared image cache.
  final Object _thumbnails = Object();

  @override
  Future<void> run(
    ConnectionsEffect effect, {
    required void Function(ConnectionsAction) dispatch,
  }) async {
    switch (effect) {
      case LoadConnectionsEffect(:final kind, :final id):
        final result = await _read.loadConnections(kind, id);
        result.onTap(
          (data) {
            // The rows render at once; each thumbnail shows once it loads.
            unawaited(_images.show(_thumbnails, data.imageIds));
            dispatch(ConnectionsLoaded(data));
          },
          (failure) {
            _log.severe(
              'Connections load failed',
              failure.error,
              failure.stackTrace,
            );
            dispatch(const LoadFailed());
          },
        );

      case ReleaseImagesEffect():
        _images.release(_thumbnails);

      case LoadMentionsEffect(:final collectionId, :final title):
        final result = await _mentions.loadMentionCorpus(collectionId);
        result.onTap(
          (corpus) => dispatch(
            MentionsLoaded(
              collectionId: collectionId,
              mentions: UnlinkedMentionFinder.find(
                collectionId: collectionId,
                title: title,
                corpus: corpus,
              ),
            ),
          ),
          // The section is extra: a failed read just leaves it out (and ends
          // its placeholder row).
          (failure) {
            _log.severe(
              'Connections mentions load failed',
              failure.error,
              failure.stackTrace,
            );
            dispatch(
              MentionsLoaded(
                collectionId: collectionId,
                mentions: UnlinkedMentions.none,
              ),
            );
          },
        );

      case LinkMentionEffect(:final cardId, :final collectionId):
        final result = await _cardLinks.link(
          sourceId: cardId,
          targetKind: ConnectedEntityKind.collection,
          targetId: collectionId,
        );
        result.onTap((_) => dispatch(const ReloadRequested()), (failure) {
          _log.severe(
            'Connections link-mention failed',
            failure.error,
            failure.stackTrace,
          );
          _effectEmitter.push(
            const ConnectionsShowMessageUiEffect(ConnectionsMessage.linkFailed),
          );
          dispatch(LinkMentionFailed(cardId));
          dispatch(const ReloadRequested());
        });

      case MakeLinkEffect(:final cardId, :final targetKind, :final targetId):
        final result = await _cardLinks.link(
          sourceId: cardId,
          targetKind: targetKind,
          targetId: targetId,
        );
        _afterMakeLink(result.error, dispatch);

      case MakeLinkToNewCollectionEffect(:final cardId, :final title):
        final result = await _cardLinks.linkToNewCollection(
          sourceIds: [cardId],
          title: title,
        );
        _afterMakeLink(result.error, dispatch);

      case RemoveLinkEffect(:final linkId, :final ends):
        final result = await _cardLinks.unlink(linkId);
        result.onTap(
          (_) => _effectEmitter.push(ConnectionsLinkRemovedUiEffect(ends)),
          (failure) {
            _log.severe(
              'Connections remove-link failed',
              failure.error,
              failure.stackTrace,
            );
            _effectEmitter.push(
              const ConnectionsShowMessageUiEffect(
                ConnectionsMessage.removeFailed,
              ),
            );
          },
        );
        dispatch(const ReloadRequested());

      case RestoreLinkEffect(:final ends):
        final result = await _cardLinks.relink(
          sourceKind: ends.sourceKind,
          sourceId: ends.sourceId,
          targetKind: ends.targetKind,
          targetId: ends.targetId,
        );
        result.onFailure((failure) {
          _log.severe(
            'Connections undo-remove failed',
            failure.error,
            failure.stackTrace,
          );
          _effectEmitter.push(
            const ConnectionsShowMessageUiEffect(ConnectionsMessage.linkFailed),
          );
        });
        dispatch(const ReloadRequested());

      case ClearLinkEffect(:final linkId, :final ends):
        final result = await _cardLinks.unlink(linkId);
        result.onTap(
          (_) => _effectEmitter.push(ConnectionsLinkClearedUiEffect(ends)),
          (failure) {
            _log.severe(
              'Connections clear-link failed',
              failure.error,
              failure.stackTrace,
            );
            _effectEmitter.push(
              const ConnectionsShowMessageUiEffect(
                ConnectionsMessage.clearFailed,
              ),
            );
          },
        );
        dispatch(const ReloadRequested());
    }
  }

  /// After "Make a link": re-read either way, so the projection shows what was
  /// written; a failed write also says so.
  void _afterMakeLink(
    CardLinksFailure? failure,
    void Function(ConnectionsAction) dispatch,
  ) {
    if (failure != null) {
      _log.severe(
        'Connections make-link failed',
        failure.error,
        failure.stackTrace,
      );
      _effectEmitter.push(
        const ConnectionsShowMessageUiEffect(ConnectionsMessage.linkFailed),
      );
    }
    dispatch(const ReloadRequested());
  }
}
