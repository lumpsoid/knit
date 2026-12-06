import 'package:knit/features/collection/domain/collection_models.dart';

/// One attachment of a card. [available] is false when its bytes are missing
/// on this device, so it renders as a placeholder.
class MarkdownMedia {
  const MarkdownMedia({
    required this.contentHash,
    this.mime,
    this.name,
    this.available = true,
  });

  final String contentHash;
  final String? mime;
  final String? name;
  final bool available;
}

/// A link out of a card: to a collection, or to a card in [collectionTitle].
class MarkdownLink {
  const MarkdownLink.collection({required this.label}) : collectionTitle = null;
  const MarkdownLink.card({
    required this.label,
    required String this.collectionTitle,
  });

  final String label;

  /// The card target's collection title; null for a collection target.
  final String? collectionTitle;

  bool get isCard => collectionTitle != null;
}

/// A card as the Markdown export reads it: its kind, text, media, links and
/// marks. [settled] and [emphasized] are exclusive in the app; when both are
/// set, settled wins.
class MarkdownCard {
  const MarkdownCard({
    required this.kind,
    required this.text,
    this.media = const [],
    this.links = const [],
    this.settled = false,
    this.emphasized = false,
  });

  final CardKind kind;
  final String text;
  final List<MarkdownMedia> media;
  final List<MarkdownLink> links;
  final bool settled;
  final bool emphasized;
}

/// The collection to render: its title and description, then its cards in
/// feed order.
class MarkdownSource {
  const MarkdownSource({
    required this.title,
    this.description,
    required this.cards,
  });

  final String title;
  final String? description;
  final List<MarkdownCard> cards;
}

/// A media file the export puts at [path] (relative to the export root). The
/// path is the raw zip entry name, `<mediaFolder>/NN-<base>`; the Markdown
/// link to it is percent-encoded.
class MarkdownMediaFile {
  const MarkdownMediaFile({
    required this.contentHash,
    required this.path,
    this.mime,
  });

  final String contentHash;
  final String path;
  final String? mime;
}

/// The rendered Markdown text and the media files it links to.
class MarkdownExport {
  const MarkdownExport({required this.markdown, required this.files});

  final String markdown;
  final List<MarkdownMediaFile> files;
}

/// The words the export writes into the file itself, in the app language
/// (the sheet passes the l10n ones).
class MarkdownLabels {
  const MarkdownLabels({
    required this.photo,
    required this.audio,
    required this.file,
    required this.card,
    required this.untitled,
    required this.within,
  });

  static const MarkdownLabels english = MarkdownLabels(
    photo: 'photo',
    audio: 'audio',
    file: 'file',
    card: 'card',
    untitled: 'Untitled',
    within: 'in',
  );

  final String photo;
  final String audio;
  final String file;

  /// The fallback link text of a card link with no label.
  final String card;

  /// The fallback link text of a collection link with no label.
  final String untitled;

  /// The word before a card link's collection: `- → card (in Trips)`.
  final String within;
}

/// Which media kind a card's attachments render as.
enum _MediaKind {
  photo,
  audio,
  file;

  static _MediaKind of(CardKind kind) => switch (kind) {
    CardKind.image => _MediaKind.photo,
    CardKind.audio => _MediaKind.audio,
    _ => _MediaKind.file,
  };
}

/// Renders a collection as Markdown (docs/collection_share.md "Markdown").
/// Pure: the caller reads the rows and passes them in. Each card is one block
/// and blocks are separated by a thematic break. Media is linked to paths under
/// the media folder (named after the collection) only when [render] is asked to
/// include it and the bytes are here; otherwise a placeholder stands in. The
/// words the file shows come in as [MarkdownLabels].
abstract final class CollectionMarkdown {
  static const String separator = '\n\n---\n\n';

  static const int _maxPathBase = 80;
  static const int _maxPathExtension = 10;

  static const String _settledMark = '~~';
  static const String _emphasisMark = '**';

  /// A line's block prefix (indent, heading, quote, bullet or number markers),
  /// its content, and its trailing spaces.
  static final RegExp _markedLine = RegExp(
    r'^(\s*(?:(?:#{1,6}\s+)|(?:>\s*)|'
    r'(?:(?:[-*+]|\d{1,9}[.)])\s+(?:\[[ xX]\]\s+)?))*)(.*?)(\s*)$',
    dotAll: true,
  );

