import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

void main() {
  group('splitPhraseLabel', () {
    test('splits A1..C2 with or without a closing mark', () {
      expect(splitPhraseLabel('A1 (8) neighbor balance'), (
        'A1',
        '(8) neighbor balance',
      ));
      expect(splitPhraseLabel('b2: swing'), ('B2', 'swing'));
      expect(splitPhraseLabel('C1) circle left'), ('C1', 'circle left'));
      expect(splitPhraseLabel('A2. long lines'), ('A2', 'long lines'));
      expect(splitPhraseLabel('B1- hey'), ('B1', 'hey'));
      expect(splitPhraseLabel('A1'), ('A1', ''));
    });

    test('leaves a line without a label as it is', () {
      expect(splitPhraseLabel('A12 swing'), (null, 'A12 swing'));
      expect(splitPhraseLabel('B1s cross'), (null, 'B1s cross'));
      expect(splitPhraseLabel('D1 swing'), (null, 'D1 swing'));
      expect(splitPhraseLabel('(8) swing'), (null, '(8) swing'));
    });
  });

  group("a card line that shares one count (#2602)", () {
    List<Figure> sheet(String text, {ShorthandMappings? shorthands}) => [
      for (final line in splitFigureTextLines(
        text,
        dropPhraseLabels: true,
      ).lines)
        ...readFigureTextLine(
          line,
          (t, {splitCounts = true}) => parseFreeTextFigureEntry(
            t,
            shorthands: shorthands,
            splitCounts: splitCounts,
          ),
        ),
    ];

    test('gives the count to its first figure and 0 to the rest', () {
      final figures = sheet(
        'A1  partner swing; cast down (8 beats)\n'
        'A1  circle left 3 places (8 beats) ¶',
      );
      expect(figures.map((f) => f.move), ['swing', 'cast', 'circle']);
      expect([for (final f in figures) f.params['beats']], [8, 0, 8]);
      expect([for (final f in figures) f.progression], [false, false, true]);
    });

    test('keeps the figures and counts of one that the caller explained', () {
      final line = splitFigureTextLines(
        'A1  zork; blit (16 beats) ¶',
        dropPhraseLabels: true,
      ).lines.single;
      final explained = [
        Figure(move: 'swing', params: const {'beats': 8}),
        Figure(move: 'circle', params: const {'beats': 4}),
        // One that says nothing of its count has its usual one, not 0.
        Figure(move: 'long_lines'),
      ];
      final asked = <String>[];
      final figures = readFigureTextLine(
        line,
        (text, {bool splitCounts = true}) => text == '(16) zork; blit'
            ? explained
            : parseFreeTextFigureEntry(text),
        isExplained: (text) {
          asked.add(text);
          return true;
        },
      );
      expect(asked, ['(16) zork; blit']);
      expect(figures, [
        ...explained.take(2),
        explained.last.copyWith(progression: true),
      ]);
    });

    test('has its marks read off its line, under a label of its own too', () {
      List<FigureTextLine> split(String text, {bool drop = true}) =>
          splitFigureTextLines(text, dropPhraseLabels: drop).lines;
      const card =
          '[Tag]  partner swing; cast down (8 beats, not counted) ¶\n'
          'A1  circle left 3 places (8 beats, not counted)';
      final [first, second] = split(card);
      expect((first.uncounted, first.phraseLabel), (true, 'Tag'));
      expect((first.sharedBeats, first.progression), (8, true));
      expect(first.cardText, 'partner swing; cast down');
      expect((second.uncounted, second.phraseLabel), (true, null));
      expect(second.label, 'A1');
      final figures = sheet(card);
      expect(figures.map((f) => f.move), ['swing', 'cast', 'circle']);
      expect([for (final f in figures) f.beats], [8, 0, 8]);
      // An English dance reads the line as it is typed.
      final [typed] = split(
        '[Tag]  partner two hand turn (8 beats)',
        drop: false,
      );
      expect(typed.text, 'partner two hand turn (8 beats)');
      expect((typed.phraseLabel, typed.sharedBeats), ('Tag', null));
      // Two lines that differ only by a mark are not the same line.
      expect(
        split('circle left (8 beats, not counted)'),
        isNot(split('circle left (8 beats)')),
      );
      expect(
        split('[A3]  circle left (8 beats)'),
        isNot(split('[A4]  circle left (8 beats)')),
      );
    });

    test('keeps its progression mark on its last figure', () {
      final figures = sheet('A1  partner swing; cast down (8 beats) ¶');
      expect([for (final f in figures) f.progression], [false, true]);
      expect([for (final f in figures) f.params['beats']], [8, 0]);
    });

    test('a card line with a clause typed entry cannot read is read as '
        'typed', () {
      expect(
        sheet('A1  frobnicate; partner swing (8 beats)'),
        parseFreeTextFigureEntry('frobnicate; partner swing (8 beats)'),
      );
    });

    test('a one-clause card line it cannot read keeps its count and mark', () {
      final figure = sheet('A1  frobnicate (8 beats) ¶').single;
      expect(figure.isCustom, isTrue);
      expect(figure.params['beats'], 8);
      expect(figure.progression, isTrue);
    });

    test('a card line typed entry reads otherwise is read as typed', () {
      // A clause with its own count, and a shorthand of several figures.
      for (final (text, beats) in [
        ('A1  balance (4); swing (12 beats)', [4, 12]),
        ('A1  (4) balance; swing (8 beats)', [4, 8]),
      ]) {
        expect(
          [for (final f in sheet(text)) f.params['beats']],
          beats,
          reason: text,
        );
      }
      final shorthands = ShorthandMappings([
        ShorthandMapping(
          token: 'nbs',
          figures: parseFreeTextFigureEntry('neighbors balance and swing'),
        ),
      ]);
      expect(
        sheet('A1  nbs (16 beats)', shorthands: shorthands),
        parseFreeTextFigureEntry('nbs (16 beats)', shorthands: shorthands),
      );
    });

    test('a figure kept as text comes back as it was', () {
      for (final (text, beats) in [
        // The card takes off the count in front.
        ('(8) partner do si do (12) partner swing', 8),
        ('(8) partner do si do (8 beats) partner swing', 8),
        ('(10) neighbor swing (6) circle left 3/4', 10),
      ]) {
        final [_, words] = text.split(RegExp(r'(?<=^\(\d+\)) '));
        final read = sheet('A1  $words ($beats beats) ¶').single;
        expect(read.params, {'text': text, 'beats': beats}, reason: text);
        expect(read.progression, isTrue, reason: text);
      }
      // Nor is one with a `;` split at its counts.
      final several = sheet(
        'A1  circle left (8 beats); star left (8 beats) partner swing (8 beats)',
      );
      expect(several.single.isCustom, isTrue);
    });

    test('has a note that is not split at its counts', () {
      const words = '(8) partner swing (8) star left';
      List<bool> cards(String text, {bool drop = true}) => [
        for (final line in splitFigureTextLines(
          text,
          dropPhraseLabels: drop,
        ).lines)
          line.isCard,
      ];
      for (final drop in [true, false]) {
        // Under a figure of the card, or of a set list.
        for (final figure in ['A1  circle left (4 beats)', 'circle left']) {
          final card = figure.startsWith('A1');
          expect(cards('$figure\n    $words', drop: drop), [card, true]);
          expect(cards('$figure\n    zork\n\n    $words', drop: drop), [
            card,
            true,
            true,
          ]);
          // Not a line that is less or more to the right, or has a tab.
          for (final indent in ['', '   ', '     ', '\t', ' \t  ']) {
            expect(cards('$figure\n$indent$words', drop: drop), [
              card,
              false,
            ], reason: '"$indent"');
          }
        }
        // Nor where every line is.
        expect(cards('    $words\n    $words', drop: drop), [false, false]);
        expect(cards('  star left\n    $words', drop: drop), [false, false]);
      }
      final read = sheet('A1  circle left 3 places (4 beats)\n    $words');
      expect(read, hasLength(2));
      expect(read.last.isCustom, isTrue);
      expect(sheet('A1  circle left 3 places (4 beats)\n$words'), hasLength(3));
    });

    test('says that it is one', () {
      FigureTextLine line(String text, {bool drop = true}) =>
          splitFigureTextLines(text, dropPhraseLabels: drop).lines.single;
      for (final drop in [true, false]) {
        expect(line('A1  swing (8 beats)', drop: drop).isCard, isTrue);
        expect(line('A1 swing (8 beats)', drop: drop).isCard, isFalse);
        expect(line('swing (8 beats)', drop: drop).isCard, isFalse);
      }
      expect(
        const FigureTextLine(text: 'swing', isCard: true),
        isNot(const FigureTextLine(text: 'swing')),
      );
    });

    test("nor is an English dance's split at its counts", () {
      List<Figure> english(String text) {
        final line = splitFigureTextLines(
          text,
          dropPhraseLabels: false,
        ).lines.single;
        return readFigureTextLine(
          line,
          (text, {splitCounts = true}) => parseFreeTextFigureEntry(
            text,
            taxonomy: ecdTaxonomy,
            danceForm: DanceForm.ecd,
            splitCounts: splitCounts,
          ),
        );
      }

      const words = 'partners set (4 beats) partners turn single (4 beats)';
      for (final label in ['A  ', 'B2  ', 'D1  ', '[Tag]  ']) {
        expect(english('$label$words').single.isCustom, isTrue, reason: label);
      }
      // A line typed under a label is.
      for (final label in ['', 'A1 ', 'A1: ']) {
        expect(english('$label$words'), hasLength(2), reason: label);
      }
      expect(
        english('A  partners set (4 beats) partners turn single (4)'),
        hasLength(2),
      );
    });

    test('a typed line keeps typed entry\'s own reading (#1870)', () {
      // One space after the label, or none: not the card's form.
      for (final text in [
        'A1 circle left; turn alone (4)',
        'circle left; turn alone (4 beats)',
      ]) {
        final figures = sheet(text);
        expect(
          [for (final f in figures) f.params['beats']],
          [null, 4],
          reason: text,
        );
      }
    });
  });

  group('splitFigureTextLines', () {
    List<String> texts(FigureTextLines result) => [
      for (final line in result.lines) line.text,
    ];

    test('reads one figure line per non-empty line, trimmed', () {
      final result = splitFigureTextLines(
        '  (8) neighbor balance & swing\n\n'
        '(8) long lines\r\n'
        '\t(8) ladies chain\r'
        '(8) half hey\u2028(8) partner swing\n   \n',
        dropPhraseLabels: false,
      );
      expect(result.refusal, isNull);
      expect(texts(result), [
        '(8) neighbor balance & swing',
        '(8) long lines',
        '(8) ladies chain',
        '(8) half hey',
        '(8) partner swing',
      ]);
    });

    test('drops a leading phrase label when asked, and label-only lines', () {
      final result = splitFigureTextLines(
        'A1 (8) Neighbor balance & swing\n'
        'B1\n'
        'b2: (8) partner swing\n'
        '(8) long lines',
        dropPhraseLabels: true,
      );
      expect(result.lines, const [
        FigureTextLine(text: '(8) Neighbor balance & swing', label: 'A1'),
        FigureTextLine(text: '(8) partner swing', label: 'B2'),
        FigureTextLine(text: '(8) long lines'),
      ]);
    });

    test('skips a line of only a phrase label, however it is closed', () {
      for (final label in ['A1', 'b2', 'D1', 'B1 & B2']) {
        for (final mark in [
          '',
          ':',
          '.',
          ')',
          '-',
          '–',
          '—',
          '--',
          ' -',
          ' –',
        ]) {
          for (final drop in [true, false]) {
            final lines = splitFigureTextLines(
              'lead up\n$label$mark\nset',
              dropPhraseLabels: drop,
            ).lines;
            expect(
              [for (final line in lines) (line.text, line.phraseLabel)],
              [('lead up', null), ('set', drop ? null : label.toUpperCase())],
              reason: '$label$mark',
            );
          }
        }
      }
      // A dash that joins a label to words is not at its end, and `A-` may be the
      // tune's key, A minor.
      expect(
        [
          for (final line in splitFigureTextLines(
            'A-line\nA1 - lead up\nA:\nset\nA-\nD –',
            dropPhraseLabels: false,
          ).lines)
            (line.text, line.phraseLabel),
        ],
        [
          ('A-line', null),
          ('lead up', 'A1'),
          ('set', 'A'),
          ('A-', null),
          ('D –', null),
        ],
      );
    });

    test('keeps a corner code that opens a line, so the line reads as the '
        'Move box reads it', () {
      final result = splitFigureTextLines(
        'C2 corner allemande left 1\n'
        'c1 corners swing\n'
        'C1 (8) corner swing',
        dropPhraseLabels: true,
      );
      expect(result.lines, const [
        FigureTextLine(text: 'C2 corner allemande left 1'),
        FigureTextLine(text: 'c1 corners swing'),
        FigureTextLine(text: '(8) corner swing', label: 'C1'),
      ]);
      // The Move box reads the code: read without it, either line would be
      // the FIRST corners. `C2` is the opposites and `C1` the first corners,
      // as The Caller's Box's codes have mapped since taxonomy v38.
      for (final (line, who) in [
        (result.lines[0], 'opposites'),
        (result.lines[1], 'firstCorners'),
      ]) {
        final typed = parseFreeTextFigureEntry(
          line.text,
          taxonomy: shippedTaxonomies.forForm(DanceForm.contra),
        );
        expect(typed.single.params['who'], who, reason: line.text);
      }
    });

    test("keeps an English step's label, from its line or one above it", () {
      List<(String, String?)> read(String text) => [
        for (final line in splitFigureTextLines(
          text,
          dropPhraseLabels: false,
        ).lines)
          (line.text, line.phraseLabel),
      ];
      expect(
        read(
          'A1\nlead up\nA2: A1 set\nfall back\nA1 1-8 lead up\nA1 & A2:\n'
          'hum\nA3 honor corner (16 beats)\nA\nset\nB  hey\nA1+2 turn\nB1:',
        ),
        [
          ('lead up', 'A1'),
          ('A1 set', 'A2'),
          ('fall back', null),
          ('1-8 lead up', 'A1'),
          ('hum', 'A1 & A2'),
          ('honor corner (16 beats)', 'A3'),
          ('set', 'A'),
          ('hey', 'B'),
          ('turn', 'A1+2'),
        ],
      );
      expect(read('A1 - set\nA2) hum\nB1. hey\nB2 -- turn'), [
        ('set', 'A1'),
        ('hum', 'A2'),
        ('hey', 'B1'),
        ('turn', 'B2'),
      ]);
      // Its line's own is nearer than one above it, and a mark nearer still.
      expect(read('A1\nB1 set\nA2\n[A3]  B2 hum (8 beats)'), [
        ('set', 'B1'),
        ('B2 hum (8 beats)', 'A3'),
      ]);
      // A mark's line is one step, and a heading's label is for the next.
      expect(
        read(
          '[A3]  set (8 beats); B1 hum (8 beats)\n— B2 (last time) —\nhey\n'
          'A2\n— Slower —\n— C1 leads —\n» B1 again\nturn',
        ),
        [
          ('set (8 beats); B1 hum (8 beats)', 'A3'),
          ('B2 (last time)', null),
          ('hey', 'B2'),
          ('Slower', null),
          ('C1 leads', null),
          ('B1 again', null),
          ('turn', 'A2'),
        ],
      );
      final marked = splitFigureTextLines(
        '[A3]  B1 hum (8 beats)',
        dropPhraseLabels: true,
      ).lines.single;
      expect((marked.text, marked.phraseLabel), ('B1 hum (8 beats)', 'A3'));
      // Each label starts a step, but not in a line the app's card wrote.
      expect(read('A1 lead up; set; B1 hum'), [
        ('lead up; set', 'A1'),
        ('hum', 'B1'),
      ]);
      expect(read('A1  lead up; B1 hum (8 beats)'), [
        ('lead up; B1 hum (8 beats)', 'A1'),
      ]);
      // A couple's or a corner's code is no label.
      expect(read('B1\nC1 cast off\nC2 corner set\nR1 set\nC1: hum'), [
        ('C1 cast off', 'B1'),
        ('C2 corner set', null),
        ('R1 set', null),
        ('hum', 'C1'),
      ]);
      // The control: a tune with a C part.
      expect(read('A1 set\nB1 hum\nC1 lead up\nC2 fall back\nC2 corner set'), [
        ('set', 'A1'),
        ('hum', 'B1'),
        ('lead up', 'C1'),
        ('fall back', 'C2'),
        ('C2 corner set', null),
      ]);
      // Another form keeps none.
      expect(
        splitFigureTextLines(
          'A1\nswing\nB2: hey',
          dropPhraseLabels: true,
        ).lines,
        const [
          FigureTextLine(text: 'swing'),
          FigureTextLine(text: 'hey', label: 'B2'),
        ],
      );
    });

    test('empty text reads no lines and is not refused', () {
      final result = splitFigureTextLines(' \n\n ', dropPhraseLabels: true);
      expect(result.lines, isEmpty);
      expect(result.refusal, isNull);
    });

    test('refuses whole text over the line cap', () {
      final atCap = List.filled(maxFigureTextLines, 'swing').join('\n');
      expect(
        splitFigureTextLines(atCap, dropPhraseLabels: false).lines,
        hasLength(maxFigureTextLines),
      );
      // Blank lines do not count toward the cap.
      expect(
        splitFigureTextLines('$atCap\n\n  \n', dropPhraseLabels: false).refusal,
        isNull,
      );
      final over = splitFigureTextLines(
        '$atCap\nswing',
        dropPhraseLabels: false,
      );
      expect(over.refusal, FigureTextRefusal.tooManyLines);
      expect(over.lines, isEmpty);
    });

    test('label-only lines do not count toward the line cap', () {
      final atCap = List.filled(maxFigureTextLines, 'swing').join('\n');
      expect(
        splitFigureTextLines('A1\n$atCap\nB2', dropPhraseLabels: true).refusal,
        isNull,
      );
    });

    test('refuses whole text with a line over the parser\'s line cap', () {
      final atCap = 'a' * maxFreeTextEntryLength;
      expect(
        splitFigureTextLines('swing\n$atCap', dropPhraseLabels: false).lines,
        hasLength(2),
      );
      // The label is not counted: the parser never sees it.
      expect(
        splitFigureTextLines('A1 $atCap', dropPhraseLabels: true).refusal,
        isNull,
      );
      final over = splitFigureTextLines(
        'swing\n${atCap}a',
        dropPhraseLabels: false,
      );
      expect(over.refusal, FigureTextRefusal.lineTooLong);
      expect(over.lines, isEmpty);
    });

    test('refuses whole text over the length cap', () {
      // 100 lines of 199 characters and a line break: exactly the cap.
      final atCap = '${List.filled(100, 'a' * 199).join('\n')}\n';
      expect(atCap.length, maxFigureTextLength);
      expect(
        splitFigureTextLines(atCap, dropPhraseLabels: false).refusal,
        isNull,
      );
      final over = splitFigureTextLines('${atCap}a', dropPhraseLabels: false);
      expect(over.refusal, FigureTextRefusal.tooLong);
      expect(over.lines, isEmpty);
    });
  });
}
