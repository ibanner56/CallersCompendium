import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/taxonomy/dance_vocabulary.dart'
    show displayDirectionPhrases;
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// A pass by written in its own words reads back as `pass_by` through the
/// Caller's Box front end as it does through free text, and a bare side after
/// `pass by` is its shoulder, not a note beside a defaulted one (#2591).
void main() {
  Figure tcb(String line) {
    final figures = parseFigureLines(line, frontEnd: tcbFigureFrontEnd);
    expect(figures, hasLength(1), reason: line);
    return figures.single;
  }

  Figure freeText(String line, {Dialect? dialect}) {
    final figures = parseFreeTextFigureEntry(line, dialect: dialect);
    expect(figures, hasLength(1), reason: line);
    return figures.single;
  }

  Figure contraDb(String line) {
    final figures = parseFigureLines(
      line,
      frontEnd: contraDbHtmlFigureFrontEnd,
    );
    expect(figures, hasLength(1), reason: line);
    return figures.single;
  }

  // The issue's table, plus the bare sides and a displayed direction.
  const cases = <String, Map<String, Object?>>{
    'role1s pass by': {'who': 'role1s'},
    'next role1s pass by': {'who': 'nextRole1s'},
    'neighbors pass by left shoulders': {
      'who': 'neighbors',
      'shoulder': 'left',
    },
    'pass by': {},
    'role1s pass by right': {'who': 'role1s', 'shoulder': 'right'},
    'neighbors pass by left': {'who': 'neighbors', 'shoulder': 'left'},
    'role1s pass by the left': {'who': 'role1s', 'shoulder': 'left'},
    'role1s pass by the left shoulder': {'who': 'role1s', 'shoulder': 'left'},
    'Larks pass by L': {'who': 'role1s', 'shoulder': 'left'},
    'role2s pass by R': {'who': 'role2s', 'shoulder': 'right'},
    'ones pass by L shoulder': {'who': 'ones', 'shoulder': 'left'},
    'role1s pass by left shoulders across': {
      'who': 'role1s',
      'shoulder': 'left',
      'where': 'across',
    },
    'pass by left along': {'shoulder': 'left', 'where': 'along'},
  };

  test('the Caller\'s Box front end reads a stated pass by', () {
    // Mutation caught: a shared `_passByNamed` that is not in the recognizer
    // list, requires a side, or reads no `where` leaves these lines custom.
    for (final MapEntry(key: line, value: params) in cases.entries) {
      final f = tcb(line);
      expect(f.move, 'pass_by', reason: line);
      expect(f.params, params, reason: line);
      expect(f.note, isNull, reason: line);
    }
  });

  test('free text and the ContraDB front end keep a bare side', () {
    // Mutation caught: a ContraDB `_passBy` that reads no bare side, which
    // leaves `left` as a note beside the default right shoulder.
    for (final MapEntry(key: line, value: params) in cases.entries) {
      for (final (reader, f) in [
        ('free text', freeText(line)),
        ('ContraDB', contraDb(line)),
      ]) {
        expect(f.move, 'pass_by', reason: '$reader: $line');
        expect(f.params, params, reason: '$reader: $line');
        expect(f.note, isNull, reason: '$reader: $line');
      }
    }
  });

  test('the app\'s own pass by text reads back', () {
    final renderer = FigureRenderer(contraTaxonomy);
    for (final dialect in Dialect.presets) {
      for (final params in <Map<String, Object?>>[
        {'who': 'role1s', 'shoulder': 'right'},
        {'who': 'role2s', 'shoulder': 'left'},
        {'who': 'neighbors', 'shoulder': 'left', 'where': 'across'},
        // Every other direction the display words as a phrase (#2644 review).
        for (final where in displayDirectionPhrases.keys)
          {'who': 'role1s', 'shoulder': 'left', 'where': where},
      ]) {
        final figure = testFigure(move: 'pass_by', params: params);
        final text = renderer.renderSummary(figure, dialect);
        final reason = '${dialect.name}: $text';
        final typed = freeText(text, dialect: dialect);
        expect(typed.move, 'pass_by', reason: reason);
        expect(typed.params, params, reason: reason);
        // The Caller's Box reader sees the import scrub's role words, which
        // spell canonical and Larks/Robins roles but leave `leads`, a verb
        // homograph, as written; Leads/Follows text is read by free text,
        // which knows the dialect.
        if (dialect == Dialect.leadsFollows) continue;
        final imported = tcb(scrubFigureText(text));
        expect(imported.move, 'pass_by', reason: reason);
        expect(imported.params, params, reason: reason);
      }
    }
  });

  test('a pass by with anything else on the line is still text', () {
    // Mutation caught: a shared reader that takes the words in any order or a
    // dancer after the move, or a ContraDB reader that takes a bare side after
    // the display's subjects, or after its own subjects with more of the line
    // left (keeping the rest as a note).
    for (final line in [
      'pass by left hand',
      'shadow pass by left hand',
      'partner pass by r hand',
      'pass by on the left',
      'neighbor pass by twice',
      'role1s cross by',
      'frobnicators pass by',
      'partner pass by left of center',
      'neighbor pass by right then left',
      'partner pass by left, swing',
      'neighbor pass by left neighbor',
      'pass by the ladies',
      'pass by ladies',
      'pass by partner',
      'pass by your partner',
      'right pass by',
      'left role1s pass by',
      'across pass by',
      'ones pass by left hand',
      'role1s pass by r hand',
      'neighbors pass by the right hand',
      'neighbors pass by L in front',
      'neighbors pass by, R in front',
      'ones pass by left of center',
      'shadows pass by the left side of the set',
      'neighbors pass by left elbow',
      'role1s pass by R L',
      'gentlespoons pass by left 1/2',
    ]) {
      expect(tcb(line).isCustom, isTrue, reason: 'TCB: $line');
      expect(contraDb(line).isCustom, isTrue, reason: 'ContraDB: $line');
      expect(freeText(line).isCustom, isTrue, reason: 'free text: $line');
    }
  });

  test('a subject only ContraDB reads takes a bare side too', () {
    // The shared grammar reads no `1st shadows`, so these reach only the
    // ContraDB reader's bare side. Mutation caught: a `_bareSide` that reads
    // no `across`/`along` after the side, or declines a side that ends the
    // line.
    for (final (line, params) in [
      ('3rd neighbors pass by left', {'shoulder': 'left'}),
      ('1st shadows pass by L along', {'shoulder': 'left', 'where': 'along'}),
      (
        '2nd shadows pass by right across',
        {'shoulder': 'right', 'where': 'across'},
      ),
    ]) {
      final f = contraDb(line);
      expect(f.move, 'pass_by', reason: line);
      expect(f.params['shoulder'], params['shoulder'], reason: line);
      expect(f.params['where'], params['where'], reason: line);
      expect(f.note, isNull, reason: line);
    }
  });

  test('a side stated as a shoulder reads the same with or without `the`', () {
    // Mutation caught: a `_bareSide` that declines a `the <side> shoulder`
    // the plain `<side> shoulder` phrase reads.
    for (final line in [
      'ones pass by left shoulder in front',
      'ones pass by the left shoulder in front',
    ]) {
      final f = contraDb(line);
      expect(f.move, 'pass_by', reason: line);
      expect(f.params, {'who': 'ones', 'shoulder': 'left'}, reason: line);
      expect(f.note, 'in front', reason: line);
    }
  });

  group('a side left over beside a defaulted shoulder', () {
    test('keeps the line as text', () {
      // Mutation caught: a ContraDB pass by or trade by that keeps a note
      // naming a side while the shoulder stays the default right one.
      for (final line in [
        'neighbors pass by along left',
        'neighbors pass by across right',
        'neighbors pass by the l',
        'ones pass by the r',
        'neighbors pass by on the left',
        'neighbors pass by left-hand',
        '3rd neighbors pass by along left',
        'neighbors trade by along left',
        'neighbors trade by left-hand',
      ]) {
        expect(contraDb(line).isCustom, isTrue, reason: 'ContraDB: $line');
        expect(
          parseFigureLinesFanOut(line).single.isCustom,
          isTrue,
          reason: 'fan-out: $line',
        );
        expect(freeText(line).isCustom, isTrue, reason: 'free text: $line');
      }
    });

    test('reads what does not leave a side in the note, as before', () {
      // Mutation caught: a check that declines any leftover word, or one that
      // looks at the words a display direction or stated shoulder took.
      for (final (line, params, note) in [
        (
          'neighbors pass by on left diagonal',
          {'who': 'neighbors', 'where': 'leftDiagonal'},
          null,
        ),
        ('neighbors pass by twice', {'who': 'neighbors'}, 'twice'),
        (
          'neighbors pass by then right hand balance',
          {'who': 'neighbors'},
          'then right hand balance',
        ),
        ('ladles trade by L', {'who': 'role2s', 'shoulder': 'left'}, null),
        (
          'ladles trade by the R shoulder',
          {'who': 'role2s', 'shoulder': 'right'},
          null,
        ),
        (
          'neighbors pass by right shoulders then left',
          {'who': 'neighbors', 'shoulder': 'right'},
          'then left',
        ),
        (
          'ladles trade by the left shoulder, catch left hands',
          {'who': 'role2s', 'shoulder': 'left'},
          'catch left hands',
        ),
      ]) {
        final f = contraDb(line);
        expect(f.move, 'pass_by', reason: line);
        expect(f.params, params, reason: line);
        expect(f.note, note, reason: line);
      }
    });
  });
}
