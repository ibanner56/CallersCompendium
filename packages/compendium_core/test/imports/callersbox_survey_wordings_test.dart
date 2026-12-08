import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// Five Caller's Box wordings whose move and values the contra taxonomy
/// already held, which used to stay free text. Found by running the importer
/// over the full-permission Caller's Box corpus (2026-12-08); each line here
/// is corpus wording unless it says otherwise.
Figure _parse(String line) =>
    parseFigureLine(line, frontEnd: tcbFigureFrontEnd)!;

void main() {
  group('forward and back in a named formation', () {
    for (final (line, formation) in const [
      ('In lines of three, go forward and back', 'linesOfThree'),
      ('In lines of four, go forward and back', 'linesOfFour'),
      ('In lines of six, go forward and back', 'linesOfSix'),
      ('In a big ring, go forward and back', 'inARing'),
      ('In a ring, go forward and back', 'inARing'),
      ('In lines at sides, go forward and back', 'inLinesAtSides'),
      ('As couples, go forward and back', 'asCouples'),
      ('Heads go forward and back', 'headCouples'),
      ('Sides go forward and back', 'sideCouples'),
    ]) {
      test('"$line" is $formation', () {
        final f = _parse(line);
        expect(f.move, 'forward_and_back');
        expect(f.params['formation'], formation);
        expect(f.note, isNull);
      });
    }

    test('an annotation is kept as the note', () {
      final f = _parse('As couples, go forward and back (along the set)');
      expect(f.move, 'forward_and_back');
      expect(f.params['formation'], 'asCouples');
      expect(f.note, 'along the set');
    });

    test('long lines still read as long lines', () {
      expect(_parse('In long lines, go forward and back').move, 'long_lines');
    });

    for (final line in const [
      // `inSquares` may not name the same formation.
      'In a square, go forward and back',
      // No param holds the ring's size.
      'In a ring of six, go forward and back',
      // No token for a line of two.
      'In a line of two, go forward and back',
      // Not corpus wording: half the phrase.
      'In lines of three, go forward',
      // Not corpus wording: a formation the map does not hold.
      'In lines of seven, go forward and back',
    ]) {
      test('"$line" stays custom', () => expect(_parse(line).isCustom, isTrue));
    }
  });

  group('move or sashay up or down is a shift', () {
    test('"Twos move up"', () {
      final f = _parse('Twos move up');
      expect(f.move, 'shift');
      expect(f.params['who'], 'twos');
      expect(f.params['direction'], 'up');
      expect(f.note, isNull);
    });

    test('"Threes move down"', () {
      final f = _parse('Threes move down');
      expect(f.params['who'], 'threes');
      expect(f.params['direction'], 'down');
    });

    test('a sashay keeps the step as the note', () {
      final f = _parse('Ones sashay down');
      expect(f.move, 'shift');
      expect(f.params['who'], 'ones');
      expect(f.params['direction'], 'down');
      expect(f.note, 'sashay');
    });

    test('a destination joins the note', () {
      final f = _parse('Ones sashay down to bottom');
      expect(f.move, 'shift');
      expect(f.note, 'sashay; to bottom');
    });

    test('an annotation joins the note', () {
      final f = _parse('Ones sashay up (gallop step)');
      expect(f.move, 'shift');
      expect(f.note, 'sashay; gallop step');
    });

    test('a pair as the subject', () {
      final f = _parse('Partner sashay up');
      expect(f.params['who'], 'partners');
      expect(f.params['direction'], 'up');
    });

    test('"Others move up" stays custom: no token for others', () {
      expect(_parse('Others move up').isCustom, isTrue);
    });
  });

  group('a couple passing through each other', () {
    test('"Ones pass through across (1R)"', () {
      final f = _parse('Ones pass through across (1R)');
      expect(f.move, 'pass_through');
      expect(f.params['who'], 'ones');
      expect(f.params['where'], 'across');
      expect(f.params['shoulder'], 'right');
    });

    test('"Twos pass through across (2L)"', () {
      final f = _parse('Twos pass through across (2L)');
      expect(f.params['who'], 'twos');
      expect(f.params['shoulder'], 'left');
    });

    test('"Role2s pass through across (WR)"', () {
      final f = _parse('Role2s pass through across (WR)');
      expect(f.params['who'], 'role2s');
      expect(f.params['shoulder'], 'right');
    });

    test('a code naming anyone else stays custom', () {
      expect(_parse('Ones pass through across (NR)').isCustom, isTrue);
      // Not corpus wording: the code names the other couple.
      expect(_parse('Ones pass through across (2R)').isCustom, isTrue);
    });
  });

  group('a numbered square corner as the subject', () {
    for (final (line, who) in const [
      ('C1 corner swing', 'firstCorners'),
      ('C2 corner swing', 'opposites'),
      ('C3 corner swing', 'thirdCorners'),
    ]) {
      test('"$line" is $who', () {
        final f = _parse(line);
        expect(f.move, 'swing');
        expect(f.params['who'], who);
      });
    }

    test('the rest of the line reads as before', () {
      final f = _parse('C3 corner allemande left 1 & 1/2');
      expect(f.move, 'allemande');
      expect(f.params['who'], 'thirdCorners');
      expect(f.params['hand'], 'left');
      expect(f.params['travel'], 1.5);
    });

    test('a promenade with an amount choice stays custom', () {
      expect(
        _parse('C1 corner promenade counterclockwise (3/8 or 5/8)').isCustom,
        isTrue,
      );
    });
  });

  group('a diagonal prefix', () {
    test('before a move with no diagonal, it is the note', () {
      final f = _parse('On left diagonal, neighbor do si do');
      expect(f.move, 'do_si_do');
      expect(f.params['who'], 'neighbors');
      expect(f.note, 'on left diagonal');
    });

    test('the rest of the line reads through every entry', () {
      final f = _parse('On right diagonal, N2 role2s allemande right 1 & 1/2');
      expect(f.move, 'allemande');
      expect(f.params['who'], 'nextRole2s');
      expect(f.params['travel'], 1.5);
      expect(f.note, 'on right diagonal');
    });

    test('a slight diagonal is the where, and slight is noted', () {
      final f = _parse(
        'On slight right diagonal, right and left through with partner',
      );
      expect(f.move, 'right_left_through');
      expect(f.params['where'], 'rightDiagonal');
      expect(f.note, 'slight right diagonal');
    });

    test('a move that already reads a diagonal reads as before', () {
      final f = _parse('On left diagonal, right and left through with partner');
      expect(f.move, 'right_left_through');
      expect(f.params['where'], 'leftDiagonal');
      expect(f.note, isNull);
    });

    test('a move named by an alias takes its target\'s where', () {
      // Not corpus wording. `pass_by` is an alias of `pass_through`, whose
      // `where` holds the diagonals.
      final f = _parse('On right diagonal, men pass left');
      expect(f.move, 'pass_by');
      expect(f.params['where'], 'rightDiagonal');
      expect(f.note, isNull);
    });

    test('a slight diagonal on an alias is the where too', () {
      final f = _parse('On slight left diagonal, men pass left');
      expect(f.move, 'pass_by');
      expect(f.params['where'], 'leftDiagonal');
      expect(f.note, 'slight left diagonal');
    });

    test('a rest that does not read stays custom', () {
      expect(_parse('On right diagonal, set to neighbor').isCustom, isTrue);
    });
  });

  test('through the importer, the beats are kept', () {
    final draft = CallersBoxAdapter().parse(
      RawRecord(
        source: ProvenanceSource.callersbox,
        externalId: '1',
        permission: 'full',
        payload: jsonEncode({
          'ID': '1',
          'Name': 'Not corpus',
          'Permission': 'full',
          'FormationBase': 'Triple Minor',
          'phrases': [
            {
              'name': 'A1',
              'figures': [
                '(8) In lines of three, go forward and back',
                '(4) Ones pass through across (1R)',
                '(4) Twos move up',
              ],
            },
          ],
        }),
      ),
    );
    final figures = switch (draft.dance.figuresSource) {
      DecodedFigures(:final figures) => figures,
      UnreadableFigures() => const <Figure>[],
    };
    expect(figures.map((f) => f.move), [
      'forward_and_back',
      'pass_through',
      'shift',
    ]);
    expect(figures.map((f) => f.beats), [8, 4, 4]);
    expect(draft.quality.customFigures, 0);
  });
}
