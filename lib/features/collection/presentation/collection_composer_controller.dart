import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:knit/core/attachments/domain/attachment_read_repository.dart';
import 'package:knit/core/attachments/domain/audio_recorder_port.dart';
import 'package:knit/core/attachments/domain/file_picker_port.dart';
import 'package:knit/core/attachments/domain/gallery_port.dart';
import 'package:knit/core/attachments/domain/image_optimizer_port.dart';
import 'package:knit/core/attachments/domain/image_picker_port.dart';
import 'package:knit/core/attachments/domain/picked_audio.dart';
import 'package:knit/core/attachments/domain/picked_file.dart';
import 'package:knit/core/attachments/domain/picked_image.dart';
import 'package:knit/features/card_links/domain/card_links_models.dart';
import 'package:knit/features/collection/domain/recent_files.dart';
import 'package:knit/features/collection/domain/recent_files_read_repository.dart';
import 'package:knit/features/collection/presentation/collection_action.dart';
import 'package:knit/features/collection/presentation/collection_composer_state.dart';
import 'package:knit/features/collection/presentation/collection_ui_effect.dart';

/// The Collection composer's input object (§4.2): stages picked images, a
/// recorded clip, or a picked file in [state] while the user writes a caption,
/// drives the recorder, and hands a send to the Collection through [onSend].
///
/// One per Collection page — the [CollectionController] builds it with the
/// page's ports and disposes it with the page.
class CollectionComposerController {
  CollectionComposerController({
    required ImagePickerPort imagePicker,
    required ImageOptimizerPort imageOptimizer,
    required AudioRecorderPort audioRecorder,
    required FilePickerPort filePicker,
    required GalleryPort gallery,
    required RecentFilesReadRepository recentFiles,
    required AttachmentReadRepository attachmentRead,
    required void Function(ComposerSubmitted send) onSend,
    required void Function(CollectionMessage message) onMessage,
    Logger? logger,
  }) : _imagePicker = imagePicker,
       _imageOptimizer = imageOptimizer,
       _recorder = audioRecorder,
       _filePicker = filePicker,
       _gallery = gallery,
       _recentFiles = recentFiles,
       _attachmentRead = attachmentRead,
       _onSend = onSend,
       _onMessage = onMessage,
       _log = logger ?? Logger('knit.collection');

  final ImagePickerPort _imagePicker;
  final ImageOptimizerPort _imageOptimizer;
  final AudioRecorderPort _recorder;
  final FilePickerPort _filePicker;
  final GalleryPort _gallery;
  final RecentFilesReadRepository _recentFiles;
  final AttachmentReadRepository _attachmentRead;
  final void Function(ComposerSubmitted send) _onSend;
  final void Function(CollectionMessage message) _onMessage;
  final Logger _log;

  final CollectionComposerState state = CollectionComposerState();

  /// Set once the page is gone: a pick or recorder call still in flight then
  /// lands on nothing.
  bool _disposed = false;

  /// Send [text] with whatever is staged. Returns false (and sends nothing)
  /// when the send wouldn't go through, so the page keeps the typed text.
  bool submit(String text) {
    if (!state.canSend(text)) return false;
    _onSend(state.takeSubmission(text));
    return true;
  }

  // --- attach sheet --------------------------------------------------------

  /// "+": the attach sheet opens on what is staged, else on Gallery.
  void openAttach() {
    state.openAttach();
    if (state.attachMode == AttachMode.gallery) unawaited(_showGallery());
    if (state.attachMode == AttachMode.file) unawaited(_loadRecentFiles());
  }

  /// A tap on the sheet's mode row.
  void setAttachMode(AttachMode mode) {
    final was = state.attachMode;
    state.setAttachMode(mode);
    if (was == state.attachMode) return;
    if (state.attachMode == AttachMode.gallery) unawaited(_showGallery());
    if (state.attachMode == AttachMode.file) unawaited(_loadRecentFiles());
  }

  // --- inline gallery --------------------------------------------------------

  /// Photos per page of the inline grid.
  static const int galleryPageSize = 60;

  /// Thumbnails kept for the grid, newest request last.
  static const int _thumbnailCap = 300;

  final LinkedHashMap<String, Future<Uint8List?>> _thumbnails = LinkedHashMap();

  /// The [_thumbnails] already read, so a cell drawn again shows its photo on
  /// its first frame.
  final Map<String, Uint8List> _thumbnailBytes = {};
  bool _loadingGalleryPage = false;

  /// Ask for library access (the system asks once) and list the first page
  /// of recent photos. Asked on every open and every return to Gallery:
  /// access, or the library, may have changed since.
  Future<void> _showGallery() async {
    GalleryAccess access;
    try {
      access = await _gallery.requestAccess();
    } catch (e, s) {
      _log.severe('Gallery access failed', e, s);
      access = GalleryAccess.unsupported;
    }
    if (_disposed) return;
    state.setGalleryAccess(access);
    if (!access.canList) return;
    await _listFirstPage();
  }

