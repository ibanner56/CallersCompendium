/// Survey family S10: The Caller's Box's broken hey, a hey whose pass list
/// ends in a turn (`Broken hey 1/2 (WL;PR;men allemande left 1)`), is two
/// figures: the hey until the turning pair meet, then the turn.
///
/// - The maintainer gave the reading of TCB 17858 on 2026-12-12 (`hey
///   {length: lessThanHalf, meetTarget: role1s, pass1: role2s, shoulder:
///   left, pass2: partners}` in 4 beats, `allemande {who: role1s, hand:
///   left, travel: 1}` in 4) and said the pass list decides the who, the
///   shoulder and the length case by case.
/// - The agent's calls, each tested here: the fraction must agree with the
///   turning pair's meeting (first on `1/2` or `1/4`, second on a whole or
///   `3/4` hey); each pass is 2 beats and the turn 4 to 8; the turn is an
///   allemande or a shoulder round by the next centre pair, with its hand
///   or shoulder and no note; a leading `Broken` is optional.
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

void _expectCustom(String line, [int beats = 8]) {
  final figures = _lines(line, beats);
  expect(figures, hasLength(1), reason: line);
  expect(figures.single.isCustom, isTrue, reason: line);
}

void main() {
  test("the maintainer's example (17858)", () {
    final figures = _lines('Broken hey 1/2 (WL;PR;men allemande left 1)');
    expect(figures, hasLength(2));
    final hey = figures.first;
    final turn = figures.last;
    expect(hey.move, 'hey');
    expect(hey.params, {
      'length': 'lessThanHalf',
      'meetTarget': 'role1s',
      'pass1': 'role2s',
      'shoulder': 'left',
      'pass2': 'partners',
      'beats': 4,
    });
    expect(turn.move, 'allemande');
    expect(turn.params, {
      'who': 'role1s',
      'hand': 'left',
      'travel': 1.0,
      'beats': 4,
    });
  });

  group('the pass list decides', () {
    for (final (id, line, beats, length, meet, pass1, shoulder, pass2, turn)
        in const [
          (
            '12338',
            'Broken hey 1/2 (ML;NR;women allemande left 1)',
            8,
            'lessThanHalf',
            'role2s',
            'role1s',
            'left',
            'neighbors',
            'allemande',
          ),
          (
            '10094',
            'Broken hey 1/2 (WL;PR;men left shoulder round 1)',
            8,
            'lessThanHalf',
            'role1s',
            'role2s',
            'left',
            'partners',
            'shoulder_round',
          ),
          (
            '16775',
            'Broken hey 1/2 (WR;N3L;men allemande right 1)',
            8,
            'lessThanHalf',
            'role1s',
            'role2s',
            'right',
            'thirdNeighbors',
            'allemande',
          ),
          (
            '12360',
            'Broken hey (MR;PL;WR;N2L;MR;PL;women allemande right 1)',
            16,
            'betweenHalfAndFull',
            'role2s',
            'role1s',
            'right',
            'partners',
            'allemande',
          ),
          (
            '2046',
            'Hey (WR;PL;MR;NL;WR;PL;men right shoulder round 1/2)',
            16,
            'betweenHalfAndFull',
            'role1s',
            'role2s',
            'right',
            'partners',
            'shoulder_round',
          ),
          (
            '18999',
            'Broken hey 3/4 (ML;PR;WL;NR;ML;PR;women right shoulder round 1)',
            16,
            'betweenHalfAndFull',
            'role2s',
            'role1s',
            'left',
            'partners',
            'shoulder_round',
          ),
          (
            '9895',
            'Hey 1/2 (ML;NR;women allemande left 1/2)',
            8,
            'lessThanHalf',
            'role2s',
            'role1s',
            'left',
            'neighbors',
            'allemande',
          ),
        ]) {
      test('$line ($id)', () {
        final figures = _lines(line, beats);
        expect(figures.map((f) => f.move), ['hey', turn], reason: line);
        final hey = figures.first.params;
        expect(hey['length'], length);
        expect(hey['meetTarget'], meet);
        expect(hey['pass1'], pass1);
        expect(hey['shoulder'], shoulder);
        expect(hey['pass2'], pass2);
        expect(figures.last.params['who'], meet);
        final passes = line.split(';').length - 1;
        expect(figures.first.beats, 2 * passes);
        expect(figures.last.beats, beats - 2 * passes);
      });
    }

    test('the turn keeps its own hand and distance (14473, 15053)', () {
      final right = _lines('Broken hey 1/2 (ML;PR;women allemande right 1)');
      expect(right.last.params['hand'], 'right');
      final threeQuarters = _lines(
        'Broken hey 1/2 (WR;PL;men allemande right 3/4)',
      );
      expect(threeQuarters.last.params['travel'], 0.75);
    });

    test('with hands is the hey\'s note (9632)', () {
      final figures = _lines(
        'Broken hey 1/2 with hands (ML;PR;women allemande left 1)',
      );
      expect(figures.first.note, 'with hands');
      expect(figures.last.note, isNull);
    });

    test('a diagonal is the hey\'s where. Not corpus wording', () {
      final figures = _lines(
        'On right diagonal, broken hey 1/2 (WR;N2L;men allemande right 1)',
      );
      expect(figures.first.params['where'], 'rightDiagonal');
      expect(figures.first.params['pass2'], 'nextNeighbors');
    });
  });

  group('left as it was', () {
    for (final (why, line, beats) in const [
      (
        'a 1/2 line whose turn is a second meeting. Not corpus wording',
        'Broken hey 1/2 (WL;PR;ML;NR;women allemande left 1)',
        16,
      ),
      (
        'a whole hey whose turn is a first meeting. Not corpus wording',
        'Broken hey (WL;PR;men allemande left 1)',
        8,
      ),
      (
        'a turn with 3 beats (19455)',
        'Broken hey 1/2 with hands (NR;WL;PR;men allemande left 1)',
        9,
      ),
      (
        'a turn with more than 8 beats. Not corpus wording',
        'Broken hey 1/2 (WL;PR;men allemande left 1)',
        32,
      ),
      (
        'an either-or turn. Not corpus wording',
        'Broken hey 1/2 (WL;PR;men allemande left 1 // swing)',
        8,
      ),
      (
        'a turn with no hand. Not corpus wording',
        'Broken hey 1/2 (WL;PR;men allemande)',
        8,
      ),
      (
        'one end pair twice running. Not corpus wording',
        'Broken hey (WR;PL;MR;PL;WR;NL;men allemande right 1)',
        16,
      ),
      (
        'a ricochet (11973)',
        'Broken ricochet hey 1/2 (W ricochet;NL;men allemande left 3/4)',
        8,
      ),
      (
        'a pull by and a [with] (20257)',
        'Broken hey 1/2 (W pull by R;PL;men allemande left 1) [with N2]',
        8,
      ),
      (
        'a turn by partners (1545)',
        'On right diagonal, hey 1/2 (WR;N2L;MR;partner allemande left 1/2)',
        8,
      ),
      (
        'a trailing clause in the list (16515)',
        'Broken hey 1/2 (ML;NR;women allemande left 1; women return to place)',
        8,
      ),
      (
        'the turn by the pair that just passed. Not corpus wording',
        'Broken hey 1/2 (WL;PR;women allemande left 1)',
        8,
      ),
      (
        'shoulders that do not alternate. Not corpus wording',
        'Broken hey 1/2 (WL;PL;men allemande left 1)',
        8,
      ),
      (
        'two centre passes in a row. Not corpus wording',
        'Broken hey 1/2 (WL;MR;women allemande left 1)',
        8,
      ),
      (
        'a turn that is not an allemande or shoulder round. Not corpus wording',
        'Broken hey 1/2 (WL;PR;men pull by left)',
        8,
      ),
      (
        'shoulders that stop alternating later. Not corpus wording',
        'Broken hey (WR;PL;MR;NL;WR;PR;men allemande right 1)',
        16,
      ),
      (
        'one centre pair twice running. Not corpus wording',
        'Broken hey (WR;PL;MR;NL;MR;PL;women allemande right 1)',
        16,
      ),
      (
        'a centre pass in an end slot. Not corpus wording',
        'Broken hey (WR;PL;MR;WL;NR;PL;men allemande right 1)',
        16,
      ),
      (
        'a turn in an end slot. Not corpus wording',
        'Broken hey (WR;PL;MR;women allemande left 1)',
        10,
      ),
      (
        'a single end pass. Not corpus wording',
        'Broken hey 1/2 (NR;women allemande left 1)',
        8,
      ),
      (
        'a code that is not a contra pair. Not corpus wording',
        'Broken hey 1/2 (C1R;WL;PR;men allemande left 1)',
        10,
      ),
      (
        'a single pass. Not corpus wording',
        'Broken hey 1/2 (WL;men allemande left 1)',
        8,
      ),
    ]) {
      test(why, () => _expectCustom(line, beats));
    }
  });

  group('every entry', () {
    test('import keeps the line\'s beats', () async {
      final adapter = CallersBoxAdapter();
      final payload = jsonEncode({
        'ID': '9010',
        'Name': 'S10',
        'Permission': 'full',
        'phrases': [
          {
            'name': 'A1',
            'figures': ['(8) Broken hey 1/2 (WL;PR;men allemande left 1)'],
          },
        ],
      });
      final found = await adapter.discover(ImportRequest(payload: payload));
      final figures = figuresOf(
        adapter.parse(await adapter.fetch(found.single)).dance,
      );
      expect(figures.map((f) => f.move), ['hey', 'allemande']);
      expect(figures.map((f) => f.beats), [4, 4]);
      expect(figures.first.params['meetTarget'], 'role1s');
    });

    test('typed entry', () {
      final figures = parseFigureLinesFanOut(
        'Broken hey 1/2 (WL;PR;men allemande left 1)',
        beats: 8,
      );
      expect(figures.map((f) => f.move), ['hey', 'allemande']);
    });

    test('Re-check leaves a stored line custom: it upgrades one figure '
        'to one figure', () {
      final stored = customFigure(
        'Broken hey 1/2 (WL;PR;men allemande left 1)',
        beats: 8,
        origin: CustomOrigin.importGap,
      );
      final result = reparseImportGapFigures([stored]);
      expect(result.upgradedCount, 0);
      expect(result.figures.single.isCustom, isTrue);
    });
  });
}