  static const Map<String, String> _extensions = {
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/gif': 'gif',
    'image/webp': 'webp',
    'image/heic': 'heic',
    'image/heif': 'heif',
    'audio/mpeg': 'mp3',
    'audio/mp4': 'm4a',
    'audio/aac': 'aac',
    'audio/ogg': 'ogg',
    'audio/opus': 'opus',
    'audio/wav': 'wav',
    'audio/flac': 'flac',
    'video/mp4': 'mp4',
    'application/pdf': 'pdf',
    'text/plain': 'txt',
    'text/markdown': 'md',
  };

  static final RegExp _thematicBreak = RegExp(
    r'^ {0,3}([-*_])(?:[ \t]*\1){2,}[ \t]*$',
  );
  static final RegExp _unsafePathChars = RegExp(
    r'[\\/:*?"<>|\x00-\x1f()\[\]\s#%]+',
  );

  static MarkdownExport render(
    MarkdownSource source, {
    required bool includeMedia,
    required String mediaFolder,
    MarkdownLabels labels = MarkdownLabels.english,
  }) {
    // Keyed by content hash, so the map's insertion order is first-use order.
    final files = <String, MarkdownMediaFile>{};
    final blocks = <String>[
      ?_header(source),
      for (final card in source.cards)
        ?_cardBlock(
          card,
          includeMedia: includeMedia,
          mediaFolder: mediaFolder,
          labels: labels,
          files: files,
        ),
    ];
    if (blocks.isEmpty) return const MarkdownExport(markdown: '', files: []);
    return MarkdownExport(
      markdown: '${blocks.join(separator)}\n',
      files: files.values.toList(),
    );
  }

  static String? _header(MarkdownSource source) {
    final title = source.title.trim();
    final description = _text(source.description ?? '');
    final parts = [
      if (title.isNotEmpty) '# $title',
      if (description.isNotEmpty) description,
    ];
    return parts.isEmpty ? null : parts.join('\n\n');
  }

  static String? _cardBlock(
    MarkdownCard card, {
    required bool includeMedia,
    required String mediaFolder,
    required MarkdownLabels labels,
    required Map<String, MarkdownMediaFile> files,
  }) {
    final parts = [
      _marked(_text(card.text), _markOf(card)),
      [
        for (final media in card.media)
          _mediaLine(
            card.kind,
            media,
            includeMedia: includeMedia,
            mediaFolder: mediaFolder,
            labels: labels,
            files: files,
          ),
      ].join('\n\n'),
      [for (final link in card.links) _linkLine(link, labels)].join('\n'),
    ].where((part) => part.isNotEmpty).toList();
    return parts.isEmpty ? null : parts.join('\n\n');
  }

  static String _text(String text) => text
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .trim()
      .split('\n')
      .map(_escapeThematicBreak)
      .join('\n');

  /// A line that is by itself a thematic break gets a backslash, so it cannot
  /// read as a separator or as a setext heading underline.
  static String _escapeThematicBreak(String line) =>
      _thematicBreak.hasMatch(line) ? '\\${line.trimLeft()}' : line;

  /// The mark a card's text is wrapped in, if any. Settled wins over emphasis.
  static String? _markOf(MarkdownCard card) =>
      card.settled ? _settledMark : (card.emphasized ? _emphasisMark : null);

  /// Wraps each line's content in [mark], after its block prefix, so a heading,
  /// quote, bullet or number keeps its meaning. Blank lines and lines with no
  /// content are left as they are.
  static String _marked(String text, String? mark) {
    if (mark == null) return text;
    return text
        .split('\n')
        .map((line) {
          final match = _markedLine.firstMatch(line);
          final prefix = match?.group(1) ?? '';
          final content = match?.group(2) ?? '';
          if (content.isEmpty) return line;
          return '$prefix$mark$content$mark';
        })
        .join('\n');
  }

