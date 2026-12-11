import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/attachments/attachments.dart';
import 'package:knit/features/card_links/domain/card_links_models.dart';
import 'package:knit/features/collection/domain/collection_failure.dart';
import 'package:knit/features/collection/domain/recent_files.dart';
import 'package:knit/features/collection/domain/recent_files_read_repository.dart';
import 'package:knit/features/connections/domain/connections_models.dart';
import 'package:knit/features/collection/presentation/collection_action.dart';
import 'package:knit/features/collection/presentation/collection_composer_controller.dart';
import 'package:knit/features/collection/presentation/collection_composer_state.dart';
import 'package:knit/features/collection/presentation/collection_ui_effect.dart';
import 'package:logging/logging.dart';
import 'package:result_dart/result_dart.dart';

class _FakeImagePicker implements ImagePickerPort {
  PickedImage? next;

  /// What a gallery pick returns; defaults to [next] alone.
  List<PickedImage>? nextMany;
  ImagePickerSource? lastSource;
  Completer<PickedImage?>? gate;

  @override
  Future<PickedImage?> pickImage({
    ImagePickerSource source = ImagePickerSource.gallery,
  }) async {
    lastSource = source;
    final gate = this.gate;
    if (gate != null) return gate.future;
    return next;
  }

  @override
  Future<List<PickedImage>> pickImages() async {
    lastSource = ImagePickerSource.gallery;
    final gate = this.gate;
    if (gate != null) return [?await gate.future];
    return nextMany ?? [?next];
  }
}

class _FakeOptimizer implements ImageOptimizerPort {
  PickedImage? next;
  Object? error;
  Completer<PickedImage?>? gate;
  final seen = <PickedImage>[];

  @override
  Future<PickedImage?> optimize(PickedImage image) async {
    seen.add(image);
    final error = this.error;
    if (error != null) throw error;
    final gate = this.gate;
    if (gate != null) return gate.future;
    return next;
  }
}

class _FakeFilePicker implements FilePickerPort {
  PickedFile? next;
  final imagesOnly = <bool>[];

  @override
  Future<PickedFile?> pickFile({bool imagesOnly = false}) async {
    this.imagesOnly.add(imagesOnly);
    return next;
  }
}

class _FakeGallery implements GalleryPort {
  GalleryAccess access = GalleryAccess.full;

  /// The library, newest first.
  List<String> ids = [];
  final Map<String, PickedImage> originals = {};
  Completer<PickedImage?>? gate;
  int asks = 0;
  int settingsOpened = 0;

  @override
  Future<GalleryAccess> requestAccess() async {
    asks++;
    return access;
  }

  @override
  Future<List<GalleryPhoto>> recent({
    required int start,
    required int count,
  }) async => [for (final id in ids.skip(start).take(count)) GalleryPhoto(id)];

  @override
  Future<Uint8List?> thumbnail(String id, {int size = 256}) async =>
      Uint8List.fromList([id.length]);

  @override
  Future<PickedImage?> load(String id) async {
    final gate = this.gate;
    if (gate != null) return gate.future;
    return originals[id];
  }

  @override
  Future<void> manageLimitedAccess() async {}

  @override
  Future<void> openSettings() async => settingsOpened++;
}

class _FakeRecentFiles implements RecentFilesReadRepository {
  List<RecentFile> files = [];

  @override
  Future<Result<List<RecentFile>, CollectionFailure>> storedFiles() async =>
      Ok(files);
}

class _FakeAttachmentRead implements AttachmentReadRepository {
  final Map<String, AttachmentBytes> stored = {};

  @override
  Future<Result<AttachmentBytes, AttachmentFailure>> bytesOf(String id) async {
    final bytes = stored[id];
    return bytes == null ? Failure(AttachmentBytesMissing(id)) : Ok(bytes);
  }
}

class _FakeRecorder implements AudioRecorderPort {
  bool grant = true;
  Object? startError;
  PickedAudio? clip;
  final calls = <String>[];

  @override
  Future<bool> start() async {
    calls.add('start');
    final error = startError;
    if (error != null) throw error;
    return grant;
  }

  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> resume() async => calls.add('resume');
  @override
  Future<PickedAudio?> stop() async {
    calls.add('stop');
    return clip;
  }

