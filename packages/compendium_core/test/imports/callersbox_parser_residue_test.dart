import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// Caller's Box wordings the 2026-12-09 corpus re-survey left in its parser-only
/// families: the move and its values were already in the contra taxonomy, and
/// only the line's wording kept it free text. Each line is corpus wording
/// unless it says otherwise.
Figure _parse(String line) =>
    parseFigureLine(line, frontEnd: tcbFigureFrontEnd)!;

void main() {
  group('a chain or orbit to a numbered shadow or corner', () {
    test('a chain to shadow S2 on a diagonal keeps its target as the note', () {
      final f = _parse('On right diagonal, role2s chain to shadow S2');
      expect(f.move, 'chain');
      expect(f.params['who'], 'role2s');
      expect(f.params['where'], 'rightDiagonal');
      expect(f.note, 'to shadow S2');
    });

    for (final (line, where, note) in const [
      ('On left diagonal, role2s chain to shadow S1', 'leftDiagonal', 'S1'),
      ('On right diagonal, role2s chain to shadow S-1', 'rightDiagonal', 'S-1'),
      ('On left diagonal, role2s chain to shadow S5', 'leftDiagonal', 'S5'),
      ('On left diagonal, role1s chain to shadow S1', 'leftDiagonal', 'S1'),
    ]) {
      test('"$line" is a chain', () {
        final f = _parse(line);
        expect(f.move, 'chain');
        expect(f.params['where'], where);
        expect(f.note, 'to shadow $note');
      });
    }

    test('a chain to corner C2 keeps the target and the annotation', () {
      final f = _parse('role2s chain to corner C2 (across the set)');
      expect(f.move, 'chain');
      expect(f.params['who'], 'role2s');
      expect(f.note, 'to corner C2; across the set');
    });

    test('an orbit to corner C1 keeps its target as the note', () {
      final f = _parse('role1s orbit counterclockwise 1/4 to corner C1');
      expect(f.move, 'orbit');
      expect(f.params['direction'], 'counterclockwise');
      expect(f.params['travel'], 0.25);
      expect(f.note, 'to corner C1');
    });

    test('another move to a numbered target stays as it read before', () {
      // Not corpus wording: a promenade's `to …` is its destination, which
      // has no numbered shadow, so it stays custom as before.
      expect(_parse('Partner promenade to shadow S4').isCustom, isTrue);
    });
  });

  group('do nothing', () {
    test('"Do nothing" is a stand still', () {
      expect(_parse('Do nothing').move, 'stand_still');
    });

    test('"Stand still" is a stand still', () {
      // Not corpus wording as a whole line: the move's own name.
      expect(_parse('Stand still').move, 'stand_still');
    });
  });

  group('a cast past couples', () {
    for (final (line, places) in const [
      ('Ones cast down to bottom (past twos and threes)', 2),
      ('Twos cast up (past ones and threes)', 2),
      ('Twos cast down (past top couple)', 1),
      ('Ones cast down (past top two couples)', 2),
    ]) {
      test('"$line" casts $places places', () {
        final f = _parse(line);
        expect(f.move, 'cast');
        expect(f.params['places'], places);
        expect(f.note, startsWith('past '));
      });
    }

    test('inverting lines is kept as the note', () {
      final f = _parse('Ones cast down to bottom, inverting lines');
      expect(f.move, 'cast');
      expect(f.params['destination'], 'bottom');
      expect(f.note, 'inverting lines');
    });
  });

  group('forward and back', () {
    test('with two-step is long lines with the step as the note', () {
      final f = _parse('In long lines, go forward and back with two-step');
      expect(f.move, 'long_lines');
      expect(f.params.containsKey('goBack'), isFalse);
      expect(f.note, 'two-step');
    });

    for (final (line, formation, note) in const [
      ('In a line of three, go forward and back', 'linesOfThree', null),
      (
        'In lines of four at sides, go forward and back [with N2]',
        'inLinesAtSides',
        'with N2',
      ),
      (
        'In lines of four at "heads", go forward and back',
        'inLinesAtHeads',
        null,
      ),
    ]) {
      test('"$line" is $formation', () {
        final f = _parse(line);
        expect(f.move, 'forward_and_back');
        expect(f.params['formation'], formation);
        expect(f.note, note);
      });
    }
  });

  group('a whole hey written "Hey 1"', () {
    test('the pass list gives pass1 and the numbered neighbours pass2', () {
      // The maintainer's reading (2026-12-09): `(WR;N2L;MR;PL)` is pass1
      // role2s and pass2 nextNeighbors.
      final f = _parse('On left diagonal, hey 1 (WR;N2L;MR;PL;WR;N2L;MR;PL~)');
      expect(f.move, 'hey');
      expect(f.params['length'], 'full');
      expect(f.params['pass1'], 'role2s');
      expect(f.params['pass2'], 'nextNeighbors');
      expect(f.params['where'], 'leftDiagonal');
    });

    test('a trailing straightening out is kept as the note', () {
      final f = _parse(
        'On left diagonal, hey (MR;N2L;WR;PL;MR;N2L;WR), straightening out',
      );
      expect(f.move, 'hey');
      expect(f.params['pass1'], 'role1s');
      expect(f.params['pass2'], 'nextNeighbors');
      expect(f.params['where'], 'leftDiagonal');
      expect(f.note, 'straightening out');
    });

    test('N0 is the previous neighbours', () {
      final f = _parse('On right diagonal, hey 1 (WR;N0L;MR;PL;WR;N0L;MR)');
      expect(f.params['length'], 'full');
      expect(f.params['pass2'], 'prevNeighbors');
    });
  });

  group('a shift after a comma is a meanwhile', () {
    test('the comma joins two halves as || does', () {
      // The maintainer (2026-12-09): this is a meanwhile, as `Women allemande
      // right 3/4 || Men shift left` (Mary Cay's Reel) already reads.
      final figures = parseFigureLines(
        'On right diagonal, role1s allemande left 1 & 1/2, role2s shift right',
        beats: 8,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(figures, hasLength(1));
      final f = figures.single;
      expect(f.move, 'meanwhile');
      expect(f.subFigures.map((s) => s.move), ['allemande', 'shift']);
      expect(f.subFigures.last.params['who'], 'role2s');
      expect(f.subFigures.last.params['direction'], 'right');
    });

    test('a line whose first half does not read stays as it was', () {
      // `Circulate 1/2:` names the whole figure, so neither half is it alone.
      final figures = parseFigureLines(
        'Circulate 1/2: role2s walk forward, role1s shift right',
        beats: 4,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(figures.single.isCustom, isTrue);
    });
  });
}
