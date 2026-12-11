import 'package:flutter/foundation.dart';
import 'package:knit/core/attachments/domain/gallery_port.dart';
import 'package:knit/core/attachments/domain/image_optimization.dart';
import 'package:knit/core/attachments/domain/picked_audio.dart';
import 'package:knit/core/attachments/domain/picked_file.dart';
import 'package:knit/core/attachments/domain/picked_image.dart';
import 'package:knit/features/card_links/domain/card_links_models.dart';
import 'package:knit/features/collection/domain/recent_files.dart';
import 'package:knit/features/collection/presentation/collection_action.dart';

/// Whether an audio message is actively being captured, and if so its sub-state
/// (§4.2). Null (the field is nullable) ⇒ no recording in flight: either the
/// Audio mode is idle or a recorded clip is already staged as the pending audio.
enum AudioRecordingPhase { recording, paused }

/// The attach sheet's modes (§4.2), in the order of its mode row.
enum AttachMode { gallery, file, audio, connection }

/// One photo staged in the composer (§4.2): the picked [original] and, once
/// "Optimize size" has run on it, its smaller [optimized] copy — or
/// [alreadySmall] when there was nothing worth saving.
@immutable
class StagedImage {
  const StagedImage(
    this.original, {
    this.optimized,
    this.alreadySmall = false,
    this.galleryId,
  });

  final PickedImage original;

  /// The library photo it was picked from in the inline grid; null for a
  /// camera shot or a system-picker pick.
  final String? galleryId;
  final PickedImage? optimized;
  final bool alreadySmall;

  /// Whether "Optimize size" can work on this photo's format.
  bool get canOptimize => ImageOptimization.canOptimize(original.mime);

  /// The optimiser has run on it (with or without a smaller copy).
  bool get optimizeDone => optimized != null || alreadySmall;
}

/// The Collection composer's state (§4.2) — a [ChangeNotifier] the
/// [CollectionComposerController] owns and mutates, and the page listens to.
///
/// Holds what the user is composing but hasn't sent: picked images, a recorded
/// clip, or a picked file (in memory only — nothing is stored or attached to a
/// card until the composer is sent), the live recording phase, and the attach
/// sheet's mode and Connection target. The composer's text stays in the page's
/// text field.
class CollectionComposerState extends ChangeNotifier {
  List<StagedImage> _images = const [];
  PickedAudio? _pendingAudio;
  PickedFile? _pendingFile;
  AudioRecordingPhase? _recordingPhase;
  bool _optimizeImages = false;
  PickedImage? _optimizing;
  AttachMode _attachMode = AttachMode.gallery;
  LinkTarget? _connection;
  GalleryAccess? _galleryAccess;
  List<GalleryPhoto> _gallery = const [];
  bool _galleryHasMore = true;
  final Set<String> _galleryLoading = {};
  List<RecentFile>? _recentFiles;
  String? _pendingFileFrom;

  /// [_pendingFile] goes as a file card, not by its mime.
  bool _pendingFileAsFile = false;
  String? _loadingRecentFile;

  /// The picked images, in pick order, shown as thumbnails above the input
  /// field. One send makes one image card holding them all. Clearing just
  /// drops the bytes — no attachment is written.
  List<StagedImage> get pendingImages => _images;

  bool get hasPendingImages => _images.isNotEmpty;

  /// A recorded clip — the audio twin of [pendingImages], shown as a chip.
  PickedAudio? get pendingAudio => _pendingAudio;

  /// A picked file — the file twin of [pendingImages], shown by its name.
  PickedFile? get pendingFile => _pendingFile;

  /// The live audio-capture sub-state: non-null while recording or paused. Null
  /// once stopped — the captured clip then lives in [pendingAudio].
  AudioRecordingPhase? get recordingPhase => _recordingPhase;

  /// Whether the user chose "Optimise size" for photos. It stays on for the
  /// next photos picked on this page.
  bool get optimizeImages => _optimizeImages;

