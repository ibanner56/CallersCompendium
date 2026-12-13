/// Survey family T6, row 8 (batch F): The Caller's Box's two heys for three
/// danced at once are a meanwhile of two `hey_for_three`s
/// ([tcbTwoHeysForThree]).
///
/// - The maintainer, 2026-12-12: a bracket line is "a meanwhile with two
///   simultaneous heys for three. Given "NL" and "M1+threes, W1+twos" you
///   have a hey for three with who=firstLark and whom=thirdRobin alongside a
///   hey for three with who=firstRobin and whom=secondLark. If you see
///   SRNL/SRNR instead of NL/NR, you would match the role of the whom"; an
///   along line is "[first lark + second robin] and [first robin + second
///   lark]"; `L`/`R` is the shoulder of both, and each hey takes the line's
///   count; `where` is the standard hey's.
/// - The agent's calls, each tested here: the two couples differ; a bracket
///   names the passing couple's two dancers, heyed with two other couples; a
///   fraction or anything else on the line keeps it custom.
///
/// Each wording is quoted from the corpus with a dance id that writes it,
/// unless marked "Not corpus wording".
library;

import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

List<Figure> _lines(String line, [int beats = 16]) =>
    parseFigureLines(line, beats: beats, frontEnd: tcbFigureFrontEnd);

/// The line's two heys as (who, whom, shoulder, stored where: `across`, the
/// default, is not stored).
List<(Object?, Object?, Object?, Object?)> _heys(String line) {
  final figures = _lines(line);
  expect(figures, hasLength(1), reason: line);
  final meanwhile = figures.single;
  expect(meanwhile.move, meanwhileMove, reason: line);
  expect(meanwhile.beats, 16, reason: line);
  return [
    for (final h in meanwhile.subFigures)
      (
        h.move == 'hey_for_three' ? h.params['who'] : h.move,
        h.params['whom'],
        h.params['shoulder'],
        h.params['where'],
      ),
  ];
}

void _expectCustom(String line) {
  final figures = _lines(line);
  expect(figures, hasLength(1), reason: line);
  expect(figures.single.isCustom, isTrue, reason: line);
}

void main() {
  test("the maintainer's example (10323)", () {
    expect(
      _heys(
        'Hey for three across (ones pass NL to begin) [M1+threes, W1+twos]',
      ),
      [
        ('onesRole1', 'threesRole2', 'left', null),
        ('onesRole2', 'twosRole1', 'left', null),
      ],
    );
  });

  group('reads', () {
    for (final (id, line, heys) in const [
      (
        '11190',
        'Hey for three along (ones and twos pass right to begin)',
        [
          ('onesRole1', 'twosRole2', 'right', 'along'),
          ('onesRole2', 'twosRole1', 'right', 'along'),
        ],
      ),
      (
        '3864',
        'Hey for three across (ones pass NR to begin) [M1+twos, W1+threes]',
        [
          ('onesRole1', 'twosRole2', 'right', null),
          ('onesRole2', 'threesRole1', 'right', null),
        ],
      ),
      (
        '3836',
        'Hey for three across (ones pass SRNL to begin) [M1+threes, W1+twos]',
        [
          ('onesRole1', 'threesRole1', 'left', null),
          ('onesRole2', 'twosRole2', 'left', null),
        ],
      ),
      (
        '19653',
        '[M1+threes, W1+twos] Hey for three across (ones pass SRNR to begin)',
        [
          ('onesRole1', 'threesRole1', 'right', null),
          ('onesRole2', 'twosRole2', 'right', null),
        ],
      ),
      (
        '18377',
        'Hey for three across (ones pass NR to begin) [W1+threes, M1+twos]',
        [
          ('onesRole2', 'threesRole1', 'right', null),
          ('onesRole1', 'twosRole2', 'right', null),
        ],
      ),
      (
        '17156',
        'Hey for three across (twos pass NL to begin) [M2+threes, W2+ones]',
        [
          ('twosRole1', 'threesRole2', 'left', null),
          ('twosRole2', 'onesRole1', 'left', null),
        ],
      ),
    ]) {
      test('$line ($id)', () => expect(_heys(line), heys));
    }
  });

  group('left as it was', () {
    for (final (why, line) in const [
      (
        'a fraction (10838)',
        'Hey for three 1/2 along (ones and threes pass right to begin)',
      ),
      (
        'a fraction and a closing note (10669)',
        'Hey for three 1 & 1/6 along (ones and twos pass left to begin) '
            '(finish 213)',
      ),
      (
        'a bracket line with a fraction (14272)',
        'Hey for three 1/2 across (ones pass NL to begin) [M1+twos, '
            'W1+threes]',
      ),
      (
        'dancers, not couples, along (19395)',
        'Hey for three along (M1+W2, W1+M3 pass right to begin) '
            '[M1+W2+W3, W1+M2+M3]',
      ),
      (
        'the same couple twice. Not corpus wording',
        'Hey for three along (ones and ones pass right to begin)',
      ),
      (
        'two brackets. Not corpus wording',
        '[M1+threes, W1+twos] Hey for three across (ones pass NL to begin) '
            '[M1+threes, W1+twos]',
      ),
      (
        'no bracket. Not corpus wording',
        'Hey for three across (ones pass NL to begin)',
      ),
      (
        'a bracket dancer of another couple. Not corpus wording',
        'Hey for three across (ones pass NL to begin) [M2+threes, W1+twos]',
      ),
      (
        'both bracket dancers of one role. Not corpus wording',
        'Hey for three across (ones pass NL to begin) [M1+threes, M1+twos]',
      ),
      (
        'both heyed with one couple. Not corpus wording',
        'Hey for three across (ones pass NL to begin) [M1+twos, W1+twos]',
      ),
      (
        'heyed with the passing couple. Not corpus wording',
        'Hey for three across (ones pass NL to begin) [M1+ones, W1+twos]',
      ),
      (
        'anything after the line. Not corpus wording',
        'Hey for three along (ones and twos pass right to begin); swing',
      ),
    ]) {
      test(why, () => _expectCustom(line));
    }
  });

  group('every entry', () {
    const line = 'Hey for three along (ones and twos pass right to begin)';

    test('import keeps the line\'s beats on the meanwhile', () async {
      final adapter = CallersBoxAdapter();
      final payload = jsonEncode({
        'ID': '9008',
        'Name': 'T6',
        'Permission': 'full',
        'phrases': [
          {
            'name': 'A1',
            'figures': ['(16) $line'],
          },
        ],
      });
      final found = await adapter.discover(ImportRequest(payload: payload));
      final figures = figuresOf(
        adapter.parse(await adapter.fetch(found.single)).dance,
      );
      expect(figures.single.move, meanwhileMove);
      expect(figures.single.beats, 16);
      expect(figures.single.subFigures.map((f) => f.move), [
        'hey_for_three',
        'hey_for_three',
      ]);
    });

    test('typed entry', () {
      final figures = parseFigureLinesFanOut(line, beats: 16);
      expect(figures.single.move, meanwhileMove);
    });

    test('Re-check upgrades a stored line', () {
      final stored = customFigure(
        line,
        beats: 16,
        origin: CustomOrigin.importGap,
      );
      final result = reparseImportGapFigures([stored]);
      expect(result.figures.single.move, meanwhileMove);
    });
  });
}
