import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// The Caller's Box's grand right and left and weave the ring pass lists
/// (`Grand right and left (N1R;N2L)`, `Weave the ring (P1R;P2L)`) and
/// `Weave the line with neighbor N2 (…)`, read with the maintainer's rulings
/// of 2026-12-11:
///
/// - a grand right and left is a "named sequence container of pull-bys": one
///   sequence titled "Grand right and left", including the ones that used to
///   import as a flat run of pull-bys ("Go ahead");
/// - "weave the ring is probably a named sequence of pass-by's";
/// - "weave the line is a zigzag", `who` from the subject, the codes the note;
/// - a `[with N2]` is kept as a note, as is a leading `In columns across the
///   hall,`, after which hand-only codes (`(R;L)`) are read;
/// - `P6` and negative partners stay custom.
///
/// Each wording is quoted from the corpus with a dance id that writes it,
/// unless marked "Not corpus wording".

/// One line read the way the Caller's Box adapter reads it.
List<Figure> _line(String text, int beats) => parseFigureLines(
  text,
  beats: beats,
  frontEnd: tcbFigureFrontEnd,
  laterClausesShareLineCount: true,
);

/// The one sequence [text] reads as, checked for its title, its count (the
/// line's), and its passes' beats, which share the count evenly.
Figure _sequence(String text, int beats, String title) {
  final figures = _line(text, beats);
  expect(figures, hasLength(1), reason: text);
  final sequence = figures.single;
  expect(sequence.isSequence, isTrue, reason: text);
  expect(sequence.containerTitle, title);
  expect(sequence.beats, beats);
  final passes = sequence.subFigures;
  expect(passes.fold(0, (sum, f) => sum + f.beats), beats);
  expect(passes.map((f) => f.beats).toSet(), {beats ~/ passes.length});
  for (final pass in passes) {
    expect(
      contraTaxonomy
          .validateFigure(pass)
          .where((i) => i.severity == ValidationSeverity.error),
      isEmpty,
      reason: '${pass.move} ${pass.params}',
    );
  }
  return sequence;
}

/// Each pass as `[move, who, hand or shoulder]`.
List<List<Object?>> _passes(Figure sequence) => [
  for (final f in sequence.subFigures)
    [f.move, f.params['who'], f.params['hand'] ?? f.params['shoulder']],
];

void _expectCustom(String text, int beats) {
  final figures = _line(text, beats);
  expect(figures, hasLength(1), reason: text);
  expect(figures.single.isCustom, isTrue, reason: text);
  expect(figures.single.beats, beats);
}