  /// The optimiser is working on one of [pendingImages]; a send waits for it.
  bool get optimizingImage => _optimizing != null;

  /// Whether the optimiser is working on [image] right now.
  bool isOptimizing(StagedImage image) =>
      identical(image.original, _optimizing);

  /// Whether any of [pendingImages] is a format "Optimise size" can work on.
  bool get canOptimizePendingImages => _images.any((i) => i.canOptimize);

  /// The bytes of every staged photo as picked.
  int get pendingImagesSize =>
      _images.fold(0, (sum, i) => sum + i.original.bytes.length);

  /// The bytes the send would store with "Optimise size" on, once every photo
  /// it can work on has been optimised; null until then.
  int? get optimizedImagesSize {
    if (_images.any((i) => i.canOptimize && !i.optimizeDone)) return null;
    return _images.fold<int>(
      0,
      (sum, i) => sum + (i.optimized ?? i.original).bytes.length,
    );
  }

  /// Optimising found nothing to save on any staged photo, so the originals
  /// are sent.
  bool get imagesAlreadySmall {
    final optimizable = _images.where((i) => i.canOptimize);
    return optimizable.isNotEmpty && optimizable.every((i) => i.alreadySmall);
  }

  /// The next photo the optimiser has to run on; null when none (or it is
  /// busy, or "Optimise size" is off).
  StagedImage? get nextToOptimize {
    if (!_optimizeImages || _optimizing != null) return null;
    for (final image in _images) {
      if (image.canOptimize && !image.optimizeDone) return image;
    }
    return null;
  }

  /// The attach sheet's current mode.
  AttachMode get attachMode => _attachMode;

  /// What the attach sheet's current mode has selected: its photos, its file
  /// or its recorded clip. A selection turns the mode row into the caption bar.
  bool get hasAttachSelection => switch (_attachMode) {
    AttachMode.gallery => _images.isNotEmpty,
    AttachMode.file => _pendingFile != null,
    AttachMode.audio => _pendingAudio != null,
    AttachMode.connection => _connection != null,
  };

  /// The Connection mode's chosen target, until it is sent.
  LinkTarget? get connectionTarget => _connection;

  /// What the inline grid may read; null until Gallery has asked.
  GalleryAccess? get galleryAccess => _galleryAccess;

  /// The library's recent photos loaded so far, newest first.
  List<GalleryPhoto> get galleryPhotos => _gallery;

  /// Whether more photos may follow [galleryPhotos].
  bool get galleryHasMore => _galleryHasMore;

  /// The library photo [id]'s place in the pick order (1-based, counting every
  /// staged photo), or null when it isn't picked.
  int? galleryPickNumber(String id) {
    for (var i = 0; i < _images.length; i++) {
      if (_images[i].galleryId == id) return i + 1;
    }
    return null;
  }

  /// The library photo [id]'s original is being read.
  bool isLoadingGalleryPhoto(String id) => _galleryLoading.contains(id);

  /// File mode's "Already in Knit"; null while it loads.
  List<RecentFile>? get recentFiles => _recentFiles;

  /// The stored attachment [pendingFile] was taken from, if it was.
  String? get pendingFileFrom => _pendingFileFrom;

  /// Whether [pendingFile] goes as a file card even when it is a photo.
  bool get pendingFileAsFile => _pendingFileAsFile;

  /// The stored file whose bytes are being read.
  String? get loadingRecentFile => _loadingRecentFile;

  /// A recording in flight pins the attach sheet to Audio.
  bool get attachModeLocked => isRecordingAudio;

  /// Whether an audio recording is actively being captured (not merely staged).
  bool get isRecordingAudio => _recordingPhase != null;

  /// Whether a send with [text] goes through: never while a recording is in
  /// flight (the user stops it first); otherwise a non-blank [text] or a staged
  /// image, clip, or file (which makes an empty caption a valid send).
  bool canSend(String text) =>
      !isRecordingAudio &&
      !optimizingImage &&
      (text.trim().isNotEmpty ||
          _images.isNotEmpty ||
          _pendingAudio != null ||
          _pendingFile != null);

