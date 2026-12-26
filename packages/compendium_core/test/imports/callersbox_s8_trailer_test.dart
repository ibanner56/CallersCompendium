/// Survey family S8: a Caller's Box line that is one recognised figure and
/// a relational trailer that reads as nothing (`Ones cast down to bottom,
/// inverting lines. Others follow`) is that figure, the trailer its note.
///
/// - The maintainer asked for it on 2026-12-12: "make a parser fix to accept
///   those lines with the declined trailer passed through to a note on the
///   recognized figure".
/// - The agent's calls, each tested here: the trailer must be relational
///   an allowlist (one return to a place after a star, hey, dolphin hey or
///   swing; or dancers following after a cast, lead or figure eight,
///   separating, and positions such as `past threes`), so
///   a trailer holding anything else declines and no figure hides in a
///   note; `Follows` (the Leads/Follows role) is
///   not the verb. `continued` stays custom (the maintainer confirmed,
///   2026-12-12).
///
/// Each wording is quoted from the corpus with a dance id that writes it,
/// unless marked "Not corpus wording".
library;

import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

List<Figure> _lines(String line, [int beats = 8]) =>
    parseFigureLines(line, beats: beats, frontEnd: tcbFigureFrontEnd);

Figure _one(String line, [int beats = 8]) {
  final figures = _lines(line, beats);
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

void _expectCustom(String line) {
  final figures = _lines(line);
  expect(figures, hasLength(1), reason: line);
  expect(figures.single.isCustom, isTrue, reason: line);
}

void main() {
  group('a figure and a relational trailer', () {
    for (final (id, line, move, who, note) in const [
      (
        '1045',
        'Ones cast down to bottom, inverting lines. Others follow',
        'cast',
        'ones',
        'inverting lines; Others follow',
      ),
      (
        '7920',
        'Twos lead up. Ones follow',
        'up_the_hall',
        'twos',
        'Ones follow',
      ),
      (
        '10766',
        'Twos cast down, ones follow (past threes)',
        'cast',
        'twos',
        'ones follow (past threes)',
      ),
      (
        '18748',
        'Threes cast down to bottom, following twos',
        'cast',
        'threes',
        'following twos',
      ),
      (
        '15429',
        'Partner swing (in center); twos separate',
        'swing',
        'partners',
        'in center; twos separate',
      ),
      (
        '1025',
        'Ones lead down (past N1); separate',
        'down_the_hall',
        'ones',
        'past N1; separate',
      ),
      (
        '17521',
        'Hey (SRNR;1L;NR;2L;SRNR;1L;NR;2L); return to original places',
        'hey',
        null,
        'return to original places',
      ),
    ]) {
      test('dance $id: "$line"', () {
        final f = _one(line);
        expect(f.move, move);
        if (who != null) expect(f.params['who'], who);
        expect(f.note, note);
        expect(f.beats, 8);
      });
    }
  });

  test('a trailer clause in parentheses after a comma', () {
    // Not corpus wording: `, (` is a cut inside a cut.
    final f = _one('Twos lead up. Ones follow, (past threes)');
    expect(f.move, 'up_the_hall');
    expect(f.note, 'Ones follow, (past threes)');
  });

  group('declines', () {
    test('a trailer that is not relational (agent\'s call)', () {
      // Dance 16834.
      _expectCustom('Partner swing (in center); finish indecent');
      // Not corpus wording.
      _expectCustom('Partner swing; bend the line');
    });

    test('a trailer holding a figure of its own (agent\'s call)', () {
      // Dances 10348 and 12994.
      _expectCustom('role1s go forward; turn alone; return; form long wave');
      _expectCustom(
        'Ones go down outside (past threes). Twos pass through across (2R); '
        'follow',
      );
    });

    test('"(continued)" marks a figure begun before (the maintainer)', () {
      // Not corpus wording: dance 11112 writes `Ones modified turn contra
      // corners (continued)`, which has no relational word. Read as a
      // figure, the dance would do it twice.
      _expectCustom('Ones lead down (continued); separate');
    });

    test('a trailer clause that is a figure, anywhere in it', () {
      // Not corpus wording, each shape the review found.
      for (final line in const [
        'Ones cast down; twos separate; Partner swing; others follow',
        'Ones cast down, twos follow, neighbor swing, others follow',
        'Ones swing; twos separate and cast down',
        'Twos lead up. Ones follow and swing',
        'Ones cast down; others follow then swing',
        'Partner swing; others balance; return',
        'Partner swing; others allemande left; return',
        'Partner swing; others do si do; twos separate',
        'Partner swing; others chain; return',
        // The second review's: names no reader knows, ruled wordings, other
        // verbs, other subjects, other joiners.
        'Partner swing; others follow; mad robin',
        'Partner swing; others follow; contra corners',
        'Partner swing; separate. Forward and back',
        'Partner swing; return. Ladies chain over',
        'Partner swing; separate; bend the line',
        'Partner swing; separate; face up',
        'Ones lead down; separate; come up the outside',
        'Ones lead down; separate down the outside, return up the center',
        'Partner swing; ones arch, others follow',
        'Partner swing; couple one gypsy; others follow',
        'Partner swing; twos separate & swing',
        'Partner swing; twos separate / swing',
        'Partner swing; twos separate [ladies chain]',
        'Partner swing; Ns follow; then swing',
        // The third review's: a figure in the `[with …]` tail, and a bare
        // `return` after a travel figure, which is the trip back.
        'Partner swing; twos separate [with partner swing 8]',
        'Partner swing; twos separate [with ladies chain]',
        'Ones lead down; return',
        'role1s turn alone; return',
      ]) {
        _expectCustom(line);
      }
    });

    test('a trailer clause that travels on its own', () {
      // Dances 14757, 17413 and 16840.
      _expectCustom('Star left 1; person one cast right, others follow');
      _expectCustom(
        'Ones lead down. Others go up outside and follow ones down the center',
      );
      _expectCustom(
        'Heads go forward; separate; go around one; return to place; form '
        'lines at sides',
      );
    });

    test('a clause another ruling owns: fall back, finish', () {
      // Not corpus wording; dance 16840's sides line.
      _expectCustom('Partner swing; fall back to place');
      _expectCustom(
        'Sides pass through across; separate; go around one; finish behind '
        'head positions',
      );
    });

    test('a trailer with no relational clause', () {
      // Not corpus wording: positions alone are not S8's.
      _expectCustom('Partner swing; past threes; in center');
    });

    test('a trailer that is only the Leads/Follows role', () {
      // Not corpus wording: `Follows` names the follows, not the verb.
      _expectCustom('Ones cast down. Follows');
    });

    test('a shift in the trailer', () {
      // Not corpus wording: `twos move up` is a shift, and not on the
      // allowlist.
      for (final line in const [
        'Ones cast down; twos move up; others follow',
        'Ones cast down; twos separate; ones move down',
      ]) {
        final figures = _lines(line);
        expect(
          figures.any((f) => f.note?.contains('move') ?? false),
          isFalse,
          reason: line,
        );
      }
    });

    test('a return after a travel figure is the trip back', () {
      // Dance 3479 and dance 7175; the rest not corpus wording.
      for (final line in const [
        'Ones lead up; return to place. role1 two follow',
        'role1 one cast off, role2 two return to place',
        // `; return to place` exactly is a clause note the maintainer ruled
        // on, read before S8 (_noteEligibleClause); these are S8's wordings.
        'role1s go forward; return to original place',
        'Ones cast down to second place; return to original place',
        'Promenade across; return to original place',
      ]) {
        _expectCustom(line);
      }
    });

    test('another dancer\'s own return or trip', () {
      // Not corpus wording, each the sixth review's: the twos travel,
      // whatever the swing or star did.
      for (final line in const [
        'Partner swing; twos return to original place',
        'Partner swing; twos separate; return to original place',
        'Star left 1; others follow; return to original place',
        'Hey (WR;NL;MR;PL); twos separate, return to original places',
        'Partner swing; twos; return to original place',
        'Partner swing; twos follow to second place',
        'Star left 1; ones separate to progressed place',
        // The seventh review's: a place other than where they began.
        'Partner swing; return to progressed place',
        'Star left 1; return to progressed places',
        'Partner swing; return to next place',
        'Partner swing; return to middle',
      ]) {
        _expectCustom(line);
      }
    });

    test('the others moving up is a shift', () {
      // Dance 1262.
      _expectCustom('Ones sashay down (past twos; threes), others move up');
    });

    test('Re-check reads a `;` line as import does', () {
      // Not corpus wording: imported as a swing and a shift.
      final stored = customFigure(
        'Partner swing; twos move up',
        beats: 8,
        origin: CustomOrigin.importGap,
      );
      final result = reparseImportGapFigures([stored]);
      expect(
        result.figures.any((f) => f.note?.contains('move up') ?? false),
        isFalse,
      );
    });

    test('a line with no readable figure first', () {
      // Dance 1045.
      _expectCustom('Others lead up under arch');
    });

    test('a hostile line is bounded', () {
      // Not corpus wording.
      _expectCustom(
        'Ones cast down; ${List.filled(200, 'others follow').join('; ')}',
      );
    });

    test('a trailer over the length bound', () {
      // Not corpus wording. About 286 characters: over the bound on the
      // scrubbed line, under the raw line's, so this pins the scrubbed one.
      // The raw bound only spares the scrub on a hostile line; no output
      // depends on it.
      final line =
          'Ones cast down; ${List.filled(18, 'others follow').join('; ')}';
      expect(line.length, inInclusiveRange(241, 480));
      _expectCustom(line);
    });
  });

  test('not with the batch D qualifier readings off', () {
    // That reading promises how a `;` line read before them.
    expect(
      parseTcbFigureLinesWithoutQualifierNotes(
        'Twos lead up. Ones follow',
        beats: 8,
      ).single.isCustom,
      isTrue,
    );
  });

  group('every entry reads it', () {
    test('import keeps the phrase\'s beats', () async {
      final adapter = CallersBoxAdapter();
      final payload = jsonEncode({
        'ID': '9008',
        'Name': 'S8',
        'Permission': 'full',
        'phrases': [
          {
            'name': 'A1',
            'figures': [
              '(8) Ones cast down to bottom, inverting lines. Others follow',
              '(8) Twos lead up. Ones follow',
            ],
          },
        ],
      });
      final found = await adapter.discover(ImportRequest(payload: payload));
      final figures = figuresOf(
        adapter.parse(await adapter.fetch(found.single)).dance,
      );
      expect(figures.map((f) => f.move), ['cast', 'up_the_hall']);
      expect(figures.map((f) => f.beats), [8, 8]);
      expect(figures.last.note, 'Ones follow');
    });

    test('typed entry', () {
      final f = parseFigureLinesFanOut(
        'Twos lead up. Ones follow',
        beats: 8,
      ).single;
      expect(f.move, 'up_the_hall');
      expect(f.note, 'Ones follow');
    });

    test('Re-check upgrades a stored line', () {
      final stored = customFigure(
        'Twos lead up. Ones follow',
        beats: 8,
        origin: CustomOrigin.importGap,
      );
      final result = reparseImportGapFigures([stored]);
      expect(result.upgradedCount, 1);
      expect(result.figures.single.move, 'up_the_hall');
    });
  });
}
