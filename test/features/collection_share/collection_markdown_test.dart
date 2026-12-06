import 'package:flutter_test/flutter_test.dart';
import 'package:knit/features/collection/domain/collection_models.dart';
import 'package:knit/features/collection_share/domain/domain.dart';

void main() {
  group('CollectionMarkdown', () {
    test('renders a header and two text cards', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(
          title: ' Trip ',
          description: 'Notes',
          cards: [
            MarkdownCard(kind: CardKind.text, text: 'a'),
            MarkdownCard(kind: CardKind.text, text: 'b\n'),
          ],
        ),
        includeMedia: false,
      );

      expect(export.markdown, '# Trip\n\nNotes\n\n---\n\na\n\n---\n\nb\n');
    });

    test('an empty title and description give no header', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(
          title: '  ',
          description: '',
          cards: [MarkdownCard(kind: CardKind.text, text: 'a')],
        ),
        includeMedia: false,
      );

      expect(export.markdown, 'a\n');
    });

    test('no cards and no title renders nothing', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(title: '', cards: []),
        includeMedia: false,
      );

      expect(export.markdown, '');
      expect(export.files, isEmpty);
    });

    test('a whitespace-only card is skipped without a separator', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [
            MarkdownCard(kind: CardKind.text, text: 'a'),
            MarkdownCard(kind: CardKind.text, text: '  \n '),
            MarkdownCard(kind: CardKind.text, text: 'b'),
          ],
        ),
        includeMedia: false,
      );

      expect(export.markdown, 'a\n\n---\n\nb\n');
    });

    test('a line that is a thematic break is backslash-escaped', () {
      final escaped = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [
            MarkdownCard(kind: CardKind.text, text: 'x\n---\n  * * *\ny'),
          ],
        ),
        includeMedia: false,
      );
      final inline = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [MarkdownCard(kind: CardKind.text, text: 'a --- b')],
        ),
        includeMedia: false,
      );

      expect(escaped.markdown, 'x\n\\---\n\\* * *\ny\n');
      expect(inline.markdown, 'a --- b\n');
    });

    test('with media off an image is a photo placeholder', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [
            MarkdownCard(
              kind: CardKind.image,
              text: 'pic',
              media: [MarkdownMedia(contentHash: 'h', mime: 'image/png')],
            ),
          ],
        ),
        includeMedia: false,
      );

      expect(export.markdown, 'pic\n\n*[photo]*\n');
      expect(export.files, isEmpty);
    });

    test('with media off audio and file show their names or none', () {
      final audio = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [
            MarkdownCard(
              kind: CardKind.audio,
              text: '',
              media: [MarkdownMedia(contentHash: 'a', name: 'memo.m4a')],
            ),
          ],
        ),
        includeMedia: false,
      );
      final file = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [
            MarkdownCard(
              kind: CardKind.file,
              text: '',
              media: [MarkdownMedia(contentHash: 'f')],
            ),
          ],
        ),
        includeMedia: false,
      );

      expect(audio.markdown, '*[audio: memo.m4a]*\n');
      expect(file.markdown, '*[file]*\n');
    });

    test('with media on an image and a named file get media paths', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [
            MarkdownCard(
              kind: CardKind.image,
              text: '',
              media: [MarkdownMedia(contentHash: 'h1', mime: 'image/png')],
            ),
            MarkdownCard(
              kind: CardKind.file,
              text: '',
              media: [
                MarkdownMedia(
                  contentHash: 'h2',
                  mime: 'application/pdf',
                  name: 'My Report (v2).pdf',
                ),
              ],
            ),
          ],
        ),
        includeMedia: true,
      );

      expect(
        export.markdown,
        '![](media/01-photo.png)\n\n---\n\n'
        '[My Report (v2).pdf](media/02-My-Report-v2-.pdf)\n',
      );
      expect(export.files.map((f) => f.path).toList(), [
        'media/01-photo.png',
        'media/02-My-Report-v2-.pdf',
      ]);
      expect(export.files.last.mime, 'application/pdf');
    });

    test('a repeated hash reuses its first path and one file entry', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [
            MarkdownCard(
              kind: CardKind.image,
              text: '',
              media: [MarkdownMedia(contentHash: 'h1', mime: 'image/png')],
            ),
            MarkdownCard(
              kind: CardKind.image,
              text: '',
              media: [MarkdownMedia(contentHash: 'h1', mime: 'image/png')],
            ),
          ],
        ),
        includeMedia: true,
      );

      expect(
        export.markdown,
        '![](media/01-photo.png)\n\n---\n\n![](media/01-photo.png)\n',
      );
      expect(export.files, hasLength(1));
      expect(export.files.single.path, 'media/01-photo.png');
    });

    test('an unavailable item is a placeholder with no file', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [
            MarkdownCard(
              kind: CardKind.image,
              text: '',
              media: [
                MarkdownMedia(
                  contentHash: 'h',
                  mime: 'image/png',
                  available: false,
                ),
              ],
            ),
          ],
        ),
        includeMedia: true,
      );

      expect(export.markdown, '*[photo]*\n');
      expect(export.files, isEmpty);
    });

    test('brackets in a name are escaped in alt text only', () {
      const card = MarkdownCard(
        kind: CardKind.image,
        text: '',
        media: [MarkdownMedia(contentHash: 'h', name: 'a[b].png')],
      );

      final off = CollectionMarkdown.render(
        const MarkdownSource(title: '', cards: [card]),
        includeMedia: false,
      );
      final on = CollectionMarkdown.render(
        const MarkdownSource(title: '', cards: [card]),
        includeMedia: true,
      );

      expect(off.markdown, '*[photo]*\n');
      expect(on.markdown, '![a\\[b\\].png](media/01-a-b-.png)\n');
    });

    test('links render as a list under the card text', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [
            MarkdownCard(
              kind: CardKind.text,
              text: 't',
              links: [
                MarkdownLink.collection(label: 'Trips'),
                MarkdownLink.card(label: '', collectionTitle: 'Home'),
              ],
            ),
          ],
        ),
        includeMedia: false,
      );

      expect(export.markdown, 't\n\n- → Trips\n- → card (in Home)\n');
    });

    test('a link-only card renders just its list', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [
            MarkdownCard(
              kind: CardKind.link,
              text: '',
              links: [MarkdownLink.collection(label: 'Trips')],
            ),
          ],
        ),
        includeMedia: false,
      );

      expect(export.markdown, '- → Trips\n');
    });

    test('CRLF and CR line endings render as LF', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [MarkdownCard(kind: CardKind.text, text: 'a\r\n---\r\nb')],
        ),
        includeMedia: false,
      );

      expect(export.markdown, 'a\n\\---\nb\n');
    });

    test('a description is escaped like card text', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(title: 'T', description: '---', cards: []),
        includeMedia: false,
      );

      expect(export.markdown, '# T\n\n\\---\n');
    });

    test('a path drops # and % and keeps the name readable', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [
            MarkdownCard(
              kind: CardKind.file,
              text: '',
              media: [
                MarkdownMedia(
                  contentHash: 'h',
                  mime: 'application/pdf',
                  name: 'report#1 50%.pdf',
                ),
              ],
            ),
          ],
        ),
        includeMedia: true,
      );

      expect(
        export.markdown,
        '[report#1 50%.pdf](media/01-report-1-50-.pdf)\n',
      );
    });

    test('a long name keeps its extension within the 80-code-point cap', () {
      final export = CollectionMarkdown.render(
        MarkdownSource(
          title: '',
          cards: [
            MarkdownCard(
              kind: CardKind.file,
              text: '',
              media: [
                MarkdownMedia(
                  contentHash: 'h',
                  mime: 'application/pdf',
                  name: '${'x' * 90}.pdf',
                ),
              ],
            ),
          ],
        ),
        includeMedia: true,
      );

      expect(export.files.single.path, 'media/01-${'x' * 76}.pdf');
    });

    test('markup characters in a name are escaped for audio labels', () {
      final export = CollectionMarkdown.render(
        const MarkdownSource(
          title: '',
          cards: [
            MarkdownCard(
              kind: CardKind.audio,
              text: '',
              media: [MarkdownMedia(contentHash: 'a', name: 'a*b_c.m4a')],
            ),
          ],
        ),
        includeMedia: false,
      );

      expect(export.markdown, '*[audio: a\\*b\\_c.m4a]*\n');
    });
  });
}
