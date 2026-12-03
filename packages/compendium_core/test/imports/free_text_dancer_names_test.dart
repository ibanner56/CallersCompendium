import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// Free text reads a dancer in front of a move's name, and a name followed by
/// punctuation (#1857), on top of the whole-line name lookup of #1826.
void main() {
  Figure only(String line, {Dialect? dialect}) {
    final fs = parseFreeTextFigureEntry(line, dialect: dialect);
    expect(fs, hasLength(1), reason: line);
    return fs.single;
  }

  group('a dancer and a move name', () {
    test('`neighbor pass by` and `ones arch and dive` read as the move', () {
      // Since #2591 the import grammar reads `neighbor pass by` before the
      // name lookup runs; `ones arch and dive` is still read by name alone.
      final pass = only('neighbor pass by');
      expect(pass.isCustom, isFalse);
      expect(pass.move, 'pass_by');
      expect(pass.params['who'], 'neighbors');
      expect(pass.assumedSubject, isFalse);
      expect(pass.note, isNull);

      final arch = only('ones arch and dive');
      expect(arch.move, 'arch_and_dive');
      expect(arch.params['who'], 'ones');
      expect(arch.assumedSubject, isFalse);
    });

    test('is case-insensitive and takes a count', () {
      final f = only('(8) Partner MAD ROBIN');
      expect(f.move, 'mad_robin');
      expect(f.params, {'who': 'partners', 'beats': 8});
    });

    test('a name with punctuation after a dancer reads too', () {
      expect(only('Ones arch & dive.').params['who'], 'ones');
    });

    test('a role word is read by its meaning, as in `ravens chain`', () {
      for (final dialect in [null, ...Dialect.presets]) {
        final f = only('ravens mad robin', dialect: dialect);
        expect(f.isCustom, isFalse, reason: dialect?.name);
        expect(f.move, 'mad_robin', reason: dialect?.name);
        expect(f.params['who'], 'role2s', reason: dialect?.name);
      }
      final ravensLarks = Dialect(
        name: 'Custom',
        roles: const {'role1': RoleTerm('raven'), 'role2': RoleTerm('lark')},
      );
      expect(
        only('ravens mad robin', dialect: ravensLarks).params['who'],
        'role1s',
      );
    });

    test('stays custom when the words are not a dancer and a name', () {
      for (final line in [
        // An unknown word in the dancer's place.
        'frobnicators pass by',
        // A dancer the move does not take: `slice` has no subject, and
        // `hey` names its dancers in `pass1`, not `who`.
        'neighbor slice',
        'ones hey',
        'ravens hey',
        // A dancer alone, a dancer twice, anything else on the line.
        'neighbor',
        'neighbor neighbor pass by',
        'neighbor pass by twice',
        'then neighbor pass by',
        'neighbor pass by?',
        'ones, arch and dive',
      ]) {
        expect(only(line).isCustom, isTrue, reason: line);
        expect(only(line).params['text'], line, reason: line);
      }
    });
  });

  group('a name followed by punctuation', () {
    test('`hey.` reads as the move', () {
      for (final line in ['hey.', 'Hey!', 'hey,', 'hey;', 'hey...', 'hey .']) {
        final f = only(line);
        expect(f.isCustom, isFalse, reason: line);
        expect(f.move, 'hey', reason: line);
        // `hey` names its dancers in `pass1`, not `who`: nothing is assumed.
        expect(f.params, isEmpty, reason: line);
      }
      expect(only('mad robin.').assumedSubject, isTrue);
      expect(only('mad robin.').move, 'mad_robin');
      expect(only('arch & dive.').move, 'arch_and_dive');
    });

    test('only trailing punctuation is dropped', () {
      for (final line in [
        '.hey',
        'he.y',
        'hey?',
        '"hey"',
        '(hey)',
        '.',
        '!!',
      ]) {
        expect(only(line).isCustom, isTrue, reason: line);
      }
    });
  });

  group('imports and re-check read no move by its name alone', () {
    test('the import fan-out keeps both custom', () {
      for (final line in ['ones arch and dive', 'hey.']) {
        expect(parseFigureLinesFanOut(line).single.isCustom, isTrue);
      }
    });

    test('Re-check custom figures keeps them custom', () {
      final outcome = reparseImportGapFigures([
        for (final line in ['ones arch and dive', 'hey.'])
          customFigure(line, origin: CustomOrigin.importGap),
      ]);
      expect(outcome.upgradedCount, 0);
      expect(outcome.figures.every((f) => f.isCustom), isTrue);
    });

    test('`neighbor pass by` is read by the grammar, not the name (#2591)', () {
      // Since #2591 the shared grammar reads a stated "pass by", so imports
      // and Re-check read this line too; the name lookup above is still
      // free text's alone. `neighbours` is the grammar's British spelling.
      for (final line in ['neighbor pass by', 'neighbours pass by']) {
        final f = parseFigureLinesFanOut(line).single;
        expect(f.move, 'pass_by', reason: line);
        expect(f.params, {'who': 'neighbors'}, reason: line);
        expect(only(line).params, {'who': 'neighbors'}, reason: line);
      }
      final outcome = reparseImportGapFigures([
        customFigure('neighbor pass by', origin: CustomOrigin.importGap),
      ]);
      expect(outcome.upgradedCount, 1);
      expect(outcome.figures.single.move, 'pass_by');
    });
  });

  group('the display\'s dancer names (#2121)', () {
    test(
      'a series name reads singular or plural, with `previous` or `prev`',
      () {
        for (final (line, who) in [
          ('prev neighbor swing', 'prevNeighbors'),
          ('previous neighbor swing', 'prevNeighbors'),
          ('next neighbour swing', 'nextNeighbors'),
          ('second neighbor swing', 'nextNeighbors'),
          ('second neighbours swing', 'nextNeighbors'),
          ('fourth neighbours swing', 'fourthNeighbors'),
          ('previous partner swing', 'prevPartners'),
          ('fifth partners swing', 'fifthPartners'),
          ('second shadows swing', 'secondShadows'),
        ]) {
          final f = only(line);
          expect(f.move, 'swing', reason: line);
          expect(f.params['who'], who, reason: line);
        }
      },
    );

    test('`centers trade` stays text: centers trade with a hand turn', () {
      expect(only('centers trade').isCustom, isTrue);
      expect(only('neighbors trade').move, 'pass_by');
    });

    test('`second neighbor` is the next neighbors; `second partner` names no '
        'set', () {
      // The display writes the next neighbors as `second neighbors`, after
      // `neighbors` and before the third and fourth. It never writes `second
      // partner`, and which set that means is unsettled.
      expect(only('second neighbor swing').params['who'], 'nextNeighbors');
      expect(only('second partner swing').isCustom, isTrue);
    });

    test('same roles, centers and one dancer read on a move the ContraDB '
        'reader does not know', () {
      for (final (line, who) in [
        ('same roles dosido once', 'sameRoles'),
        ('centers two hand turn once', 'centers'),
        ('first role1 orbit clockwise 1/2', 'onesRole1'),
        ('second role2 dosido once', 'twosRole2'),
      ]) {
        final f = only(line);
        expect(f.isCustom, isFalse, reason: line);
        expect(f.params['who'], who, reason: line);
      }
    });
  });
}