  /// List the first page again without emptying the grid first.
  Future<void> _listFirstPage() async {
    if (_loadingGalleryPage) return;
    _loadingGalleryPage = true;
    try {
      final page = await _gallery.recent(start: 0, count: galleryPageSize);
      if (!_disposed) {
        state.showGalleryFirstPage(page, pageSize: galleryPageSize);
      }
    } catch (e, s) {
      _log.severe('Gallery listing failed', e, s);
    } finally {
      _loadingGalleryPage = false;
    }
  }

  /// The grid neared its end: list the next page.
  Future<void> loadMoreGallery() async {
    final access = state.galleryAccess;
    if (_loadingGalleryPage ||
        !state.galleryHasMore ||
        access == null ||
        !access.canList) {
      return;
    }
    _loadingGalleryPage = true;
    try {
      final page = await _gallery.recent(
        start: state.galleryPhotos.length,
        count: galleryPageSize,
      );
      if (!_disposed) state.addGalleryPage(page, pageSize: galleryPageSize);
    } catch (e, s) {
      _log.severe('Gallery listing failed', e, s);
    } finally {
      _loadingGalleryPage = false;
    }
  }

  /// Library photo [id]'s thumbnail, read once and kept for a while.
  Future<Uint8List?> galleryThumbnail(String id) {
    final cached = _thumbnails.remove(id);
    final thumb =
        cached ??
        _gallery
            .thumbnail(id)
            .then((bytes) {
              if (bytes != null && _thumbnails.containsKey(id)) {
                _thumbnailBytes[id] = bytes;
              }
              return bytes;
            })
            .catchError((Object e, StackTrace s) {
              _log.severe('Gallery thumbnail failed', e, s);
              return null;
            });
    _thumbnails[id] = thumb;
    if (_thumbnails.length > _thumbnailCap) {
      _thumbnailBytes.remove(_thumbnails.keys.first);
      _thumbnails.remove(_thumbnails.keys.first);
    }
    return thumb;
  }

  /// Library photo [id]'s thumbnail if it has been read already.
  Uint8List? readGalleryThumbnail(String id) => _thumbnailBytes[id];

  /// A tap on a grid photo: pick it (its original joins the staged photos,
  /// numbered in pick order), or unpick it. A tap while its original is
  /// still being read does nothing.
  Future<void> toggleGalleryPhoto(String id) async {
    if (state.galleryPickNumber(id) != null) {
      state.removeGalleryPhoto(id);
      return;
    }
    if (state.isLoadingGalleryPhoto(id)) return;
    state.startLoadingGalleryPhoto(id);
    PickedImage? image;
    try {
      image = await _gallery.load(id);
    } catch (e, s) {
      _log.severe('Gallery photo read failed', e, s);
      image = null;
    }
    if (_disposed) return;
    state.finishLoadingGalleryPhoto(id, image);
    await _optimizePendingImages();
  }

  /// "Allow access" on a denied Gallery: ask again, and when the system
  /// won't ask any more, open the app's settings.
  Future<void> allowGalleryAccess() async {
    final access = await _gallery.requestAccess();
    if (_disposed) return;
    if (!access.canList) {
      await _gallery.openSettings();
      return;
    }
    state.setGalleryAccess(access);
    await _listFirstPage();
  }

  /// "Manage" on limited access: change which photos are shared, then list
  /// them again.
  Future<void> manageGalleryAccess() async {
    await _gallery.manageLimitedAccess();
    if (_disposed) return;
    _thumbnails.clear();
    _thumbnailBytes.clear();
    await _showGallery();
  }

  /// The attach page's Discard: drop what the sheet selected.
  void discardAttachSelection() => state.discardAttachSelection();

  /// A target tapped in the Connection mode: chosen, or un-chosen again.
  void chooseConnection(LinkTarget target) => state.chooseConnection(target);

  /// Send the chosen Connection: hands its target over and drops it.
  LinkTarget? takeConnection() => state.takeConnection();

  // --- photo -----------------------------------------------------------------

  /// Gallery's Camera or system-picker tile: stage what was picked — any
  /// number of photos from the gallery, one shot from the camera — after the
  /// photos already staged (a cancelled pick changes nothing).
  Future<void> pickImage(ImagePickerSource source) async {
    final picked = switch (source) {
      ImagePickerSource.gallery => await _imagePicker.pickImages(),
      ImagePickerSource.camera => [
        ?await _imagePicker.pickImage(source: source),
      ],
    };
    if (_disposed || picked.isEmpty) return;
    state.stageImages(picked);
    await _optimizePendingImages();
  }

  void removeImage(StagedImage image) => state.removeImage(image);

  void clearImages() => state.clearImages();

  /// The "Optimise size" toggle on the staged photos. Turning it on shrinks
  /// them now, so the preview can show what it saves; the choice carries over
  /// to the next photos.
  Future<void> setOptimizeImages(bool optimize) async {
    state.setOptimizeImages(optimize);
    await _optimizePendingImages();
  }

