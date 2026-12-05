/// A finished file ready to hand to the OS share sheet or a save dialog: the
/// [path] to it, the suggested [fileName] (with its [extension]) and its
/// [mimeType].
class OutgoingFile {
  const OutgoingFile({
    required this.path,
    required this.fileName,
    required this.mimeType,
    required this.extension,
  });

  /// A finished file on disk, in the scratch space.
  final String path;
  final String fileName;
  final String mimeType;

  /// Without the dot, e.g. `zip`.
  final String extension;
}
