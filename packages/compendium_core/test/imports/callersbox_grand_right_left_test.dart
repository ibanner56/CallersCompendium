import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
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
/// - a 10-count, four-pass grand right and left is read "as 2 beats each",
///   handing "the extra remainder back to whatever 6-count figure shares the
///   phrase with them".
///
/// `P6` and negative partners stay custom: they have no taxonomy token, and
/// the custom-figure survey's proposed reading counts them under another
/// family (T4); that is not one of these rulings. Which other uneven counts
/// stay custom is the coordinator's call.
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

/// A dance of [phrases] (name to lines) imported by the Caller's Box adapter,
/// with [phraseStructure] when given; its top-level figures.
Future<List<Figure>> _import(
  Map<String, List<String>> phrases, {
  String? phraseStructure,
}) async {
  final adapter = CallersBoxAdapter();
  final payload = jsonEncode({
    'ID': '9001',
    'Name': 'Grand right and left',
    'Permission': 'full',
    'PhraseStructure': ?phraseStructure,
    'phrases': [
      for (final e in phrases.entries) {'name': e.key, 'figures': e.value},
    ],
  });
  final found = await adapter.discover(ImportRequest(payload: payload));
  return figuresOf(adapter.parse(await adapter.fetch(found.single)).dance);
}

int _total(List<Figure> figures) => figures.fold(0, (sum, f) => sum + f.beats);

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
      // Uneven: 10 beats over 4 passes would invent a per-pass count. On its
      // own, as here, the line stays custom; in its phrase the importer
      // rebalances it (see the 10-count group below).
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
      // A trailing facing after a line that does not read on its own. (A
      // facing after one that does is its note: dance 5319, in
      // callersbox_trailing_clauses_test.dart.)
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
    // Since taxonomy v41 (#2705) a bracket that is only the weave's path
    // fills `places` and `destination` and is not kept as a note; the
    // midpoint (`to S1`) is dropped. A path with a word for a destination
    // (`to partner`) or a leg begun and not finished (`; R`) is read as
    // before: the first pair's slide, the bracket as the note.
    final read = <String, (String, int, Map<String, Object?>, String?)>{
      'dances 10965, 927': (
        'Weave the line with neighbor N2 (L;R to S1; R;L to S2)',
        8,
        {
          'who': 'nextNeighbors',
          'slide': 'left',
          'places': 2,
          'destination': 'secondShadows',
        },
        null,
      ),
      'dance 14182': (
        'Weave the line with neighbor N2 (R;L to S1; L;R to S2)',
        8,
        {
          'who': 'nextNeighbors',
          'slide': 'right',
          'places': 2,
          'destination': 'secondShadows',
        },
        null,
      ),
      'dance 10865': (
        'Weave the line with neighbor N3 (L;R to S1; R;L to partner)',
        8,
        {
          'who': 'thirdNeighbors',
          'slide': 'left',
          'places': 2,
          'destination': 'partners',
        },
        null,
      ),
      'dance 15257': (
        'Weave the line with neighbor N2 (L;R to P)',
        8,
        {
          'who': 'nextNeighbors',
          'slide': 'left',
          'places': null,
          'destination': 'partners',
        },
        null,
      ),
      // Reads as `Weave the line with partner (L;R to N2; R); form
      // two-faced line` (dance 14826) already does.
      'dance 10028': (
        'Weave the line with neighbor N2 (L;R to P; R); form two-faced line',
        8,
        {
          'who': 'nextNeighbors',
          'slide': 'left',
          'places': null,
          'destination': null,
        },
        // The two-faced line is the `ender` (2026-12-29), tested in
        // `callersbox_note_fields_test.dart`.
        'L;R to P; R',
      ),
      // Custom until the maintainer's ruling on the survey's T5 lines
      // (2026-12-12): a clause that only says what shape the dancers form is
      // a note on the figure before it.
      'dance 19327': (
        'Weave the line with partner (L;R to N2; R); form two-faced line '
            'with N2',
        6,
        {
          'who': 'partners',
          'slide': 'left',
          'places': null,
          'destination': null,
        },
        'L;R to N2; R; form two-faced line with N2',
      ),
    };
    read.forEach((label, c) {
      test(label, () {
        final f = _line(c.$1, c.$2).single;
        expect(f.move, 'zig_zag');
        for (final MapEntry(key: key, value: value) in c.$3.entries) {
          expect(f.params[key], value, reason: key);
        }
        expect(f.note, c.$4);
        expect(f.beats, c.$2);
      });
    });

    final custom = <String, (String, int)>{
      'dance 13800': (
        'Weave the line with partner (R;L to N2); merge into wave of four '
            'positions (N2R,ML)',
        4,
      ),
      // `N5` reads since taxonomy v41 (#2907); `N6` is past the series.
      'Not corpus wording: a neighbor past N5': (
        'Weave the line with neighbor N6 (L;R to S1)',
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
        move: 'custom',
        params: const {'text': 'Grand right and left (N3R;N2L)', 'beats': 4},
        customOrigin: CustomOrigin.importGap,
      );
      final outcome = reparseImportGapFigures([
        stored,
      ], phraseStructure: PhraseStructure.standard);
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

  group('a 10-count, four-pass grand right and left shares its phrase with a '
      '6-count figure', () {
    // The maintainer's ruling (2026-12-11): "Read them as 2 beats each and
    // hand the extra remainder back to whatever 6-count figure shares the
    // phrase with them".
    test(
      'the custom figure before it takes the remainder (dance 17836)',
      () async {
        final figures = await _import({
          'A2': [
            '(6) N2 C1 corner allemande left 1',
            '(10) Grand right and left (PR;C3L;C2R;C1L) [with N2]',
          ],
        });
        expect(figures, hasLength(2));
        expect(figures.first.isCustom, isTrue);
        expect(figures.first.params['text'], 'N2 C1 corner allemande left 1');
        expect(figures.first.beats, 8);
        final grand = figures.last;
        expect(grand.containerTitle, 'Grand right and left');
        expect(grand.note, 'with N2');
        expect(grand.beats, 8);
        expect(grand.subFigures.map((f) => f.beats), [2, 2, 2, 2]);
        expect(_total(figures), 16);
      },
    );

    test('the allemande before it takes the remainder (dance 10467)', () async {
      final figures = await _import({
        'A2': [
          '(6) P0 partner allemande left',
          '(10) Grand right and left (P1R;P2L;P3R;P4L)',
        ],
      });
      expect(figures.map((f) => f.move), ['allemande', sequenceMove]);
      expect(figures.first.beats, 8);
      expect(figures.last.subFigures, hasLength(4));
      expect(figures.last.subFigures.map((f) => f.beats), [2, 2, 2, 2]);
      expect(_total(figures), 16);
    });

    test('the do-si-do after it takes the remainder (dance 10369)', () async {
      final figures = await _import({
        'B1': [
          '(10) Grand right and left (PR;C3L;C2R;C1L)',
          '(6) Partner do-si-do',
        ],
      });
      expect(figures.map((f) => f.move), [sequenceMove, 'do_si_do']);
      expect(figures.map((f) => f.beats), [8, 8]);
    });

    final unchanged = <String, List<String>>{
      // Three passes in 10: not the shape the ruling was asked about.
      'dance 18651, three passes': [
        '(6) Partner allemande left 1',
        '(10) Grand right and left (C1R;C2L;C3R)',
      ],
      // Passes the importer does not read stay custom, so nothing moves.
      'dance 6586, negative partners': [
        '(10) Grand right and left (P-1R;P0L;P1R;P2L)',
        '(6) P3 partner do-si-do',
      ],
      'dance 17613, hand-only codes with no formation': [
        '(10) Grand right and left (R;L;R;L)',
        '(6) Partner do-si-do (in center)',
      ],
      // The 6-count figure is not the only other one in the phrase.
      'Not corpus wording: a third line': [
        '(6) P0 partner allemande left',
        '(10) Grand right and left (P1R;P2L;P3R;P4L)',
        '(0) Face partner',
      ],
      // The other figure does not state 6.
      'Not corpus wording: the other figure states 4': [
        '(4) Partner do-si-do',
        '(10) Grand right and left (P1R;P2L;P3R;P4L)',
      ],
      'Not corpus wording: the other figure states a span': [
        '(6-11) Partner do-si-do',
        '(10) Grand right and left (P1R;P2L;P3R;P4L)',
      ],
      // A count that implies more than its beats: square through 2 in 8 is
      // balanced and in 6 is not, so 8 would change the figure.
      'Not corpus wording: the other figure reads differently at 8': [
        '(6) Square through 2',
        '(10) Grand right and left (P1R;P2L;P3R;P4L)',
      ],
    };
    unchanged.forEach((label, lines) {
      test('$label: the phrase is read as before', () async {
        final figures = await _import({'A2': lines});
        final grand = figures
            .where(
              (f) =>
                  f.isContainer ||
                  (f.isCustom &&
                      (f.params['text']! as String).contains('rand right')),
            )
            .toList();
        expect(grand, hasLength(1), reason: '$figures');
        expect(grand.single.isCustom, isTrue);
        expect(grand.single.beats, 10);
        for (final f in figures.where((f) => !identical(f, grand.single))) {
          expect(f.beats, isNot(8), reason: '$f');
        }
      });
    });

    test('a two-pass one in 10 already splits evenly and is left alone (Not '
        'corpus wording)', () async {
      final figures = await _import({
        'A2': [
          '(6) P0 partner allemande left',
          '(10) Grand right and left (N1R;N2L)',
        ],
      });
      expect(figures.map((f) => f.beats), [6, 10]);
      expect(figures.last.subFigures.map((f) => f.beats), [5, 5]);
    });

    test('a 6-count compound sharing the phrase is read as before, children '
        'and all (Not corpus wording)', () async {
      // The grand right and left and the compound's parent are a 10 and a 6,
      // but the phrase entry is four lines, not two.
      final figures = await _import({
        'A2': [
          '(10) Grand right and left (P1R;P2L;P3R;P4L)',
          '(6) Mixer swing:',
          '     (2) Partner balance',
          '     (4) Partner swing',
        ],
      });
      expect(figures.first.isCustom, isTrue);
      expect(figures.first.beats, 10);
      expect(_total(figures.skip(1).toList()), 6);
      expect(figures.skip(1).map((f) => f.beats), isNot(contains(8)));
      expect(_total(figures), 16);
    });

    test('typed entry, CSV import and Re-check read the line alone: it '
        'stays custom', () {
      const line = 'Grand right and left (P1R;P2L;P3R;P4L)';
      expect(
        parseFigureLinesFanOut(
          line,
          beats: 10,
          demoteNoteTails: true,
        ).single.isCustom,
        isTrue,
      );
      expect(parseFigureLinesFanOut(line, beats: 10).single.isCustom, isTrue);
      expect(
        parseFigureLineFanOut(line, beats: 10, demoteNoteTails: true)!.isCustom,
        isTrue,
      );
    });
  });

  group('Re-check reads a line as import does', () {
    test('a grand right and left side of a meanwhile stays custom (dance '
        '1834)', () async {
      final imported = await _import({
        'A2': [
          '(6) Partner do-si-do',
          '(10) Square through 4 (PR;NL;PR;NL) || Grand right and left '
              '(PR;C3L;C2R;C1L)',
        ],
      });
      final meanwhile = imported.last;
      expect(meanwhile.isMeanwhile, isTrue);
      expect(meanwhile.subFigures.last.isCustom, isTrue);
      // The dance's own phrases, as the app's Re-check passes them, so the
      // side is not kept custom only for want of a phrase.
      final outcome = reparseImportGapFigures(
        imported,
        taxonomy: contraTaxonomy,
        phraseStructure: PhraseStructure.standard,
      );
      final side = outcome.figures.last.subFigures.last;
      expect(side.isCustom, isTrue, reason: '$side');
    });

    test('a weave the ring side of a meanwhile stays custom (Not corpus '
        'wording)', () {
      final stored = Figure.meanwhile(
        figures: [
          Figure(
            move: 'custom',
            params: const {'text': 'Men pass through', 'beats': 0},
            customOrigin: CustomOrigin.importGap,
          ),
          Figure(
            move: 'custom',
            params: const {'text': 'Weave the ring (P1R;P2L)', 'beats': 0},
            customOrigin: CustomOrigin.importGap,
          ),
        ],
        beats: 8,
      );
      final outcome = reparseImportGapFigures([
        stored,
      ], phraseStructure: PhraseStructure.standard);
      expect(outcome.figures.single.subFigures.last.isCustom, isTrue);
    });

    for (final line in [
      'Grand right and left (N1R;N2L);',
      'Grand right and left; (N1R;N2L)',
      'Weave the ring (P1R;P2L);',
    ]) {
      test(
        'a stray `;` keeps `$line` custom everywhere (Not corpus wording)',
        () {
          bool allCustom(List<Figure> f) => f.every((x) => x.isCustom);
          expect(allCustom(_line(line, 4)), isTrue);
          expect(
            allCustom(
              parseFigureLinesFanOut(line, beats: 4, demoteNoteTails: true),
            ),
            isTrue,
          );
          expect(allCustom(parseFigureLinesFanOut(line, beats: 4)), isTrue);
          expect(
            parseFigureLineFanOut(
              line,
              beats: 4,
              demoteNoteTails: true,
            )!.isCustom,
            isTrue,
          );
        },
      );
    }
  });

  group('a grand right and left longer than a sequence holds', () {
    // Five or six passes only ever read as the old flat run, and only from a
    // plain line: a note or hand-only codes have nowhere to go in it.
    test('with `[with N2]` it stays custom (Not corpus wording)', () {
      _expectCustom('Grand right and left (PR;C3L;C2R;C1L;PR) [with N2]', 10);
    });

    test('in columns across the hall it stays custom (Not corpus wording)', () {
      _expectCustom(
        'In columns across the hall, grand right and left (R;L;R;L;R)',
        10,
      );
    });

    test('a plain line is the flat run (Not corpus wording)', () {
      final figures = _line('Grand right and left (PR;C3L;C2R;C1L;PR)', 10);
      expect(figures, hasLength(5));
      expect(figures.map((f) => f.move), everyElement('pull_by'));
    });
  });

  group('a sequence must fit the phrase it starts in', () {
    // Eight-beat phrases; the editor will not hold a sequence longer than
    // its phrase.
    const shortPhrases = '8*4*2';

    test('a plain grand right and left too long for it is the flat run '
        '(Not corpus wording)', () async {
      final figures = await _import({
        'A1': ['(12) Grand right and left (PR;C1L;C2R;C3L)'],
      }, phraseStructure: shortPhrases);
      expect(figures.any((f) => f.isContainer), isFalse);
      expect(figures.map((f) => f.move), List.filled(4, 'pull_by'));
      expect(figures.first.note, 'grand right and left');
      expect(_total(figures), 12);
    });

    test('the phrase is the one it starts in, counted from the dance\'s '
        'start (Not corpus wording)', () async {
      // A1 and A2 are 8 beats each, B is 16: the same 12-beat line is too
      // long for A2 and fits B.
      const unevenPhrases = '2*4*2 + 1*8*2';
      const line = '(12) Grand right and left (PR;C1L;C2R;C3L)';
      final inA2 = await _import({
        'A1': ['(8) Neighbor swing'],
        'A2': [line],
      }, phraseStructure: unevenPhrases);
      expect(inA2.any((f) => f.isContainer), isFalse);
      expect(inA2.map((f) => f.beats), [8, 3, 3, 3, 3]);

      final inB = await _import({
        'A1': ['(8) Neighbor swing'],
        'A2': ['(8) Partner swing'],
        'B': [line],
      }, phraseStructure: unevenPhrases);
      expect(inB.last.containerTitle, 'Grand right and left');
      expect(inB.last.beats, 12);
    });

    test('a line later in its phrase entry starts after the figures before '
        'it (Not corpus wording)', () async {
      // One 16-beat phrase, then 8-beat ones: one entry's second line starts
      // at beat 16, in an 8-beat phrase.
      final figures = await _import({
        'A': [
          '(16) Neighbor balance and swing',
          '(12) Grand right and left (PR;C1L;C2R;C3L)',
        ],
      }, phraseStructure: '1*8*2 + 2*4*2');
      expect(figures.any((f) => f.isContainer), isFalse);
      expect(figures.map((f) => f.beats), [16, 3, 3, 3, 3]);
    });

    test(
      'the flat run is only for a plain line whose passes name a dancer',
      () {
        Figure pass(String hand, [String? who]) => testFigure(
          move: 'pull_by',
          params: {'who': ?who, 'hand': hand, 'beats': 2},
        );
        final named = Figure.sequence(
          figures: [pass('right', 'partners'), pass('left', 'neighbors')],
          beats: 4,
          title: 'Grand right and left',
        );
        expect(grandRightAndLeftFlatRun(named), hasLength(2));
        final handOnly = Figure.sequence(
          figures: [pass('right'), pass('left')],
          beats: 4,
          title: 'Grand right and left',
        );
        expect(grandRightAndLeftFlatRun(handOnly), isNull);
        final noted = Figure.sequence(
          figures: [pass('right', 'partners'), pass('left', 'neighbors')],
          beats: 4,
          title: 'Grand right and left',
          note: 'with N2',
        );
        expect(grandRightAndLeftFlatRun(noted), isNull);
      },
    );

    test('one that fits is still a sequence', () async {
      final figures = await _import({
        'A1': ['(8) Grand right and left (PR;C1L;C2R;C3L)'],
      }, phraseStructure: shortPhrases);
      expect(figures.single.containerTitle, 'Grand right and left');
    });

    final custom = <String, String>{
      'with a note': 'Grand right and left (PR;C1L;C2R;C3L) [with N2]',
      'in columns': 'In columns across the hall, grand right and left (R;L)',
      'weave the ring': 'Weave the ring (P1R;P2L;P3R;P4L)',
    };
    custom.forEach((label, line) {
      test(
        '$label, too long for it, stays custom (Not corpus wording)',
        () async {
          final figures = await _import({
            'A1': ['(12) $line'],
          }, phraseStructure: shortPhrases);
          expect(figures, hasLength(1));
          expect(figures.single.isCustom, isTrue);
          expect(figures.single.params['text'], line);
          expect(figures.single.beats, 12);
        },
      );
    });
  });

  group('Re-check keeps a sequence to the phrase it starts in', () {
    Figure stored(String text) => testFigure(
      move: 'custom',
      params: {'text': text, 'beats': 12},
      customOrigin: CustomOrigin.importGap,
    );
    final eightBeatPhrases = PhraseStructure.parseOrStandard('8*4*2');
    for (final text in [
      'Weave the ring (P1R;P2L;P3R;P4L)',
      'Grand right and left (PR;C1L;C2R;C3L) [with N2]',
      'Grand right and left (PR;C1L;C2R;C3L)',
    ]) {
      test('`$text` in 12 counts (Not corpus wording)', () {
        // Too long for an 8-beat phrase: stays custom.
        final short = reparseImportGapFigures([
          stored(text),
        ], phraseStructure: eightBeatPhrases);
        expect(short.upgradedCount, 0);
        expect(short.figures.single.isCustom, isTrue);
        // Fits a 16-beat one.
        final long = reparseImportGapFigures([
          stored(text),
        ], phraseStructure: PhraseStructure.standard);
        expect(long.figures.single.isSequence, isTrue);
        expect(
          sequenceExceedsPhrase(
            long.figures.single,
            PhraseStructure.standard,
            startBeat: 0,
          ),
          isFalse,
        );
        // With no phrases to check against, it stays custom.
        final unknown = reparseImportGapFigures([stored(text)]);
        expect(unknown.figures.single.isCustom, isTrue);
      });
    }

    test('counted from where the figure starts (Not corpus wording)', () {
      // 8, 8, then 16: the same 12-count line is too long at beat 8 and fits
      // at beat 16.
      final uneven = PhraseStructure.parseOrStandard('2*4*2 + 1*8*2');
      Figure swing(int beats) => testFigure(
        move: 'custom',
        params: {'text': 'Partner swing and twirl', 'beats': beats},
      );
      final atEight = reparseImportGapFigures([
        swing(8),
        stored('Weave the ring (P1R;P2L;P3R;P4L)'),
      ], phraseStructure: uneven);
      expect(atEight.figures.last.isCustom, isTrue);
      final atSixteen = reparseImportGapFigures([
        swing(16),
        stored('Weave the ring (P1R;P2L;P3R;P4L)'),
      ], phraseStructure: uneven);
      expect(atSixteen.figures.last.isSequence, isTrue);
    });
  });

  group('a compound child is never a pass-list sequence', () {
    const mixer = [
      '(16) Mixer:',
      '     (4) P0 partner allemande left',
      '     (12) Grand right and left (P1R;P2L;P3R;P4L)',
    ];
    for (final structure in ['8*4*2', '2*8*2']) {
      test('a grand right and left child is its flat run ($structure; Not '
          'corpus wording)', () async {
        final figures = await _import({
          'A1': mixer,
        }, phraseStructure: structure);
        expect(figures.any(isPassListSequence), isFalse);
        expect(
          figures
              .expand((f) => f.isContainer ? f.subFigures : [f])
              .any((f) => f.isContainer),
          isFalse,
        );
        expect(
          figures
              .expand((f) => f.isContainer ? f.subFigures : [f])
              .where((f) => f.move == 'pull_by')
              .map((f) => f.beats),
          [3, 3, 3, 3],
        );
        expect(_total(figures), 16);
      });
    }

    test('a weave the ring child keeps the block custom (Not corpus '
        'wording)', () async {
      final figures = await _import({
        'A1': [
          '(16) Mixer:',
          '     (4) P0 partner allemande left',
          '     (12) Weave the ring (P1R;P2L;P3R;P4L)',
        ],
      }, phraseStructure: '8*4*2');
      expect(figures, hasLength(1));
      expect(figures.single.isCustom, isTrue);
      expect(figures.single.beats, 16);
    });
  });
}
