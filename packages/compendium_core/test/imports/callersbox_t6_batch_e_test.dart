import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// T6 batch E of the Caller's Box custom-figure survey: the Decisions rows
/// the maintainer marked "Parser fix" on 2026-12-12, and the couple's hey
/// for three from their answers to the questions on rows 8 and 33.
///
/// Who decided each reading:
/// - The maintainer (2026-12-12): row 41, "turning kept as note on the pull
///   by"; row 53, "mad robin `whom` can carry shadows, second shadows"; row
///   50, "the rest are just standard slices with notes", and "Slice right;
///   role2s give-and-take neighbor N2" is "a modifier, slice + take"; and
///   "As a couple, ones hey for three with twos (ones pass M2R to begin)" is
///   "a dolphin hey".
/// - Row 33: a hole-in-the-wall trade is "a modifier container with those
///   two figures and the hole-in-the-wall title", whatever steps The Caller's
///   Box writes under the heading ("all of these are describing the same
///   thing").
/// - The agent's calls, each named where it is tested.
///
/// Each wording is quoted from the corpus with a dance id that writes it,
/// unless marked "Not corpus wording".

List<Figure> _line(String text, [int beats = 8]) => parseFigureLines(
  text,
  beats: beats,
  frontEnd: tcbFigureFrontEnd,
  laterClausesShareLineCount: true,
);

Figure _one(String text, [int beats = 8]) {
  final figures = _line(text, beats);
  expect(figures, hasLength(1), reason: text);
  return figures.single;
}

void _expectCustom(String text, [int beats = 8]) {
  final figures = _line(text, beats);
  expect(figures, hasLength(1), reason: text);
  expect(figures.single.isCustom, isTrue, reason: '$text: ${figures.single}');
}

/// A dance of [phrases] (name to lines) imported by the Caller's Box adapter;
/// its top-level figures.
Future<List<Figure>> _import(Map<String, List<String>> phrases) async {
  final adapter = CallersBoxAdapter();
  final payload = jsonEncode({
    'ID': '9004',
    'Name': 'Batch E',
    'Permission': 'full',
    'phrases': [
      for (final e in phrases.entries) {'name': e.key, 'figures': e.value},
    ],
  });
  final found = await adapter.discover(ImportRequest(payload: payload));
  return figuresOf(adapter.parse(await adapter.fetch(found.single)).dance);
}