  /// Build the send for [text] and drop what it carries.
  /// One kind of attachment rides per send — the images win, then a file, then
  /// a clip; whatever else is staged stays for the next send. Call only when
  /// [canSend] holds. Optimised photos go in place of their originals.
  ComposerSubmitted takeSubmission(String text) {
    final images = [
      for (final i in _images)
        (_optimizeImages ? i.optimized : null) ?? i.original,
    ];
    final file = images.isEmpty ? _pendingFile : null;
    final keepAsFile = file != null && _pendingFileAsFile;
    final audio = images.isEmpty && file == null ? _pendingAudio : null;
    if (images.isNotEmpty) _dropImages();
    if (file != null) {
      _pendingFile = null;
      _pendingFileFrom = null;
      _pendingFileAsFile = false;
    }
    if (audio != null) _pendingAudio = null;
    notifyListeners();
    return ComposerSubmitted(
      text,
      images: images,
      file: file,
      keepAsFile: keepAsFile,
      audio: audio,
    );
  }

  /// The attach sheet opens: on the mode of what is already staged, so it
  /// shows as the selection, else on Gallery.
  void openAttach() {
    _connection = null;
    _attachMode = _images.isNotEmpty
        ? AttachMode.gallery
        : _pendingFile != null
        ? AttachMode.file
        : _pendingAudio != null
        ? AttachMode.audio
        : AttachMode.gallery;
    notifyListeners();
  }

  /// Switch the attach sheet to [mode]. The selection goes with the mode it
  /// was made in. Ignored while a recording pins the sheet to Audio.
  void setAttachMode(AttachMode mode) {
    if (mode == _attachMode || attachModeLocked) return;
    _attachMode = mode;
    _dropImages();
    _pendingFile = null;
    _pendingFileFrom = null;
    _pendingFileAsFile = false;
    _pendingAudio = null;
    _connection = null;
    notifyListeners();
  }

  /// Back from the attach page, discarded: drop the selection, whatever the
  /// mode (the typed text is the composer's and stays).
  void discardAttachSelection() {
    _dropImages();
    _pendingFile = null;
    _pendingFileFrom = null;
    _pendingFileAsFile = false;
    _pendingAudio = null;
    _connection = null;
    notifyListeners();
  }

  /// Choose [target] for the Connection; choosing it again un-chooses it.
  void chooseConnection(LinkTarget target) {
    _connection = _connection?.id == target.id ? null : target;
    notifyListeners();
  }

  /// The chosen target, now being sent; the selection is gone.
  LinkTarget? takeConnection() {
    final target = _connection;
    if (target == null) return null;
    _connection = null;
    notifyListeners();
    return target;
  }

  /// Add [images] after the ones already staged.
  void stageImages(List<PickedImage> images) {
    if (images.isEmpty) return;
    _images = [..._images, for (final i in images) StagedImage(i)];
    notifyListeners();
  }

  /// Drop the staged photo [image]; one being optimised stops there.
  void removeImage(StagedImage image) {
    if (isOptimizing(image)) _optimizing = null;
    _images = [
      for (final i in _images)
        if (!identical(i, image)) i,
    ];
    notifyListeners();
  }

  void clearImages() {
    _dropImages();
    notifyListeners();
  }

  /// Turning it off mid-run cancels the run: its result is dropped and a send
  /// goes through with the originals.
  void setOptimizeImages(bool optimize) {
    if (optimize == _optimizeImages) return;
    _optimizeImages = optimize;
    if (!optimize) _optimizing = null;
    notifyListeners();
  }

  void startOptimizing(StagedImage image) {
    _optimizing = image.original;
    notifyListeners();
  }

