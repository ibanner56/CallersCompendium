import 'dart:io';

import 'package:compendium_core/compendium_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../storage/test_database.dart';
import '../test_package_root.dart';

/// A text or Markdown file import (#2330): splitting, reading, and planning
/// through the spreadsheet import.
void main() {
  late String fixtures;

  setUpAll(() async {
    fixtures = p.join(
      await packageRootPath(),
      'test',
      'imports',
      'support',
      'text_documents',
    );
  });

  String fixture(String name) =>
      File(p.join(fixtures, name)).readAsStringSync();

  group('splitting into dances', () {
    test(
      'a Markdown file splits at ## headings and leaves out its # title',
      () {
        final dances = readTextDocument(fixture('three_dances.md'));
        expect(
          [for (final d in dances) d.title],
          ["Rory's Reel", 'The Second Dance', 'Third, Title Only'],
        );
      },
    );

    test('a plain-text file splits at a title line after a blank line', () {
      final dances = readTextDocument(fixture('three_dances.txt'));
      expect(
        [for (final d in dances) d.title],
        ["Rory's Reel", 'The Second Dance', 'Third, Title Only'],
      );
      // A blank line before a labelled figure line does not start a dance.
      expect(dances[1].figureLines, [
        'A1 (16) Neighbor swing',
        'A2 (16) Partner swing',
      ]);
    });

    test('both files read the same details and figures', () {
      final md = readTextDocument(fixture('three_dances.md'));
      final txt = readTextDocument(fixture('three_dances.txt'));
      for (var i = 0; i < 3; i++) {
        expect(md[i].labels, txt[i].labels, reason: md[i].title);
        expect(md[i].figureLines, txt[i].figureLines, reason: md[i].title);
      }
      expect(md.first.labels, const [
        ('Authors', 'Pat Example'),
        ('Formation', 'Becket'),
        ('Music', 'Any reel'),
        ('Composed', '2019'),
      ]);
      // List markers are removed; phrase labels and counts are kept.
      expect(md.first.figureLines.first, 'A1 (8) Neighbor balance & swing');
      expect(md.first.figureLines, hasLength(6));
      // A paragraph after the list is a note, as written; the file title's
      // own text, left out with the title, is kept ahead of it.
      expect(md.first.notes, [
        'These are the dances I call most.',
        'Watch the **chain** at the top.',
      ]);
    });

    test('a # heading with figures under it is a dance', () {
      final dances = readTextDocument('# Solo\n\n(8) Swing\n');
      expect(dances.single.title, 'Solo');
      expect(dances.single.figureLines, ['(8) Swing']);
    });

    test('a lone # title above dances split by blank lines is left out', () {
      final dances = readTextDocument(
        '# My contra dances\n\nChorus Jig\nFormation: Proper\n'
        'A1 (8) balance\n\nPetronella\nA1 (8) balance\n',
      );
      expect([for (final d in dances) d.title], ['Chorus Jig', 'Petronella']);
      expect(dances.first.figureLines, ['A1 (8) balance']);
    });

    test('a # title with a by line, above ## dances, is left out', () {
      final dances = readTextDocument(
        '# My dances\nby Jane Smith\n\n## Dance A\n(8) Swing\n',
      );
      expect([for (final d in dances) d.title], ['Dance A']);
    });

    test('in a file of # dances, each is a dance, figures or not', () {
      final dances = readTextDocument('# One\n(8) Swing\n# Two\n');
      expect([for (final d in dances) d.title], ['One', 'Two']);
    });

    test('a title starting with a number, after a blank line, is a dance', () {
      final dances = readTextDocument(
        'Chorus Jig\nA1 (8) balance\n\n12 Days of Christmas\nA1 (16) swing\n',
      );
      expect(
        [for (final d in dances) d.title],
        ['Chorus Jig', '12 Days of Christmas'],
      );
    });

    test('"by" in a note is not an author', () {
      final dance = readTextDocument(
        '## Dance\nby Pat\n(8) Swing\n\nBy the end everyone is home.\n',
      ).single;
      expect(dance.labels, const [('Authors', 'Pat')]);
      expect(dance.notes, ['By the end everyone is home.']);
    });

    test('a line with a colon straight after a figure is a figure', () {
      final dance = readTextDocument(
        'Dance\n(8) Swing\nCircle left: 3 places\n',
      ).single;
      expect(dance.labels, isEmpty);
      expect(dance.figureLines, ['(8) Swing', 'Circle left: 3 places']);
    });

    test('emphasised and full-width labels are read; a long one is not', () {
      final dance = readTextDocument(
        'Dance\n**Formation:** Becket\n__Music__: Any reel\n'
        '形式：ベケット\n'
        'これはとても長い文章でありラベルではないので注記として残されるべきです：はい\n',
      ).single;
      expect(dance.labels, const [
        ('Formation', 'Becket'),
        ('Music', 'Any reel'),
        ('形式', 'ベケット'),
      ]);
      expect(dance.notes, hasLength(1));
    });

    test('a # inside a heading is kept; a closing sequence is not', () {
      final dances = readTextDocument('## Reel in F#\n\n## Jig ##\n');
      expect([for (final d in dances) d.title], ['Reel in F#', 'Jig']);
    });

    test('Unicode line separators split lines', () {
      final dance = readTextDocument(
        'Dance A\u2028A1 swing\u0085(8) Long lines\u2029(8) Swing',
      ).single;
      expect(dance.title, 'Dance A');
      expect(dance.figureLines, ['A1 swing', '(8) Long lines', '(8) Swing']);
    });

    test('# dances with ## sections under each read as the # dances', () {
      final dances = readTextDocument(
        "# Rory's Reel\nFormation: Becket\n\n## Figures\n- A1 (8) swing\n"
        '\n## Notes\nWatch it.\n\n# Petronella\n## Figures\n- A1 (8) balance\n',
      );
      expect([for (final d in dances) d.title], ["Rory's Reel", 'Petronella']);
      expect(dances.first.labels, const [('Formation', 'Becket')]);
      expect(dances.first.figureLines, ['A1 (8) swing']);
      expect(dances.first.notes, ['Watch it.']);
      expect(dances.last.figureLines, ['A1 (8) balance']);
    });

    test('one # dance with details and ## parts is one dance', () {
      final dance = readTextDocument(
        "# Rory's Reel\nFormation: Becket\n\n## Figures\n- A1 (8) swing\n"
        '\n## Notes\nWatch it.\n',
      ).single;
      expect(dance.title, "Rory's Reel");
      expect(dance.labels, const [('Formation', 'Becket')]);
      expect(dance.figureLines, ['A1 (8) swing']);
      expect(dance.notes, ['Watch it.']);
    });

    test('a # file title with a detail, above ## dances that each have '
        'figures, is left out', () {
      final dances = readTextDocument(
        '# My dances\nAuthor: Jane Smith\n\n## Chorus Jig\n(8) Swing\n\n'
        '## Petronella\nFormation: Improper\n(8) Balance\n',
      );
      expect([for (final d in dances) d.title], ['Chorus Jig', 'Petronella']);
      expect(dances.first.figureLines, ['(8) Swing']);
      expect(dances.last.labels, const [('Formation', 'Improper')]);
      expect(dances.last.figureLines, ['(8) Balance']);
    });

    test('one # dance with a bulleted ## notes part is still one dance', () {
      final dance = readTextDocument(
        "# Rory's Reel\nFormation: Becket\n\n## Figures\n- A1 (8) swing\n"
        '\n## Notes\n- Watch the swing.\n',
      ).single;
      expect(dance.title, "Rory's Reel");
      expect(dance.labels, const [('Formation', 'Becket')]);
      // A list-marked line is a figure line wherever it sits; review shows
      // the note as an unrecognized figure, so nothing is lost.
      expect(dance.figureLines, ['A1 (8) swing', 'Watch the swing.']);
    });

    test('# sections of a file with ## dances are left out', () {
      final dances = readTextDocument(
        '# Contras\n\n## Chorus Jig\n(8) Swing\n\n# Squares\n\n'
        '## Grand Square\n(16) Grand square\n',
      );
      expect([for (final d in dances) d.title], ['Chorus Jig', 'Grand Square']);
    });

    test('a lone # dance with details is kept above blank-split dances', () {
      final dances = readTextDocument(
        '# Solo\nFormation: Proper\n\nOther\n(8) Swing\n',
      );
      expect([for (final d in dances) d.title], ['Solo', 'Other']);
    });

    test('a lone # heading with figures is a dance beside another', () {
      final dances = readTextDocument(
        '# Solo\n(8) Swing\n\nOther\n(8) Swing\n',
      );
      expect([for (final d in dances) d.title], ['Solo', 'Other']);
    });

    test("after a dance's figures, a title with a colon starts a dance", () {
      final dances = readTextDocument(
        'Chorus Jig\nA1 (8) balance\n\nPetronella: Revisited\nA1 (8) swing\n',
      );
      expect(
        [for (final d in dances) d.title],
        ['Chorus Jig', 'Petronella: Revisited'],
      );
      expect(dances.first.labels, isEmpty);
    });

    test('more emphasis forms and a time are read right', () {
      final dance = readTextDocument(
        'Dance\n***Formation:*** Becket\n**Music** : Any reel\n10:30 start\n',
      ).single;
      expect(dance.labels, const [
        ('Formation', 'Becket'),
        ('Music', 'Any reel'),
      ]);
      expect(dance.notes, ['10:30 start']);
    });

    test('a long heading line with spaces before its end is read', () {
      final title = 'a${' ' * 60000}x';
      final dance = readTextDocument('## $title\n(8) Swing').single;
      expect(dance.title, title);
    });

    test('an empty heading is not a dance', () {
      final dances = readTextDocument('## ##\n\n## Real\n(8) Swing\n');
      expect([for (final d in dances) d.title], ['Real']);
    });

    test('a web address is not a label', () {
      final dance = readTextDocument('Dance\nSee https://example.org\n').single;
      expect(dance.labels, isEmpty);
      expect(dance.notes, ['See https://example.org']);
    });
  });

  group('a heading inside a dance (ADR-014 §7)', () {
    List<String> figures(String body, {int danceLevel = 1}) => readTextDocument(
      '# Winter Reel\nFormation: Improper\n\n$body',
      danceLevel: danceLevel,
    ).single.figureLines;

    test('with figures under it is a heading in its place', () {
      final dance = readTextDocument(
        '# Winter Reel\n\n## Figures\n\n### Part 1\n- A1 (8) swing\n'
        '- A2 (8) hey\n\n### Part 2\nSlower.\n- A1 (8) circle\n\n'
        '## Notes\nWatch it.\n',
        danceLevel: 1,
      ).single;
      expect(dance.figureLines, [
        '— Part 1 —',
        'A1 (8) swing',
        'A2 (8) hey',
        '— Part 2 —',
        'A1 (8) circle',
      ]);
      expect(dance.notes, ['Slower.', 'Watch it.']);
    });

    test('that names the list or a phrase is left out', () {
      for (final name in [
        'Figures',
        'The Figures:',
        '**Instructions**',
        'Dance',
        'A1',
        'a2.',
        '(B1)',
        'B',
        'B1 & B2',
        'A1-A2',
        'B1 and B2',
        'A1A2',
        'AABB',
        'Figurer',
        'Anleitung',
        'Les figures',
        'Aanwijzingen',
        'フィギュア',
        // Its length, or how the list is phrased, names no part either.
        'A1 (16)',
        'A1 (8 bars)',
        'A1: 16 counts',
        'B2 - 16 counts',
        'A1 16',
        'Phrase B2',
        '[B2]',
        'A 1',
        'A 1 & A 2',
        'A1 x2',
        'A1 (x2)',
        'A1 (2×)',
        '(16 bars)',
        'Figures (AABB)',
        // Nor does one with no word.
        '---',
        '…',
        '- ' * 40,
        'A1: (16)',
        'A1 - (16)',
        'A1 (bars 1-8)',
        'B2 (1–8)',
        'A1（16）',
        'A1 und A2',
        'B1 og B2',
        'A1 et A2',
        'A1 en A2',
        'A1、A2',
        'Caller’s notes',
        'ノート：',
        'A1 (16 beats, 8 bars)',
        'A1 (twice)',
        'A1 x 2',
        'B2 (8 Takte)',
        'A1（8小節）',
        'Phrases A1 and A2',
        'Dance (AABB)',
        'Figures (A1 A2 B1 B2)',
        'Moves (32 bars)',
        'A1 (1 beat)',
        'A1 (16 cts.)',
        'A1 (8 measures)',
        'A1 (2 times)',
        'A1 (times 2)',
        // Danish
        'A1 (16 taktslag)',
        'A1 (16 slag)',
        'A1 (1 takt)',
        'A1 (8 takter)',
        'A1 (1 gang)',
        'A1 (2 gange)',
        // German
        'A1 (1 Schlag)',
        'A1 (16 Schläge)',
        'A1 (16 Zählzeiten)',
        'A1 (2 mal)',
        // French
        'A1 (1 mesure)',
        'A1 (16 temps)',
        'A1 (2 fois)',
        // Dutch
        'A1 (1 maat)',
        'A1 (8 maten)',
        'A1 (1 tel)',
        'A1 (16 tellen)',
        'A1 (2 keer)',
        'A1 (2 maal)',
        // Japanese
        'A1（16拍）',
        'A1（16カウント）',
        'A1（2回）',
        'A1（1〜8小節）',
        'A1（1～8小節）',
        'Figures (ABAB)',
        'Figures (AABA)',
        'Figures (A A B B)',
        'Figures (A1-B2)',
        'Figures (A1/A2/B1/B2)',
        'Figures (A1 & B1)',
        'Figures (A1+A2, B1+B2)',
        'Figures (AABB, 32 bars)',
        'Dance (AABB x3)',
      ]) {
        final read = figures('### $name\n- swing\n');
        expect(read.last, 'swing', reason: name);
        expect(read.where((line) => line.startsWith('—')), isEmpty);
      }
      // Near misses are parts of the dance.
      for (final name in [
        'Figure 2',
        'Part A',
        'Dance on',
        'Bad',
        'A5',
        'Ad',
        'Figure (2)',
        'Figure (A)',
        'Dance (A)',
        'Figures (A–C)',
        'Figures (D–F)',
        'Figure (A & B)',
        'Figure (A, B)',
        'Figure (A/B)',
        'Figures (C D)',
        'Dance (CD 2)',
        '(1)',
        'B2 (gang 2)',
        'A1 (keer 2)',
        'B2 (last time)',
        'A1 (part 2)',
        'A1 (1-8, slowly)',
        'Part 2 (16 bars)',
        'A new figure',
        'The second time, first couples cast as the others fall back a double',
        'Figures (part 2)',
        'Moves (2nd half)',
        'The figures (men only)',
        'A1 (2nd)',
        'B1 - 2 stars',
        'A1 (4 only)',
        'A1 - bar 2 swing',
        'A1 (bars 1-8 only)',
      ]) {
        expect(figures('### $name\n- swing\n'), [
          '— $name —',
          'swing',
        ], reason: name);
      }
    });

    test('or a line that starts with a label past B2 is a figure', () {
      final dance = readTextDocument(
        'Winter Reel\n\nA1 set\n\nA3 cast off\n\nB3: hum\n\nD1\nhey\n\n'
        'A1 & A2\nlead up\nB\nfall back\n',
      ).single;
      expect(dance.title, 'Winter Reel');
      expect(dance.figureLines, [
        'A1 set',
        'A3 cast off',
        'B3: hum',
        'D1',
        'hey',
        'A1 & A2',
        'lead up',
        'B',
        'fall back',
      ]);
      expect(figures('A1\nset\nturn\n'), ['A1', 'set', 'turn']);
      // A tune's key is written as a phrase is, so a letter alone is one only
      // among the figures, and not under a label.
      final keyed = readTextDocument(
        '# Winter Reel\n\nKey:\nD\nFormation: Longways\n\nA1 set\nB\nhum\n\n'
        'Key:\nD\n\n## Second key\n\nA\n\n- hey\n**Key:**\nC\nB1:\nB\nset\n',
        danceLevel: 1,
      ).single;
      expect(keyed.figureLines, [
        'A1 set',
        'B',
        'hum',
        '— Second key —',
        'hey',
        '**Key:**',
        'B1:',
        'B',
        'set',
      ]);
      expect(keyed.notes, ['D', 'D', 'A', 'C']);
      expect(figures('- hum\n\nFigures:\nA\nset\n'), ['hum', 'A', 'set']);
      expect(keyed.labels, [
        ('Key', ''),
        ('Formation', 'Longways'),
        ('Key', ''),
      ]);
      // The control: a title that only looks a little like one.
      expect(
        [
          for (final dance in readTextDocument(
            'A3cast\n\nA1 set\n\nA Tin Kettle\n\nA1 hum\n',
          ))
            dance.title,
        ],
        ['A3cast', 'A Tin Kettle'],
      );
    });

    test('that names a phrase labels the figures under it', () {
      for (final (name, label) in [
        ('A1', 'A1'),
        ('a2.', 'A2'),
        ('**(B1)**', 'B1'),
        ('B', 'B'),
        ('B1 and B2:', 'B1 & B2'),
        ('A1、A2', 'A1 & A2'),
        ('A 1 & A 2', 'A1 & A2'),
        ('B1-B2', 'B1-B2'),
        ('Phrases A1, A2', 'A1, A2'),
        ('A1 (16)', 'A1'),
        ('B2 – 16 counts', 'B2'),
        ('B1 B2', 'B1 & B2'),
        ('B1B2 (16)', 'B1 & B2'),
        ('A B', 'A & B'),
        ('A1-2', 'A1-2'),
        ('A1+2', 'A1+2'),
        ('A1 & 2 (16)', 'A1 & 2'),
        ('A1 and 2', 'A1 & 2'),
        ('A1 - 8', 'A1'),
        ('A 4 bars', 'A'),
        ('A 2', 'A2'),
        // The whole tune, the list and a length name no phrase.
        ('AABB', null),
        ('Figures', null),
        ('(16 bars)', null),
      ]) {
        expect(figures('### $name\n- swing\n- hey\n'), [
          ?label,
          'swing',
          'hey',
        ], reason: name);
      }
      // One with words of its own is a heading, which the spreadsheet import
      // reads the label from.
      expect(figures('### B2\n- swing\n### B2 (last time)\n- hey\n'), [
        'B2',
        'swing',
        '— B2 (last time) —',
        'hey',
      ]);
      // Under the headings it is in, and only until a heading beside it.
      expect(
        figures('### A1\n#### Slowly\n- swing\n### A2\n### Part 2\n- hey\n'),
        ['— Slowly —', 'A1', 'swing', '— Part 2 —', 'hey'],
      );
      // Straight above the step, not above the lines that are no step.
      expect(
        figures(
          '### A1\n- swing\n### A2\n» All home\n┌\n│ x o\n└\n- hey\n- walk\n',
        ),
        ['A1', 'swing', '» All home', '┌', '│ x o', '└', 'A2', 'hey', 'walk'],
      );
    });

    test(
      "over the dance's notes is left out, so it isn't over the figures",
      () {
        for (final name in ['Notes', 'Teaching tips:', 'Musik', 'メモ']) {
          expect(
            figures('## $name\n- an easy one\n## Figures\n- A1 (8) swing\n'),
            ['an easy one', 'A1 (8) swing'],
            reason: name,
          );
          expect(figures('## $name\n- an easy one\n### A1\n- swing\n'), [
            'an easy one',
            'A1',
            'swing',
          ], reason: name);
        }
        expect(figures('## Notes on Part 2\n- swing\n'), [
          '— Notes on Part 2 —',
          'swing',
        ]);
      },
    );

    test('over the list or the notes is kept after a part it ends', () {
      expect(
        figures(
          '## Introduction\n- honours\n## Figures\n- lead up\n'
          '## Notes\n- an easy one\n',
        ),
        [
          '— Introduction —',
          'honours',
          '— Figures —',
          'lead up',
          '— Notes —',
          'an easy one',
        ],
      );
      expect(
        figures(
          '## Opener\n- honours\n## Figure\n- heads lead\n## Middle break\n'
          '- allemande\n## Figure\n- sides lead\n',
        ).where((line) => line.startsWith('—')),
        ['— Opener —', '— Figure —', '— Middle break —', '— Figure —'],
      );
      // Under a part that goes on, it is left out still.
      expect(
        figures(
          '## Part 1\n### Heads lead\n- swing\n## Part 2\n### Figures\n- hey\n'
          '### Notes\n- an easy one\n',
        ),
        [
          '— Part 1 —',
          '— Heads lead —',
          'swing',
          '— Part 2 —',
          'hey',
          'an easy one',
        ],
      );
      // A phrase beside its part is a phrase of it.
      expect(figures('### Part 1\n- walk\n### A2\n- swing\n'), [
        '— Part 1 —',
        'walk',
        'A2',
        'swing',
      ]);
    });

    test('over the notes is kept after the innermost part it ends', () {
      expect(
        figures(
          '## Introduction\n### First Figure\n- walk\n### Notes\n- smile\n',
        ),
        ['— Introduction —', '— First Figure —', 'walk', '— Notes —', 'smile'],
      );
    });

    test('with no figure under it is left out, its lines kept', () {
      final dance = readTextDocument(
        '# Winter Reel\n## Source\nMy notebook.\n## Figures\n- swing\n'
        '## Afterwards\nThank the band.\n',
        danceLevel: 1,
      ).single;
      expect(dance.figureLines, ['swing']);
      expect(dance.notes, ['My notebook.', 'Thank the band.']);
    });

    test('over a deeper one comes first, and one beside it replaces it', () {
      expect(figures('## Part 1\n### A1\n- swing\n'), [
        '— Part 1 —',
        'A1',
        'swing',
      ]);
      expect(
        figures('## Part 1\n### Heads lead\n- swing\n### Sides lead\n- hey'),
        ['— Part 1 —', '— Heads lead —', 'swing', '— Sides lead —', 'hey'],
      );
      expect(figures('## Part 1\n## Part 2\n- swing\n'), [
        '— Part 2 —',
        'swing',
      ]);
      expect(figures('### Part 1\n## Part 2\n- swing\n'), [
        '— Part 2 —',
        'swing',
      ]);
    });

    test('is over the comments, diagrams and dashed headings below it', () {
      expect(
        figures('## Part 1\n» All home\n- swing\n## Part 2\n— Slowly —\n- hey'),
        [
          '— Part 1 —',
          '» All home',
          'swing',
          '— Part 2 —',
          '— Slowly —',
          'hey',
        ],
      );
    });

    test('leaves a marked line above it where it was', () {
      ({List<String> figures, List<String> notes}) read(String body) {
        final dance = readTextDocument(
          '# Winter Reel\nFormation: Improper\n\n$body',
          danceLevel: 1,
        ).single;
        return (figures: dance.figureLines, notes: dance.notes);
      }

      for (final (heading, line) in [
        ('### A1', 'A1'),
        ('## Figures', null),
        ('## Notes', null),
        ('## Slower', '— Slower —'),
      ]) {
        final dance = read('- swing\n\n— Part 2 —\n\n$heading\n- hey');
        expect(dance.figures, [
          'swing',
          '— Part 2 —',
          ?line,
          'hey',
        ], reason: heading);
        expect(dance.notes, isEmpty, reason: heading);
      }
      // The heading it stood above has no figure of its own.
      for (final (next, line) in [
        ('## Part 3', '— Part 3 —'),
        ('### A1\n## A2', 'A2'),
        ('## Part 3\n## A1', 'A1'),
      ]) {
        expect(
          read('- swing\n\n— Slowly —\n### Part 2\n$next\n- hey').figures,
          ['swing', '— Slowly —', line, 'hey'],
          reason: next,
        );
      }
      // Nor has any other.
      final last = read('- swing\n\n— Slowly —\n## Afterwards\nThank them.');
      expect(last.figures, ['swing']);
      expect(last.notes, ['— Slowly —', 'Thank them.']);
      expect(read('- swing\n\n— Slowly —\n## Afterwards').notes, [
        '— Slowly —',
      ]);
      // Words under the heading show it to be a note, as with no heading there.
      for (final heading in ['', '## Variations\n']) {
        for (final (words, notes) in [
          ('Try these slowly.', ['Try these slowly.']),
          ('Tune: any reel', <String>[]),
        ]) {
          final credit = read(
            '- swing\n\n— Pat Example —\n\n$heading$words\n\n- hey',
          );
          expect(credit.notes, ['— Pat Example —', ...notes]);
          expect(credit.figures, [
            'swing',
            if (heading.isNotEmpty) '— Variations —',
            'hey',
          ]);
        }
      }
      // Above the first figure it is a credit.
      for (final heading in ['## Part 1', '### A1']) {
        final dance = read('— Pat Example —\n$heading\n- swing');
        expect(dance.notes, ['— Pat Example —'], reason: heading);
        expect(dance.figures, [
          heading == '## Part 1' ? '— Part 1 —' : 'A1',
          'swing',
        ]);
      }
    });

    test('is one in a dance above the first # heading too', () {
      final dance = readTextDocument(
        'Winter Reel\nTune: any reel\n\n### Figures\n- walk\n\n'
        '### Part 2\nSlower.\n- hey\nand home\n\n### After\nThank them.\n'
        '# The Paper Lantern\n- balance\n',
        danceLevel: 1,
      ).first;
      expect(dance.title, 'Winter Reel');
      expect(dance.figureLines, [
        'walk',
        // There, a line after the figures goes on with them, wherever it is.
        '— Part 2 —',
        'Slower.',
        'hey',
        'and home',
        '— After —',
        'Thank them.',
      ]);
      expect(dance.notes, isEmpty);
    });

    test(
      'is over a line marked as an export marks one, under a list label',
      () {
        expect(
          figures('- walk\n\n### Part 2\nFigures:\n» All home\n- swing\n'),
          ['walk', '— Part 2 —', '» All home', 'swing'],
        );
      },
    );

    test('is over a list its label opens', () {
      expect(
        figures('## Part 1\nFigures:\njoin hands\n— Slowly —\ncircle left'),
        ['— Part 1 —', 'join hands', '— Slowly —', 'circle left'],
      );
    });

    test('at the level the dances start at is a title still', () {
      expect(
        [
          for (final dance in readTextDocument(
            '# Winter Reel\n- swing\n\n# Part 2\n- hey\n',
          ))
            '${dance.title}: ${dance.figureLines.join(', ')}',
        ],
        ['Winter Reel: swing', 'Part 2: hey'],
      );
    });
  });

  group('one # dance in parts', () {
    List<String> titles(String text) => [
      for (final dance in readTextDocument(text)) dance.title,
    ];

    test('is one dance, whatever level its parts are at', () {
      for (final hashes in ['##', '###']) {
        final dance = readTextDocument(
          '# Winter Reel\n\n$hashes Part 1\n- A1 (8) swing\n'
          '\n$hashes Part 2\n- A1 (8) hey\n\n$hashes Notes\nWatch it.\n',
        ).single;
        expect(dance.title, 'Winter Reel');
        expect(dance.figureLines, [
          '— Part 1 —',
          'A1 (8) swing',
          '— Part 2 —',
          'A1 (8) hey',
        ]);
        expect(dance.notes, ['Watch it.']);
      }
      expect(
        titles(
          '# Winter Reel\n## Figures\n- A1 (8) swing\n## Second Figure\n'
          '### Slower\n- A1 (8) hey\n',
        ),
        ['Winter Reel'],
      );
    });

    test('is one dance beside others, and with deeper headings first', () {
      expect(
        titles(
          '# Winter Reel\n## Part 1\n(8) Swing\n## Part 2\n(8) Hey\n'
          '# The Paper Lantern\n(8) Balance\n',
        ),
        ['Winter Reel', 'The Paper Lantern'],
      );
      expect(
        titles(
          '# Winter Reel\n#### Slower\n(8) Swing\n## Part 1\n(8) Circle\n'
          '## Part 2\n(8) Hey\n',
        ),
        ['Winter Reel'],
      );
    });

    test('is one dance with an eighth figure', () {
      final parts = [for (var i = 1; i <= 8; i++) '## Figure $i\n(8) Swing\n'];
      expect(titles('# Winter Reel\n${parts.join()}'), ['Winter Reel']);
    });

    test('is one dance with lines of prose between its figures', () {
      // Nothing is danced under this one.
      expect(
        titles(
          '# Winter Reel\n### Part 1\n(8) Swing\n\nThank the band.\n\n'
          '### Part 2\n(8) Hey\n',
        ),
        ['Winter Reel'],
      );
      // Under a ## heading, no title after a blank line starts a dance.
      expect(
        titles(
          '# Winter Reel\n## Part 1\n(8) Swing\n\nSlower now\n(8) Circle\n'
          '## Part 2\n(8) Hey\n',
        ),
        ['Winter Reel'],
      );
      // Details after a blank line, above the figures or below them.
      expect(
        titles(
          '# Winter Reel\n\nFor three couples\nFormation: longways\n\n'
          '### Part 1\n(8) Swing\n### Part 2\n(8) Hey\n\n'
          'Tune: any reel\nSource: a friend\n',
        ),
        ['Winter Reel'],
      );
    });

    test('is not guessed where a title after a blank line starts a dance', () {
      const others = '\nThe Paper Lantern\nA1 Hey\n\nTin Kettle\nA1 Hey\n';
      for (final (file, dances) in [
        (
          '# Winter Reel\nA1 Circle\n\n### Part 2\nA1 Swing\n$others',
          ['Winter Reel', 'Part 2', 'The Paper Lantern', 'Tin Kettle'],
        ),
        (
          '# My dances\n$others### Chorus\nA2 Swing\n',
          ['The Paper Lantern', 'Tin Kettle', 'Chorus'],
        ),
        (
          '# Winter Reel\nA1 Circle\n\nTin Kettle: Revisited\nA1 Hey\n\n'
              '### Chorus\nA2 Swing\n',
          ['Winter Reel', 'Tin Kettle: Revisited', 'Chorus'],
        ),
        // Neither details nor figures of their own: the parts start again.
        (
          '# My dances\n\nThe Paper Lantern\n\n### Part 1\n- lead up\n'
              '### Part 2\n- circle\n\nTin Kettle\n\n### Part 1:\n- hey\n',
          ['The Paper Lantern', 'Part 1', 'Part 2', 'Tin Kettle', 'Part 1:'],
        ),
        // As a second introduction or a second ending of the dance does.
        for (final part in ['Introduction', 'Intro', 'Finale', 'Outro'])
          (
            '# My dances\n\nThe Paper Lantern\n\n### $part\n- lead up\n'
                '### Chorus\n- circle\n\nTin Kettle\n\n### $part.\n'
                '- hey\n### Chorus\n- circle\n',
            [
              'The Paper Lantern',
              part,
              'Chorus',
              'Tin Kettle',
              '$part.',
              'Chorus',
            ],
          ),
        // Figures only under the parts, so the second title shows it.
        (
          '# My dances\n\nThe Paper Lantern\nFormation: longways\n\n'
              '### Part 1\n- lead up\n\nTin Kettle\nFormation: becket\n\n'
              '### Chorus\n- circle\n',
          ['The Paper Lantern', 'Part 1', 'Tin Kettle', 'Chorus'],
        ),
      ]) {
        expect(titles(file), dances);
        expect(detectTextDocumentDanceLevel(file), 0);
      }
    });

    test('is one dance where only a part with no number comes again', () {
      for (final mark in ['##', '###']) {
        for (final part in [
          'Chorus',
          'Coda',
          'Ending',
          'The first progression',
        ]) {
          expect(
            titles(
              '# Winter Reel\n$mark Part 1\n- swing\n$mark $part\n- hey\n'
              '$mark Part 2\n- circle\n$mark $part\n- hey\n',
            ),
            ['Winter Reel'],
            reason: '$mark $part',
          );
        }
      }
    });

    test('is one dance by its outer parts, whatever is inside them', () {
      expect(
        titles(
          '# Winter Reel\n### Part 1\n- walk\n## Part 1\n- swing\n'
          '## Part 2\n- circle\n',
        ),
        ['Winter Reel'],
      );
      expect(
        titles(
          '# Winter Reel\n### Figure 1\n- walk\n### Figure 1\n- hey\n'
          '## Part 2\n- swing\n### Figure 1\n- circle\n',
        ),
        ['Winter Reel'],
      );
    });

    test('is not guessed where the file is too long to look for titles', () {
      // Split at its titles it has too many dances, so it is refused, not read
      // as one.
      final others = [
        for (var i = 0; i <= kMaxTextDocumentDances; i++) 'Dance $i',
      ].join('\n\n');
      final file = '# My dances\n### Part 1\n- walk\n\n$others';
      expect(detectTextDocumentDanceLevel(file), 0);
      expect(
        () => readTextDocument(file),
        throwsA(isA<TextDocumentReadException>()),
      );
    });

    test('is not guessed with no # heading over the parts', () {
      expect(titles('## Part 1\n(8) Swing\n## Part 2\n(8) Hey\n'), [
        'Part 1',
        'Part 2',
      ]);
    });

    test('is not guessed from a heading that may be a title', () {
      expect(
        titles(
          '# My dances\n## Winter Reel\n(8) Swing\n### Part 2\n(8) Hey\n'
          '## Chorus\n(8) Balance\n',
        ),
        ['Winter Reel', 'Chorus'],
      );
      expect(titles('# My dances\n## Notes\n(8) Swing\n## A1\n(8) Balance\n'), [
        'Notes',
        'A1',
      ]);
    });
  });

  group('a dance as the text export writes it', () {
    const top = 'Winter Reel\nPat Example\nType: Contra\nFormation: Improper';
    const figures =
        '\n\nFigures:\nA1  partner swing (16 beats)\nA2  circle left (8 beats)';
    const labels = [
      ('Type', 'Contra'),
      ('Formation', 'Improper'),
      ('Figures', ''),
    ];

    List<String> titles(String text, {int? danceLevel}) => [
      for (final dance in readTextDocument(text, danceLevel: danceLevel))
        dance.title,
    ];

    test('has its texts, whatever is in them', () {
      final dance = readTextDocument(
        '$top$figures\n\nCalling notes:\nWatch the ends.\nMusic: slow\n\n'
        'A1 is quick.\n- Smile\n  - and again\n\n\nA last word.\n\n'
        'Walkthrough:\nFirst circle left.\n\nA2 (8) then swing.\n\n'
        'Tunes:\nTin Kettle, Winter Jig\n\n'
        'Sources:\nA book, 12\nAnother: a web page\n',
      ).single;
      expect(dance.title, 'Winter Reel');
      expect(dance.labels, [
        ...labels,
        ('Walkthrough', 'First circle left.\n\nA2 (8) then swing.'),
        ('Tunes', 'Tin Kettle, Winter Jig'),
        ('Sources', 'A book, 12\nAnother: a web page'),
      ]);
      expect(dance.notes, [
        'Pat Example',
        'Watch the ends.',
        'Music: slow',
        '',
        'A1 is quick.',
        '- Smile',
        '  - and again',
        '',
        'A last word.',
      ]);
      expect(dance.figureLines, [
        'A1  partner swing (16 beats)',
        'A2  circle left (8 beats)',
      ]);
    });

    test('has its texts with no figures too', () {
      final dance = readTextDocument(
        '$top\n\nCalling notes:\nSmile.\n\nAnd bow.\n\nWalkthrough:\nWalk it.',
      ).single;
      expect(dance.notes, ['Pat Example', 'Smile.', '', 'And bow.']);
      expect(dance.labels.last, ('Walkthrough', 'Walk it.'));
      // A blank line under the label is none of the text's.
      expect(
        readTextDocument('$top\n\nCalling notes:\n\nSmile.').single.notes,
        ['Pat Example', 'Smile.'],
      );
      // A line in dashes may be a heading or a credit until the text starts.
      expect(
        readTextDocument(
          '$top\n— slowly —\n\nCalling notes:\nSmile.',
        ).single.notes,
        ['Pat Example', '— slowly —', 'Smile.'],
      );
      // Typed by hand, a figure may come below a text.
      for (final (more, figures) in [
        ('- Smile\nTip: bow\nThen wait.', <String>[]),
        ('Smile.\nA1 swing\nand bow', ['A1 swing', 'and bow']),
        ('Smile.\n(8) swing', ['(8) swing']),
        ('Smile.\nFigures:\nA1 swing', ['A1 swing']),
        ('Smile.\n\n- swing\n- bow', ['swing', 'bow']),
      ]) {
        final dance = readTextDocument('$top\n\nWalkthrough:\n$more').single;
        expect(dance.figureLines, figures, reason: more);
        expect(dance.notes, ['Pat Example'], reason: more);
        expect(
          dance.labels.firstWhere((label) => label.$1 == 'Walkthrough').$2,
          figures.isEmpty ? more : 'Smile.',
          reason: more,
        );
      }
    });

    for (final (what, next) in [
      ('its type', 'Pat Example\nType: Contra'),
      ('its formation in another language', 'Formatie: Improper'),
      ('its author', 'by Pat Example'),
      ('its author, with a label', 'Bow.\nAuthor: Pat Example'),
      ('its authors, with a label', 'Bow.\nAuthors: Pat Example'),
      ('its figures', 'circle left\nA1 swing'),
      ('a figure with a bracketed count', '- (8) swing'),
      ('a figure that ends with its count', 'partner swing (8 beats)'),
      ('the label of its figures', 'Figures:\nswing'),
      ('the label of its figures, below a blank line', '\nFigures:\nswing'),
      ('the same text', '\nCalling notes:\nBow.'),
      ('its formation, below a blank line', '\nFormation: Improper'),
      ('its author, below a blank line', '\nby Pat Example\n\nA1 swing'),
      ('its figures, below a blank line', '\nA1 swing'),
      ('its figures, below a name', 'Pat Example\n\nA1 swing'),
      ('its figures, below a sentence', 'Quick.\n\n(8) swing'),
      ('its figures, in a list below a blank line', 'Easy\n\n- A1 swing'),
      ('the label of its figures, below its level', 'Easy\n\nFigures:\nswing'),
    ]) {
      test('ends at the next dance, known by $what', () {
        final text =
            '$top$figures\n\nCalling notes:\nSmile.\n\nAnd bow.'
            '\n\nTin Kettle\n$next';
        expect(titles(text), ['Winter Reel', 'Tin Kettle']);
        expect(readTextDocument(text).first.notes, [
          'Pat Example',
          'Smile.',
          '',
          'And bow.',
        ]);
      });
    }

    test('goes on with a paragraph that shows none of these', () {
      for (final more in [
        'And bow\nThen smile.\nBy the end everyone is home.',
        'And bow\n\nswing (8 beats)',
        'And bow\n\nThen smile.\nA1 is quick.',
        // Lines that a dance has, below one that is no title.
        'And bow.\nBy the end everyone is home.',
        'And bow.\nA1 swing',
        'The A parts:\nA1 circle left\nA2 swing (8 beats)',
        'And bow.\n\nA1 is quick.',
        // Neither a list nor a number is a dance's alone.
        'Look out\n- for the wave\n- for the ends',
        'Look out\n\n- for the wave\n- for the ends',
        'The robins chain over and back in\n8 beats, so be ready.',
        'Look out\n» for the wave',
        'And bow.\nVariation: swing instead',
        'And bow.\nTunes:\nany reel',
        '**Tunes:**\nany reel',
      ]) {
        final text = '$top$figures\n\nCalling notes:\nSmile.\n\n$more';
        expect(titles(text), ['Winter Reel'], reason: more);
        expect(
          readTextDocument(text).single.notes.join('\n'),
          'Pat Example\nSmile.\n\n$more',
        );
      }
      expect(
        titles(
          '$top$figures\n\nCalling notes:\nSmile.\n\nAnd bow.\n\n'
          'Walkthrough:\nWalk it.',
        ),
        ['Winter Reel'],
      );
      // What is under the next heading is not this paragraph's.
      expect(
        titles(
          '$top$figures\n\nCalling notes:\nSmile.\n\nAnd bow\n'
          '# Tin Kettle\nA1 swing',
          danceLevel: 0,
        ),
        ['Winter Reel', 'Tin Kettle'],
      );
    });

    test('ends at a --- line or a heading', () {
      for (final next in ['---\nTin Kettle\nBow.', '# Tin Kettle\n- hey']) {
        final text = '$top$figures\n\nWalkthrough:\nSmile.\n\nBow.\n\n$next';
        expect(titles(text, danceLevel: 0), ['Winter Reel', 'Tin Kettle']);
        final first = readTextDocument(text, danceLevel: 0).first;
        expect(first.labels.last, ('Walkthrough', 'Smile.\n\nBow.'));
      }
      // What is under the line is not the paragraph's above it.
      expect(
        titles(
          '$top$figures\n\nWalkthrough:\nSmile.\n\nBow\n---\nA1 swing',
          danceLevel: 0,
        ),
        ['Winter Reel'],
      );
      // Above a file's first heading, where a dance goes on past a blank line.
      final [lead, _] = readTextDocument(
        '$top$figures\n\nWalkthrough:\nSmile.\n\nBow.\n---\nTin Kettle\n\n'
        '## Paper Lantern\nA1 swing',
        danceLevel: 2,
      );
      expect(lead.labels.last, ('Walkthrough', 'Smile.\n\nBow.'));
      expect(lead.figureLines.last, 'Tin Kettle');
      final noted = readTextDocument(
        '---\n$top\n\nFigures:\nA1 swing (8 beats)\n    gently\n\n'
        '## Paper Lantern\nA1 swing',
        danceLevel: 2,
      );
      expect(
        [for (final dance in noted) dance.title],
        ['Winter Reel', 'Paper Lantern'],
      );
      expect(noted.first.figureLines, ['A1 swing (8 beats)', '    gently']);
    });

    test('has tunes and sources up to a blank line', () {
      for (final label in ['Tunes', 'Sources']) {
        final [first, second] = readTextDocument(
          '$top$figures\n\n$label:\nReel A: a reel\nReel B\n\n'
          'Tin Kettle\n- hey',
        );
        expect(first.labels.last, (label, 'Reel A: a reel\nReel B'));
        expect(second.title, 'Tin Kettle');
        expect(second.figureLines, ['hey']);
        // Under a heading, where a blank line starts no dance.
        final dance = readTextDocument(
          '# Winter Reel$figures\n\n$label:\nReel A\n\nSmile.',
          danceLevel: 1,
        ).single;
        expect(dance.labels.last, (label, 'Reel A'));
        expect(dance.notes, ['Smile.']);
      }
    });

    // Neither shape: its figures have no count, or its details are not the two
    // an export starts with.
    test('is not a dance typed by hand', () {
      const dance = 'Winter Reel\n\nFigures:\nA1 swing\nB1 hey';
      for (final text in ['Calling notes', 'Walkthrough', 'Tunes', 'Sources']) {
        expect(titles('$dance\n\n$text:\nReel A\n\nTin Kettle\n\nA1 swing'), [
          'Winter Reel',
          '$text:',
          'Tin Kettle',
        ]);
      }
      for (final details in [
        'Formation: Improper\nType: Contra',
        'Type: Contra\n\nFormation: Improper',
        'Type: Contra\nSmile.\nFormation: Improper',
        'Type: Contra\n**Formation:** Improper',
        'Type: Contra\nFormation:',
        'Type:\nFormation: Improper',
      ]) {
        final dance = readTextDocument(
          'Winter Reel\n$details\n\nWalkthrough:\nWalk it.',
        ).single;
        expect(dance.labels.last, ('Walkthrough', ''), reason: details);
        expect(dance.notes.last, 'Walk it.');
      }
      // Under a heading.
      final [first, second] = readTextDocument(
        '## Winter Reel\nType: Contra\nFormation: Improper\n\n**Figures:**\n'
        '- A1 swing\n- B1 hey\n\nWalkthrough:\nWalk it.\n\n'
        '**Tempo:** 112\n\n**Author:** Pat Example\n\n## Tin Kettle\nA1 hey',
      );
      expect(first.labels, [
        ('Type', 'Contra'),
        ('Formation', 'Improper'),
        ('Figures', ''),
        ('Walkthrough', ''),
        ('Tempo', '112'),
        ('Authors', 'Pat Example'),
      ]);
      expect(second.title, 'Tin Kettle');
      expect(
        titles(
          '## Winter Reel\nType: Contra\nFormation: Improper\nA1 swing\n\n'
          'Tunes:\nReel A',
          danceLevel: 0,
        ),
        ['Winter Reel', 'Tunes:'],
      );
      // A comment alone is no figure of an export.
      expect(titles('Winter Reel\n\nFigures:\n» All home\n\nTunes:\nReel A'), [
        'Winter Reel',
        'Tunes:',
      ]);
    });

    test('has its texts under a heading', () {
      final [first, second] = readTextDocument(
        '# Winter Reel\n\nType: Contra$figures\n\n'
        'Calling notes:\nSmile.\n\nType: a slow one.\n\n'
        'Walkthrough:\nWalk it.\n\n## History\nAn old one.\n\n'
        '# Tin Kettle\nA1 swing',
        danceLevel: 1,
      );
      expect(first.notes, ['Smile.', '', 'Type: a slow one.', 'An old one.']);
      expect(first.labels, [
        ('Type', 'Contra'),
        ('Figures', ''),
        ('Walkthrough', 'Walk it.'),
      ]);
      expect(second.title, 'Tin Kettle');
    });

    test('has a detail for each part of the line about its music', () {
      final dance = readTextDocument(
        'Winter Reel\nMeter: 9/8 · Counted in 3 · Key: G · Tempo: 110 BPM\n'
        'Barnes: BI p. 63\nHook: Slow · and low\n\nA1 swing',
      ).single;
      expect(dance.labels, [
        ('Meter', '9/8'),
        ('Beats per bar', '3'),
        ('Key', 'G'),
        ('Tempo', '110 BPM'),
        ('Barnes', 'BI p. 63'),
        ('Hook', 'Slow · and low'),
      ]);
      expect(dance.notes, isEmpty);
      // A value may have the mark between two parts.
      expect(
        readTextDocument(
          'Winter Reel\nMeter: 6/8 · Key: G · D · Tempo: 110 BPM\n\nA1 swing',
        ).single.labels,
        [('Meter', '6/8'), ('Key', 'G · D'), ('Tempo', '110 BPM')],
      );
      // An export writes the beats alone when there is nothing else.
      final bare = readTextDocument('$top\nCounted in 2').single;
      expect(bare.labels.last, ('Beats per bar', '2'));
      expect(bare.notes, ['Pat Example']);
      // Typed by hand.
      final other = readTextDocument(
        'Winter Reel\nMusic: any reel · Key: G\nTempo: slow · then fast\n'
        'Warm up · Key: G · Tempo: 110\nCounted in 4\nCounted in 4 · slowly',
      ).single;
      expect(other.labels, [
        ('Music', 'any reel · Key: G'),
        ('Tempo', 'slow · then fast'),
      ]);
      expect(other.notes, [
        'Warm up · Key: G · Tempo: 110',
        'Counted in 4',
        'Counted in 4 · slowly',
      ]);
      // A figure's words are not looked at.
      expect(
        readTextDocument(
          'Winter Reel\nA1 swing\nfall back · Key: G',
        ).single.figureLines,
        ['A1 swing', 'fall back · Key: G'],
      );
    });

    test('another label alone after the figures starts a dance, as before', () {
      expect(titles('$top$figures\n\nNotes:\nSmile.'), [
        'Winter Reel',
        'Notes:',
      ]);
    });

    test('has a text only below a blank line', () {
      // Straight under a figure, the label is a wrapped line of the figures.
      final dance = readTextDocument(
        'Winter Reel\nA1 swing\nWalkthrough:\nand hey',
      ).single;
      expect(dance.figureLines, ['A1 swing', 'Walkthrough:', 'and hey']);
      expect(dance.labels, isEmpty);
    });

    List<String> listed(String lines, {String label = 'Figures:'}) =>
        readTextDocument('Winter Reel\n$label\n$lines').single.figureLines;

    test("keeps a step's note indented under it", () {
      const lines =
          'A1  partner swing (16 beats)\n'
          '    End facing down\n'
          '    » and wait\n'
          '    - then smile\n'
          '» All home\n'
          'A2  circle left (4½ bars, not counted) ¶\n'
          '    once';
      expect(listed(lines), lines.split('\n'));
      // The whole list may be indented.
      expect(listed('  swing (8 beats)\n      gently\n  hey (8 beats)'), [
        'swing (8 beats)',
        '    gently',
        'hey (8 beats)',
      ]);
      // A line with a count of its own is a figure.
      expect(listed('A1 swing (8 beats)\n    circle left (4 beats)'), [
        'A1 swing (8 beats)',
        'circle left (4 beats)',
      ]);
    });

    test('takes no indented line of a list typed by hand for a note', () {
      for (final lines in [
        // One step with no count.
        'A1 swing (8 beats)\n    gently\nA2 hey',
        // A phrase with its figures below it, or a count with no words.
        'A1 (16 beats)\n    balance and swing',
        'A1 swing (8 beats)\n    gently\n(8 beats)',
        // An indented line below a comment.
        'A1 swing (8 beats)\n    gently\n» All home\n    and bow',
        // List markers.
        'A1 swing\n    gently',
      ]) {
        expect(listed(lines), [
          for (final line in lines.split('\n')) line.trim(),
        ], reason: lines);
      }
      expect(
        listed('- A1 (16 beats)\n  - balance and swing\n  - circle left'),
        ['A1 (16 beats)', 'balance and swing', 'circle left'],
      );
      expect(listed('- A1 swing (8 beats)\n  - gently'), [
        'A1 swing (8 beats)',
        'gently',
      ]);
      // Under another label, in bold, or with none.
      for (final label in ['Steps:', '**Figures:**', 'Smile.']) {
        expect(listed('A1 swing (8 beats)\n   gently', label: label), [
          'A1 swing (8 beats)',
          'gently',
        ], reason: label);
      }
      // Not straight under the figure.
      expect(listed('A1 swing (8 beats)\n\n    - and bow'), [
        'A1 swing (8 beats)',
        'and bow',
      ]);
    });

    test('has figures with no phrase label, by a count at their end', () {
      const lines = 'partner swing (8 beats)\nstar left (8 beats, not counted)';
      expect(listed(lines), lines.split('\n'));
      expect(listed('— Part 1 —\n» Slowly\n$lines'), [
        '— Part 1 —',
        '» Slowly',
        ...lines.split('\n'),
      ]);
      // One without, typed by hand.
      for (final list in [
        '$lines\nand bow',
        '  swing (8 beats)\n  and bow',
        'circle left (3 places)',
        'swing (16)',
        'star (from 2 counties)',
        'circle left (2 counties)',
      ]) {
        expect(listed(list), isEmpty, reason: list);
      }
      expect(listed(lines, label: 'Directions:'), isEmpty);
      expect(listed(''), isEmpty);
      // The name of the list twice starts no list past a blank line.
      expect(
        readTextDocument(
          '# Winter Reel\nFigures:\nFigures:\n\nswing (8 beats)',
          danceLevel: 1,
        ).single.notes,
        ['swing (8 beats)'],
      );
      // One is enough in a dance that starts as an export does.
      final text =
          '$top\n\nFigures:\ncast off\nand turn (8 beats)\n    slowly\n'
          '» All home (8 beats)\n    and bow';
      expect(readTextDocument(text).single.figureLines, [
        'cast off',
        'and turn (8 beats)',
        '    slowly',
        // Not below a step.
        '» All home (8 beats)',
        'and bow',
      ]);
      expect(
        readTextDocument(
          '$top\n\nFigures:\nA1 swing (16 beats)\nA2 (16 beats)\n'
          '  - circle left\n  - hey',
        ).single.figureLines,
        ['A1 swing (16 beats)', 'A2 (16 beats)', 'circle left', 'hey'],
      );
      // The words of a free-form square's figure may start like a list item.
      expect(
        readTextDocument(
          '$top\n\nFigures:\nswing (8 beats)\n- sides star (8 beats)\n    softly',
        ).single.figureLines,
        ['swing (8 beats)', 'sides star (8 beats)', '    softly'],
      );
      expect(
        readTextDocument('$top\n\nFigures:\ncast off').single.figureLines,
        isEmpty,
      );
    });
  });

  group('a line marked as an export marks one (ADR-014)', () {
    ({List<(String, String)> labels, List<String> notes, List<String> figures})
    only(String text, {int? danceLevel}) {
      final dance = readTextDocument(text, danceLevel: danceLevel).single;
      return (
        labels: dance.labels,
        notes: dance.notes,
        figures: dance.figureLines,
      );
    }

    for (final title in ['Winter Reel', '# Winter Reel']) {
      test('is a credit above the details of "$title"', () {
        final dance = only(
          '$title\n— Pat Example —\nFormation: Improper\n\nA1 swing\nA2 hey',
        );
        expect(dance.labels, [('Formation', 'Improper')]);
        expect(dance.notes, ['— Pat Example —']);
        expect(dance.figures, ['A1 swing', 'A2 hey']);
      });
    }

    test('is a credit when nothing but notes is under it', () {
      final dance = only(
        '# Winter Reel\nA1 swing\n\nEnd facing down.\n— Pat Example —',
      );
      expect(dance.notes, ['End facing down.', '— Pat Example —']);
      expect(dance.figures, ['A1 swing']);
    });

    test('is a heading above a figure, and in a run of figures', () {
      final dance = only(
        '# Winter Reel\nFormation: Improper\n\n— Part 1 —\n'
        'A1 swing\n— Part 2 —\nand again',
        danceLevel: 1,
      );
      expect(dance.notes, isEmpty);
      expect(dance.figures, [
        '— Part 1 —',
        'A1 swing',
        '— Part 2 —',
        'and again',
      ]);
    });

    test('is a heading with a blank line on either side, by its figures', () {
      final dance = only(
        '# Winter Reel\nA1 swing\n\n— Part 2 —\n\nA1 hey\n\nSmile.',
        danceLevel: 1,
      );
      expect(dance.figures, ['A1 swing', '— Part 2 —', 'A1 hey']);
      expect(dance.notes, ['Smile.']);
    });

    test('after a blank line under the figures keeps all of its words', () {
      for (final added in [
        ['— Part 2 —', '│ slower'],
        ['» Music: slow', '│ to the end'],
      ]) {
        final dance = only(
          '# Winter Reel\nA1 swing\n\n${added.join('\n')}',
          danceLevel: 1,
        );
        expect(dance.figures, ['A1 swing', ...added]);
        expect(dance.labels, isEmpty);
        expect(dance.notes, isEmpty);
      }
    });

    test('is a heading with more of its words under it', () {
      final dance = only(
        '# Winter Reel\nFormation: Improper\n— Part 1 —\n│ first time\nA1 swing',
      );
      expect(dance.figures, ['— Part 1 —', '│ first time', 'A1 swing']);
    });

    test('is a note above the figures of a dance above the first heading', () {
      const rest = '\n\n# Spring Reel\nA1 swing\n\n# Summer Reel\nA1 hey';
      for (final line in ['— Pat Example —', '» An easy one']) {
        final dance = readTextDocument(
          'Winter Reel\n$line\n\nA1 swing\n\nand again$rest',
        ).first;
        expect(dance.title, 'Winter Reel');
        expect(dance.notes, [line]);
        // Above the first heading, a blank line ends no run of figures.
        expect(dance.figureLines, ['A1 swing', 'and again']);
        // The control: straight above the first.
        expect(
          readTextDocument(
            'Winter Reel\n$line\nA1 swing$rest',
          ).first.figureLines,
          [line, 'A1 swing'],
        );
      }
    });

    test('is a note above a heading of a dance above the first #', () {
      const rest = '\n\n# Spring Reel\nA1 swing\n\n# Summer Reel\nA1 hey';
      for (final line in ['— Pat Example —', '» An easy one']) {
        for (final heading in ['## Figures', '### A1', '## Part 1']) {
          final dance = readTextDocument(
            'Winter Reel\n$line\n\n$heading\n- walk\n- hey$rest',
          ).first;
          expect(dance.notes, [line], reason: heading);
          expect(dance.figureLines, [
            if (heading == '## Part 1') '— Part 1 —',
            if (heading == '### A1') 'A1',
            'walk',
            'hey',
          ]);
        }
      }
    });

    test('above the first # is over a line straight under the details', () {
      final dance = readTextDocument(
        'Winter Reel\n## Part 1\nFormation: longways\n— Slowly —\n- hey\n\n'
        '# Spring Reel\nA1 swing\n\n# Summer Reel\nA1 hey',
      ).first;
      expect(dance.notes, isEmpty);
      expect(dance.figureLines, ['— Part 1 —', '— Slowly —', 'hey']);
    });

    test('a list above the first # ends at a heading', () {
      final dance = readTextDocument(
        'Winter Reel\nFigures:\nby Pat Example\n## Afterwards\nThank them.\n'
        '- hey\n\n# Spring Reel\nA1 swing\n\n# Summer Reel\nA1 hey',
      ).first;
      // Still one of the details at the top.
      expect(dance.labels, [('Figures', ''), ('Authors', 'Pat Example')]);
      expect(dance.notes, ['Thank them.']);
      expect(dance.figureLines, ['— Afterwards —', 'hey']);
    });

    test('a name under a heading above the first # makes no dance', () {
      const about = 'My dance notes\n\n## About\nby Pat Example';
      final dance = readTextDocument(
        '$about\n\n# The Paper Lantern\n- balance\n',
        danceLevel: 1,
      ).single;
      expect(dance.title, 'The Paper Lantern');
      expect(dance.notes, ['My dance notes', '## About', 'by Pat Example']);
      expect(dance.labels, isEmpty);
    });

    test('in dashes goes with the line straight under it', () {
      expect(
        only(
          '# Winter Reel\nA1 swing\n\n— Part 2 —\ncircle left\nA2 hey',
          danceLevel: 1,
        ).figures,
        ['A1 swing', '— Part 2 —', 'circle left', 'A2 hey'],
      );
    });

    test('is a note above the first figure, unless straight above it', () {
      for (final line in ['— Pat Example —', '» An easy one', '┌ Our hall']) {
        for (final (between, labels, notes) in [
          ('\n', const <(String, String)>[], const <String>[]),
          ('## Figures\n', const <(String, String)>[], const <String>[]),
          (
            'Formation: Improper\nby Pat Example\n',
            const [('Formation', 'Improper')],
            // As in any file, a `by` line below a note is a note.
            const ['by Pat Example'],
          ),
          ('Smile.\n', const <(String, String)>[], const ['Smile.']),
        ]) {
          final reason = '"$line" then "$between"';
          final dance = only(
            '# Winter Reel\n$line\n${between}A1 swing\nA2 hey',
            danceLevel: 1,
          );
          expect(dance.notes, [line, ...notes], reason: reason);
          expect(dance.labels, labels, reason: reason);
          expect(dance.figures, ['A1 swing', 'A2 hey'], reason: reason);
        }
        // The control: straight above it.
        expect(only('# Winter Reel\n$line\nA1 swing', danceLevel: 1).figures, [
          line,
          'A1 swing',
        ]);
      }
    });

    test(
      'in dashes twice above the first figure is a credit and a heading',
      () {
        final dance = only(
          '# Winter Reel\n— Pat Example —\n— Part 1 —\n» Slowly\nA1 swing',
          danceLevel: 1,
        );
        expect(dance.notes, ['— Pat Example —']);
        expect(dance.figures, ['— Part 1 —', '» Slowly', 'A1 swing']);
      },
    );

    test('a whole diagram above the first figure stays together', () {
      const drawing = ['┌ Facing down', '│  x o', '└', '    » as before'];
      final dance = only(
        '# Winter Reel\n${drawing.join('\n')}\nA1 swing',
        danceLevel: 1,
      );
      expect(dance.figures, [...drawing, 'A1 swing']);
      expect(
        only(
          '# Winter Reel\n${drawing.join('\n')}\nSmile.\n- swing',
          danceLevel: 1,
        ).notes,
        [...drawing, 'Smile.'],
      );
    });

    test('is with the figures under any name for their list', () {
      final dance = only(
        '# Winter Reel\nInstructions:\nall join hands\n1 & 3 lead right\n'
        '- swing\n2. star left\n— Opener —\n'
        'circle left: once\n\nMusic: slow',
        danceLevel: 1,
      );
      expect(dance.figures, [
        'all join hands',
        '1 & 3 lead right',
        // Without its list marker, as any figure line.
        'swing',
        'star left',
        '— Opener —',
        'circle left: once',
      ]);
      expect(dance.labels, [('Instructions', ''), ('Music', 'slow')]);
    });

    test('below a blank line under the list leaves the list as it was', () {
      final dance = only(
        '# Winter Reel\nFigures:\nWait 8.\n\n— Part 1 —\nA1 swing',
        danceLevel: 1,
      );
      expect(dance.notes, ['Wait 8.']);
      expect(dance.figures, ['— Part 1 —', 'A1 swing']);
    });

    test('leaves a list with none of them as it was', () {
      // Without a mark or a phrase label, nothing shows them to be figures.
      final dance = only(
        '# Winter Reel\nFigures:\nall join hands\nMusic: slow\n\n'
        'Notes:\nSmile.',
        danceLevel: 1,
      );
      expect(dance.figures, isEmpty);
      expect(dance.notes, ['all join hands', 'Smile.']);
      expect(dance.labels, [('Figures', ''), ('Music', 'slow'), ('Notes', '')]);
      final labelled = only(
        '# Winter Reel\nFigures:\nWait 8.\nA1 swing\nand again',
        danceLevel: 1,
      );
      expect(labelled.notes, ['Wait 8.']);
      expect(labelled.figures, ['A1 swing', 'and again']);
    });

    test('is a note under any other label with no value', () {
      final dance = only(
        '# Winter Reel\nNotes:\n— Slow tempo —\nKeep it smooth.\n'
        'Tell them to listen.\n\nA1 swing',
        danceLevel: 1,
      );
      expect(dance.notes, [
        '— Slow tempo —',
        'Keep it smooth.',
        'Tell them to listen.',
      ]);
      expect(dance.figures, ['A1 swing']);
    });

    test('in a dance above the first heading, a blank line ends the list', () {
      final dances = readTextDocument(
        'Winter Reel\nFigures:\ncircle left\n\n» All home\n'
        'Music: slow\n\n# Spring Reel\nA1 swing\n\n# Summer Reel\nA1 hey',
      );
      expect(dances.first.title, 'Winter Reel');
      expect(dances.first.figureLines, isEmpty);
      expect(dances.first.notes, ['circle left', '» All home']);
      expect(dances.first.labels, [('Figures', ''), ('Music', 'slow')]);
    });

    test('under a # title does not make a section a dance', () {
      for (final line in ['» an easy set', '┌ our hall']) {
        final dances = readTextDocument(
          // One section alone has a figure, so a figure or a detail under the
          // title would make the file one dance.
          '# Reels\n$line\n\n## Winter Reel\nTo come.\n\n'
          '## Spring Reel\nA1 hey',
        );
        expect(
          [for (final dance in dances) dance.title],
          ['Winter Reel', 'Spring Reel'],
        );
        expect(dances.first.notes, [line, 'To come.']);
      }
    });

    test('is a heading under a label with no value, whatever is next', () {
      // As this app exports a square whose figures have no phrase labels.
      final dance = only(
        'Winter Reel\nFormation: Square\n\nFigures:\n— Opener —\n'
        'partner swing (8 beats)',
      );
      expect(dance.figures, ['— Opener —', 'partner swing (8 beats)']);
    });

    for (final (kind, figures) in [
      ('bulleted', '- swing\n- hey'),
      ('labelled', 'A1 swing\nA2 hey'),
    ]) {
      test('under a file\'s title leaves its $kind dances as they were', () {
        String file(String subtitle) =>
            '# Winter dances\n$subtitle\n## Dance one\n$figures\n'
            '## Dance two\n$figures';
        final dances = readTextDocument(file('— for the January ball —'));
        expect(
          [for (final dance in dances) dance.title],
          ['Dance one', 'Dance two'],
        );
        expect(dances.first.notes, ['— for the January ball —']);
        // The control: a subtitle with no dashes.
        expect(
          [for (final d in readTextDocument(file('for the ball'))) d.title],
          ['Dance one', 'Dance two'],
        );
      });
    }
  });

  group('guessing where dances start', () {
    List<String> titles(String text) => [
      for (final d in readTextDocument(text)) d.title,
    ];

    test('## dances that start with a detail, under a # file title with '
        'details, are the dances', () {
      final dances = readTextDocument(
        '# My dances\nAuthor: Jane Smith\nUpdated: 2026-01-05\n\n'
        '## Chorus Jig\nFormation: Proper\n- Actives down the outside\n'
        '- Down the center\n\n'
        '## Petronella\nFormation: Proper\n- Balance and spin right\n',
      );
      expect([for (final d in dances) d.title], ['Chorus Jig', 'Petronella']);
      expect(dances.last.figureLines, ['Balance and spin right']);
    });

    test('# sections with a note under one, over ## dances with figures, '
        'are left out', () {
      expect(
        titles(
          '# Contras\nNote: all improper unless marked\n\n'
          '## Chorus Jig\n(8) Swing\n\n## Petronella\n(8) Balance\n\n'
          '# Squares\n\n## Grand Square\n(16) Grand square\n',
        ),
        ['Chorus Jig', 'Petronella', 'Grand Square'],
      );
    });

    test('a one-dance file headed # keeps its later paragraphs as notes', () {
      final dance = readTextDocument(
        "# Rory's Reel\n\nby Pat Example\nFormation: Improper\n\n"
        '- A1 (8) Neighbor balance & swing\n- A2 (16) Partner swing\n\n'
        'Watch the chain at the top.\n\nGood for beginners.\n',
      ).single;
      expect(dance.title, "Rory's Reel");
      expect(dance.notes, [
        'Watch the chain at the top.',
        'Good for beginners.',
      ]);
    });

    test('### headings without blank lines each start a dance', () {
      expect(
        titles('### Chorus Jig\n(8) Swing\n### Petronella\n(8) Balance\n'),
        ['Chorus Jig', 'Petronella'],
      );
    });

    test('a --- line between dances reads as a blank line', () {
      expect(titles('Chorus Jig\n(8) Swing\n---\nPetronella\n(8) Balance\n'), [
        'Chorus Jig',
        'Petronella',
      ]);
    });

    test('the guess is reported', () {
      expect(detectTextDocumentDanceLevel('Chorus Jig\n(8) Swing\n'), 0);
      expect(
        detectTextDocumentDanceLevel('# A\n(8) Swing\n\n# B\n(8) Balance\n'),
        1,
      );
      expect(detectTextDocumentDanceLevel('# Mine\n\n## A\n(8) Swing\n'), 2);
    });
    test('a list of titles under a # heading with a detail stays a list of '
        'dances', () {
      expect(
        titles(
          "# My dances\nby Me\n\nPetronella\n\nHull's Victory\n\n"
          'Chorus Jig\n',
        ),
        ['My dances', 'Petronella', "Hull's Victory", 'Chorus Jig'],
      );
    });

    test('a phrase-labelled figure under ## parts is not a detail', () {
      final dance = readTextDocument(
        "# Rory's Reel\nFormation: Improper\n\n## Figures\n"
        'A1: Neighbor balance and swing\nA2: Long lines\n\n'
        '## Notes\nCredit: Pat\nTeach slowly\n',
      ).single;
      expect(dance.title, "Rory's Reel");
      expect(dance.labels.first, ('Formation', 'Improper'));
    });

    test('text under a # section that is left out is kept in the next '
        "dance's notes", () {
      final dances = readTextDocument(
        '# Contras\nNote: all improper unless marked\n\n'
        '## Chorus Jig\n(8) Swing\n\n## Petronella\n(8) Balance\n\n'
        '# Squares\n\n## Grand Square\n(16) Grand square\n',
      );
      expect(dances.first.title, 'Chorus Jig');
      expect(dances.first.notes, ['Note: all improper unless marked']);
    });
  });

  group('choosing where dances start', () {
    const parts =
        "# Rory's Reel\n\n## Figures\n(8) Swing\n\n## Variations\n(8) Gypsy\n";

    test('the heading levels a file uses are offered', () {
      expect(textDocumentHeadingLevels(parts), [1, 2]);
      expect(textDocumentHeadingLevels('Chorus Jig\n(8) Swing\n'), isEmpty);
    });

    test('# headings chosen: a dance the guess split into parts is one', () {
      expect(
        [for (final d in readTextDocument(parts)) d.title],
        ['Figures', 'Variations'],
      );
      final dance = readTextDocument(parts, danceLevel: 1).single;
      expect(dance.title, "Rory's Reel");
      expect(dance.figureLines, ['(8) Swing', '— Variations —', '(8) Gypsy']);
    });

    test('## headings chosen: # sections are left out', () {
      final dances = readTextDocument(
        '# Contras\nNote: favourites\n\n## Chorus Jig\n(8) Swing\n\n'
        '## Petronella\n(8) Balance\n',
        danceLevel: 2,
      );
      expect([for (final d in dances) d.title], ['Chorus Jig', 'Petronella']);
    });

    test('### headings chosen: shallower headings without figures are left '
        'out, and #### parts stay with their dance', () {
      final dances = readTextDocument(
        '# Book\n\n## Contras\n\n### Chorus Jig\n#### Figures\n(8) Swing\n\n'
        '### Petronella\n(8) Balance\n',
        danceLevel: 3,
      );
      expect([for (final d in dances) d.title], ['Chorus Jig', 'Petronella']);
      expect(dances.first.figureLines, ['(8) Swing']);
    });

    test('blank lines chosen: every heading and paragraph title starts a '
        'dance', () {
      final dances = readTextDocument(
        '## Chorus Jig\n(8) Swing\n\nPetronella\n(8) Balance\n',
        danceLevel: 0,
      );
      expect([for (final d in dances) d.title], ['Chorus Jig', 'Petronella']);
    });

    test('a level outside 0 to 6 is refused', () {
      expect(() => readTextDocument('A', danceLevel: 7), throwsArgumentError);
      expect(() => readTextDocument('A', danceLevel: -1), throwsArgumentError);
    });
  });

  group('caps', () {
    test('lines held above nested headings with no figure stay in order', () {
      final dance = readTextDocument(
        '# One\n- walk\n\n— x —\n\n### P\n\n— y —\n\n#### Q\n\n— z —\n\n'
        '### R\n- hey\n',
        danceLevel: 1,
      ).single;
      expect(dance.notes, isEmpty);
      expect(dance.figureLines, [
        'walk',
        '— x —',
        '— y —',
        '— z —',
        '— R —',
        'hey',
      ]);
    });

    // This pins the output, not the time, as the next test does: the lines held
    // above a heading were once copied at every heading after it (over a minute
    // for twice as many), and are now handed on.
    test('many lines held above many headings all stay, in order', () {
      const count = 20000;
      final held = [for (var i = 0; i < count; i++) '— Line $i —'];
      final headings = [
        for (var i = 0; i < count; i++) '${'#' * (3 + i % 3)} P$i',
      ];
      final dance = readTextDocument(
        '# One\n- walk\n\n${held.join('\n')}\n${headings.join('\n')}\n- hey',
        danceLevel: 1,
      ).single;
      expect(dance.notes, isEmpty);
      expect(dance.figureLines.first, 'walk');
      expect(dance.figureLines.sublist(1, count + 1), held);
      expect(dance.figureLines.last, 'hey');
    });

    // Every paragraph is folded into the one dance, in order, near the dance
    // cap. This pins the output, not the time: the fold was once a `removeAt`
    // per paragraph, quadratic in their number (about two seconds for this
    // file), and its one-pass replacement must read the file the same way.
    test('prose under a single # dance folds in whole, near the cap', () {
      // Each paragraph is a block until it is folded, and so counts towards
      // the cap; the two dances take the rest.
      final count = kMaxTextDocumentDances - 2;
      final paragraphs = [for (var i = 0; i < count; i++) 'Prose $i here.'];
      final dances = readTextDocument(
        '# One\nFormation: x\n\n${paragraphs.join('\n\n')}\n\n'
        'Two\n- A1 swing',
      );
      expect(dances.map((d) => d.title), ['One', 'Two']);
      expect(dances.first.labels, [('Formation', 'x')]);
      expect(dances.first.notes, paragraphs);
      expect(dances.last.notes, isEmpty);
      expect(dances.last.figureLines, ['A1 swing']);
    });

    test('too many dances is refused', () {
      final atCap = List.generate(
        kMaxTextDocumentDances,
        (i) => '## D$i',
      ).join('\n');
      expect(readTextDocument(atCap), hasLength(kMaxTextDocumentDances));
      expect(
        () => readTextDocument('$atCap\n## One more'),
        throwsA(
          isA<TextDocumentReadException>().having(
            (e) => e.reason,
            'reason',
            TextDocumentReadFailure.tooManyDances,
          ),
        ),
      );
    });

    test('a line over the cap is refused', () {
      final atCap = 'x' * kMaxTextDocumentLineChars;
      expect(readTextDocument('T\n$atCap'), hasLength(1));
      expect(
        () => readTextDocument('T\n${atCap}x'),
        throwsA(
          isA<TextDocumentReadException>().having(
            (e) => e.reason,
            'reason',
            TextDocumentReadFailure.lineTooLong,
          ),
        ),
      );
    });

    test('a file at the dance cap is a spreadsheet the reader accepts', () {
      final atCap = List.generate(
        kMaxTextDocumentDances,
        (i) => '## D$i',
      ).join('\n');
      expect(readCsv(textDocumentToCsv(readTextDocument(atCap))), isNotEmpty);
    });

    test('a dance before the first heading counts toward the cap', () {
      final text =
          'Pre\nFormation: X\n${List.generate(kMaxTextDocumentDances, (i) => '## D$i').join('\n')}';
      expect(
        () => readTextDocument(text),
        throwsA(
          isA<TextDocumentReadException>().having(
            (e) => e.reason,
            'reason',
            TextDocumentReadFailure.tooManyDances,
          ),
        ),
      );
    });

    test('a # title left out does not count toward the cap', () {
      final text =
          '# Title\n${List.generate(kMaxTextDocumentDances, (i) => '## D$i').join('\n')}';
      expect(readTextDocument(text), hasLength(kMaxTextDocumentDances));
    });

    test('a cell the formula guard lengthens past the cap is refused', () {
      final atCap = '-${'x' * (kMaxTextDocumentLineChars - 1)}';
      expect(
        () => textDocumentToCsv([
          TextDocumentDance(
            title: 'T',
            labels: const [],
            notes: [atCap],
            figureLines: const [],
          ),
        ]),
        throwsA(
          isA<TextDocumentReadException>().having(
            (e) => e.reason,
            'reason',
            TextDocumentReadFailure.danceTooLong,
          ),
        ),
      );
    });

    test('a dance whose figures come to more than a cell holds is refused', () {
      final line = '(8) ${'x' * 1000}';
      final lines = List.filled(
        kMaxTextDocumentLineChars ~/ line.length + 1,
        line,
      );
      final dances = readTextDocument('T\n${lines.join('\n')}');
      expect(
        () => textDocumentToCsv(dances),
        throwsA(
          isA<TextDocumentReadException>().having(
            (e) => e.reason,
            'reason',
            TextDocumentReadFailure.danceTooLong,
          ),
        ),
      );
    });

    test('too many different labels is refused', () {
      String doc(int n) =>
          'T\n${List.generate(n, (i) => 'Label$i: v').join('\n')}';
      expect(
        textDocumentToCsv(readTextDocument(doc(kMaxTextDocumentLabels))),
        isNotEmpty,
      );
      expect(
        () => textDocumentToCsv(
          readTextDocument(doc(kMaxTextDocumentLabels + 1)),
        ),
        throwsA(
          isA<TextDocumentReadException>().having(
            (e) => e.reason,
            'reason',
            TextDocumentReadFailure.tooManyLabels,
          ),
        ),
      );
    });

    test('bytes that are not UTF-8 are refused', () {
      expect(
        () => decodeTextDocumentBytes([0x63, 0x61, 0x66, 0xE9]),
        throwsA(
          isA<TextDocumentReadException>().having(
            (e) => e.reason,
            'reason',
            TextDocumentReadFailure.notUtf8,
          ),
        ),
      );
    });
  });

  group('planning through the spreadsheet import', () {
    late CompendiumDatabase db;
    late DanceRepository dances;
    late ImportPipeline pipeline;
    late CsvImporter importer;
    String Function() ids() {
      var n = 0;
      return () => 'id-${n++}';
    }

    setUp(() {
      db = openTestDatabase();
      dances = DanceRepository(db, contraTaxonomy);
      pipeline = ImportPipeline(dances, ChoreographerRepository(db));
      importer = CsvImporter(
        pipeline,
        TagRepository(db),
        CustomFieldDefRepository(db),
      );
    });
    tearDown(() => db.close());

    /// The file as a spreadsheet, its columns mapped as the map-columns step
    /// starts them, with `Formation` and `Author` matched by name.
    (String, CsvImportMapping) mapped(String text) {
      final csv = textDocumentToCsv(readTextDocument(text));
      final header = readCsv(csv).first;
      final auto = [
        for (final name in header)
          switch (name) {
            'Formation' => const CsvColumnMapping(CsvColumnTarget.formation),
            'Authors' => const CsvColumnMapping(CsvColumnTarget.authors),
            _ => CsvColumnMapping.ignore,
          },
      ];
      return (
        csv,
        CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: textDocumentDefaultColumns(header, auto),
          vocabulary: const CsvValueVocabulary(
            formations: {
              'becket': FormationShape.becketCw,
              'improper': FormationShape.dupleImproper,
            },
          ),
        ),
      );
    }

    Future<ImportBatchResult> plan(String text) {
      final (csv, mapping) = mapped(text);
      return pipeline.plan(
        CsvAdapter(),
        ImportRequest(
          payload: csv,
          options: {CsvAdapter.mappingOption: mapping},
        ),
      );
    }

    test('the Markdown fixture plans three dances', () async {
      final batch = await plan(fixture('three_dances.md'));
      expect(batch.errors, isEmpty);
      expect(batch.records, hasLength(3));
    });

    test("a dance's one line reads the same under a heading", () async {
      Future<List<Figure>> figures(String heading, String line) async {
        final batch = await plan('# Winter Reel\n$heading$line\n');
        final dance = batch.records.single.draft.dance;
        return (dance.figuresSource as DecodedFigures).figures;
      }

      const list = '- Neighbor swing; long lines; mystery spiral';
      final alone = await figures('', list);
      expect(
        [for (final f in alone) f.move],
        ['swing', 'long_lines', 'custom'],
      );
      final [heading, ...under] = await figures('### Part 1\n', list);
      expect(heading, figureLineOf(FigureLineKind.heading, text: 'Part 1'));
      expect(under, alone);
      // Its parts stay above the line that follows them.
      expect(await figures('### Part 1\n', '$list\n» All home'), [
        heading,
        ...alone,
        figureLineOf(FigureLineKind.comment, text: 'All home'),
      ]);
      // Nor does it matter that the line would read whole: each part has its
      // count.
      for (final line in [
        '- balance (4); swing (12)',
        '- (4) neighbor balance; (12) neighbor swing; face down',
        '- (8) long lines; (8) circle left 3 places; face partner',
      ]) {
        final alone = await figures('', line);
        expect(alone.fold(0, (sum, f) => sum + f.beats), 16, reason: line);
        final under = await figures('### Part 1\n', line);
        expect(under.skip(1), alone, reason: line);
      }
      // One the export wrote is a step of its own: the free text of one figure
      // keeps its `;`.
      for (final line in [
        '- A1  wander off; find a friend (8 beats)',
        '- circle left; mystery; swing (0 beats)',
      ]) {
        final [_, only, ...rest] = await figures('### Part 1\n', line);
        expect(only.move, 'custom');
        expect(only.params['text'], contains(';'));
        expect(rest, isEmpty);
      }
      // Joined as the export joins an unlabelled line, under its count.
      const joined = '- partner swing; long lines (16 beats)';
      final whole = await figures('### Part 1\n', joined);
      final beside = await figures('### Part 1\n', '- circle left\n$joined');
      expect(whole.skip(1), beside.skip(2));
      // Split at the `;`, the count would be the second figure's.
      expect([for (final f in whole.skip(1)) f.beats], [16, 0]);
    });

    test('the plain-text fixture plans the same dances', () async {
      final md = await plan(fixture('three_dances.md'));
      final txt = await plan(fixture('three_dances.txt'));
      List<Object?> shape(ImportBatchResult b) => [
        for (final r in b.records)
          [
            r.draft.dance.title,
            r.draft.authorNames,
            r.draft.dance.formation,
            (r.draft.dance.figuresSource as DecodedFigures).figures,
          ],
      ];
      expect(shape(txt), shape(md));
    });

    test('a mapped Formation sets the formation; an unmapped label is kept '
        'in calling notes with its label', () async {
      final batch = await plan(fixture('three_dances.md'));
      final rory = batch.records.first.draft;
      expect(rory.dance.formation.shape, FormationShape.becketCw);
      expect(rory.authorNames, ['Pat Example']);
      expect(rory.dance.callingNotes, contains('Music: Any reel'));
      expect(rory.dance.callingNotes, contains('Composed: 2019'));
      expect(
        rory.dance.callingNotes,
        contains('Watch the **chain** at the top.'),
      );
    });

    test(
      'labelled and list-marked figure lines parse as the bare line',
      () async {
        List<Figure> figuresOf(ImportBatchResult b) =>
            (b.records.single.draft.dance.figuresSource as DecodedFigures)
                .figures;
        final bare = await plan('D\n(8) Neighbor swing\n(8) Long lines\n');
        final marked = await plan(
          'D\n- A1 (8) Neighbor swing\n* (8) Long lines\n',
        );
        final numbered = await plan(
          '# D\n\n1. (8) Neighbor swing\n2) (8) Long lines\n',
        );
        expect(figuresOf(bare), hasLength(2));
        expect(figuresOf(marked), figuresOf(bare));
        expect(figuresOf(numbered), figuresOf(bare));
      },
    );

    test('committed dances have no provenance row', () async {
      final batch = await plan(fixture('three_dances.txt'));
      final session = await importer.commit(
        batch,
        mapping: mapped(fixture('three_dances.txt')).$2,
        now: DateTime.utc(2026, 11, 24),
        newId: ids(),
      );
      expect(session.session.insertedDanceIds, hasLength(3));
      for (final id in session.session.insertedDanceIds) {
        expect((await dances.getById(id))!.provenance, isNull);
      }
    });
  });
}