  static String _mediaLine(
    CardKind cardKind,
    MarkdownMedia media, {
    required bool includeMedia,
    required String mediaFolder,
    required MarkdownLabels labels,
    required Map<String, MarkdownMediaFile> files,
  }) {
    final kind = _MediaKind.of(cardKind);
    final name = (media.name ?? '').trim();
    if (includeMedia && media.available) {
      final href = _href(
        _pathFor(kind, media, mediaFolder: mediaFolder, files: files),
      );
      final shown = _escapeName(name);
      return switch (kind) {
        _MediaKind.photo => '![$shown]($href)',
        _MediaKind.audio =>
          '[${shown.isEmpty ? _escapeName(labels.audio) : shown}]($href)',
        _MediaKind.file =>
          '[${shown.isEmpty ? _escapeName(labels.file) : shown}]($href)',
      };
    }
    final label = _escapeName(_kindLabel(kind, labels));
    if (kind == _MediaKind.photo) return '*[$label]*';
    return name.isEmpty ? '*[$label]*' : '*[$label: ${_escapeName(name)}]*';
  }

  static String _kindLabel(_MediaKind kind, MarkdownLabels labels) =>
      switch (kind) {
        _MediaKind.photo => labels.photo,
        _MediaKind.audio => labels.audio,
        _MediaKind.file => labels.file,
      };

  /// The path a media item is linked at. The first item with a hash fixes its
  /// number and base name; a repeat reuses that path.
  static String _pathFor(
    _MediaKind kind,
    MarkdownMedia media, {
    required String mediaFolder,
    required Map<String, MarkdownMediaFile> files,
  }) {
    final known = files[media.contentHash];
    if (known != null) return known.path;
    final number = (files.length + 1).toString().padLeft(2, '0');
    final path = '$mediaFolder/$number-${_pathBase(kind, media)}';
    files[media.contentHash] = MarkdownMediaFile(
      contentHash: media.contentHash,
      path: path,
      mime: media.mime,
    );
    return path;
  }

  static String _pathBase(_MediaKind kind, MarkdownMedia media) {
    final name = (media.name ?? '').trim();
    var base = name.isEmpty ? kind.name : name;
    if (!base.contains('.')) {
      final ext = _extensions[_bareMime(media.mime)];
      if (ext != null) base = '$base.$ext';
    }
    base = base.replaceAll(_unsafePathChars, '-');
    return _capBase(base);
  }

  /// Cuts [base] to [_maxPathBase] code points. A short extension (1 to 10
  /// code points after the last dot) survives the cut: only the stem is cut.
  static String _capBase(String base) {
    final dot = base.lastIndexOf('.');
    if (dot >= 0) {
      final ext = base.substring(dot + 1);
      final extLength = ext.runes.length;
      if (extLength >= 1 && extLength <= _maxPathExtension) {
        final stem = base.substring(0, dot);
        final kept = stem.runes.take(_maxPathBase - extLength - 1);
        return '${String.fromCharCodes(kept)}.$ext';
      }
    }
    return String.fromCharCodes(base.runes.take(_maxPathBase));
  }

  /// The mime without its `;charset=…` style parameters, lowercased.
  static String _bareMime(String? mime) =>
      (mime ?? '').split(';').first.trim().toLowerCase();

  static String _linkLine(MarkdownLink link, MarkdownLabels labels) {
    final label = link.label.trim();
    final target = link.collectionTitle;
    if (target == null) {
      return '- → ${label.isEmpty ? _escapeName(labels.untitled) : label}';
    }
    final name = label.isEmpty ? _escapeName(labels.card) : label;
    final collection = target.trim();
    return collection.isEmpty
        ? '- → $name'
        : '- → $name (${_escapeName(labels.within)} $collection)';
  }

  /// The Markdown link target for a raw media [path]: percent-encodes the
  /// characters that would end or break the link. `%` goes first, so the
  /// escapes it adds are not escaped again.
  static String _href(String path) => path
      .replaceAll('%', '%25')
      .replaceAll(' ', '%20')
      .replaceAll('#', '%23')
      .replaceAll('(', '%28')
      .replaceAll(')', '%29')
      .replaceAll('[', '%5B')
      .replaceAll(']', '%5D');

  /// Backslash-escapes the characters that would open markup in alt text,
  /// link text or a placeholder. The backslash goes first, so it is not
  /// doubled twice.
  static String _escapeName(String name) => name
      .replaceAll('\\', r'\\')
      .replaceAll('[', r'\[')
      .replaceAll(']', r'\]')
      .replaceAll('*', r'\*')
      .replaceAll('_', r'\_')
      .replaceAll('`', r'\`');
}
