import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/imports/hey_ricochets.dart';
import 'package:test/test.dart';

import 'package:compendium_core/testing.dart' show testFigure;

void main() {
  /// The ricochets of [figure], or its move where it is no hey.
  String ricochets(Figure figure) => figure.move != 'hey'
      ? figure.move
      : [
          for (var slot = 1; slot <= 4; slot++)
            if (figure.params['rico$slot'] == true) '$slot',
        ].join(' ');

  test('a hey the app reads has the ricochets that name the dancers', () {
    for (final (line, slots) in [
      ('half hey, robins start right, larks ricochet', '2'),
      ('half hey, robins start right - robins ricochet', '1'),
      ('larks start a half hey (with the ladies ricocheting) (8)', '2'),
      ('robins start half hey right (larks ricochet, robins ricochet)', '1 2'),
      (
        'robins start half hey right, larks ricochet and robins ricochet',
        '1 2',
      ),
      (
        'robins start half hey right [larks ricochet and robins ricochet]',
        '1 2',
      ),
      ('robins start full hey right, larks ricochet second time', '4'),
      ('robins start full hey right, ladies ricochet both times', '1 3'),
      (
        'robins start full hey right, larks ricochet the 1st time and '
            'robins ricochet 2nd time',
        '2 3',
      ),
    ]) {
      final figure = parseFreeTextFigureEntry(line).single;
      expect(ricochets(figure), slots, reason: line);
      expect(figure.note, isNull, reason: line);
      // A line of the caller's own files is read alike.
      expect(ricochets(parseFigureLineFanOut(line)!), slots, reason: line);
    }
  });

  test('brackets that say anything else of one are a note, whole', () {
    for (final remark in [
      'no larks ricochet',
      'without larks ricochet',
      'don\'t let larks ricochet',
      'maybe larks ricochet',
      'robins or larks ricochet',
      'robins and larks ricochet',
      'larks ricochet or robins ricochet',
      'no larks ricochet, robins ricochet',
      'larks ricochet, not robins',
    ]) {
      for (final (open, close) in [('(', ')'), ('[', ']')]) {
        final line = 'robins start half hey right $open$remark$close';
        final figure = parseFreeTextFigureEntry(line).single;
        expect(ricochets(figure), anyOf('', 'custom'), reason: line);
        expect(takeNamedRicochets(line), isNull, reason: line);
      }
    }
    expect(
      parseFreeTextFigureEntry(
        'robins start half hey right (no larks ricochet)',
      ).single.note,
      'no role1s ricochet',
    );
  });

  test('also in brackets around or beside its own', () {
    const line = 'robins start half hey right';
    for (final remark in [
      '(no (larks ricochet))',
      '(no) (larks ricochet)',
      '(larks ricochet) (optional)',
    ]) {
      final figure = parseFreeTextFigureEntry('$line $remark').single;
      expect(ricochets(figure), anyOf('', 'custom'), reason: remark);
    }
    for (final remark in [
      '(8) (larks ricochet)',
      '(larks ricochet) (8)',
      '(larks ricochet) (8 beats)',
    ]) {
      final figure = parseFreeTextFigureEntry('$line $remark').single;
      expect(ricochets(figure), '2', reason: remark);
    }
  });

  test('nor does it read one that is not in brackets, by itself or with a '
      'lesson', () {
    const line = 'robins start half hey right';
    final lessons = LearnedWordings([
      WordingLesson(
        id: 'hey',
        text: 'zorky half hey',
        figures: parseFreeTextFigureEntry(line),
      ),
    ], taxonomy: contraTaxonomy);
    for (final remark in [
      'no larks ricochet',
      'without larks ricochet',
      'don\'t let larks ricochet',
      'maybe larks ricochet',
      'robins or larks ricochet',
      'instead of larks ricochet',
      'larks ricochet, not robins',
    ]) {
      for (final join in [', ', ' ', '; ', ' - ']) {
        for (final hey in [line, 'zorky half hey']) {
          final said = '$hey$join$remark';
          final read = lessons.resolve(said, builtIn: parseFreeTextFigureEntry);
          expect(ricochets(read.figures.single), 'custom', reason: said);
        }
      }
    }
    // Both are read with one that says no more.
    for (final hey in [line, 'zorky half hey']) {
      final said = '$hey, larks ricochet';
      final read = lessons.resolve(said, builtIn: parseFreeTextFigureEntry);
      expect(ricochets(read.figures.single), '2', reason: said);
    }
  });

  test('but none that leaves something open or says more', () {
    for (final line in [
      // Once or twice?
      'robins start full hey right, larks ricochet',
      'robins start a half hey, with a ricochet',
      'robins start a half hey, partners ricochet',
      'robins start a half hey, larks ricochet 2nd time',
      'robins start a half hey, larks ricochet back to partner',
      'robins start a half hey, larks ricochet, larks ricochet',
      'swing, larks ricochet',
    ]) {
      final figure = parseFreeTextFigureEntry(line).single;
      expect(ricochets(figure), anyOf('', 'custom', 'swing'), reason: line);
      // Nor are its words lost.
      expect(
        '${figure.note} ${figure.params['text']}',
        contains('ricochet'),
        reason: line,
      );
    }
    expect(takeNamedRicochets('larks ricochet'), isNull);
  });

  group('a lesson for a hey', () {
    final hey = testFigure(
      move: 'hey',
      params: {
        ...contraTaxonomy.effectiveParams(testFigure(move: 'hey')),
        'pass1': 'role2s',
        'length': 'half',
        'shoulder': 'right',
      },
    );
    LearnedWordings taught({bool exactOnly = false}) => LearnedWordings([
      WordingLesson(
        id: 'hey',
        text: 'robins half hey right',
        figures: [hey],
        exactOnly: exactOnly,
      ),
    ], taxonomy: contraTaxonomy);
    ResolvedLine resolve(LearnedWordings lessons, String line) =>
        lessons.resolve(line, builtIn: parseFreeTextFigureEntry);

    test('reads it with the ricochets too, and says why', () {
      for (final (line, slots) in [
        ('robins half hey right, larks ricochet', ['2']),
        ('robins half hey right with a larks ricochet (8)', ['2']),
        ('gents half hey left (robins ricochet)', ['2']),
        ('robins full hey right, larks ricochet 2nd time', ['4']),
        (
          '(8) robins half hey right, robins ricochet (8) partner swing',
          ['1', 'swing'],
        ),
      ]) {
        final read = resolve(taught(), line);
        expect(read.figures.map(ricochets), slots, reason: line);
        expect(read.learned!.lessonIds, ['hey'], reason: line);
        expect(
          read.learned!.pieces
              .where((piece) => piece.param == 'rico${slots.first}')
              .single
              .words,
          matches(r'^role[12]s ricochet( 2nd time)?$'),
          reason: line,
        );
      }
    });

    test('unless it is for that very line, or something is open', () {
      expect(
        resolve(
          taught(exactOnly: true),
          'robins half hey right, larks ricochet',
        ).learned,
        isNull,
      );
      for (final line in [
        'robins half hey right with a ricochet',
        'robins full hey right, larks ricochet',
        'robins half hey right, larks ricochet back to partner',
      ]) {
        expect(resolve(taught(), line).learned, isNull, reason: line);
      }
    });
  });

  test('what the caller corrected of the hey is not read past', () {
    const line = 'robins start half hey right';
    ResolvedLine resolve(List<Figure> figures, String line) => LearnedWordings(
      [
        WordingLesson(
          id: 'hey',
          text: 'robins start half hey right',
          figures: figures,
        ),
      ],
      taxonomy: contraTaxonomy,
    ).resolve(line, builtIn: parseFreeTextFigureEntry);
    final left = testFigure(
      move: 'hey',
      params: {
        ...parseFreeTextFigureEntry(line).single.params,
        'shoulder': 'left',
      },
    );
    final hey = resolve([left], '$line, larks ricochet');
    expect(hey.figures.single.params['shoulder'], 'left');
    expect(ricochets(hey.figures.single), '2');
    expect(hey.learned?.lessonIds, ['hey']);
    // One that is no hey can't have it, so the caller is asked.
    final swing = testFigure(move: 'swing', params: {'who': 'partners'});
    final asked = resolve([swing], '$line, larks ricochet (8)');
    expect(asked.figures.single.customOrigin, CustomOrigin.importGap);
    expect(asked.figures.single.params['beats'], 8);
    expect(asked.learned, isNull);
    // Also where it is one figure of several, and when it is read again.
    final lessons = LearnedWordings([
      WordingLesson(id: 'hey', text: line, figures: [swing]),
    ], taxonomy: contraTaxonomy);
    for (final several in [
      '$line, larks ricochet; partner swing',
      '$line, larks ricochet (8) partner swing (8)',
      'neighbor swing; $line, larks ricochet',
    ]) {
      final figures = resolve([swing], several).figures;
      expect(figures.single.customOrigin, CustomOrigin.importGap);
      final again = reparseImportGapFigures(figures, lessons: lessons);
      expect(again.upgradedCount, 0, reason: several);
      expect(again.figures, figures, reason: several);
    }
    // Without the correction the app reads this.
    expect(reparseImportGapFigures(asked.figures).upgradedCount, 1);
    expect(
      reparseImportGapFigures(asked.figures, lessons: lessons).figures,
      asked.figures,
    );
    // Nothing was corrected here.
    final same = resolve(
      parseFreeTextFigureEntry(line),
      '$line, larks ricochet',
    );
    expect(ricochets(same.figures.single), '2');
  });

  test('the words are matched with the ricochet they set', () {
    const line = 'half hey, robins start right, larks ricochet';
    final pieces = LearnedWordings(
      const [],
      taxonomy: contraTaxonomy,
    ).explain(line, parseFreeTextFigureEntry(line));
    expect(pieces.last.words, 'role1s ricochet');
    expect(pieces.last.param, 'rico2');
  });
}