  /// The optimiser finished on [source]: keep the smaller [optimized] copy, or
  /// note that there was nothing to gain (null). Ignored when the run was
  /// cancelled or [source] is no longer staged.
  void finishOptimizing(PickedImage source, PickedImage? optimized) {
    if (!identical(source, _optimizing)) return;
    _optimizing = null;
    _images = [
      for (final i in _images)
        identical(i.original, source)
            ? StagedImage(
                source,
                optimized: optimized,
                alreadySmall: optimized == null,
                galleryId: i.galleryId,
              )
            : i,
    ];
    notifyListeners();
  }

  void _dropImages() {
    _images = const [];
    _optimizing = null;
  }

  void setGalleryAccess(GalleryAccess access) {
    if (access == _galleryAccess) return;
    _galleryAccess = access;
    if (!access.canList) {
      _gallery = const [];
      _galleryHasMore = false;
    }
    notifyListeners();
  }

  /// The library's first page, listed again (the sheet reopened, Gallery came
  /// back, access changed). A list that already starts with [photos] stays as
  /// it is, with its later pages, so the grid doesn't redraw; any other is
  /// replaced in one go, never emptied first.
  void showGalleryFirstPage(
    List<GalleryPhoto> photos, {
    required int pageSize,
  }) {
    final unchanged =
        photos.isNotEmpty &&
        _gallery.length >= photos.length &&
        Iterable<int>.generate(
          photos.length,
        ).every((i) => _gallery[i].id == photos[i].id);
    if (unchanged) return;
    _gallery = photos;
    _galleryHasMore = photos.length >= pageSize;
    notifyListeners();
  }

  /// Append a page of [photos]; a short page means the library ran out.
  void addGalleryPage(List<GalleryPhoto> photos, {required int pageSize}) {
    _gallery = [..._gallery, ...photos];
    _galleryHasMore = photos.length >= pageSize;
    notifyListeners();
  }

  void startLoadingGalleryPhoto(String id) {
    _galleryLoading.add(id);
    notifyListeners();
  }

  /// The original of library photo [id] arrived (null: it is gone): stage it
  /// after the photos already staged.
  void finishLoadingGalleryPhoto(String id, PickedImage? image) {
    _galleryLoading.remove(id);
    if (image != null && galleryPickNumber(id) == null) {
      _images = [..._images, StagedImage(image, galleryId: id)];
    }
    notifyListeners();
  }

  /// Unpick library photo [id].
  void removeGalleryPhoto(String id) {
    for (final image in _images) {
      if (image.galleryId == id) return removeImage(image);
    }
  }

  /// Stage [file]; [from] names the stored attachment it was taken from, and
  /// [asFile] sends it as a file card whatever its mime (§4.2 "Photo as file").
  void stageFile(PickedFile file, {String? from, bool asFile = false}) {
    _pendingFile = file;
    _pendingFileFrom = from;
    _pendingFileAsFile = asFile;
    notifyListeners();
  }

  void clearFile() {
    _pendingFile = null;
    _pendingFileFrom = null;
    _pendingFileAsFile = false;
    notifyListeners();
  }

  void setRecentFiles(List<RecentFile> files) {
    _recentFiles = files;
    notifyListeners();
  }

  void setLoadingRecentFile(String? attachmentId) {
    _loadingRecentFile = attachmentId;
    notifyListeners();
  }

  void clearAudio() {
    _pendingAudio = null;
    notifyListeners();
  }

  void setRecordingPhase(AudioRecordingPhase? phase) {
    if (phase == _recordingPhase) return;
    _recordingPhase = phase;
    notifyListeners();
  }

  /// The recorder stopped: leave recording mode and stage [audio] (null when
  /// nothing was captured) as the pending clip.
  void finishRecording(PickedAudio? audio) {
    _recordingPhase = null;
    if (audio != null) _pendingAudio = audio;
    notifyListeners();
  }

  /// Back out of a recording: drop the phase and any staged clip.
  void discardRecording() {
    _recordingPhase = null;
    _pendingAudio = null;
    notifyListeners();
  }
}