void main() {
  group('grand right and left is a titled sequence of pull-bys', () {
    test('two passes (dance 10042), which used to import flat', () {
      final s = _sequence(
        'Grand right and left (N1R;N2L)',
        4,
        'Grand right and left',
      );
      expect(_passes(s), [
        ['pull_by', 'neighbors', 'right'],
        ['pull_by', 'nextNeighbors', 'left'],
      ]);
      expect(s.note, isNull);
      // The title carries the name; no pass repeats it.
      expect(s.subFigures.map((f) => f.note), everyElement(isNull));
    });

    test('a four-part grand right and left (dance 20142), which used to '
        'import flat', () {
      final s = _sequence(
        'Grand right and left (PR;C1L;C2R;C3L)',
        8,
        'Grand right and left',
      );
      expect(_passes(s), [
        ['pull_by', 'partners', 'right'],
        ['pull_by', 'firstCorners', 'left'],
        ['pull_by', 'opposites', 'right'],
        ['pull_by', 'thirdCorners', 'left'],
      ]);
    });

    test('`[with N3]` is the note (dance 18025)', () {
      final s = _sequence(
        'Grand right and left (PR;C1L;C2R;C3L) [with N3]',
        8,
        'Grand right and left',
      );
      expect(s.note, 'with N3');
      expect(_passes(s).map((p) => p[1]), [
        'partners',
        'firstCorners',
        'opposites',
        'thirdCorners',
      ]);
    });

    test('in columns, hand-only codes read with no dancer (dances 142, 9725, '
        '14580)', () {
      final s = _sequence(
        'In columns across the hall, grand right and left (R;L)',
        4,
        'Grand right and left',
      );
      expect(s.note, 'in columns across the hall');
      expect(_passes(s), [
        ['pull_by', null, 'right'],
        ['pull_by', null, 'left'],
      ]);
      // No dancer is stated, so none is stored.
      expect(s.subFigures.any((f) => f.params.containsKey('who')), isFalse);
    });

    test('a list longer than a sequence holds stays the flat run '
        '(dance 12008)', () {
      final figures = _line('Grand right and left (PR;C2L;C1R;PL;C2R;C1L)', 12);
      expect(figures, hasLength(6));
      expect(figures.any((f) => f.isContainer), isFalse);
      expect(figures.map((f) => f.move), everyElement('pull_by'));
      expect(figures.first.note, 'grand right and left');
      expect(figures.fold(0, (sum, f) => sum + f.beats), 12);
    });

    test('a dance imports the sequence in its phrase (dance 10042)', () async {
      final adapter = CallersBoxAdapter();
      final payload = jsonEncode({
        'ID': '10042',
        'Name': '334',
        'Permission': 'full',
        'phrases': [
          {
            'name': 'A2',
            'figures': [
              '(4) Grand right and left (N3R;N2L)',
              '(12) N1 neighbor swing',
            ],
          },
        ],
      });
      final found = await adapter.discover(ImportRequest(payload: payload));
      final figures = figuresOf(
        adapter.parse(await adapter.fetch(found.single)).dance,
      );
      expect(figures.map((f) => f.move), [sequenceMove, 'swing']);
      expect(figures.first.containerTitle, 'Grand right and left');
      expect(figures.first.beats, 4);
    });
  });

  group('grand right and left stays custom when it cannot be read', () {
    final custom = <String, (String, int)>{
      // Uneven: 10 beats over 4 passes would invent a per-pass count.
      'dance 10467': ('Grand right and left (P1R;P2L;P3R;P4L)', 10),
      'dance 17827': ('Grand right and left (PR;C3L;C2R;C1L) [with N2]', 10),
      // Who starts with whom differs by dancer: no one `who` per pass.
      'dance 17410': (
        'Grand right and left (R;L;R;L;R;L) (ones and threes begin with '
            'neighbor, twos with partner)',
        16,
      ),
      // Hand-only codes with no formation naming the pairs.
      'dance 10217': ('Grand right and left (R;L)', 4),
      'dance 17608': ('Grand right and left (R;L;R)', 8),
      // Some passes name a dancer and some do not.
      'dance 19805': ('Grand right and left (PL;R;L)', 8),
      // P6 is counted elsewhere (T4) and stays custom.
      'dance 17176': ('Grand right and left (P5R;P6L)', 6),
      'dance 10604': ('Grand right and left (P3R;P4L;P5R;P6L)', 8),
      // Corners past C3, phantoms.
      'dance 15202': ('Grand right and left (PR;C7L;C6R;C5L)', 8),
      'dance 17247': (
        'Grand right and left (Ph1R;Ph2L;Ph3R;Ph4L) [with phantoms]',
        8,
      ),
      // A trailing clause.
      'dance 5319': (
        'Grand right and left (PR;C3L;C2R;C1L); face opposite neighbor',
        12,
      ),
      'dance 6940': ('Grand right and left (R;L;R;L); face across', 10),
      'Not corpus wording: hand-only and coded cells after the formation': (
        'In columns across the hall, grand right and left (PR;L)',
        4,
      ),
      'Not corpus wording: a bracket that is not `with`': (
        'Grand right and left (N1R;N2L) [around N2]',
        4,
      ),
      'Not corpus wording: hand-only codes with a bracket but no formation': (
        'Grand right and left (R;L) [with N2]',
        4,
      ),
      'Not corpus wording: a bracket naming no dancer after the formation': (
        'In columns across the hall, grand right and left (R;L) [with '
            'phantoms]',
        4,
      ),
    };
    custom.forEach((label, line) {
      test(label, () => _expectCustom(line.$1, line.$2));
    });
  });

  group('weave the ring is a titled sequence of pass-bys', () {
    test('four passes (dances 17165, 17168, 17169)', () {
      final s = _sequence(
        'Weave the ring (P1R;P2L;P3R;P4L)',
        8,
        'Weave the ring',
      );
      expect(_passes(s), [
        ['pass_by', 'partners', 'right'],
        ['pass_by', 'nextPartners', 'left'],
        ['pass_by', 'thirdPartners', 'right'],
        ['pass_by', 'fourthPartners', 'left'],
      ]);
      expect(s.note, isNull);
    });

    test('square corners (dance 15025)', () {
      final s = _sequence(
        'Weave the ring (PR;C3L;C2R;C1L)',
        8,
        'Weave the ring',
      );
      expect(_passes(s).map((p) => p[1]), [
        'partners',
        'thirdCorners',
        'opposites',
        'firstCorners',
      ]);
    });

    test('two passes over 6 beats share them (dances 6588, 20189)', () {
      final s = _sequence('Weave the ring (P3R;P4L)', 6, 'Weave the ring');
      expect(_passes(s), [
        ['pass_by', 'thirdPartners', 'right'],
        ['pass_by', 'fourthPartners', 'left'],
      ]);
      expect(s.subFigures.map((f) => f.beats), [3, 3]);
    });
  });

  group('weave the ring stays custom when it cannot be read', () {
    final custom = <String, (String, int)>{
      'dance 5887': ('Weave the ring (P1R;P2L;P3R;P4L)', 10),
      'dance 1051': ('Weave the ring (P1R;P2L;P3R)', 8),
      'dance 11813': ('Weave the ring (P1R;P0L;P-1R;P-2L)', 10),
      'dance 15202': ('Weave the ring (C4R;C3L;C2R;C1L)', 8),
      'dance 16353': ('Weave the ring (SRTBR;C1L;OSRNR)', 8),
      'dance 12386': (
        'Weave the ring (WR;NL;SRNR;N2L;N2 MR while N3 women allemande right '
            '1) (around the entire major set)',
        12,
      ),
      'dance 5856': (
        'Progressive weave the ring to place (1R;1+2L;R;L;R;L;2+3R;3L)',
        16,
      ),
      'Not corpus wording: more passes than a sequence holds': (
        'Weave the ring (P1R;P2L;P3R;P4L;P5R)',
        10,
      ),
      'Not corpus wording: hand-only codes': ('Weave the ring (R;L)', 4),
      'Not corpus wording: a second parenthetical': (
        'Weave the ring (P1R;P2L) (along the set)',
        4,
      ),
    };
    custom.forEach((label, line) {
      test(label, () => _expectCustom(line.$1, line.$2));
    });
  });

  group('weave the line with neighbor N2 is a zig zag', () {
    final read = <String, (String, int, String, String, String)>{
      'dances 10965, 927': (
        'Weave the line with neighbor N2 (L;R to S1; R;L to S2)',
        8,
        'nextNeighbors',
        'left',
        'L;R to S1; R;L to S2',
      ),
      'dance 14182': (
        'Weave the line with neighbor N2 (R;L to S1; L;R to S2)',
        8,
        'nextNeighbors',
        'right',
        'R;L to S1; L;R to S2',
      ),
      'dance 10865': (
        'Weave the line with neighbor N3 (L;R to S1; R;L to partner)',
        8,
        'thirdNeighbors',
        'left',
        'L;R to S1; R;L to partner',
      ),
      'dance 15257': (
        'Weave the line with neighbor N2 (L;R to P)',
        8,
        'nextNeighbors',
        'left',
        'L;R to P',
      ),
      // Reads as `Weave the line with partner (L;R to N2; R); form
      // two-faced line` (dance 14826) already does.
      'dance 10028': (
        'Weave the line with neighbor N2 (L;R to P; R); form two-faced line',
        8,
        'nextNeighbors',
        'left',
        'L;R to P; R; form two-faced line',
      ),
    };
    read.forEach((label, c) {
      test(label, () {
        final f = _line(c.$1, c.$2).single;
        expect(f.move, 'zig_zag');
        expect(f.params['who'], c.$3);
        expect(f.params['slide'], c.$4);
        expect(f.note, c.$5);
        expect(f.beats, c.$2);
      });
    });

    final custom = <String, (String, int)>{
      'dance 19327': (
        'Weave the line with partner (L;R to N2; R); form two-faced line '
            'with N2',
        6,
      ),
      'dance 13800': (
        'Weave the line with partner (R;L to N2); merge into wave of four '
            'positions (N2R,ML)',
        4,
      ),
      'Not corpus wording: a neighbor past N4': (
        'Weave the line with neighbor N5 (L;R to S1)',
        8,
      ),
    };
    custom.forEach((label, line) {
      test('stays custom: $label', () => _expectCustom(line.$1, line.$2));
    });
  });

  // Typed entry passes `demoteNoteTails: true` to the plural reader, CSV
  // import leaves it off, and Re-check reads one line with the singular
  // reader. All three read these lines as the import does, except a grand
  // right and left too long for one sequence, which is several figures and
  // so stays custom on Re-check.
  group('typed entry, CSV import and Re-check', () {
    const grand = 'Grand right and left (N1R;N2L)';
    const ring = 'Weave the ring (P1R;P2L;P3R;P4L)';
    const zigZag = 'Weave the line with neighbor N2 (L;R to S1; R;L to S2)';

    for (final (line, beats) in [(grand, 4), (ring, 8), (zigZag, 8)]) {
      test(line, () {
        final imported = _line(line, beats).single;
        final typed = parseFigureLinesFanOut(
          line,
          beats: beats,
          demoteNoteTails: true,
        );
        final csv = parseFigureLinesFanOut(line, beats: beats);
        final recheck = parseFigureLineFanOut(
          line,
          beats: beats,
          demoteNoteTails: true,
        );
        expect(imported.isCustom, isFalse);
        expect(typed, [imported]);
        expect(csv, [imported]);
        expect(recheck, imported);
      });
    }

    test('a grand right and left longer than a sequence: typed and CSV read '
        'the flat run, Re-check keeps it custom', () {
      const line = 'Grand right and left (PR;C2L;C1R;PL;C2R;C1L)';
      final typed = parseFigureLinesFanOut(
        line,
        beats: 12,
        demoteNoteTails: true,
      );
      final csv = parseFigureLinesFanOut(line, beats: 12);
      expect(typed, hasLength(6));
      expect(csv, typed);
      final recheck = parseFigureLineFanOut(
        line,
        beats: 12,
        demoteNoteTails: true,
      );
      expect(recheck!.isCustom, isTrue);
    });

    test('Re-check upgrades a stored custom grand right and left', () {
      final stored = Figure(
        move: customMove,
        params: const {'text': 'Grand right and left (N3R;N2L)', 'beats': 4},
        customOrigin: CustomOrigin.importGap,
      );
      final outcome = reparseImportGapFigures([stored]);
      expect(outcome.upgradedCount, 1);
      final upgraded = outcome.figures.single;
      expect(upgraded.containerTitle, 'Grand right and left');
      expect(upgraded.beats, 4);
      expect(upgraded.subFigures.map((f) => f.params['who']), [
        'thirdNeighbors',
        'nextNeighbors',
      ]);
    });
  });
}