  /// Run the optimiser over the staged photos one at a time, until none is
  /// left to do (or the toggle goes off, or the page leaves).
  Future<void> _optimizePendingImages() async {
    while (!_disposed) {
      final image = state.nextToOptimize;
      if (image == null) return;
      state.startOptimizing(image);
      PickedImage? optimized;
      try {
        optimized = await _imageOptimizer.optimize(image.original);
      } catch (e, s) {
        _log.severe('Optimise image failed', e, s);
        optimized = null;
      }
      if (_disposed) return;
      state.finishOptimizing(image.original, optimized);
    }
  }

  // --- file ------------------------------------------------------------------

  /// File's "Browse device": open the platform picker and stage the file.
  Future<void> pickFile() async {
    final picked = await _filePicker.pickFile();
    if (_disposed || picked == null) return;
    state.stageFile(picked);
  }

  /// File's "Photo as file": pick an image through the file picker (so its
  /// name is kept) and stage it to go as a file card, not an image card.
  Future<void> pickPhotoAsFile() async {
    final picked = await _filePicker.pickFile(imagesOnly: true);
    if (_disposed || picked == null) return;
    state.stageFile(picked, asFile: true);
  }

  void clearFile() => state.clearFile();

  /// File mode's "Already in Knit": the stored files [RecentFiles] offers.
  Future<void> _loadRecentFiles() async {
    final result = await _recentFiles.storedFiles();
    if (_disposed) return;
    result.fold((files) => state.setRecentFiles(RecentFiles.pick(files)), (
      failure,
    ) {
      _log.severe(
        'Reading stored files failed',
        failure.error,
        failure.stackTrace,
      );
      state.setRecentFiles(const []);
    });
  }

  /// A tap on a stored file: stage a copy of it (its bytes, read back), or
  /// unstage it when it is the one staged. It was stored as a file, so it goes
  /// as one again, a photo too. A file whose bytes this device doesn't hold
  /// says so.
  Future<void> pickRecentFile(RecentFile file) async {
    if (state.pendingFileFrom == file.attachmentId) {
      state.clearFile();
      return;
    }
    if (state.loadingRecentFile != null) return;
    state.setLoadingRecentFile(file.attachmentId);
    final result = await _attachmentRead.bytesOf(file.attachmentId);
    if (_disposed) return;
    state.setLoadingRecentFile(null);
    result.fold(
      (bytes) => state.stageFile(
        PickedFile(
          bytes: bytes.bytes,
          mime: bytes.mime,
          name: bytes.name ?? file.name,
        ),
        from: file.attachmentId,
        asFile: true,
      ),
      (_) => _onMessage(CollectionMessage.fileUnavailable),
    );
  }

  // --- audio -----------------------------------------------------------------

  /// Begin capturing. The phase is staged only once the recorder confirms it
  /// started; a denied microphone permission (or an error) says why and leaves
  /// Audio idle.
  Future<void> startRecording() async {
    try {
      final started = await _recorder.start();
      if (_disposed) {
        if (started) await _safeRecorder(_recorder.cancel, 'cancel recording');
        return;
      }
      if (started) {
        state.setRecordingPhase(AudioRecordingPhase.recording);
      } else {
        _onMessage(CollectionMessage.micPermissionDenied);
        state.setRecordingPhase(null);
      }
    } catch (e, s) {
      _log.severe('Start audio recording failed', e, s);
      if (_disposed) return;
      _onMessage(CollectionMessage.saveFailed);
      state.setRecordingPhase(null);
    }
  }

  /// The live input level for the recording's waveform (0 … 1).
  Stream<double> recordingLevels() => _recorder.levels();

  /// Pause/Resume flip the phase optimistically, then tell the recorder; a
  /// recorder failure is logged only.
  Future<void> pauseRecording() async {
    state.setRecordingPhase(AudioRecordingPhase.paused);
    await _safeRecorder(_recorder.pause, 'pause recording');
  }

  Future<void> resumeRecording() async {
    state.setRecordingPhase(AudioRecordingPhase.recording);
    await _safeRecorder(_recorder.resume, 'resume recording');
  }

  /// Stop capturing and stage the clip once the recorder hands it back
  /// (nothing captured, or a failure, just leaves recording mode). The
  /// recording shows until then, since the phase is still set.
  Future<void> stopRecording() async {
    PickedAudio? audio;
    try {
      audio = await _recorder.stop();
    } catch (e, s) {
      _log.severe('Stop audio recording failed', e, s);
      if (!_disposed) _onMessage(CollectionMessage.saveFailed);
      audio = null;
    }
    if (_disposed) return;
    state.finishRecording(audio);
  }

  /// The attach sheet went away mid-recording: discard the recording.
  Future<void> cancelRecording() async {
    if (!state.isRecordingAudio) return;
    state.discardRecording();
    await _safeRecorder(_recorder.cancel, 'cancel recording');
  }

  void clearAudio() => state.clearAudio();

  Future<void> _safeRecorder(Future<void> Function() op, String label) async {
    try {
      await op();
    } catch (e, s) {
      _log.severe('Audio $label failed', e, s);
    }
  }

  /// The page left: release the recorder if it is still capturing, and drop
  /// the state.
  void dispose() {
    _disposed = true;
    if (state.isRecordingAudio) {
      unawaited(_safeRecorder(_recorder.cancel, 'cancel recording'));
    }
    state.dispose();
  }
}