  @override
  Stream<double> levels() => const Stream.empty();

  @override
  Future<void> cancel() async => calls.add('cancel');
}

void main() {
  final image = PickedImage(
    bytes: Uint8List.fromList([1, 2, 3]),
    mime: 'image/png',
  );
  final audio = PickedAudio(
    bytes: Uint8List.fromList([4, 5, 6]),
    mime: 'audio/mp4',
  );
  final file = PickedFile(
    bytes: Uint8List.fromList([7, 8, 9]),
    mime: 'application/pdf',
    name: 'report.pdf',
  );

  final smaller = PickedImage(
    bytes: Uint8List.fromList([1]),
    mime: 'image/jpeg',
  );

  late _FakeImagePicker imagePicker;
  late _FakeOptimizer optimizer;
  late _FakeFilePicker filePicker;
  late _FakeRecorder recorder;
  late _FakeGallery gallery;
  late _FakeRecentFiles recentFiles;
  late _FakeAttachmentRead attachmentRead;
  late List<ComposerSubmitted> sent;
  late List<CollectionMessage> messages;
  late CollectionComposerController composer;
  var disposed = false;

  setUp(() {
    imagePicker = _FakeImagePicker();
    optimizer = _FakeOptimizer();
    filePicker = _FakeFilePicker();
    recorder = _FakeRecorder();
    gallery = _FakeGallery();
    recentFiles = _FakeRecentFiles();
    attachmentRead = _FakeAttachmentRead();
    sent = [];
    messages = [];
    disposed = false;
    composer = CollectionComposerController(
      imagePicker: imagePicker,
      imageOptimizer: optimizer,
      audioRecorder: recorder,
      filePicker: filePicker,
      gallery: gallery,
      recentFiles: recentFiles,
      attachmentRead: attachmentRead,
      onSend: sent.add,
      onMessage: messages.add,
      logger: Logger('test.composer'),
    );
  });

  tearDown(() {
    if (!disposed) composer.dispose();
  });

  CollectionComposerState state() => composer.state;

  /// Stage a recorded clip by running a full record → stop round.
  Future<void> stageClip() async {
    recorder.clip = audio;
    await composer.startRecording();
    await composer.stopRecording();
  }

  group('send', () {
    test('plain text is sent and reported as sent', () {
      expect(composer.submit('hi'), isTrue);
      expect(sent.single.text, 'hi');
      expect(sent.single.images, isEmpty);
    });

    test('blank text with nothing staged sends nothing', () {
      expect(composer.submit('   '), isFalse);
      expect(sent, isEmpty);
    });

    test('a staged image goes with an empty caption and is dropped', () async {
      imagePicker.next = image;
      await composer.pickImage(ImagePickerSource.gallery);
      expect(composer.submit(''), isTrue);
      expect(sent.single.images.single, same(image));
      expect(state().pendingImages, isEmpty);
    });

    test('one attachment per send: image, then file, then clip', () async {
      imagePicker.next = image;
      filePicker.next = file;
      await composer.pickImage(ImagePickerSource.gallery);
      await composer.pickFile();
      await stageClip();

      composer.submit('1');
      composer.submit('2');
      composer.submit('3');

      expect(sent[0].images.single, same(image));
      expect(sent[0].file, isNull);
      expect(sent[0].audio, isNull);
      expect(sent[1].file, same(file));
      expect(sent[1].audio, isNull);
      expect(sent[2].audio, same(audio));
      expect(state().pendingAudio, isNull);
    });

    test('send is inert while a recording is in flight', () async {
      await composer.startRecording();
      expect(composer.submit('hi'), isFalse);
      expect(sent, isEmpty);
      expect(state().recordingPhase, AudioRecordingPhase.recording);
    });
  });

  group('photo', () {
    test('a camera shot is staged', () async {
      imagePicker.next = image;
      await composer.pickImage(ImagePickerSource.camera);
      expect(imagePicker.lastSource, ImagePickerSource.camera);
      expect(state().pendingImages.single.original, same(image));
    });

    test('a cancelled pick keeps the staged image', () async {
      imagePicker.next = image;
      await composer.pickImage(ImagePickerSource.gallery);
      imagePicker.next = null;
      await composer.pickImage(ImagePickerSource.gallery);
      expect(state().pendingImages.single.original, same(image));
    });

    test('clearing drops the staged image', () async {
      imagePicker.next = image;
      await composer.pickImage(ImagePickerSource.gallery);
      composer.clearImages();
      expect(state().pendingImages, isEmpty);
    });

    test('a gallery pick stages every photo, in pick order', () async {
      final second = PickedImage(
        bytes: Uint8List.fromList([7]),
        mime: 'image/png',
      );
      imagePicker.nextMany = [image, second];
      await composer.pickImage(ImagePickerSource.gallery);
      expect(
        [for (final i in state().pendingImages) i.original],
        [image, second],
      );
    });

    test(
      'more picks join the staged photos; one send carries them all',
      () async {
        final shot = PickedImage(
          bytes: Uint8List.fromList([7]),
          mime: 'image/png',
        );
        imagePicker.next = image;
        await composer.pickImage(ImagePickerSource.gallery);
        imagePicker.next = shot;
        await composer.pickImage(ImagePickerSource.camera);
        expect(composer.submit('two'), isTrue);
        expect(sent.single.images, [image, shot]);
        expect(sent.single.text, 'two');
        expect(state().pendingImages, isEmpty);
      },
    );

    test('removing one staged photo keeps the others', () async {
      final second = PickedImage(
        bytes: Uint8List.fromList([7]),
        mime: 'image/png',
      );
      imagePicker.nextMany = [image, second];
      await composer.pickImage(ImagePickerSource.gallery);
      composer.removeImage(state().pendingImages.first);
      expect(state().pendingImages.single.original, same(second));
    });

    test('a pick that lands after the page left is dropped', () async {
      final gate = Completer<PickedImage?>();
      imagePicker.gate = gate;
      final pick = composer.pickImage(ImagePickerSource.gallery);
      composer.dispose();
      disposed = true;
      gate.complete(image);
      await expectLater(pick, completes);
    });
  });

  group('optimize size', () {
    Future<void> stage(PickedImage picked) async {
      imagePicker.next = picked;
      await composer.pickImage(ImagePickerSource.gallery);
    }

    test('off by default: the original is sent untouched', () async {
      optimizer.next = smaller;
      await stage(image);
      expect(optimizer.seen, isEmpty);
      composer.submit('');
      expect(sent.single.images.single, same(image));
    });

    test(
      'turning it on optimizes the staged photo and sends the copy',
      () async {
        optimizer.next = smaller;
        await stage(image);
        await composer.setOptimizeImages(true);
        expect(state().pendingImages.single.optimized, same(smaller));
        composer.submit('caption');
        expect(sent.single.images.single, same(smaller));
        expect(sent.single.text, 'caption');
      },
    );

    test('turning it back off sends the original', () async {
      optimizer.next = smaller;
      await stage(image);
      await composer.setOptimizeImages(true);
      await composer.setOptimizeImages(false);
      composer.submit('');
      expect(sent.single.images.single, same(image));
    });

    test('the choice carries over to the next photo', () async {
      optimizer.next = smaller;
      await stage(image);
      await composer.setOptimizeImages(true);
      composer.submit('');
      final next = PickedImage(
        bytes: Uint8List.fromList([9, 9]),
        mime: 'image/jpeg',
      );
      await stage(next);
      expect(optimizer.seen, [image, next]);
      expect(state().optimizeImages, isTrue);
    });

    test('a send waits while optimizing', () async {
      final gate = Completer<PickedImage?>();
      optimizer.gate = gate;
      await stage(image);
      final running = composer.setOptimizeImages(true);
      expect(state().optimizingImage, isTrue);
      expect(composer.submit('hi'), isFalse);
      gate.complete(smaller);
      await running;
      expect(composer.submit('hi'), isTrue);
      expect(sent.single.images.single, same(smaller));
    });

    test('turning it off mid-run cancels: the original goes at once', () async {
      final gate = Completer<PickedImage?>();
      optimizer.gate = gate;
      await stage(image);
      final running = composer.setOptimizeImages(true);
      await composer.setOptimizeImages(false);
      expect(state().optimizingImage, isFalse);
      expect(composer.submit(''), isTrue);
      expect(sent.single.images.single, same(image));
      gate.complete(smaller);
      await running;
      expect(state().pendingImages, isEmpty);
    });

    test('nothing to gain keeps the original and says so', () async {
      optimizer.next = null;
      await stage(image);
      await composer.setOptimizeImages(true);
      expect(state().imagesAlreadySmall, isTrue);
      composer.submit('');
      expect(sent.single.images.single, same(image));
    });

    test('an optimizer error keeps the original', () async {
      optimizer.error = StateError('boom');
      await stage(image);
      await composer.setOptimizeImages(true);
      expect(state().optimizingImage, isFalse);
      composer.submit('');
      expect(sent.single.images.single, same(image));
    });

    test('a format it cannot read is left alone', () async {
      final gif = PickedImage(
        bytes: Uint8List.fromList([1]),
        mime: 'image/gif',
      );
      await stage(gif);
      expect(state().canOptimizePendingImages, isFalse);
      await composer.setOptimizeImages(true);
      expect(optimizer.seen, isEmpty);
      composer.submit('');
      expect(sent.single.images.single, same(gif));
    });

    test('it runs over every staged photo, one at a time', () async {
      final second = PickedImage(
        bytes: Uint8List.fromList([5, 5, 5]),
        mime: 'image/jpeg',
      );
      imagePicker.nextMany = [image, second];
      await composer.pickImage(ImagePickerSource.gallery);
      optimizer.next = smaller;
      await composer.setOptimizeImages(true);
      expect(optimizer.seen, [image, second]);
      expect(state().optimizedImagesSize, 2);
      composer.submit('');
      expect(sent.single.images, [smaller, smaller]);
    });

    test('a result for a photo that was replaced is dropped', () async {
      final gate = Completer<PickedImage?>();
      optimizer.gate = gate;
      await stage(image);
      final running = composer.setOptimizeImages(true);
      composer.clearImages();
      gate.complete(smaller);
      await running;
      expect(state().pendingImages, isEmpty);
      expect(state().optimizingImage, isFalse);
    });
  });

  group('attach sheet', () {
    test('opens on Gallery with nothing staged', () {
      composer.setAttachMode(AttachMode.file);
      composer.openAttach();
      expect(state().attachMode, AttachMode.gallery);
      expect(state().hasAttachSelection, isFalse);
    });

    test('opens on the mode of what is staged, as its selection', () async {
      filePicker.next = file;
      await composer.pickFile();
      composer.openAttach();
      expect(state().attachMode, AttachMode.file);
      expect(state().hasAttachSelection, isTrue);
    });

    test('photos picked in Gallery are its selection', () async {
      composer.openAttach();
      imagePicker.next = image;
      await composer.pickImage(ImagePickerSource.camera);
      expect(state().hasAttachSelection, isTrue);
    });

    test('switching mode drops the selection', () async {
      composer.openAttach();
      imagePicker.next = image;
      await composer.pickImage(ImagePickerSource.gallery);
      composer.setAttachMode(AttachMode.file);
      expect(state().attachMode, AttachMode.file);
      expect(state().pendingImages, isEmpty);
      expect(state().hasAttachSelection, isFalse);
    });

    test('tapping the current mode keeps the selection', () async {
      composer.openAttach();
      imagePicker.next = image;
      await composer.pickImage(ImagePickerSource.gallery);
      composer.setAttachMode(AttachMode.gallery);
      expect(state().pendingImages, hasLength(1));
    });

    test('a recording pins the sheet to its mode', () async {
      composer.setAttachMode(AttachMode.audio);
      await composer.startRecording();
      expect(state().attachModeLocked, isTrue);
      composer.setAttachMode(AttachMode.gallery);
      expect(state().attachMode, AttachMode.audio);
    });

    test('a Connection target is its selection, and a second tap drops it', () {
      const trips = LinkTarget(
        kind: ConnectedEntityKind.collection,
        id: 'trips',
        label: 'Trips',
      );
      composer.openAttach();
      composer.setAttachMode(AttachMode.connection);
      composer.chooseConnection(trips);
      expect(state().connectionTarget, same(trips));
      expect(state().hasAttachSelection, isTrue);
      composer.chooseConnection(trips);
      expect(state().hasAttachSelection, isFalse);
    });

    test('sending the Connection hands its target over once', () {
      const trips = LinkTarget(
        kind: ConnectedEntityKind.collection,
        id: 'trips',
        label: 'Trips',
      );
      composer.setAttachMode(AttachMode.connection);
      composer.chooseConnection(trips);
      expect(composer.takeConnection(), same(trips));
      expect(composer.takeConnection(), isNull);
      expect(sent, isEmpty);
    });

    test('leaving Connection, or reopening the sheet, drops the target', () {
      const trips = LinkTarget(
        kind: ConnectedEntityKind.collection,
        id: 'trips',
        label: 'Trips',
      );
      composer.setAttachMode(AttachMode.connection);
      composer.chooseConnection(trips);
      composer.setAttachMode(AttachMode.gallery);
      expect(state().connectionTarget, isNull);
      composer.setAttachMode(AttachMode.connection);
      composer.chooseConnection(trips);
      composer.openAttach();
      expect(state().connectionTarget, isNull);
    });

    test('a send from the sheet carries the selection and clears it', () async {
      composer.openAttach();
      imagePicker.next = image;
      await composer.pickImage(ImagePickerSource.gallery);
      expect(composer.submit('caption'), isTrue);
      expect(sent.single.images, [image]);
      expect(sent.single.text, 'caption');
      expect(state().hasAttachSelection, isFalse);
    });
  });

  group('inline gallery', () {
    PickedImage photo(int n) =>
        PickedImage(bytes: Uint8List.fromList([n]), mime: 'image/jpeg');

    /// Let the sheet's open (access, then the first page) finish.
    Future<void> settle() => pumpEventQueue();

    test('opening asks for access and lists the first page', () async {
      gallery.ids = ['a', 'b', 'c'];
      composer.openAttach();
      await settle();
      expect(gallery.asks, 1);
      expect(state().galleryAccess, GalleryAccess.full);
      expect(state().galleryPhotos.map((p) => p.id), ['a', 'b', 'c']);
      expect(state().galleryHasMore, isFalse);
    });

    test('denied access lists nothing', () async {
      gallery
        ..access = GalleryAccess.denied
        ..ids = ['a'];
      composer.openAttach();
      await settle();
      expect(state().galleryPhotos, isEmpty);
    });

    test('pages follow until the library runs out', () async {
      final size = CollectionComposerController.galleryPageSize;
      gallery.ids = [for (var i = 0; i < size + 5; i++) 'p$i'];
      composer.openAttach();
      await settle();
      expect(state().galleryPhotos, hasLength(size));
      expect(state().galleryHasMore, isTrue);
      await composer.loadMoreGallery();
      expect(state().galleryPhotos, hasLength(size + 5));
      expect(state().galleryHasMore, isFalse);
    });

    test(
      'picks are numbered in pick order and unpick on a second tap',
      () async {
        gallery
          ..ids = ['a', 'b']
          ..originals.addAll({'a': photo(1), 'b': photo(2)});
        composer.openAttach();
        await settle();
        await composer.toggleGalleryPhoto('b');
        await composer.toggleGalleryPhoto('a');
        expect(state().galleryPickNumber('b'), 1);
        expect(state().galleryPickNumber('a'), 2);
        expect(state().hasAttachSelection, isTrue);

        await composer.toggleGalleryPhoto('b');
        expect(state().galleryPickNumber('b'), isNull);
        expect(state().galleryPickNumber('a'), 1);
        expect(
          state().pendingImages.single.original,
          same(gallery.originals['a']),
        );
      },
    );

    test('a camera shot counts in the pick order', () async {
      gallery
        ..ids = ['a']
        ..originals['a'] = photo(1);
      imagePicker.next = image;
      composer.openAttach();
      await settle();
      await composer.pickImage(ImagePickerSource.camera);
      await composer.toggleGalleryPhoto('a');
      expect(state().galleryPickNumber('a'), 2);
    });

    test('a tap while the original loads does nothing more', () async {
      final gate = Completer<PickedImage?>();
      gallery
        ..ids = ['a']
        ..gate = gate;
      final first = composer.toggleGalleryPhoto('a');
      expect(state().isLoadingGalleryPhoto('a'), isTrue);
      await composer.toggleGalleryPhoto('a');
      gate.complete(photo(1));
      await first;
      expect(state().pendingImages, hasLength(1));
      expect(state().isLoadingGalleryPhoto('a'), isFalse);
    });

    test('a photo gone from the library is not staged', () async {
      gallery.ids = ['a'];
      await composer.toggleGalleryPhoto('a');
      expect(state().pendingImages, isEmpty);
    });

    test('Allow access opens settings when the system will not ask', () async {
      gallery.access = GalleryAccess.denied;
      await composer.allowGalleryAccess();
      expect(gallery.settingsOpened, 1);
    });

    test('thumbnails are read once', () async {
      final a = composer.galleryThumbnail('a');
      expect(composer.galleryThumbnail('a'), same(a));
      expect(composer.readGalleryThumbnail('a'), isNull, reason: 'reading');
      await a;
      expect(composer.readGalleryThumbnail('a'), await a);
    });

    test('back on Gallery, an unchanged library keeps its list', () async {
      final size = CollectionComposerController.galleryPageSize;
      gallery.ids = [for (var i = 0; i < size + 5; i++) 'p$i'];
      composer.openAttach();
      await settle();
      await composer.loadMoreGallery();
      final listed = state().galleryPhotos;
      var notified = 0;
      state().addListener(() => notified++);

      composer.setAttachMode(AttachMode.file);
      await settle();
      notified = 0;
      composer.setAttachMode(AttachMode.gallery);
      expect(state().galleryPhotos, same(listed), reason: 'never emptied');
      await settle();
      expect(state().galleryPhotos, same(listed));
      expect(notified, 1, reason: 'the mode change alone');
    });

    test('back on Gallery, a new photo relists from the top', () async {
      gallery.ids = ['a', 'b'];
      composer.openAttach();
      await settle();
      composer.setAttachMode(AttachMode.file);
      await settle();
      gallery.ids = ['new', 'a', 'b'];
      composer.setAttachMode(AttachMode.gallery);
      expect(state().galleryPhotos.map((p) => p.id), ['a', 'b']);
      await settle();
      expect(state().galleryPhotos.map((p) => p.id), ['new', 'a', 'b']);
    });
  });

  group('file', () {
    test('a picked file is staged; a cancelled pick changes nothing', () async {
      await composer.pickFile();
      expect(state().pendingFile, isNull);
      filePicker.next = file;
      await composer.pickFile();
      expect(state().pendingFile, same(file));
      composer.clearFile();
      expect(state().pendingFile, isNull);
    });

    test('a browsed file goes by its mime', () async {
      filePicker.next = file;
      await composer.pickFile();
      expect(filePicker.imagesOnly, [false]);
      expect(state().takeSubmission('').keepAsFile, isFalse);
    });

    test('Photo as file picks an image and sends it as a file', () async {
      filePicker.next = PickedFile(
        bytes: Uint8List.fromList([1]),
        mime: 'image/png',
        name: 'scan.png',
      );
      await composer.pickPhotoAsFile();
      expect(filePicker.imagesOnly, [true]);
      expect(state().pendingFileAsFile, isTrue);
      final sent = state().takeSubmission('');
      expect(sent.file!.name, 'scan.png');
      expect(sent.keepAsFile, isTrue);
      expect(state().pendingFileAsFile, isFalse);
    });

    test('a file picked after Photo as file goes by its mime', () async {
      filePicker.next = file;
      await composer.pickPhotoAsFile();
      composer.clearFile();
      await composer.pickFile();
      expect(state().pendingFileAsFile, isFalse);
    });
  });

  test('discarding the attach selection drops it in any mode', () async {
    filePicker.next = file;
    composer.setAttachMode(AttachMode.file);
    await composer.pickFile();
    expect(state().hasAttachSelection, isTrue);
    composer.discardAttachSelection();
    expect(state().pendingFile, isNull);
    expect(state().hasAttachSelection, isFalse);
    expect(state().attachMode, AttachMode.file);
  });

  group('already in Knit', () {
    RecentFile stored(String id, {String hash = '', int at = 0}) => RecentFile(
      attachmentId: id,
      name: '$id.pdf',
      size: 3,
      contentHash: hash.isEmpty ? id : hash,
      storedAt: at,
    );

    test('File mode lists the stored files, newest first, once each', () async {
      recentFiles.files = [
        stored('old', at: 1),
        stored('new', at: 3),
        stored('copy', hash: 'new', at: 2),
      ];
      composer.setAttachMode(AttachMode.file);
      await pumpEventQueue();
      expect(state().recentFiles!.map((f) => f.attachmentId), ['new', 'old']);
    });

    test('picking one stages a copy of its bytes; again unstages it', () async {
      attachmentRead.stored['a'] = AttachmentBytes(
        bytes: Uint8List.fromList([1]),
        mime: 'application/pdf',
        name: 'a.pdf',
      );
      final a = stored('a');
      await composer.pickRecentFile(a);
      expect(state().pendingFile!.name, 'a.pdf');
      expect(state().pendingFileFrom, 'a');
      // Stored as a file, so it goes as one again.
      expect(state().pendingFileAsFile, isTrue);

      await composer.pickRecentFile(a);
      expect(state().pendingFile, isNull);
    });

    test('a file whose bytes are not here says so', () async {
      await composer.pickRecentFile(stored('gone'));
      expect(state().pendingFile, isNull);
      expect(messages, [CollectionMessage.fileUnavailable]);
    });
  });

  group('audio recording', () {
    test('a confirmed start enters the recording phase', () async {
      await composer.startRecording();
      expect(recorder.calls, ['start']);
      expect(state().recordingPhase, AudioRecordingPhase.recording);
      expect(state().isRecordingAudio, isTrue);
    });

    test('a denied microphone says why and stays idle', () async {
      recorder.grant = false;
      await composer.startRecording();
      expect(state().recordingPhase, isNull);
      expect(messages, [CollectionMessage.micPermissionDenied]);
    });

    test('a recorder error says save failed and stays idle', () async {
      recorder.startError = StateError('boom');
      await composer.startRecording();
      expect(state().recordingPhase, isNull);
      expect(messages, [CollectionMessage.saveFailed]);
    });

    test('pause and resume flip the phase and tell the recorder', () async {
      await composer.startRecording();
      await composer.pauseRecording();
      expect(state().recordingPhase, AudioRecordingPhase.paused);
      await composer.resumeRecording();
      expect(state().recordingPhase, AudioRecordingPhase.recording);
      expect(recorder.calls, ['start', 'pause', 'resume']);
    });

    test('stop stages the captured clip', () async {
      await stageClip();
      expect(state().recordingPhase, isNull);
      expect(state().pendingAudio, same(audio));
    });

    test('an empty capture just leaves recording mode', () async {
      await composer.startRecording();
      await composer.stopRecording();
      expect(state().recordingPhase, isNull);
      expect(state().pendingAudio, isNull);
    });

    test('cancelling mid-recording discards it', () async {
      await stageClip();
      await composer.startRecording();
      await composer.cancelRecording();
      expect(state().recordingPhase, isNull);
      expect(state().pendingAudio, isNull);
      expect(recorder.calls.last, 'cancel');
    });

    test('cancelling with no recording leaves the recorder alone', () async {
      await composer.cancelRecording();
      expect(recorder.calls, isEmpty);
    });

    test('clearing drops the staged clip', () async {
      await stageClip();
      composer.clearAudio();
      expect(state().pendingAudio, isNull);
    });

    test('leaving the page cancels an in-flight recording', () async {
      await composer.startRecording();
      composer.dispose();
      disposed = true;
      await Future<void>.delayed(Duration.zero);
      expect(recorder.calls, ['start', 'cancel']);
    });

    test('leaving the page with no recording leaves the recorder alone', () {
      composer.dispose();
      disposed = true;
      expect(recorder.calls, isEmpty);
    });
  });
}
