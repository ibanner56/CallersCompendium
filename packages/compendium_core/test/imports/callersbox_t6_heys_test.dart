import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// Caller's Box hey wordings the maintainer marked "Parser fix" on the
/// 2026-12-10 custom-figure survey (rows 6, 12 and 26: hey pass codes,
/// ricochet heys and dolphin heys). Each line is corpus wording unless it
/// says "Not corpus wording"; the corpus writes `Men` and `Women`, which the
/// scrubber reads as `role1s` and `role2s`, and keeps pass codes (`WR`, `M2L`)
/// as written.

/// The figures of one line read on its own through the Caller's Box front end
/// (a `;` line is split as the importer splits it).
List<Figure> _parse(String line) =>
    parseFigureLines(line, beats: 8, frontEnd: tcbFigureFrontEnd);

Figure _one(String line) {
  final figures = _parse(line);
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

void _expectCustom(String line) {
  final figures = _parse(line);
  expect(figures, hasLength(1), reason: line);
  expect(figures.single.move, 'custom', reason: line);
}

/// The figures of [lines], one phrase, read through the whole Caller's Box
/// importer, so its cross-line passes run.
Future<List<Figure>> _import(List<String> lines) async {
  final payload = jsonEncode({
    'ID': '42',
    'Name': 'Test Dance',
    'Permission': 'full',
    'phrases': [
      {'name': 'A1', 'figures': lines},
    ],
  });
  final adapter = CallersBoxAdapter();
  final discovered = await adapter.discover(ImportRequest(payload: payload));
  final raw = await adapter.fetch(discovered.single);
  return figuresOf(adapter.parse(raw).dance);
}

Future<Figure> _importOne(String line) async {
  final figures = await _import(['(8) $line']);
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

/// The figures of [line] as typed entry and Re-check read it: every source
/// front end, demoting a reading that leaves words unread.
List<Figure> _typed(String line) =>
    parseFigureLinesFanOut(line, beats: 8, demoteNoteTails: true);

void main() {
  group('typed entry and Re-check', () {
    for (final (line, move) in const [
      ('Hey 1/2 (P pull by R;ML;NR;WL)', 'hey'),
      ('Hey 3/4 (WR;NL;MR;PL;WR;NL) (along the set)', 'hey'),
      ('Modified hey (WR;PL;MR;NL;WR;PL;MR;NL~)', 'hey'),
      ('Ricochet hey (NR;2 ricochet;NR;1L;SRNR;2 ricochet;SRNR;1L)', 'hey'),
      ('Dolphin hey (ones pass W2L to begin)', 'dolphin_hey'),
      ('Dolphin hey (twos pass W1L to begin) [with N2]', 'dolphin_hey'),
    ]) {
      test('read "$line" as the import does', () {
        final typed = _typed(line);
        expect(typed.map((f) => f.move), [move]);
        expect(typed.single.params, _one(line).params);
        expect(typed.single.note, _one(line).note);
      });
    }

    // A note that opens with an amount, on a figure with no amount param, is
    // an amount the reading did not take (#1971), so these are read only when
    // a Caller's Box dance is imported, as `Hey 1/8 (WR)` already was.
    for (final line in const [
      'Dolphin hey 1 & 1/6 (ones pass W2L to begin) [with N2]',
      'Hey (1 pull by R;NL;2R;SRNL;1R;NL;2R;SRNL)',
      'Hey 1/8 (WR) (along the set)',
      'Hey 5/8 (WL;PR;ML;NR;WL)',
      // A diagonal before the amount: typed entry still keeps it as text.
      'On left diagonal, dolphin hey 1 & 1/6 (ones pass W2L to begin)',
    ]) {
      test('keep "$line" as text', () {
        expect(_typed(line).map((f) => f.move), ['custom']);
      });
    }

    test(
      'a CSV import reads a dolphin hey with a diagonal before its amount',
      () {
        // CSV import does not demote a note tail; the note then opens with the
        // diagonal, not the amount.
        final csv = parseFigureLinesFanOut(
          'On left diagonal, dolphin hey 1 & 1/6 (ones pass W2L to begin)',
          beats: 8,
        );
        expect(csv.map((f) => f.move), ['dolphin_hey']);
        expect(csv.single.note, 'on left diagonal; 1 & 1/6');
      },
    );

    const pastWhole =
        'Ricochet hey 1 & 1/4 (M ricochet;NR;W ricochet;NR;M ricochet;NR;'
        'W ricochet;NR;ML)';

    test('typed entry splits a hey past one whole hey when both read', () {
      expect(_typed(pastWhole).map((f) => f.move), ['hey', 'hey']);
    });

    test('typed entry keeps the line as text when the second hey does not '
        'read', () {
      // Corpus-shaped: a lone ricochet is no quarter hey.
      expect(
        _typed(
          'Ricochet hey 1 & 1/4 (M ricochet;NR;W ricochet;NR;M ricochet;NR;'
          'W ricochet;NR;M ricochet)',
        ).map((f) => f.move),
        ['custom'],
      );
    });

    test('Re-check, one figure per line, never splits it', () {
      expect(parseFigureLineFanOut(pastWhole, beats: 8)?.move, 'custom');
    });
  });

  group('row 6: a pull by in a hey\'s pass list', () {
    test('the first pass a pull by: its dancer and hand, noted', () {
      final f = _one('Hey (N pull by L;WR;PL;MR;NL;WR;PL;MR;NL~)');
      expect(f.move, 'hey');
      expect(f.params['pass1'], 'neighbors');
      expect(f.params['shoulder'], 'left');
      expect(f.params['pass2'], 'role2s');
      expect(f.params['length'], 'full');
      expect(f.note, 'N pull by L; last pass partial');
    });

    for (final (line, pass1, shoulder, pass2, length, note) in const [
      (
        'Hey 1/2 (P pull by R;ML;NR;WL)',
        'partners',
        'right',
        'role1s',
        'half',
        'P pull by R',
      ),
      (
        'Hey 1/2 (W pull by L;PR;ML)',
        'role2s',
        'left',
        'partners',
        'half',
        'W pull by L',
      ),
      (
        'Hey (M pull by L;N2R;WL;PR;ML;N2R;WL)',
        'role1s',
        'left',
        'nextNeighbors',
        'full',
        'M pull by L',
      ),
      (
        'Hey 1/2 (N2 pull by L;WR;PL;MR)',
        'nextNeighbors',
        'left',
        'role2s',
        'half',
        'N2 pull by L',
      ),
      (
        'Hey (1 pull by R;NL;2R;SRNL;1R;NL;2R;SRNL)',
        'ones',
        'right',
        'neighbors',
        'full',
        '1 pull by R',
      ),
    ]) {
      test('"$line"', () {
        final f = _one(line);
        expect(f.move, 'hey');
        expect(f.params['pass1'], pass1);
        expect(f.params['shoulder'], shoulder);
        expect(f.params['pass2'], pass2);
        expect(f.params['length'], length);
        expect(f.note, note);
      });
    }

    test('reads the same when the whole dance is imported', () async {
      final f = await _importOne('Hey 1/2 (P pull by R;WL;NR;ML)');
      expect(f.move, 'hey');
      expect(f.params['pass1'], 'partners');
      expect(f.params['pass2'], 'role2s');
      expect(f.note, 'P pull by R');
    });

    test('a pull by on a dancer the hey cannot name stays custom', () {
      // `women pull by left` inside the list: the scrubbed word `role2s` is
      // not a pass code.
      _expectCustom(
        'Ricochet hey (M ricochet;PR;W ricochet;PR;M ricochet;PR; women pull '
        'by left)',
      );
    });

    test('a pull by with no hand stays custom', () {
      // Not corpus wording.
      _expectCustom('Hey 1/2 (N pull by;WR;PL;MR)');
    });

    test(
      'a pull by whose hand breaks the shoulder alternation stays custom',
      () {
        // Not corpus wording: `N pull by R` then `WR` passes the same shoulder
        // twice running.
        _expectCustom('Hey 1/2 (N pull by R;WR;PL;MR)');
      },
    );
  });

  group('row 6: a trailing "(along the set)" or "(across …)"', () {
    for (final (line, where, length) in const [
      (
        'Hey 3/4 (WR;NL;MR;PL;WR;NL) (along the set)',
        'along',
        'betweenHalfAndFull',
      ),
      ('Hey (WR;NL;MR;PL;WR;NL;MR;PL~) (along the set)', 'along', 'full'),
      ('Hey 1/2 (WR;PL;MR) (across the set)', 'across', 'half'),
      ('Hey 1/2 (WR;NL;MR;PL~) (along the set)', 'along', 'half'),
    ]) {
      test('"$line" sets where', () {
        final f = _one(line);
        expect(f.move, 'hey');
        expect(f.params['where'], where);
        expect(f.params['length'], length);
        expect(f.params['pass1'], 'role2s');
        expect(f.params['shoulder'], 'right');
      });
    }

    test('"(across the hall)" is across', () {
      // Not corpus wording: the corpus's one `(across the hall)` hey has
      // bare `L`/`R` codes, which stay custom (below).
      final f = _one('Hey 1/2 (WR;PL;MR;NL) (across the hall)');
      expect(f.move, 'hey');
      expect(f.params['where'], 'across');
    });

    test('a diagonal and a stated direction together stay custom', () {
      // Not corpus wording.
      _expectCustom('On left diagonal, hey 1/2 (WR;PL;MR;NL) (along the set)');
    });

    test('any other trailing parenthetical stays custom', () {
      _expectCustom(
        'Hey 1/2 (W2+M3R;L;W1+W3R;L) (along the set, on role2s\'s side) '
        '[with role2s and M3]',
      );
    });

    test('an eighth of a hey along the set is a pass by along', () {
      final f = _one('Hey 1/8 (WR) (along the set)');
      expect(f.move, 'pass_by');
      expect(f.params['who'], 'role2s');
      expect(f.params['shoulder'], 'right');
      expect(f.params['where'], 'along');
      expect(f.note, '1/8 hey');
    });

    test('an eighth of a hey keeps a "[with N2]" as its note', () {
      final f = _one('Hey 1/8 (WL) [with N2]');
      expect(f.move, 'pass_by');
      expect(f.params['who'], 'role2s');
      expect(f.params['shoulder'], 'left');
      expect(f.note, '1/8 hey; with N2');
    });

    test('an eighth of a hey with any other annotation stays custom', () {
      // Not corpus wording.
      _expectCustom('Hey 1/8 (WR) (role1s begin by looping left)');
      _expectCustom('Hey 1/8 (WR) [with whoever]');
    });
  });

  group('row 6: "Modified hey"', () {
    test('is the hey, noted "modified"', () {
      final f = _one('Modified hey (WR;PL;MR;NL;WR;PL;MR;NL~)');
      expect(f.move, 'hey');
      expect(f.params['pass1'], 'role2s');
      expect(f.params['length'], 'full');
      expect(f.note, 'modified; last pass partial');
    });

    test('"modified" followed by no word stays custom', () {
      // Not corpus wording.
      _expectCustom('Hey modified (WR;PL;MR;NL)');
    });
  });

  group('row 6: pass codes that stay custom', () {
    for (final line in const [
      // No dancer token: `N6`, `?`, bare `R`/`L`.
      'Hey 1/2 (WR;N6L;MR;SL~)',
      'Hey 1/2 (?L;?R;?L)',
      'Hey 1/2 (NR;L;R;L) (across the hall)',
      'Hey 1/2 (R;L;R;L) (across the set)',
      // A compound `SRN2R` code.
      'Hey 1/2 (N2R;2L;SRN2R;1L)',
      // `A // B (dancer's choice)` alternatives: every one in the corpus also
      // carries a `?` code.
      'Hey (ML//M ricochet;?R;WL//W ricochet;?R;ML//M ricochet;?R;'
          'WL//W ricochet;?R~) (dancer\'s choice)',
    ]) {
      test('"$line"', () => _expectCustom(line));
    }
  });

  group('row 6: a hey longer than one whole hey', () {
    // The maintainer, 2026-12-10: split it into two heys, one full and one
    // for the rest; if the second stays custom, that is looked at later.
    const line =
        'Ricochet hey 1 & 1/4 (M ricochet;NR;W ricochet;NR;M ricochet;NR;'
        'W ricochet;NR;ML)';

    test('"$line" is a full ricochet hey, then a quarter hey', () {
      final figures = _parse(line);
      expect(figures.map((f) => f.move), ['hey', 'hey']);
      final full = figures.first.params;
      expect(full['length'], 'full');
      expect(full['pass1'], 'role1s');
      expect(full['pass2'], 'neighbors');
      for (final slot in ['rico1', 'rico2', 'rico3', 'rico4']) {
        expect(full[slot], isTrue, reason: slot);
      }
      final rest = figures.last.params;
      expect(rest['length'], 'lessThanHalf');
      expect(rest['pass1'], 'role1s');
      expect(rest['shoulder'], 'left');
    });

    test('a whole dance shares the beats by passes', () async {
      // Corpus beats: nine passes in sixteen beats, eight of them the full
      // hey's.
      final figures = await _import(['(16) $line']);
      expect(figures.map((f) => f.move), ['hey', 'hey']);
      expect(figures.map((f) => f.beats), [14, 2]);
    });

    test('a short line still leaves the second hey a beat', () {
      final figures = parseFigureLines(
        line,
        beats: 4,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(figures.map((f) => f.beats), [3, 1]);
    });

    test('the progression mark goes on the second hey', () {
      final figures = parseFigureLines(
        line,
        beats: 16,
        progression: true,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(figures.map((f) => f.progression), [false, true]);
    });

    test('a second ricochet hey reads too', () {
      // Corpus wording.
      final figures = _parse(
        'Ricochet hey 1 & 1/4 (W ricochet;PL;M ricochet;PL;W ricochet;PL;'
        'M ricochet;PL;WR)',
      );
      expect(figures.map((f) => f.move), ['hey', 'hey']);
      expect(figures.first.params['pass1'], 'role2s');
      expect(figures.first.params['rico4'], isTrue);
      expect(figures.last.params['length'], 'lessThanHalf');
    });

    test('a remainder of a whole hey or more stays custom', () {
      // Not corpus wording: sixteen passes are two whole heys, not one and a
      // quarter.
      _expectCustom(
        'Hey 1 & 1/4 (WR;PL;MR;NL;WR;PL;MR;NL;WR;PL;MR;NL;WR;PL;MR;NL)',
      );
    });

    test('a list with no pass left for the second hey stays custom', () {
      // Corpus wording: eight passes for one and a quarter heys.
      _expectCustom(
        'Ricochet hey 1 & 1/4 (M ricochet;NR;W ricochet;NR;M ricochet;NR;'
        'W ricochet;NR)',
      );
    });

    test('a first hey that does not read keeps the whole line custom', () {
      // Not corpus wording: the first eight passes do not alternate.
      _expectCustom('Hey 1 & 1/4 (WR;PL;MR;NR;WR;PL;MR;NL;WR)');
    });
  });

  group('row 6: five and seven eighths of a hey', () {
    // The maintainer, 2026-12-10: between half and full, the fraction kept
    // as a note.
    for (final (line, fraction) in const [
      ('Hey 5/8 (WL;PR;ML;NR;WL)', '5/8'),
      ('Hey 5/8 (ML;PR;WL;NR;ML)', '5/8'),
      ('Hey 5/8 (NL;WR;SL;MR;NL)', '5/8'),
      // Not corpus wording: the corpus's one 7/8 hey uses couple codes.
      ('Hey 7/8 (WL;PR;ML;NR;WL;PR;ML)', '7/8'),
    ]) {
      test('"$line" is between half and full, noted $fraction', () {
        final f = _one(line);
        expect(f.move, 'hey');
        expect(f.params['length'], 'betweenHalfAndFull');
        expect(f.note, fraction);
      });
    }

    for (final line in const [
      // Two fractions.
      'Hey 1/2 5/8 (WL;PR;ML;NR;WL)',
      // Corpus wording: couple codes the hey cannot name.
      'Hey 7/8 (2+3L;R;1+4L;R;2+3L;R;1+4L) (along the set)',
    ]) {
      test('"$line" stays custom', () => _expectCustom(line));
    }
  });

  group('row 12: ricochet heys', () {
    test('a twos ricochet on the ones-and-twos hey', () {
      final f = _one(
        'Ricochet hey (1R;SRNL;2 ricochet;SRNL;1R;NL;2 ricochet;NL)',
      );
      expect(f.move, 'hey');
      expect(f.params['pass1'], 'ones');
      expect(f.params['shoulder'], 'right');
      expect(f.params['pass2'], 'sameRoles');
      expect(f.params['length'], 'full');
      expect(f.params['rico2'], isTrue);
      expect(f.params['rico4'], isTrue);
      expect(f.params.containsKey('rico1'), isFalse);
      expect(f.params.containsKey('rico3'), isFalse);
    });

    test('both couples ricochet on a half hey', () {
      final f = _one('Ricochet hey 1/2 (2 ricochet;SRNR;1 ricochet;SRNR)');
      expect(f.move, 'hey');
      expect(f.params['pass1'], 'twos');
      expect(f.params['shoulder'], 'left');
      expect(f.params['length'], 'half');
      expect(f.params['rico1'], isTrue);
      expect(f.params['rico2'], isTrue);
    });

    test('a ricochet on the second centre pass', () {
      final f = _one('Ricochet hey 1/2 (1L;NR;2 ricochet)');
      expect(f.move, 'hey');
      expect(f.params['pass1'], 'ones');
      expect(f.params['rico2'], isTrue);
      expect(f.params.containsKey('rico1'), isFalse);
    });

    test('a list that opens with the ends pass counts the centre passes', () {
      final f = _one(
        'Ricochet hey (NR;2 ricochet;NR;1L;SRNR;2 ricochet;SRNR;1L)',
      );
      expect(f.move, 'hey');
      expect(f.params['pass1'], 'neighbors');
      expect(f.params['pass2'], 'twos');
      expect(f.params['shoulder'], 'right');
      expect(f.params['rico1'], isTrue);
      expect(f.params['rico3'], isTrue);
      expect(f.params.containsKey('rico2'), isFalse);
      expect(f.params.containsKey('rico4'), isFalse);
    });

    for (final (line, length, ricos) in const [
      ('Ricochet hey 1/2 (PR;W ricochet;PR;ML)', 'half', ['rico1']),
      ('Ricochet hey 1/4 (PR;W ricochet)', 'lessThanHalf', ['rico1']),
      ('Ricochet hey 1/2 (NR;WL;PR;M ricochet)', 'half', ['rico2']),
      (
        'Ricochet hey (PL;WR;NL;MR;PL;W ricochet;PL;M ricochet;PL)',
        'full',
        ['rico3', 'rico4'],
      ),
    ]) {
      test('"$line"', () {
        final f = _one(line);
        expect(f.move, 'hey');
        expect(f.params['length'], length);
        for (final r in ['rico1', 'rico2', 'rico3', 'rico4']) {
          expect(f.params[r] == true, ricos.contains(r), reason: r);
        }
      });
    }

    test('a ricochet hey along the set', () {
      final f = _one('Ricochet hey 1/2 (WR;PL;M ricochet;PL~) (along the set)');
      expect(f.move, 'hey');
      expect(f.params['where'], 'along');
      expect(f.params['rico2'], isTrue);
      expect(f.note, 'last pass partial');
    });

    test('reads the same when the whole dance is imported', () async {
      final f = await _importOne(
        'Ricochet hey (2L;SRNR;1 ricochet;SRNR;2 ricochet;SRNR;1L;NR~)',
      );
      expect(f.move, 'hey');
      expect(f.params['pass1'], 'twos');
      expect(f.params['rico2'], isTrue);
      expect(f.params['rico3'], isTrue);
    });

    test('a ricochet naming the wrong dancers for its pass stays custom', () {
      // Not corpus wording: the second centre pass is the women's, not the
      // men's again.
      _expectCustom('Ricochet hey 1/2 (M ricochet;NR;M ricochet;NR)');
      _expectCustom('Ricochet hey 1/2 (NR;1 ricochet;NR;1 ricochet)');
    });

    test('a ricochet after a first pass by corners stays custom', () {
      // Not corpus wording. The display takes the first pass's pair, the
      // first corners, as the centre pair, so a ricochet stored for the ones
      // would be shown as the corners'.
      _expectCustom('Ricochet hey 1/2 (C1R;1 ricochet;C1R;2L)');
    });

    test('a ricochet by dancers who are not a centre pair stays custom', () {
      // Not corpus wording.
      _expectCustom('Ricochet hey 1/2 (WR;N ricochet;MR;PL)');
    });

    for (final line in const [
      // A bare role ricochet names no hey.
      'Women ricochet',
      'Men ricochet',
      // One ricochet is not an eighth of a hey's pass by.
      'Ricochet hey 1/8 (W ricochet)',
      // Prose inside the pass list.
      'Ricochet hey 1/2 (M ricochet;NR;W ricochet to the left across the set;'
          'PR~)',
    ]) {
      test('"$line" stays custom', () => _expectCustom(line));
    }
  });

  group('contra corners in a pass list', () {
    for (final (line, pass1, pass2, shoulder) in const [
      // Dance 2351.
      (
        'Hey (1CR;SRNL;2CR;PL;1CR;SRNL;2CR)',
        'firstCorners',
        'sameRoles',
        'right',
      ),
      // Dance 4284.
      ('Hey 1/2 (PR;2CL;SRNR;1CL)', 'partners', 'secondCorners', 'right'),
    ]) {
      test('"$line" names them', () {
        final f = _one(line);
        expect(f.move, 'hey');
        expect(f.params['pass1'], pass1);
        expect(f.params['pass2'], pass2);
        expect(f.params['shoulder'], shoulder);
        expect(f.note, isNull);
      });
    }

    for (final (line, pass1, ricochets) in const [
      // Dance 7116.
      ('Ricochet hey 1/2 (2CL;PR;1C ricochet)', 'secondCorners', ['rico2']),
      // Dance 9691.
      (
        'Ricochet hey (2CR;PL;1C ricochet;PL;2C ricochet;PL;1CR;SRNL~)',
        'secondCorners',
        ['rico2', 'rico3'],
      ),
    ]) {
      test('"$line" says when each pair ricochets', () {
        final f = _one(line);
        expect(f.move, 'hey');
        expect(f.params['pass1'], pass1);
        expect([
          for (final slot in ['rico1', 'rico2', 'rico3', 'rico4'])
            if (f.params[slot] == true) slot,
        ], ricochets);
      });
    }

    test('a code the hey has no dancers for stays custom', () {
      // Dance 2849.
      _expectCustom(
        'Hey (NL;2R;SRNL;1SR;NL;2R;SRNL;1SR~) [with twos, W1, and N2 M1]',
      );
    });
  });

  group('a remark after a hey is its note', () {
    for (final (line, note) in const [
      // Dance 16332.
      (
        'Hey (WR;N2L;MR;PL;WR;N2L;MR) (role1s begin by looping left)',
        '(role1s begin by looping left)',
      ),
      // Dance 13267.
      ('Hey 1/2 (1R;SRNL;2R;NL); finish progressed', 'finish progressed'),
      // Dance 5746.
      ('Hey (ML;PR;WL;N2R;ML;PR;WL); stay with N2', 'stay with N2'),
      // Dance 19493.
      (
        'Hey 1/2 (N1L;MR;PL;WR); finish in column of four',
        'finish in column of four',
      ),
      // Dance 794.
      (
        'Hey (WR;SL;MR;N2L;WR;SL;MR) [with shadow]; '
            'form left diagonal wave of four',
        'with shadow; form left diagonal wave of four',
      ),
    ]) {
      test('"$line"', () {
        final f = _one(line);
        expect(f.move, 'hey');
        expect(f.note, note);
      });
    }

    for (final line in const [
      // Dance 5035: what one dancer does next.
      'Hey 1/2 (1R;NL;2R;SRNL); role2 one go down between twos',
      // Dance 10414: a wave of four is a figure of its own.
      'Hey (ML;NR;WL;PR;ML;NR;WL;PR); '
          'form wave of four without hands (PR,ML)',
      // Dance 2880: one dancer leaves the hey.
      'Hey 1/2 (WR;PL;MR;NL) (M1 skips last pass of hey, instead looping '
          'right)',
    ]) {
      test('"$line" stays custom', () => _expectCustom(line));
    }
  });

  group('row 26: dolphin heys', () {
    test('"(ones pass W2L to begin)" fills who, whom and shoulder', () {
      final f = _one('Dolphin hey (ones pass W2L to begin)');
      expect(f.move, 'dolphin_hey');
      expect(f.params['who'], 'ones');
      expect(f.params['whom'], 'twosRole2');
      expect(f.params['shoulder'], 'left');
      expect(f.note, isNull);
    });

    for (final (line, who, whom, shoulder, note) in const [
      (
        'Dolphin hey 1 & 1/6 (twos pass W1R to begin) [with N2]',
        'twos',
        'onesRole2',
        'right',
        '1 & 1/6; with N2',
      ),
      (
        'Dolphin hey 1 & 1/6 (ones pass W2R to begin)',
        'ones',
        'twosRole2',
        'right',
        '1 & 1/6',
      ),
      (
        'Dolphin hey 1 & 2/3 (ones pass M2R to begin) [with N3]',
        'ones',
        'twosRole1',
        'right',
        '1 & 2/3; with N3',
      ),
      (
        'Dolphin hey 1 (role2s pass M1L to begin)',
        'role2s',
        'onesRole1',
        'left',
        '1',
      ),
      (
        'Dolphin hey 1/6 (twos pass W1R to begin)',
        'twos',
        'onesRole2',
        'right',
        '1/6',
      ),
    ]) {
      test('"$line"', () {
        final f = _one(line);
        expect(f.move, 'dolphin_hey');
        expect(f.params['who'], who);
        expect(f.params['whom'], whom);
        expect(f.params['shoulder'], shoulder);
        expect(f.note, note);
      });
    }

    test('"; face N2" after it is kept as the note', () {
      final f = _one('Dolphin hey (ones pass W2R to begin); face N2');
      expect(f.move, 'dolphin_hey');
      expect(f.params['whom'], 'twosRole2');
      expect(f.note, 'face N2');
    });

    test('a diagonal before it is a note, with the contra corners', () {
      final f = _one(
        'On left diagonal, dolphin hey 1/2 (ones pass W2R to begin) '
        '[with second contra corners]',
      );
      expect(f.move, 'dolphin_hey');
      expect(f.params['who'], 'ones');
      expect(f.params['whom'], 'twosRole2');
      expect(f.params['shoulder'], 'right');
      expect(f.params.containsKey('where'), isFalse);
      expect(f.note, 'on left diagonal; 1/2; with second contra corners');
    });

    test('a corners bracket naming its dancers keeps them in the note', () {
      final f = _one(
        'On right diagonal, dolphin hey 1/2 (twos pass W1L to begin) '
        '[with first contra corners (W1+W3)]',
      );
      expect(f.move, 'dolphin_hey');
      expect(f.params['whom'], 'onesRole2');
      expect(
        f.note,
        'on right diagonal; 1/2; with first contra corners (W1+W3)',
      );
    });

    test('reads the same when the whole dance is imported', () async {
      final f = await _importOne(
        'Dolphin hey 1 & 1/6 (ones pass W2L to begin) [with N2]',
      );
      expect(f.move, 'dolphin_hey');
      expect(f.params['who'], 'ones');
      expect(f.params['whom'], 'twosRole2');
      expect(f.params['shoulder'], 'left');
      expect(f.note, '1 & 1/6; with N2');
    });

    for (final line in const [
      'Double dolphin hey (Persons four and five as a unit pass person one R '
          'to begin, persons two and three also act as a unit)',
      'Dolphin hey 1 & 1/3 (center two pass lone role1 R to begin) '
          '(across the set)',
      // The twos passing one of themselves: which of them passes is not said.
      'Dolphin hey 1 & 1/6 (twos pass M2R to begin)',
      // Not corpus wording: a role passing one of its own role, as above.
      'Dolphin hey 1/2 (role1s pass M1L to begin)',
      'Dolphin hey 1/2 (role2s pass W1L to begin)',
      'Dolphin hey 1/2 (ones pass M1L to begin)',
      // Not corpus wording: no such dancer, no shoulder, a bracket that names
      // no dancers, prose after the start.
      'Dolphin hey (ones pass W5L to begin)',
      'Dolphin hey (ones pass W2 to begin)',
      'Dolphin hey (ones pass W2L to begin) [with whoever]',
      'Dolphin hey (ones pass W2L to begin) twice',
    ]) {
      test('"$line" stays custom', () => _expectCustom(line));
    }
  });
}
