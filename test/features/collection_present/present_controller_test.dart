import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/app_graph.dart';
import 'package:knit/core/attachments/presentation/attachment_image_cache.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/collection_present/models/present_link.dart';
import 'package:knit/features/collection_present/models/slide.dart';
import 'package:knit/features/collection_present/present_controller.dart';
import 'package:knit/features/collection_present/present_follow.dart';
import 'package:knit/features/collection_present/present_message.dart';
import 'package:knit/features/collection_present/present_repository.dart';
import 'package:knit/features/collection_present/present_state.dart';
import 'package:knit/shared/audio_playback/audio_playback.dart';
import 'package:knit/shared/audio_playback/models/playback_source.dart';
import 'package:knit/shared/audio_playback/models/playback_state.dart';
import 'package:knit/shared/url_opener/url_open_failure.dart';
import 'package:knit/sync/sync.dart';
import 'package:logging/logging.dart';

import '../../fakes/fake_audio_player.dart';
import '../../fakes/fake_present_progress_store.dart';
import '../../fakes/fake_url_opener.dart';
import 'present_support.dart';

/// The presentation controller over the real read on an in-memory
/// [SyncStore], with the preferences, the player and the browser faked.
///
/// 'col': title, [gate + built], [square + market], [museum]; `built` links
/// to the card `museum` and to the collection 'other'.
/// 'other': title, [m1], [m2 + back]; `back` links to 'col' and to `square`.
void main() {
  late AppGraph graph;
  late FakePresentProgressStore progress;
  late CountingAttachments attachments;
  late FakeAudioPlayer player;
  late AudioPlayback playback;
  late FakeUrlOpener urls;
  final controllers = <PresentController>[];

  setUp(() async {
    final opened = await openGraph();
    final store = opened.store;
    graph = opened.graph;
    await addCollection(store, 'col', 'Old town', coverAttachmentId: 'cover');
    await addCard(
      store,
      'gate',
      'col',
      'a1',
      kind: 'image',
      attachmentId: 'gate-att',
    );
    await addCard(store, 'built', 'col', 'a2', text: 'Built in 1400');
    await addCard(
      store,
      'square',
      'col',
      'a3',
      kind: 'image',
      attachmentId: 'square-att',
    );
    await addCard(
      store,
      'market',
      'col',
      'a4',
      kind: 'audio',
      attachmentId: 'market-att',
    );
    await addCard(
      store,
      'museum',
      'col',
      'a5',
      kind: 'image',
      attachmentId: 'museum-att',
    );
    await addCollection(store, 'other', 'Museums');
    await addCard(store, 'm1', 'other', 'b1', text: 'The city museum');
    await addCard(
      store,
      'm2',
      'other',
      'b2',
      kind: 'image',
      attachmentId: 'm2-att',
    );
    await addCard(
      store,
      'back',
      'other',
      'b3',
      text: 'Back to town, see the square',
    );
    await addLink(store, 'l1', 'built', 'card', 'museum');
    await addLink(store, 'l2', 'built', 'collection', 'other');
    await addLink(store, 'l3', 'back', 'collection', 'col');
    await addLink(store, 'l4', 'back', 'card', 'square');

    progress = FakePresentProgressStore();
    attachments = CountingAttachments();
    player = FakeAudioPlayer();
    playback = AudioPlayback(player: player, attachments: attachments);
    urls = FakeUrlOpener();
  });

  tearDown(() {
    for (final c in controllers) {
      c.dispose();
    }
    controllers.clear();
  });

  PresentController present(
    String collectionId, {
    String? focusCardId,
    List<String> presentedBelow = const [],
  }) {
    final c = PresentController(
      collectionId: collectionId,
      focusCardId: focusCardId,
      presentedBelow: presentedBelow,
      presentations: PresentRepository(graph: graph, logger: Logger('test')),
      progress: progress,
      images: AttachmentImageCache(attachmentReadRepository: attachments),
      playback: playback,
      urls: urls,
    );
    controllers.add(c);
    return c;
  }

  PresentReady ready(PresentController c) => switch (c.state) {
    final PresentReady r => r,
    final other => throw StateError('not ready: $other'),
  };

  CardSlide slide(PresentController c, int index) =>
      ready(c).deck.slides[index] as CardSlide;

  PresentLink linkTo(CardSlide slide, String id) =>
      slide.notes.expand((n) => n.links).firstWhere((l) => l.id == id);

  /// Follows [link] from [from] and presents its target on top, loaded.
  Future<(PresentFollow, PresentController?)> follow(
    PresentController from,
    PresentLink link,
  ) async {
    final where = from.followLink(link);
    if (where case PresentOnTop(
      :final collectionId,
      :final focusCardId,
      :final presentedBelow,
    )) {
      final top = present(
        collectionId,
        focusCardId: focusCardId,
        presentedBelow: presentedBelow,
      );
      await top.load();
      return (where, top);
    }
    return (where, null);
  }

  test('load plans the slides and loads the first images', () async {
    final c = present('col');
    expect(c.state, isA<PresentLoading>());
    await c.load();
    await pumpEventQueue();

    final r = ready(c);
    expect(r.deck.length, 4);
    expect(r.index, 0);
    expect(r.resumeIndex, isNull);
    expect(r.overlayVisible, isTrue);
    // The title slide and the one after it.
    expect(attachments.reads, unorderedEquals(['cover', 'gate-att']));
  });

  test('a collection that is gone shows the failure', () async {
    final c = present('nope');
    await c.load();
    expect(c.state, isA<PresentFailed>());
  });

  test('a second load reads nothing again', () async {
    final c = present('col');
    await Future.wait([c.load(), c.load()]);
    await pumpEventQueue();
    expect(attachments.reads, hasLength(2));
  });

  test('offers the slide it was left on until the viewer moves', () async {
    progress.anchors['col'] = 'square';
    final c = present('col');
    await c.load();
    expect(ready(c).resumeIndex, 2);

    c.pageChanged(2);
    expect(ready(c).resumeIndex, isNull);
    expect(ready(c).overlayVisible, isFalse);
  });

  test('a slide that no longer exists offers nothing', () async {
    progress.anchors['col'] = 'deleted-card';
    final c = present('col');
    await c.load();
    expect(ready(c).resumeIndex, isNull);
  });

  test('a failing preferences store still presents, from the title', () async {
    progress.failing = true;
    final c = present('col');
    await c.load();
    expect(ready(c).index, 0);
    expect(ready(c).resumeIndex, isNull);
  });

  test('turning a slide remembers it; the title slide forgets', () async {
    final c = present('col');
    await c.load();

    c.pageChanged(3);
    await pumpEventQueue();
    expect(progress.anchors['col'], 'museum');
    expect(attachments.reads, contains('museum-att'));

    c.pageChanged(0);
    await pumpEventQueue();
    expect(progress.anchors.containsKey('col'), isFalse);
  });

  test('a tap toggles the overlay', () async {
    final c = present('col');
    await c.load();
    c.toggleOverlay();
    expect(ready(c).overlayVisible, isFalse);
    c.toggleOverlay();
    expect(ready(c).overlayVisible, isTrue);
  });

  group('following links', () {
    test('a card in this collection turns the deck to its slide', () async {
      final c = present('col');
      await c.load();
      final (where, top) = await follow(c, linkTo(slide(c, 1), 'museum'));
      expect(where, const JumpToSlide(3));
      expect(top, isNull);
    });

    test('another collection is presented on top, over this stack', () async {
      final c = present('col');
      await c.load();
      final (where, top) = await follow(c, linkTo(slide(c, 1), 'other'));

      expect(where, const PresentOnTop('other', presentedBelow: ['col']));
      expect(ready(top!).deck.slides[0], isA<TitleSlide>());
      expect(ready(top).index, 0);
    });

    test(
      'a collection further down is gone back to, not pushed again',
      () async {
        final c = present('col');
        await c.load();
        final (_, top) = await follow(c, linkTo(slide(c, 1), 'other'));
        final back = slide(top!, 2);

        final toCol = top.followLink(linkTo(back, 'col'));
        expect(toCol, const ReturnToPresentation('col'));
        final toSquare = top.followLink(linkTo(back, 'square'));
        expect(
          toSquare,
          const ReturnToPresentation('col', focusCardId: 'square'),
        );

        // The one below stays on its slide, or turns to the card's.
        c.pageChanged(1);
        expect(c.returnedTo(toCol as ReturnToPresentation), 1);
        expect(c.returnedTo(toSquare as ReturnToPresentation), 2);
        // A presentation that isn't the target passes it on.
        expect(top.returnedTo(toCol), isNull);
      },
    );

    test(
      'opening at a linked slide leaves the remembered slide alone',
      () async {
        progress.anchors['other'] = 'm1';
        final top = present(
          'other',
          focusCardId: 'm2',
          presentedBelow: ['col'],
        );
        await top.load();
        await pumpEventQueue();

        expect(ready(top).index, 2);
        expect(ready(top).resumeIndex, isNull);
        expect(progress.anchors['other'], 'm1');

        // The viewer's own turns count as usual.
        top.pageChanged(0);
        await pumpEventQueue();
        expect(progress.anchors.containsKey('other'), isFalse);
        top.pageChanged(2);
        await pumpEventQueue();
        expect(progress.anchors['other'], 'm2');
      },
    );
  });

  test('openUrl reports a browser that refused', () async {
    final c = present('col');
    expect(
      await c.openUrl('https://example.com'),
      isA<Ok<void, PresentMessage>>(),
    );
    urls.failure = UrlOpenFailure.declined;
    expect(
      await c.openUrl('nope'),
      isA<Err<void, PresentMessage>>().having(
        (e) => e.failure,
        'failure',
        PresentMessage.linkOpenFailed,
      ),
    );
    expect(urls.opened, ['https://example.com', 'nope']);
  });

  test('an audio card plays through the shared player, and stops when the '
      'presentation closes', () async {
    final c = present('col');
    await c.load();
    final audio = slide(c, 2).notes.single;
    await c.toggleAudio(audio);
    final states = <PlaybackState>[];
    final sub = playback.watch().listen(states.add);
    await pumpEventQueue();
    expect(
      states.last,
      isA<PlaybackActive>().having(
        (s) => s.source,
        'source',
        const AttachmentClip('market-att'),
      ),
    );
    expect(player.calls, ['play']);

    controllers.remove(c);
    c.dispose();
    await pumpEventQueue();
    expect(player.calls, contains('stop'));
    expect(states.last, isA<PlaybackIdle>());
    await sub.cancel();
  });

  test(
    'closing a presentation that played nothing leaves the player alone',
    () async {
      final c = present('col');
      await c.load();
      controllers.remove(c);
      c.dispose();
      await pumpEventQueue();
      expect(player.calls, isNot(contains('stop')));
    },
  );
}
