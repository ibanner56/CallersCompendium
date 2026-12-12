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
      final f = _parse('In long lines, go forward and back');
      expect(f.move, 'long_lines');
      expect(f.params.containsKey('goBack'), isFalse);
    });

    for (final (line, formation) in const [
      ('In a square, go forward and back', 'inSquares'),
      ('As a square, go forward and back', 'inSquares'),
    ]) {
      test('"$line" is $formation', () {
        final f = _parse(line);
        expect(f.move, 'forward_and_back');
        expect(f.params['formation'], formation);
        expect(f.note, isNull);
      });
    }

    test('a square\'s annotation is kept as the note', () {
      final f = _parse('In a square, go forward and back [with square #2]');
      expect(f.params['formation'], 'inSquares');
      expect(f.note, 'with square #2');
    });

    for (final (line, size) in const [
      ('In a ring of six, go forward and back', 'six'),
      ('In a ring of eight, go forward and back', 'eight'),
      ('In a ring of four, go forward and back', 'four'),
    ]) {
      test('"$line" is a ring, its size in the note', () {
        final f = _parse(line);
        expect(f.move, 'forward_and_back');
        expect(f.params['formation'], 'inARing');
        expect(f.note, 'ring of $size');
      });
    }

    for (final (line, move, formation) in const [
      ('In long lines, go forward', 'long_lines', null),
      // Not corpus wording: the app's own long-lines spelling, forward only.
      ('Long lines forward', 'long_lines', null),
      ('In a big ring, go forward', 'forward_and_back', 'inARing'),
      ('In lines of three, go forward', 'forward_and_back', 'linesOfThree'),
      ('In lines of four, go forward', 'forward_and_back', 'linesOfFour'),
      // Not corpus wording.
      ('Heads go forward', 'forward_and_back', 'headCouples'),
    ]) {
      test('"$line" goes forward without coming back', () {
        final f = _parse(line);
        expect(f.move, move);
        expect(f.params['formation'], formation);
        expect(f.params['goBack'], isFalse);
      });
    }

    test('forward only keeps its annotation', () {
      final f = _parse('As couples, go forward (along the set)');
      expect(f.params['formation'], 'asCouples');
      expect(f.params['goBack'], isFalse);
      expect(f.note, 'along the set');
    });

    // Taxonomy v41 (#2808): a shape no token names, or a subject in place of
    // a formation, is the `custom` formation in the line's own words.
    for (final (line, words, goBack, note) in const [
      (
        'In lines of eight, go forward and back',
        'in lines of eight',
        true,
        null,
      ),
      (
        'In lines of five at sides, go forward and back',
        'in lines of five at sides',
        true,
        null,
      ),
      (
        'In lines of five at sides, go forward',
        'in lines of five at sides',
        false,
        null,
      ),
      (
        'In diagonal lines of four, go forward and back',
        'in diagonal lines of four',
        true,
        null,
      ),
      (
        'In other diagonal lines of four, go forward and back',
        'in other diagonal lines of four',
        true,
        null,
      ),
      (
        'In a double square, go forward and back',
        'in a double square',
        true,
        null,
      ),
      ('In two big rings, go forward', 'in two big rings', false, null),
      (
        'In two concentric circles, go forward and back (facing center of circle)',
        'in two concentric circles',
        true,
        'facing center of circle',
      ),
      ('In a line of two, go forward and back', 'in a line of two', true, null),
      ('Ones go forward and back', 'ones', true, null),
      // The scrub writes a role as its token, as custom text stores it.
      ('Women go forward', 'role2s', false, null),
      ('Men go forward and back', 'role1s', true, null),
      (
        'Top and bottom couple go forward and back (along the set)',
        'top and bottom couple',
        true,
        'along the set',
      ),
      (
        'Individually, go forward and back (role1s out and back; role2s in and back)',
        'individually',
        true,
        'role1s out and back; role2s in and back',
      ),
      // Not corpus wording: a size no token names.
      (
        'In lines of seven, go forward and back',
        'in lines of seven',
        true,
        null,
      ),
    ]) {
      test('"$line" is a custom formation in its own words', () {
        final f = _parse(line);
        expect(f.move, 'forward_and_back');
        expect(f.params['formation'], 'custom');
        expect(f.params['formationText'], words);
        expect(f.params['goBack'], goBack ? isNull : isFalse);
        expect(f.note, note);
        expect(contraTaxonomy.validateFigure(f), isEmpty);
      });
    }

    for (final line in const [
      // Not corpus wording: a ring of an odd size is no set's ring.
      'In a ring of five, go forward and back',
      // Not corpus wording: the corpus writes a ring's size in words only.
      'In a ring of 6, go forward and back',
      // Not corpus wording: a phrase the custom formation does not list.
      'Partners go forward and back',
      'Balance and swing, go forward',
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

  test('through the importer, a forward and back is the core of a while', () {
    final draft = CallersBoxAdapter().parse(
      RawRecord(
        source: ProvenanceSource.callersbox,
        externalId: '2',
        permission: 'full',
        payload: jsonEncode({
          'ID': '2',
          'Name': 'Not corpus',
          'Permission': 'full',
          'FormationBase': 'Improper',
          'phrases': [
            {
              'name': 'A1',
              'figures': [
                '(8) In lines of four, go forward and back while partner '
                    'roll away (W roll L, M side-step R)',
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
    expect(figures, hasLength(1));
    final f = figures.single;
    expect(f.isModifier, isTrue);
    expect(f.beats, 8);
    expect(f.subFigures.map((s) => s.move), ['forward_and_back', 'roll_away']);
    expect(f.subFigures.first.params['formation'], 'linesOfFour');
    expect(draft.quality.customFigures, 0);
  });
}
