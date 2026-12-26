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
          (t) => parseFreeTextFigureEntry(t, shorthands: shorthands),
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

    test('keeps the label when not asked to drop it (English), but skips a '
        'label-only line', () {
      final result = splitFigureTextLines(
        'A1\nA1 1-8 lead up\nB1:',
        dropPhraseLabels: false,
      );
      expect(result.lines, const [FigureTextLine(text: 'A1 1-8 lead up')]);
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
