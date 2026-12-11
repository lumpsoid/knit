import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:knit/features/collection/presentation/collection_composer_state.dart';
import 'package:knit/features/collection/presentation/widgets/attach_audio_panel.dart';
import 'package:knit/features/collection/presentation/widgets/attach_gallery_grid.dart';
import 'package:knit/features/collection/presentation/widgets/attach_sheet.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The "+" attach sheet (§4.2): a mode row, swapped for the caption bar once
/// the mode has a selection.
void main() {
  Widget host(Widget sheet) => MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Align(alignment: Alignment.bottomCenter, child: sheet),
    ),
  );

  testWidgets('the mode row offers every mode and reports a tap', (
    tester,
  ) async {
    final picked = <AttachMode>[];
    await tester.pumpWidget(
      host(
        AttachSheet(
          mode: AttachMode.gallery,
          title: 'Photos',
          body: const SizedBox(),
          onModeSelected: picked.add,
        ),
      ),
    );

    for (final label in ['Gallery', 'File', 'Audio', 'Connection']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('File'));
    expect(picked, [AttachMode.file]);
  });

  testWidgets('a locked row ignores the other modes', (tester) async {
    final picked = <AttachMode>[];
    await tester.pumpWidget(
      host(
        AttachSheet(
          mode: AttachMode.audio,
          title: 'Voice note',
          locked: true,
          body: const SizedBox(),
          onModeSelected: picked.add,
        ),
      ),
    );

    await tester.tap(find.text('Gallery'));
    expect(picked, isEmpty);
  });

  testWidgets('a selection swaps the mode row for the caption bar', (
    tester,
  ) async {
    final caption = TextEditingController(text: 'typed');
    addTearDown(caption.dispose);
    var sends = 0;
    await tester.pumpWidget(
      host(
        AttachSheet(
          mode: AttachMode.gallery,
          title: 'Photos',
          body: const SizedBox(),
          onModeSelected: (_) {},
          captionBar: AttachCaptionBar(
            preview: const Text('3 photos'),
            captionController: caption,
            count: 3,
            onSend: () => sends++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gallery'), findsNothing);
    expect(find.text('typed'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.send));
    expect(sends, 1);
  });

  group('attach page', () {
    late TextEditingController caption;
    late FocusNode focus;

    setUp(() {
      caption = TextEditingController();
      focus = FocusNode();
    });

    tearDown(() {
      caption.dispose();
      focus.dispose();
    });

    Widget sheet({bool selected = true, VoidCallback? onDiscard}) => host(
      AttachSheet(
        mode: AttachMode.gallery,
        title: 'Recent',
        body: const SizedBox(),
        onModeSelected: (_) {},
        captionFocus: focus,
        onDiscard: onDiscard,
        captionBar: selected
            ? AttachCaptionBar(
                preview: const SizedBox(),
                captionController: caption,
                captionFocus: focus,
                onSend: () {},
              )
            : null,
      ),
    );

    testWidgets('focusing the caption turns the sheet into a page', (
      tester,
    ) async {
      await tester.pumpWidget(sheet());
      expect(find.byType(BackButton), findsNothing);
      expect(tester.getRect(find.byType(AttachSheet)).top, greaterThan(0));
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('Recent'), findsOneWidget);
      // It grows to the very top: a page, not a sheet.
      expect(tester.getRect(find.byType(AttachSheet)).top, 0);
      // Unmount before tearDown disposes the focus node.
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the page keeps its header below the status bar', (
      tester,
    ) async {
      // A 24-logical-pixel status bar, which the sheet's route hides from its
      // MediaQuery (useSafeArea: false).
      final statusBar = FakeViewPadding(top: 24 * tester.view.devicePixelRatio);
      tester.view
        ..padding = statusBar
        ..viewPadding = statusBar;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Builder(
          builder: (context) => MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: sheet(),
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      expect(tester.getRect(find.byType(AttachSheet)).top, 0);
      expect(
        tester.getRect(find.byType(BackButton)).top,
        greaterThanOrEqualTo(24),
      );
      expect(tester.getRect(find.text('Recent')).top, greaterThanOrEqualTo(24));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('back asks to discard; Cancel keeps, Discard drops', (
      tester,
    ) async {
      var discarded = 0;
      await tester.pumpWidget(sheet(onDiscard: () => discarded++));
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Discard selection?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(discarded, 0);
      expect(find.byType(BackButton), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(discarded, 1);
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('send waits while a photo is optimized', (tester) async {
    final caption = TextEditingController();
    addTearDown(caption.dispose);
    var sends = 0;
    await tester.pumpWidget(
      host(
        AttachCaptionBar(
          preview: const SizedBox(),
          captionController: caption,
          busy: true,
          onSend: () => sends++,
        ),
      ),
    );

    expect(find.byIcon(Icons.send), findsNothing);
    await tester.tap(find.byType(FloatingActionButton));
    expect(sends, 0);
  });

  group('Audio body', () {
    late List<String> calls;
    setUp(() => calls = []);

    Widget panel({AudioRecordingPhase? phase, bool hasClip = false}) =>
        AttachAudioPanel(
          phase: phase,
          hasClip: hasClip,
          levels: () => const Stream.empty(),
          onStart: () => calls.add('start'),
          onPause: () => calls.add('pause'),
          onResume: () => calls.add('resume'),
          onStop: () => calls.add('stop'),
          onDiscard: () => calls.add('discard'),
          onPlayClip: () => calls.add('play'),
        );

    testWidgets('idle: the big button starts', (tester) async {
      await tester.pumpWidget(host(SizedBox(height: 500, child: panel())));
      expect(find.text('Tap to record'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.mic));
      expect(calls, ['start']);
    });

    testWidgets('recording: stop, and pause beside it', (tester) async {
      await tester.pumpWidget(
        host(
          SizedBox(
            height: 500,
            child: panel(phase: AudioRecordingPhase.recording),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.pause));
      await tester.tap(find.byIcon(Icons.stop));
      expect(calls, ['pause', 'stop']);
    });

    testWidgets('a staged clip can be discarded', (tester) async {
      await tester.pumpWidget(
        host(SizedBox(height: 500, child: panel(hasClip: true))),
      );
      await tester.tap(find.byIcon(Icons.delete_outline));
      expect(calls, ['discard']);
    });

    testWidgets('a staged clip plays before it is sent', (tester) async {
      await tester.pumpWidget(
        host(SizedBox(height: 500, child: panel(hasClip: true))),
      );
      await tester.tap(find.byIcon(Icons.play_arrow));
      expect(calls, ['play']);
    });
  });

  group('Gallery grid', () {
    Widget grid({
      required List<String> tapped,
      Map<String, int> picked = const {},
      bool limited = false,
      Map<String, Uint8List> read = const {},
    }) => SizedBox(
      height: 500,
      child: AttachGalleryGrid(
        photoIds: const ['a', 'b', 'c'],
        pickNumberOf: (id) => picked[id],
        isLoading: (_) => false,
        thumbnail: (id) => Completer<Uint8List?>().future, // never lands
        readThumbnail: (id) => read[id],
        onToggle: tapped.add,
        onCamera: () => tapped.add('camera'),
        onBrowse: () => tapped.add('browse'),
        onNearEnd: () {},
        limited: limited,
        onManage: () => tapped.add('manage'),
      ),
    );

    testWidgets('a thumbnail read before shows on the first frame', (
      tester,
    ) async {
      final png = Uint8List.fromList(
        img.encodePng(img.Image(width: 4, height: 4)),
      );
      await tester.pumpWidget(host(grid(tapped: [], read: {'b': png})));
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('camera first, photos, then All photos', (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(host(grid(tapped: tapped)));
      await tester.tap(find.text('Camera'));
      await tester.tap(find.text('All photos…'));
      expect(tapped, ['camera', 'browse']);
    });

    testWidgets('picked photos carry their number', (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(
        host(grid(tapped: tapped, picked: {'c': 1, 'a': 2})),
      );
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('limited access leads with Manage', (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(host(grid(tapped: tapped, limited: true)));
      await tester.tap(find.text('Manage'));
      expect(tapped, ['manage']);
    });
  });

  group('File options', () {
    Widget options({
      List<StoredFileRow>? stored = const [],
      VoidCallback? onPhotoAsFile,
    }) => host(
      SizedBox(
        height: 500,
        child: AttachFileOptions(
          onBrowse: () {},
          onPhotoAsFile: onPhotoAsFile ?? () {},
          storedFiles: stored,
        ),
      ),
    );

    testWidgets('offers Photo as file', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(options(onPhotoAsFile: () => tapped++));
      await tester.tap(find.text('Photo as file'));
      expect(tapped, 1);
    });

    testWidgets('Already in Knit shows a hint while it is empty', (
      tester,
    ) async {
      await tester.pumpWidget(options());
      expect(find.text('Already in Knit'), findsOneWidget);
      expect(find.text('Files you send show up here.'), findsOneWidget);
    });

    testWidgets('a stored file names its size and collection', (tester) async {
      await tester.pumpWidget(
        options(
          stored: const [
            StoredFileRow(name: 'a.pdf', size: 3, collectionTitle: 'Trips'),
            StoredFileRow(name: 'b.pdf', size: 4),
          ],
        ),
      );
      expect(find.text('3 B · in Trips'), findsOneWidget);
      expect(find.text('4 B'), findsOneWidget);
      expect(find.text('Files you send show up here.'), findsNothing);
    });
  });
}
