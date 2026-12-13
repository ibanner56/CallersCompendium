/// Survey family S7, batch F: a Caller's Box heading the contra taxonomy has,
/// glossed after a colon, reads as that figure ([tcbGlossedHeading]).
///
/// - The maintainer approved reading the trade the wave gloss into
///   `trade_the_wave`, and keeping the modified box the gnat gloss as a note
///   (2026-12-12).
/// - The agent's calls, each tested here: who trades must be the opposite of
///   the new wave's sides; the arc's code must be the traders' by the right;
///   the wave's two hands must differ; a gloss with no codes is read only
///   when partners trade; `without hands` is the note; a box the gnat gloss
///   holds no `,` or `;` outside parentheses and no `//`, `||` or `while`,
///   and its heading has no note but `modified`.
///
/// Each wording is quoted from the corpus with a dance id that writes it,
/// unless marked "Not corpus wording".
library;

import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

List<Figure> _lines(String line, [int beats = 4]) =>
    parseFigureLines(line, beats: beats, frontEnd: tcbFigureFrontEnd);

Figure _one(String line, [int beats = 4]) {
  final figures = _lines(line, beats);
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

void _expectCustom(String line, [int beats = 4]) {
  final figures = _lines(line, beats);
  expect(figures, hasLength(1), reason: line);
  expect(figures.single.isCustom, isTrue, reason: line);
}

const _partnerWave =
    'Trade the wave: Trade places with partner in arc (PR); form new wave '
    '(NL,MR), all facing other direction';

void main() {
  group('trade the wave', () {
    for (final (id, line, params, note) in const [
      (
        '18065',
        _partnerWave,
        {'sides': 'neighbors', 'center': 'role1s', 'centerHand': 'right'},
        null,
      ),
      (
        '18304',
        'Trade the wave: Trade places with partner in arc (PR); form new '
            'wave of four without hands (NL,MR), all facing other direction',
        {'sides': 'neighbors', 'center': 'role1s', 'centerHand': 'right'},
        'without hands',
      ),
      (
        '19277',
        'Trade the wave: Trade places with neighbor in arc (NR); form new '
            'wave without hands (PR,WL), all facing other direction',
        {'sides': 'partners', 'center': 'role2s', 'centerHand': 'left'},
        'without hands',
      ),
      (
        '20254',
        'Trade the wave: Trade places with partner in arc (PR); form new '
            'wave (N2L,MR), all facing other direction',
        {'sides': 'nextNeighbors', 'center': 'role1s', 'centerHand': 'right'},
        null,
      ),
      (
        '12772',
        'Trade the wave: Trade places with partner in arc (PR); form new '
            'wave, all facing other direction',
        {'sides': 'neighbors'},
        null,
      ),
    ]) {
      test('$line ($id)', () {
        final f = _one(line);
        expect(f.move, 'trade_the_wave');
        expect(f.params, {...params, 'beats': 4});
        expect(f.note, note);
      });
    }

    test('the line\'s count is kept and no balance is read in (18691 writes '
        '18304\'s line in 3 beats)', () {
      final f = _one(
        'Trade the wave: Trade places with partner in arc (PR); form new '
        'wave of four without hands (NL,MR), all facing other direction',
        3,
      );
      expect(f.beats, 3);
      expect(f.params.containsKey('balance'), isFalse);
    });

    test('a gloss with no codes leaves the centre at the move\'s default, '
        'as the display shows it', () {
      final f = _one(
        'Trade the wave: Trade places with partner in arc (PR); form new '
        'wave, all facing other direction',
      );
      expect(contraTaxonomy.effectiveParams(f)['center'], 'role1s');
      expect(contraTaxonomy.effectiveParams(f)['centerHand'], 'right');
      expect(
        FigureRenderer(contraTaxonomy).render(f, Dialect.canonical),
        contains('partners pass right shoulder'),
      );
    });
  });

  group('modified box the gnat', () {
    for (final (id, line, gloss) in const [
      (
        '16468',
        'Partner modified box the gnat: Trade places with joined right hands '
            '(Woman turns clockwise under joined hands, man goes '
            'counterclockwise around outside)',
        'Trade places with joined right hands (role2 turns clockwise under '
            'joined hands, role1 goes counterclockwise around outside)',
      ),
      (
        '16469',
        'Partner modified box the gnat: Trade places with joined right hands '
            '(Man turns clockwise under joined hands, woman goes '
            'counterclockwise around outside)',
        'Trade places with joined right hands (role1 turns clockwise under '
            'joined hands, role2 goes counterclockwise around outside)',
      ),
    ]) {
      test('$id: the gloss is the note, after "modified"', () {
        final f = _one(line);
        expect(f.move, 'box_the_gnat');
        expect(f.params, {'who': 'partners', 'beats': 4});
        expect(f.note, 'modified: $gloss');
      });
    }
  });

  group('left as it was', () {
    for (final (why, line) in const [
      (
        'the arc\'s code is not the traders\' (18443)',
        'Trade the wave: Trade places with neighbor in arc (PR); form new '
            'wave of four without hands (PL,MR), all facing other direction',
      ),
      (
        'the arc is by the left. Not corpus wording',
        'Trade the wave: Trade places with partner in arc (PL); form new '
            'wave (NL,MR), all facing other direction',
      ),
      (
        'who trades is not the opposite of the sides. Not corpus wording',
        'Trade the wave: Trade places with partner in arc (PR); form new '
            'wave (PL,MR), all facing other direction',
      ),
      (
        'the wave\'s two hands are the same. Not corpus wording',
        'Trade the wave: Trade places with partner in arc (PR); form new '
            'wave (NR,MR), all facing other direction',
      ),
      (
        'a sides code with no dancer token. Not corpus wording',
        'Trade the wave: Trade places with partner in arc (PR); form new '
            'wave (N9L,MR), all facing other direction',
      ),
      (
        'anything after the gloss. Not corpus wording',
        '$_partnerWave; balance',
      ),
      (
        'a box the gnat gloss with a second clause. Not corpus wording',
        'Partner modified box the gnat: Trade places with joined right '
            'hands; swing',
      ),
      (
        'a neighbor trade with no codes (18832)',
        'Trade the wave: Trade places with neighbor in arc (NR); form new '
            'wave, all facing other direction',
      ),
      (
        'a box the gnat gloss with a comma outside parentheses. Not corpus '
            'wording',
        'Partner modified box the gnat: Woman turns under, partner swing',
      ),
      (
        'a box the gnat gloss with an either-or. Not corpus wording',
        'Partner modified box the gnat: Trade places // swing',
      ),
      (
        'a box the gnat gloss with a while. Not corpus wording',
        'Partner modified box the gnat: Trade places while men swing',
      ),
      (
        'a heading with a note besides "modified". Not corpus wording',
        'As couples, partner modified box the gnat: Trade places with '
            'joined right hands',
      ),
      (
        'a gloss on a heading that is not a modified box the gnat. Not '
            'corpus wording',
        'Partner box the gnat: Trade places with joined right hands',
      ),
    ]) {
      test(why, () => _expectCustom(line));
    }

    test('a box the gnat gloss with a meanwhile, which the reader itself '
        'refuses (parseFigureLines splits the line first; Re-check reads its '
        'sides). Not corpus wording', () {
      expect(
        tcbGlossedHeading(
          'Partner modified box the gnat: Trade places || men swing',
          beats: 4,
        ),
        isNull,
      );
    });

    test('a line over the length bound. Not corpus wording', () {
      final line =
          'Partner modified box the gnat: Trade places with joined right '
          'hands (${List.filled(8, 'and then some more').join(', ')})';
      expect(line.length, inInclusiveRange(201, 400));
      _expectCustom(line);
    });
  });

  group('every entry', () {
    test('import keeps the line\'s beats', () async {
      final adapter = CallersBoxAdapter();
      final payload = jsonEncode({
        'ID': '9007',
        'Name': 'S7',
        'Permission': 'full',
        'phrases': [
          {
            'name': 'A1',
            'figures': ['(4) $_partnerWave'],
          },
        ],
      });
      final found = await adapter.discover(ImportRequest(payload: payload));
      final figures = figuresOf(
        adapter.parse(await adapter.fetch(found.single)).dance,
      );
      expect(figures.map((f) => f.move), ['trade_the_wave']);
      expect(figures.single.beats, 4);
    });

    test('typed entry', () {
      final figures = parseFigureLinesFanOut(_partnerWave, beats: 4);
      expect(figures.map((f) => f.move), ['trade_the_wave']);
    });

    test('Re-check upgrades a stored line', () {
      final stored = customFigure(
        _partnerWave,
        beats: 4,
        origin: CustomOrigin.importGap,
      );
      final result = reparseImportGapFigures([stored]);
      expect(result.figures.single.move, 'trade_the_wave');
    });
  });
}
