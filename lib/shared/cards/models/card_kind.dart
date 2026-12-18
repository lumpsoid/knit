/// A card's `kind` (spec §6.4). `text` is the everyday quick-capture; `link` is
/// the "+"-block standalone link card; `image`/`audio`/`file` arrive with
/// attachments (`file` is an arbitrary attachment, labelled by its file name).
enum CardKind {
  text,
  image,
  audio,
  file,
  link,
  unknown;

  /// The wire/`content.kind` tag (spec §7.4.3).
  String get tag => this == CardKind.unknown ? 'text' : name;

  /// Resolve a stored `kind` tag; unknown tags degrade to [CardKind.unknown]
  /// rather than throwing, so a newer peer's card kind still renders.
  static CardKind fromTag(String? tag) => switch (tag) {
    'text' => CardKind.text,
    'image' => CardKind.image,
    'audio' => CardKind.audio,
    'file' => CardKind.file,
    'link' => CardKind.link,
    _ => CardKind.unknown,
  };

  /// Classify a picked file by its declared [mime] into the card kind it should
  /// become (§4.2): an `image/*` file is an [image] card, an `audio/*` file an
  /// [audio] card, and anything else a generic [file] card. Pure — the picker
  /// derives the mime from the extension when the platform omits one, so this is
  /// effectively the "judge it by extension" rule. Lives here (not in a shell)
  /// because it is a business decision (business_logic.md §placement ladder).
  static CardKind forFileMime(String mime) =>
      switch (mime.split('/').first.toLowerCase()) {
        'image' => CardKind.image,
        'audio' => CardKind.audio,
        _ => CardKind.file,
      };

  /// Whether a card of this kind without text is named by its attachment's
  /// file name (file and audio cards).
  bool get namedByFile => this == file || this == audio;

  /// URL schemes a bare-link text becomes a [link] card for.
  static const Set<String> linkSchemes = {'http', 'https'};

  /// Classify trimmed [text] sent as a card: nothing but one http(s) URL with
  /// a host is a [link] card, anything else a [text] card. The rule share
  /// capture and the widget's quick input both follow.
  static CardKind forText(String text) =>
      isBareUrl(text) ? link : CardKind.text;

  /// Whether [text] is nothing but one http(s) URL with a host.
  static bool isBareUrl(String text) {
    if (text.contains(RegExp(r'\s'))) return false;
    final uri = Uri.tryParse(text);
    return uri != null &&
        linkSchemes.contains(uri.scheme.toLowerCase()) &&
        uri.host.isNotEmpty;
  }
}