void main() {
  group('row 41: a pull by\'s closing turn is its note', () {
    for (final (id, line, who, hand, note) in const [
      (
        '16223',
        'Partner pull by right, individually turning counterclockwise 1/2',
        'partners',
        'right',
        'individually turning counterclockwise 1/2',
      ),
      (
        '19540',
        'Shadow pull by right, individually turning counterclockwise 1/2',
        'shadows',
        'right',
        'individually turning counterclockwise 1/2',
      ),
      (
        '16206',
        'Twos pull by left, turning clockwise 1/2',
        'twos',
        'left',
        'turning clockwise 1/2',
      ),
    ]) {
      test('dance $id: "$line"', () {
        final f = _one(line, 4);
        expect(f.move, 'pull_by');
        expect(f.params['who'], who);
        expect(f.params['hand'], hand);
        expect(f.note, note);
        expect(f.beats, 4);
      });
    }

    test('only after a pull by (agent\'s call)', () {
      // Not corpus wording.
      _expectCustom('Partner allemande right, individually turning clockwise');
    });
  });

  group('row 53: a mad robin around a numbered or stationary dancer', () {
    for (final (id, line, whom, note) in const [
      (
        '19660',
        'mad robin counterclockwise 1/2 around shadow S1',
        'shadows',
        null,
      ),
      (
        '19660',
        'mad robin clockwise 1/2 around shadow S2',
        'secondShadows',
        null,
      ),
      (
        '20132',
        'mad robin counterclockwise around partner P1',
        'partners',
        null,
      ),
      (
        '20277',
        'Ones mad robin clockwise around stationary neighbor',
        'neighbors',
        'ones; stationary',
      ),
    ]) {
      test('dance $id: "$line"', () {
        final f = _one(line);
        expect(f.move, 'mad_robin');
        expect(f.params['whom'], whom);
        // `who` is the pair in front, which the source never states.
        expect(f.params['who'], ParamVocab.unspecified);
        expect(f.note, note);
      });
    }

    test('a code of another kind than its word stays custom', () {
      // Not corpus wording.
      _expectCustom('mad robin clockwise around shadow N2');
    });
  });

  group('row 50: a slice with a qualifier is a slice with a note', () {
    for (final (id, line, note) in const [
      ('11244', 'Reverse-order slice left', 'reverse-order'),
      ('10155', 'Slice left with neighbor', 'with neighbor'),
      ('Not corpus wording', 'Half slice right', 'half'),
      (
        '10473',
        'Half slice left; form line of four facing down the hall',
        'half; form line of four facing down the hall',
      ),
    ]) {
      test('$id: "$line"', () {
        final f = _one(line);
        expect(f.move, 'slice');
        expect(f.note, note);
      });
    }

    test('"Double slice left" stays custom (agent\'s call)', () {
      // Dance 15216. As a compound's header it is a diagonal-return slice
      // only when its steps say so.
      _expectCustom('Double slice left');
    });

    test('dance 6074: the slice side of a while modifier now reads', () {
      final f = _one(
        'Slice left with shadow while shadow roll away (W roll R, M side-step L)',
      );
      expect(f.move, modifierMove);
      expect(f.subFigures.map((c) => c.move), ['slice', 'roll_away']);
      expect(f.subFigures.first.note, 'with shadow');
    });
  });

  group('row 50: a slice and its give and take are one modifier', () {
    test('dance 19593: "Slice left; men give-and-take neighbor N2"', () {
      final f = _one('Slice left; role1s give-and-take neighbor N2', 4);
      expect(f.move, modifierMove);
      expect(f.beats, 4);
      expect(f.containerTitle, isNull);
      final [slice, take] = f.subFigures;
      expect(slice.move, 'slice');
      expect(slice.params['slice'], 'left');
      expect(take.move, 'give_and_take');
      expect(take.params['who'], 'role1s');
      expect(take.params['whom'], 'nextNeighbors');
    });

    test('a roll away after a slice is not this modifier', () {
      // Not corpus wording. A `while` modifier would take it, so only the
      // give-and-take test keeps it out.
      final figures = _line('Slice left; role2s roll away neighbor', 8);
      expect(figures.map((f) => f.move), isNot(contains(modifierMove)));
    });

    test('a meanwhile side reads it on import and in Re-check alike', () {
      // Not corpus wording.
      const line = 'Slice left; role1s give-and-take neighbor N2 || Twos swing';
      final imported = _one(line);
      expect(imported.move, meanwhileMove);
      expect(imported.subFigures.first.move, modifierMove);
      final stored = Figure.meanwhile(
        figures: [
          customFigure(
            'Slice left; role1s give-and-take neighbor N2',
            beats: 0,
            origin: CustomOrigin.importGap,
          ),
          parseFigureLine('Twos swing', frontEnd: tcbFigureFrontEnd)!,
        ],
        beats: 8,
      );
      final rechecked = reparseImportGapFigures([stored]).figures.single;
      expect(rechecked.subFigures.first.move, modifierMove);
    });
  });

  group('row 33: a hole-in-the-wall trade is a titled modifier', () {
    for (final (id, line, who, where, note) in const [
      (
        '10007',
        'Hole-in-the-wall trade with neighbor',
        'neighbors',
        'across',
        null,
      ),
      (
        '132',
        'Hole-in-the-wall trade with partner',
        'partners',
        'across',
        null,
      ),
      (
        '14431',
        'Twos hole-in-the-wall trade with partner',
        'twos',
        'across',
        null,
      ),
      ('12609', 'Ones hole-in-the-wall trade', 'ones', 'across', null),
      (
        '987',
        'Hole-in-the-wall trade with neighbor N3',
        'thirdNeighbors',
        'across',
        null,
      ),
      (
        '975',
        'Hole-in-the-wall trade with neighbor N2 on right diagonal',
        'nextNeighbors',
        'rightDiagonal',
        null,
      ),
    ]) {
      test('dance $id: "$line"', () {
        final f = _one(line, 4);
        expect(f.move, modifierMove);
        expect(f.containerTitle, 'Hole-in-the-wall trade');
        expect(f.beats, 4);
        expect(f.note, note);
        final [pass, turn] = f.subFigures;
        expect(pass.move, 'pass_through');
        expect(pass.params['who'], who);
        expect(pass.params['where'], where);
        expect(turn.move, 'turn_alone');
      });
    }

    test('dance 132: the heading reads, its steps are the note', () async {
      final figures = await _import({
        'A1': [
          '(8) In long lines, go forward and back',
          '(8) Hole-in-the-wall trade with partner:',
          '     (3) Go forward',
          '     (2) Partner right shoulder round 1/2',
          '     (3) Fall back from partner',
        ],
      });
      expect(figures.map((f) => f.move), ['long_lines', modifierMove]);
      final hole = figures[1];
      expect(hole.containerTitle, 'Hole-in-the-wall trade');
      expect(hole.beats, 8);
      expect(hole.subFigures.first.params['who'], 'partners');
      expect(hole.subFigures.first.params.containsKey('shoulder'), isFalse);
      expect(
        hole.note,
        '(3) Go forward; (2) Partner right shoulder round 1/2; '
        '(3) Fall back from partner',
      );
    });

    test('dance 16953: a Modified heading over the ruling\'s steps', () async {
      final figures = await _import({
        'A1': [
          '(8) Modified hole-in-the-wall trade with partner:',
          '     (3) Individually, go forward',
          '     (2) Partner right shoulder round 1/2',
          '     (3) In long lines, fall back',
        ],
      });
      final hole = figures.single;
      expect(hole.move, modifierMove);
      expect(hole.containerTitle, 'Hole-in-the-wall trade');
      expect(hole.note, startsWith('modified — (3) Individually, go forward'));
    });

    test('dance 10007: a Modified heading ending in a give and take keeps its '
        'steps (the maintainer, 2026-12-12)', () async {
      final figures = await _import({
        'A1': [
          '(8) Modified hole-in-the-wall trade with neighbor:',
          '     (2) In long lines, go forward',
          '     (4) Neighbor right shoulder round 1/2',
          '     (2) Men give-and-take neighbor',
        ],
      });
      final block = figures.single;
      expect(block.move, sequenceMove);
      expect(
        block.containerTitle,
        'Modified hole-in-the-wall trade with neighbor',
      );
      expect(block.subFigures.last.move, 'give_and_take');
    });

    test('a Modified line with no steps to see stays custom', () {
      _expectCustom('Modified hole-in-the-wall trade with partner', 4);
    });

    test(
      'dance 10153: a heading without its colon is still a heading',
      () async {
        final figures = await _import({
          'A1': [
            '(8) Hole-in-the-wall trade with neighbor',
            '     (3) Walk forward to center',
            '     (2) Neighbor left shoulder round 1/2',
            '     (3) Fall back from neighbor',
            '(8) Star left 3/4',
          ],
        });
        expect(figures.map((f) => f.move), [modifierMove, 'star']);
        expect(figures.first.subFigures.first.params['shoulder'], 'left');
        expect(figures.first.note, startsWith('(3) Walk forward to center'));
      },
    );

    test(
      'a heading whose steps go round by the left passes by the left',
      () async {
        final figures = await _import({
          'A1': [
            '(8) Hole-in-the-wall trade with neighbor:',
            '     (3) Go forward',
            '     (2) Neighbor left shoulder round 1/2',
            '     (3) Fall back from neighbor',
          ],
        });
        expect(figures.single.subFigures.first.params['shoulder'], 'left');
      },
    );

    test('it shows with its title', () {
      final f = _one('Hole-in-the-wall trade with partner', 4);
      expect(
        FigureRenderer(contraTaxonomy).render(f, Dialect.canonical),
        startsWith('Hole-in-the-wall trade - '),
      );
    });

    test('a subject with another pair stays custom (agent\'s call)', () {
      // Not corpus wording.
      _expectCustom('Twos hole-in-the-wall trade with neighbor', 4);
    });

    test('a code of another kind than its word stays custom', () {
      // Not corpus wording.
      _expectCustom('Hole-in-the-wall trade with neighbor S2', 4);
    });

    test('a subject with a coded pair stays custom', () {
      // Not corpus wording.
      _expectCustom('Twos hole-in-the-wall trade with partner S2', 4);
      _expectCustom('Ones hole-in-the-wall trade with partner P2', 4);
    });
  });

  group('a couple\'s hey for three is a dolphin hey', () {
    for (final (id, line, who, whom, shoulder, note) in const [
      (
        '10235',
        'As a couple, ones hey for three with twos (ones pass M2R to begin)',
        'ones',
        'twosRole1',
        'right',
        'with twos',
      ),
      (
        '10614',
        'As a couple, twos hey for three with ones (twos pass M1L to begin)',
        'twos',
        'onesRole1',
        'left',
        'with ones',
      ),
      (
        '6537',
        'As a couple, ones hey for three with role1s (ones pass M3L to begin)',
        'ones',
        'threesRole1',
        'left',
        'with role1s',
      ),
      (
        '368',
        'As a couple, ones hey for three 1/2 with twos (ones pass M2R to begin)',
        'ones',
        'twosRole1',
        'right',
        '1/2; with twos',
      ),
      (
        '15402',
        'As a couple, ones hey for three with twos (across) (ones pass W2L to begin)',
        'ones',
        'twosRole2',
        'left',
        'with twos; across',
      ),
    ]) {
      test('dance $id: "$line"', () {
        final f = _one(line);
        expect(f.move, 'dolphin_hey');
        expect(f.params['who'], who);
        expect(f.params['whom'], whom);
        expect(f.params['shoulder'], shoulder);
        expect(f.note, note);
      });
    }

    test('dance 3881: a closing parenthetical is the note too', () {
      final f = _one(
        'As a couple, ones hey for three with twos (ones pass M2R to begin) '
        '(ones in tandem, role1 one follow role2 one closely)',
      );
      expect(f.move, 'dolphin_hey');
      expect(f.params['whom'], 'twosRole1');
      expect(
        f.note,
        'with twos; ones in tandem, role1 one follow role2 one closely',
      );
    });

    test('a group that does not hold the dancer passed stays custom', () {
      // Not corpus wording.
      _expectCustom(
        'As a couple, ones hey for three with threes (ones pass M2R to begin)',
      );
      _expectCustom(
        'As a couple, ones hey for three with role2s (ones pass M3L to begin)',
      );
    });

    test('a couple not the one in the code stays custom', () {
      // Not corpus wording.
      _expectCustom(
        'As a couple, ones hey for three with twos (twos pass M1R to begin)',
      );
    });
  });

  group('the adapter, typed entry and Re-check read them alike', () {
    test('an imported pull by keeps the phrase\'s beats', () async {
      final figures = await _import({
        'A1': [
          '(4) Partner pull by right, individually turning counterclockwise 1/2',
          '(4) Neighbor pull by right, individually turning counterclockwise 1/2',
        ],
      });
      expect(figures.map((f) => f.move), ['pull_by', 'pull_by']);
      expect(figures.fold(0, (sum, f) => sum + f.beats), 8);
    });

    test('an imported slice and give and take are one modifier', () async {
      final figures = await _import({
        'A1': ['(4) Slice left; men give-and-take neighbor N2'],
      });
      expect(figures.single.move, modifierMove);
      expect(figures.single.beats, 4);
    });

    test('typed entry reads them as the import does', () {
      for (final line in const [
        'Slice left; role1s give-and-take neighbor N2',
        'Partner pull by right, individually turning counterclockwise 1/2',
      ]) {
        final figures = parseFigureLinesFanOut(line, beats: 4);
        expect(figures, hasLength(1), reason: line);
        expect(figures.single.isCustom, isFalse, reason: line);
      }
    });

    test('Re-check upgrades a stored line', () {
      for (final line in const [
        'Slice left; role1s give-and-take neighbor N2',
        'mad robin clockwise 1/2 around shadow S2',
        'Hole-in-the-wall trade with partner',
      ]) {
        final stored = customFigure(
          line,
          beats: 4,
          origin: CustomOrigin.importGap,
        );
        final result = reparseImportGapFigures([stored]);
        expect(result.upgradedCount, 1, reason: line);
        expect(result.figures.single.isCustom, isFalse, reason: line);
      }
    });
  });
}
