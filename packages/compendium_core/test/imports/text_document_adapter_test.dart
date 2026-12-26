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
      expect(dance.figureLines, ['(8) Swing', '(8) Gypsy']);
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
