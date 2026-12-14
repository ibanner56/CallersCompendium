import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import '../figures_support.dart';

/// Issue #295 — **grand right and left** and **flutterwheel** are compound
/// SHORTHANDS, not taxonomy moves. Both decompose into moves the taxonomy
/// already has, so neither adds a `MoveDef` and `contraTaxonomyVersion` is
/// unchanged.
///
/// * `Grand right and left (<pass list>)` → one `pull_by` per stated
///   pass. Decisive evidence: *334* by Diane Silver, transcribed in BOTH
///   sources — TCB #10042 A2 `(4) Grand right and left (N3R;N2L)` is ContraDB
///   #3403 A2 `[2] 3rd neighbors pull by right` + `[2] 2nd neighbors pull by
///   left`. ContraDB carries no grand-right-and-left figure at all. Since the
///   maintainer's ruling of 2026-12-11 the pull-bys are one sequence titled
///   "Grand right and left" (up to [kMaxSequenceFigures] passes; a longer
///   list stays a flat run). The newer wordings are pinned in
///   `callersbox_grand_right_left_test.dart`.
/// * `(8) <who> flutterwheel:` + indented children → the children, which TCB
///   itself writes as `allemande ½` + `star promenade ½`, as one sequence
///   titled with the block's name (`"Neighbor flutterwheel - …"`), so the
///   name stays with the figures it names.
///
/// The negatives matter as much as the positives: a pass code the taxonomy
/// cannot faithfully represent, or any leftover prose, must keep the line
/// custom rather than approximate it.
Future<StructuredDraft> _import(List<String> figures) async {
  final adapter = CallersBoxAdapter();
  final payload = jsonEncode({
    'ID': '9001',
    'Name': 'Synthetic',
    'Permission': 'full',
    'phrases': [
      {'name': 'A1', 'figures': figures},
    ],
  });
  final discovered = await adapter.discover(ImportRequest(payload: payload));
  final raw = await adapter.fetch(discovered.single);
  return adapter.parse(raw);
}

Future<List<Figure>> _figures(List<String> lines) async =>
    figuresOf((await _import(lines)).dance);

/// Parses ONE figure line the way the CallersBox adapter does.
List<Figure> _line(String text, {int beats = 0}) =>
    parseFigureLines(text, beats: beats, frontEnd: tcbFigureFrontEnd);

/// The pull-bys a grand right and left line reads as: the children of the
/// one titled sequence it becomes, or the flat run a list longer than a
/// sequence holds stays.
List<Figure> _passes(List<Figure> figures) {
  if (figures.length == 1 && figures.single.isSequence) {
    expect(figures.single.containerTitle, 'Grand right and left');
    return figures.single.subFigures;
  }
  return figures;
}

int _totalBeats(Iterable<Figure> figures) =>
    figures.fold(0, (sum, f) => sum + f.beats);

String _text(Figure f) => f.params['text'] as String;

/// The figures a dance dances, in order: a top-level sequence's children in
/// its place, as a caller reads them.
List<Figure> _danced(List<Figure> figures) => [
  for (final f in figures)
    if (f.isSequence) ...f.subFigures else f,
];

/// The one titled sequence a named compound block becomes.
Figure _named(List<Figure> figures) {
  expect(figures, hasLength(1));
  expect(figures.single.isSequence, isTrue);
  return figures.single;
}

void main() {
  // --- Part A: grand right and left ------------------------------------------

  group('grand right and left decomposes into pull_by (#295)', () {
    test('adds NO taxonomy move (the shorthands lower onto existing ones)', () {
      // This change itself bumped nothing; the version has moved on since (v21
      // is the unrelated wave-formation work, #295), so assert the invariant
      // that matters here — neither shorthand became a move.
      expect(contraTaxonomy.moves.containsKey('grand_right_and_left'), isFalse);
      expect(contraTaxonomy.moves.containsKey('flutterwheel'), isFalse);
      // The moves both shorthands lower onto DO exist.
      expect(contraTaxonomy.moves.containsKey('pull_by'), isTrue);
      expect(contraTaxonomy.moves.containsKey('allemande'), isTrue);
      expect(contraTaxonomy.moves.containsKey('star_promenade'), isTrue);
    });

    test('TCB #10042 A2 matches ContraDB #3403 A2 pass-for-pass', () {
      // TCB: `(4) Grand right and left (N3R;N2L)`
      // ContraDB: `[2] 3rd neighbors pull by right` + `[2] 2nd neighbors pull
      // by left`. Same dancers, same hands, same 2-beat shares, same 4 total.
      final line = _line('Grand right and left (N3R;N2L)', beats: 4);
      expect(line.single.beats, 4);
      final figures = _passes(line);
      expect(figures.map((f) => f.move), ['pull_by', 'pull_by']);
      expect(figures[0].params['who'], 'thirdNeighbors');
      expect(figures[0].params['hand'], 'right');
      expect(figures[0].beats, 2);
      expect(figures[1].params['who'], 'nextNeighbors');
      expect(figures[1].params['hand'], 'left');
      expect(figures[1].beats, 2);
      expect(_totalBeats(figures), 4);
    });

    test('the shorthand name is the sequence title, not a pass note', () {
      // The maintainer's ruling (2026-12-11): a named sequence container of
      // pull-bys. The title carries the name, so no pass repeats it.
      final sequence = _line('Grand right and left (N1R;N2L)', beats: 4).single;
      expect(sequence.containerTitle, 'Grand right and left');
      expect(sequence.note, isNull);
      expect(sequence.subFigures.map((f) => f.note), [null, null]);
    });

    test('a list longer than a sequence holds keeps the flat run, name on the '
        'first pass', () {
      final figures = _line(
        'Grand right and left (P0L;P1R;P2L;P3R;P4L;P5R)',
        beats: 12,
      );
      expect(figures.length, 6);
      expect(figures.any((f) => f.isContainer), isFalse);
      expect(figures.first.note, 'grand right and left');
      expect(figures[1].note, isNull);
    });

    // Every pass-list shape attested in the full TCB corpus that this decoder
    // can faithfully map, with its corpus frequency.
    final attested = <String, List<List<String>>>{
      'Grand right and left (N1R;N2L)': [
        ['neighbors', 'right'],
        ['nextNeighbors', 'left'],
      ],
      'Grand right and left (N3R;N2L)': [
        ['thirdNeighbors', 'right'],
        ['nextNeighbors', 'left'],
      ],
      'Grand right and left (S2R;S1L)': [
        ['secondShadows', 'right'],
        ['shadows', 'left'],
      ],
      'Grand right and left (N1R;N2L;N3R)': [
        ['neighbors', 'right'],
        ['nextNeighbors', 'left'],
        ['thirdNeighbors', 'right'],
      ],
      'Grand right and left (PR;S1L;S2R)': [
        ['partners', 'right'],
        ['shadows', 'left'],
        ['secondShadows', 'right'],
      ],
      'Grand right and left (N1L;N2R)': [
        ['neighbors', 'left'],
        ['nextNeighbors', 'right'],
      ],
      'Grand right and left (N4R;N3L)': [
        ['fourthNeighbors', 'right'],
        ['thirdNeighbors', 'left'],
      ],
      'Grand right and left (N0R;N1L)': [
        ['prevNeighbors', 'right'],
        ['neighbors', 'left'],
      ],
      // Mixer partner series: P0–P5 now map (taxonomy v24, issue #732 PR E).
      // Falsify by removing p2/p3/p4 from tcbPassPeople.
      'Grand right and left (P1R;P2L;P3R;P4L)': [
        ['partners', 'right'],
        ['nextPartners', 'left'],
        ['thirdPartners', 'right'],
        ['fourthPartners', 'left'],
      ],
      'Grand right and left (P0L;P1R;P2L;P3R;P4L;P5R)': [
        ['prevPartners', 'left'],
        ['partners', 'right'],
        ['nextPartners', 'left'],
        ['thirdPartners', 'right'],
        ['fourthPartners', 'left'],
        ['fifthPartners', 'right'],
      ],
      'Grand right and left (N1R;N2L;N3R;N4L)': [
        ['neighbors', 'right'],
        ['nextNeighbors', 'left'],
        ['thirdNeighbors', 'right'],
        ['fourthNeighbors', 'left'],
      ],
    };

    attested.forEach((line, expected) {
      test('corpus shape: $line', () {
        // 12 divides 2, 3 and 4 passes evenly, so one beat count exercises
        // every shape without the divisibility guard interfering.
        final figures = _passes(_line(line, beats: 12));
        if (expected.isEmpty) {
          expect(figures.single.isCustom, isTrue);
          return;
        }
        expect(figures.length, expected.length);
        for (var i = 0; i < expected.length; i++) {
          expect(figures[i].move, 'pull_by');
          expect(figures[i].params['who'], expected[i][0]);
          expect(figures[i].params['hand'], expected[i][1]);
        }
        expect(_totalBeats(figures), 12, reason: 'beats must be preserved');
      });
    });

    test('a beats-absent line yields beats-absent passes', () {
      final line = _line('Grand right and left (N1R;N2L)');
      expect(line.single.beats, 0);
      final figures = _passes(line);
      expect(figures.length, 2);
      expect(figures.every((f) => f.beats == 0), isTrue);
      expect(figures.every((f) => f.params.containsKey('beats')), isFalse);
    });

    // Fixtures are not automatically validated against the taxonomy (AGENTS.md):
    // an invalid param renders literally and the test still passes, so drift
    // goes undetected. Validating explicitly here prevents that silent failure.
    test('P-series decoded figures pass taxonomy validation', () {
      final figures = _line(
        'Grand right and left (P0L;P1R;P2L;P3R;P4L;P5R)',
        beats: 12,
      );
      expect(figures.length, 6);
      for (final f in figures) {
        expect(
          contraTaxonomy.validateFigure(f),
          isEmpty,
          reason: 'figure ${f.params} failed taxonomy validation',
        );
      }
    });
  });

  group('grand right and left declines (prefer-custom, never fabricate)', () {
    // Each entry is a real corpus line that must NOT decompose.
    final declines = <String, String>{
      'no pass list at all': 'Grand right and left',
      // P6+ has no taxonomy token; the whole list stays custom.
      // Falsify by adding p6→fifthPartners to tcbPassPeople.
      'P6 in the pass list — beyond modelled depth':
          'Grand right and left (P1R;P2L;P3R;P4L;P5R;P6L)',
      // Negative P-codes have no taxonomy token; the whole list stays custom.
      // Falsify by adding p-1→prevPartners to tcbPassPeople.
      'negative P-code in the pass list': 'Grand right and left (P0L;P-1R)',
      'neighbors beyond the modelled depth':
          'Grand right and left (N9R;N8L;N7R;N6L)',
      'negative-index neighbors': 'Grand right and left (N1R;N0L;N-1R)',
      'phantoms': 'Grand right and left (Ph1R;Ph2L)',
      // Read with no formation, where `TB` names no set (v41, #2907).
      'trail buddy with no formation stated':
          'Grand right and left (TBR;L;R;L)',
      'a bare hand with no dancer': 'Grand right and left (R;L)',
      'progressive grand right and left is a different figure':
          'Progressive grand right and left (N1R;N2L)',
      'same-role grand right and left is a different figure':
          'Same-role grand right and left (N1R;N2L)',
      // A `[with N2]` naming dancers and `In columns across the hall,` are
      // read since 2026-12-11 (callersbox_grand_right_left_test.dart); a
      // bracket that names nobody the notation resolves, or another leading
      // formation, still is not.
      'a trailing qualifier naming no dancer':
          'Grand right and left (N1R;N2L) [with phantoms]',
      'a leading qualifier that is not the columns formation':
          'In lines of four, grand right and left (N1R;N2L)',
      'a second parenthetical':
          'Grand right and left (N1R;N2L) (ones and twos '
          'begin with neighbor)',
      'a single pass is not a grand right and left':
          'Grand right and left (N1R)',
      'an empty cell': 'Grand right and left (N1R;;N2L)',
    };

    declines.forEach((why, line) {
      test('stays custom: $why', () {
        final figures = _line(line, beats: 12);
        expect(figures.length, 1, reason: 'must not fan out');
        expect(figures.single.isCustom, isTrue);
        expect(figures.single.beats, 12);
        // The source text is kept verbatim (scrubbed), never dropped.
        expect(_text(figures.single), isNotEmpty);
      });
    });

    test(
      'a trailing `;` clause that is not a facing keeps the WHOLE line custom '
      '(nothing dropped)',
      () {
        // Decomposing here would silently drop "separate". A trailing facing
        // (`; face across`) is the sequence's note instead (T6 batch D,
        // callersbox_trailing_clauses_test.dart).
        final figures = _line(
          'Grand right and left (N1R;N2L); separate',
          beats: 8,
        );
        expect(figures.single.isCustom, isTrue);
        expect(_text(figures.single).toLowerCase(), contains('separate'));
        expect(_totalBeats(figures), 8);
      },
    );

    test('beats that do not divide by the pass count stay custom', () {
      // `(8) Grand right and left (N0L;N1R;N2L)` — the ONE corpus line where an
      // even split is impossible. Splitting 8 over 3 passes would invent a
      // per-pass duration the source never states.
      final figures = _line('Grand right and left (N0L;N1R;N2L)', beats: 8);
      expect(figures.single.isCustom, isTrue);
      expect(figures.single.beats, 8);
      // The same shape DOES decompose when the beats divide.
      expect(
        _passes(_line('Grand right and left (N0L;N1R;N2L)', beats: 6)).length,
        3,
      );
    });

    test(
      'a hostile over-long pass list degrades safely instead of fanning out',
      () {
        // OWASP: imported text is untrusted; the fan-out is bounded by
        // `kMaxPassListCells`, and going over it declines rather than throwing.
        final cells = List.generate(
          kMaxPassListCells + 1,
          (i) => i.isEven ? 'N1R' : 'N2L',
        ).join(';');
        final figures = _line('Grand right and left ($cells)', beats: 0);
        expect(figures.single.isCustom, isTrue);

        // A list exactly AT the cap still decomposes.
        final atCap = List.generate(
          kMaxPassListCells,
          (i) => i.isEven ? 'N1R' : 'N2L',
        ).join(';');
        expect(
          _line('Grand right and left ($atCap)').length,
          kMaxPassListCells,
        );
      },
    );

    test('a pathological line never throws (parse-never-fails)', () {
      for (final line in [
        'Grand right and left (',
        'Grand right and left )',
        'Grand right and left ()',
        'Grand right and left (;;;)',
        'Grand right and left (${'N1R;' * 400}N2L)',
        'Grand right and left (${'(' * 200})',
      ]) {
        expect(() => _line(line, beats: 8), returnsNormally, reason: line);
      }
    });
  });

  group('the shared TCB people-code map gains P1/S1/S2 (glossary-backed)', () {
    // Glossary: "Your current partner is P1", "Shadow S1 is the first shadow…
    // S2 is one hands-four beyond that". The map is shared with the hey
    // decoder, so the hey gains the same codes.
    test('a hey pass list may use P1', () {
      final figure = _line('Hey 1/2 (P1R;N2L)', beats: 8).single;
      expect(figure.move, 'hey');
      expect(figure.params['pass1'], 'partners');
    });

    test('a hey pass list may use S1/S2', () {
      final figure = _line('Hey 1/2 (S1R;S2L)', beats: 8).single;
      expect(figure.move, 'hey');
      expect(figure.params['pass1'], 'shadows');
      expect(figure.params['pass2'], 'secondShadows');
    });

    // Non-regression: extending a SHARED map must not perturb any hey the
    // decoder already read. These are corpus-shaped pass lists whose codes are
    // untouched by the P1/S1/S2 addition.
    final heyBaseline = <String, Map<String, Object?>>{
      'Hey 1/2 (WR;PL;MR;N2L~)': {
        'length': 'half',
        'pass1': 'role2s',
        'shoulder': 'right',
        'pass2': 'partners',
      },
      'Full hey (ML;PR)': {
        'length': 'full',
        'pass1': 'role1s',
        'shoulder': 'left',
        'pass2': 'partners',
      },
      'Hey 1/2 (WR;NL;MR;PL)': {
        'length': 'half',
        'pass1': 'role2s',
        'shoulder': 'right',
        'pass2': 'neighbors',
      },
      'Hey 1/2 (W ricochet;PL;MR)': {
        'length': 'half',
        'rico1': true,
        'pass1': 'role2s',
        'shoulder': 'right',
        'pass2': 'partners',
      },
    };

    heyBaseline.forEach((line, expected) {
      test('hey is unchanged: $line', () {
        final figure = _line(line, beats: 16).single;
        expect(figure.move, 'hey');
        expected.forEach((key, value) {
          expect(figure.params[key], value, reason: key);
        });
        expect(figure.params['beats'], 16);
      });
    });

    test('a hey with an unmapped code still drops to custom', () {
      // P6+ is absent from the map (beyond modelled depth), so it degrades the
      // hey exactly as it degrades a grand right and left.
      expect(_line('Hey 1/2 (P6R;P7L)', beats: 16).single.isCustom, isTrue);
    });

    test('square corners read as the v38 corner sets (#1975)', () {
      // Maintainer decision: C1, C2 and C3 are the first corners, the
      // opposites and the third corners.
      final hey = _line('Hey 1/2 (C1R;C2L)', beats: 16).single;
      expect(hey.move, 'hey');
      expect(hey.params['pass1'], 'firstCorners');
      expect(hey.params['pass2'], 'opposites');
      final grand = _passes(
        _line('Grand right and left (PR;C3L;C2R;C1L)', beats: 16),
      );
      expect(grand.every((f) => !f.isCustom), isTrue);
      expect(
        [for (final f in grand) f.params['who'] ?? f.params['whom']],
        ['partners', 'thirdCorners', 'opposites', 'firstCorners'],
      );
    });
  });

  // --- Part B: flutterwheel ---------------------------------------------------

  group('an unknown compound parent emits TCB\'s own children (#295)', () {
    test('neighbor flutterwheel becomes allemande + star promenade', () async {
      final imported = await _figures([
        '(8) Neighbor flutterwheel:',
        '     (4) Women allemande right 1/2',
        '     (4) Neighbor star promenade 1/2 (WR) (hand-in-hand with neighbor)',
      ]);
      // One sequence named for the block, holding TCB's own children.
      final group = _named(imported);
      expect(group.containerTitle, 'Neighbor flutterwheel');
      expect(group.beats, 8);
      final figures = group.subFigures;
      expect(figures.map((f) => f.move), ['allemande', 'star_promenade']);
      expect(figures[0].params['who'], 'role2s');
      expect(figures[0].params['hand'], 'right');
      expect(figures[1].params['who'], 'neighbors');
      // Beats are the children's own, summing EXACTLY to the parent's 8.
      expect(figures.map((f) => f.beats), [4, 4]);
      expect(_totalBeats(figures), 8);
      // No custom figure survives for the shorthand parent.
      expect(figures.any((f) => f.isCustom), isFalse);
    });

    test('the shorthand parent name is the group\'s title, and no child\'s '
        'note', () async {
      final group = _named(
        await _figures([
          '(8) Partner flutterwheel:',
          '     (4) Women allemande right 1/2',
          '     (4) Partner star promenade 1/2 (WR) (hand-in-hand with partner)',
        ]),
      );
      expect(group.containerTitle, 'Partner flutterwheel');
      expect(group.note, isNull);
      final figures = group.subFigures;
      // The title carries the name, so no child repeats it as a note.
      expect(figures.first.note, isNull);
      expect(
        figures[1].note?.toLowerCase() ?? '',
        isNot(contains('flutterwheel')),
      );
      // Every display line opens with the name.
      expect(
        FigureRenderer(contraTaxonomy).renderSummary(group, Dialect.canonical),
        startsWith('Partner flutterwheel - '),
      );
      // The star promenade's own annotations survive: since taxonomy v41
      // (#2789) `(WR)` fills the center params (a canonical role token, so it
      // renders under the active dialect; v26 to v40 kept it as a note), and
      // the trailing prose qualifier — which this line dropped outright before
      // v26 — is preserved verbatim as the note.
      expect(figures[1].params['center'], 'role2s');
      expect(figures[1].params['centerHand'], 'right');
      expect(figures[1].note, 'hand-in-hand with partner');
    });

    final variants = <String, List<String>>{
      'partner': [
        '(8) Partner flutterwheel:',
        '     (4) Women allemande right 1/2',
        '     (4) Partner star promenade 1/2 (WR) (hand-in-hand with partner)',
      ],
      'partner reverse (men lead, left hand)': [
        '(8) Partner reverse flutterwheel:',
        '     (4) Men allemande left 1/2',
        '     (4) Partner star promenade 1/2 (ML) (hand-in-hand with partner)',
      ],
      'neighbor reverse': [
        '(8) Neighbor reverse flutterwheel:',
        '     (4) Men allemande left 1/2',
        '     (4) Neighbor star promenade 1/2 (ML) (hand-in-hand with neighbor)',
      ],
      'along the set': [
        '(8) Partner flutterwheel (along the set):',
        '     (4) Women allemande right 1/2',
        '     (4) Partner star promenade 1/2 (WR) (hand-in-hand with partner)',
      ],
      'with an N-relationship qualifier': [
        '(8) Partner flutterwheel [with N2]:',
        '     (4) Women allemande right 1/2',
        '     (4) Partner star promenade 1/2 (WR) (hand-in-hand with partner)',
      ],
      'N2 neighbor': [
        '(8) N2 neighbor flutterwheel:',
        '     (4) Women allemande right 1/2',
        '     (4) N2 neighbor star promenade 1/2 (WR)',
      ],
      'shadow, uneven child beats': [
        '(6) Shadow reverse flutterwheel:',
        '     (2) Men allemande left 1/2',
        '     (4) Shadow star promenade 1/2 (ML) (hand-in-hand with shadow)',
      ],
    };

    variants.forEach((label, lines) {
      test('corpus variant: $label', () async {
        final group = _named(await _figures(lines));
        expect(group.containerTitle?.toLowerCase(), contains('flutterwheel'));
        final figures = group.subFigures;
        expect(figures.map((f) => f.move), ['allemande', 'star_promenade']);
        expect(figures.any((f) => f.isCustom), isFalse);
        // Children's beats always total the parent's stated beats.
        final parentBeats = int.parse(
          RegExp(r'^\((\d+)\)').firstMatch(lines.first)!.group(1)!,
        );
        expect(_totalBeats(figures), parentBeats);
        expect(group.beats, parentBeats);
      });
    });

    test(
      'ANY unstructurable child keeps the block whole-custom (never a mix)',
      () async {
        // `Right-hand star left` contradicts itself and does not structure,
        // so the block `(12) Grand partner flutterwheel:` stays one custom
        // parent. (The corpus's own `Women star right 1/2` has structured
        // since taxonomy v41 gave a star a `who`, #3022.)
        final figures = await _figures([
          '(12) Grand partner flutterwheel:',
          '     (4) Right-hand star left',
          '     (8) Partner star promenade 1/2 (WR) (hand-in-hand with partner)',
        ]);
        expect(figures.length, 1);
        expect(figures.single.isCustom, isTrue);
        expect(figures.single.beats, 12);
        // The decomposition still rides along in the note (nothing dropped).
        expect(figures.single.note, contains('star promenade'));
        expect(figures.single.note, contains('star left'));
      },
    );

    test('a preceding balance line does NOT fold into a child', () async {
      final figures = await _figures([
        '(4) Balance ring',
        '(8) Neighbor flutterwheel:',
        '     (4) Women allemande right 1/2',
        '     (4) Neighbor star promenade 1/2 (WR) (hand-in-hand with neighbor)',
      ]);
      expect(figures.map((f) => f.move), ['balance_the_ring', sequenceMove]);
      expect(_danced(figures).map((f) => f.move), [
        'balance_the_ring',
        'allemande',
        'star_promenade',
      ]);
      expect(_totalBeats(figures), 12);
    });
  });

  // --- Grouping a named block never costs a fold or a figure -----------------

  group('a named block stays flat when grouping it would change it', () {
    test('a balance line folded into its first child keeps it flat, and '
        'keeps the fold', () async {
      final figures = await _figures([
        '(4) Partner balance',
        '(16) Swing and circle:',
        '     (8) Partner swing',
        '     (8) Circle left 3/4',
      ]);
      // The balance folds into the swing exactly as it did before titles:
      // grouping must not steal a figure the fold consumed.
      expect(figures.any((f) => f.isContainer), isFalse);
      expect(figures.map((f) => f.move), ['swing', 'circle']);
      expect(figures.first.params['prefix'], 'balance');
      expect(_totalBeats(figures), 20);
      // The name stays where it was, on the first child.
      expect(figures.first.note, contains('Swing and circle'));
    });

    test('a line folded into its last child keeps it flat, and keeps the '
        'fold', () async {
      final figures = await _figures([
        '(8) Ocean opener:',
        '     (4) Neighbor allemande right 1/2',
        '     (4) Pass the ocean',
        '(4) Balance wave',
      ]);
      expect(figures.any((f) => f.isContainer), isFalse);
      expect(figures.map((f) => f.move), ['allemande', 'pass_the_ocean']);
      expect(figures.last.params['balance'], isTrue);
      expect(_totalBeats(figures), 12);
    });

    test('a fold inside the block keeps it flat (interrupted square '
        'through)', () async {
      final figures = await _figures([
        '(8) Interrupted square through 2:',
        '     (4) Partner balance (RH)',
        '     (4) Square through 2 (PR;N1L)',
      ]);
      expect(figures.single.move, 'square_through');
      expect(figures.single.note, 'Interrupted square through 2');
    });

    test('a block longer than its phrase keeps it flat', () async {
      // Eight-beat phrases: a sequence must fit one, as the editor requires.
      final adapter = CallersBoxAdapter();
      Future<List<Figure>> eightBeatPhrases(List<String> lines) async {
        final payload = jsonEncode({
          'ID': '9002',
          'Name': 'Short phrases',
          'Permission': 'full',
          'PhraseStructure': '8*4*2',
          'phrases': [
            {'name': 'A1', 'figures': lines},
          ],
        });
        final found = await adapter.discover(ImportRequest(payload: payload));
        return figuresOf(
          adapter.parse(await adapter.fetch(found.single)).dance,
        );
      }

      final long = await eightBeatPhrases([
        '(16) Georgia Rang Tang:',
        '     (4) Partner allemande right 3/4',
        '     (4) Women pass left',
        '     (4) N2 neighbor allemande left 1',
        '     (4) Women pass right',
      ]);
      expect(long.any((f) => f.isContainer), isFalse);
      expect(long.first.note, 'Georgia Rang Tang');

      // One that fits the phrase is still grouped.
      final fits = await eightBeatPhrases([
        '(8) Neighbor flutterwheel:',
        '     (4) Women allemande right 1/2',
        '     (4) Neighbor star promenade 1/2 (WR)',
      ]);
      expect(_named(fits).containerTitle, 'Neighbor flutterwheel');
    });

    test('a block is grouped only if it fits the phrase it starts in '
        '(23 November 2026)', () async {
      // A1 and A2 are 8 beats each, B is 16. The same 12-beat block is too
      // long for A1 and fits B.
      final adapter = CallersBoxAdapter();
      Future<List<Figure>> import(List<Map<String, Object>> phrases) async {
        final payload = jsonEncode({
          'ID': '9003',
          'Name': 'Uneven phrases',
          'Permission': 'full',
          'PhraseStructure': '2*4*2 + 1*8*2',
          'phrases': phrases,
        });
        final found = await adapter.discover(ImportRequest(payload: payload));
        return figuresOf(
          adapter.parse(await adapter.fetch(found.single)).dance,
        );
      }

      const block = [
        '(12) Allemande run:',
        '     (4) Neighbor allemande right 1/2',
        '     (4) Partner allemande left 1/2',
        '     (4) Neighbor allemande right 1/2',
      ];
      final inA1 = await import([
        {'name': 'A1', 'figures': block},
      ]);
      expect(inA1.any((f) => f.isContainer), isFalse);
      expect(inA1.first.note, 'Allemande run');

      final inB = await import([
        {
          'name': 'A1',
          'figures': ['(8) Neighbor swing'],
        },
        {
          'name': 'A2',
          'figures': ['(8) Partner swing'],
        },
        {'name': 'B', 'figures': block},
      ]);
      expect(inB, hasLength(3));
      expect(inB.last.isSequence, isTrue);
      expect(inB.last.containerTitle, 'Allemande run');
    });

    test('a block later in a phrase entry starts after the figures and blocks '
        'before it', () async {
      // A is 16 beats, then two phrases of 8 from 16. In one entry: a block
      // at 0 fits A; after it and a 4-beat line, the same block starts at
      // 16, in an 8-beat phrase, and stays flat.
      final payload = jsonEncode({
        'ID': '9004',
        'Name': 'Long then short phrases',
        'Permission': 'full',
        'PhraseStructure': '1*8*2 + 2*4*2',
        'phrases': [
          {
            'name': 'A',
            'figures': [
              '(12) Allemande run:',
              '     (4) Neighbor allemande right 1/2',
              '     (4) Partner allemande left 1/2',
              '     (4) Neighbor allemande right 1/2',
              '(4) Partner allemande left 1/2',
              '(12) Allemande run:',
              '     (4) Neighbor allemande right 1/2',
              '     (4) Partner allemande left 1/2',
              '     (4) Neighbor allemande right 1/2',
            ],
          },
        ],
      });
      final adapter = CallersBoxAdapter();
      final found = await adapter.discover(ImportRequest(payload: payload));
      final figures = figuresOf(
        adapter.parse(await adapter.fetch(found.single)).dance,
      );
      expect(figures.first.isSequence, isTrue);
      expect(figures.where((f) => f.isSequence), hasLength(1));
      expect(figures, hasLength(5));
    });

    test('more figures than a sequence holds keeps it flat', () async {
      final figures = await _figures([
        '(20) Allemande marathon:',
        '     (4) Neighbor allemande right 1/2',
        '     (4) Partner allemande left 1/2',
        '     (4) Neighbor allemande right 1/2',
        '     (4) Partner allemande left 1/2',
        '     (4) Neighbor allemande right 1/2',
      ]);
      expect(figures, hasLength(kMaxSequenceFigures + 1));
      expect(figures.any((f) => f.isContainer), isFalse);
      expect(figures.first.note, 'Allemande marathon');
    });

    test(
      'a name longer than a title holds keeps it flat, name intact',
      () async {
        final name = 'Neighbor flutterwheel ${'very ' * 20}slowly';
        expect(name.length, greaterThan(kMaxContainerTitleLength));
        final figures = await _figures([
          '(8) $name:',
          '     (4) Women allemande right 1/2',
          '     (4) Neighbor star promenade 1/2 (WR)',
        ]);
        expect(figures.any((f) => f.isContainer), isFalse);
        expect(figures.first.note, name);
      },
    );
  });

  // --- The decomposition rule is GENERAL, not flutterwheel-only --------------

  group('corpus compound families all decompose (#295)', () {
    // The "unknown parent + all children structure" rule fires on 877 compound
    // blocks across 81 distinct parent names in the full TCB corpus —
    // flutterwheel is only ~135 of them. These are the biggest families,
    // verbatim from the corpus, so the tests cover the real blast radius rather
    // than one figure.
    final families =
        <
          String,
          ({List<String> lines, List<String> moves, int beats, String note})
        >{
          // 331 blocks (with the `… 4` and `[with …]` variants), dance #19238.
          // #804: square_through is now in _balanceMergeMoves, so the
          // preceding balance child folds into the square_through (balance:
          // true, summed beats = 8). One structured figure, not two.
          'interrupted square through 2': (
            lines: [
              '(8) Interrupted square through 2:',
              '     (4) Partner balance (RH)',
              '     (4) Square through 2 (PR;N1L)',
            ],
            moves: ['square_through'],
            beats: 8,
            note: 'Interrupted square through 2',
          ),
          // 141 blocks (all `modified right and left through` variants), #6523.
          'modified right and left through with partner': (
            lines: [
              '(8) Modified right and left through with partner:',
              '     (4) Pass through across (N3R)',
              '     (4) Partner California twirl',
            ],
            moves: ['pass_through', 'california_twirl'],
            beats: 8,
            note: 'Modified right and left through with partner',
          ),
          // 66 blocks across the open ladies/gents chain family, #6165.
          'open ladies chain to neighbor': (
            lines: [
              '(8) Open ladies chain to neighbor:',
              '     (4) Women allemande right 1/2',
              '     (4) Neighbor allemande left 3/4',
            ],
            moves: ['allemande', 'allemande'],
            beats: 8,
            // Gendered terms are canonicalized to role tokens by `scrubFigureText`
            // repo-wide (the revolving-door suite pins the same for the custom
            // path); the QUALIFIER "Open …" survives untouched, which is what
            // matters — the shorthand name must not be normalized away.
            note: 'Open role2s chain to neighbor',
          ),
          // 47 blocks, #300798 — four children, not two.
          'georgia rang tang': (
            lines: [
              '(16) Georgia Rang Tang:',
              '     (4) Partner allemande right 3/4',
              '     (4) Women pass left',
              '     (4) N2 neighbor allemande left 1',
              '     (4) Women pass right',
            ],
            moves: ['allemande', 'pass_by', 'allemande', 'pass_by'],
            beats: 16,
            note: 'Georgia Rang Tang',
          ),
          // 34 blocks, #6000 — four children with uneven beats (2+6+2+6).
          'hey along sides': (
            lines: [
              '(16) Hey along sides:',
              '     (2) Pass through along (NR)',
              '     (6) N2 neighbor left shoulder round 1',
              '     (2) Pass through along (N1R)',
              '     (6) N0 neighbor left shoulder round 1',
            ],
            moves: [
              'pass_through',
              'shoulder_round',
              'pass_through',
              'shoulder_round',
            ],
            beats: 16,
            note: 'Hey along sides',
          ),
          // 8 blocks, #11487.
          'catch all eight': (
            lines: [
              '(10) Catch all eight:',
              '     (4) Neighbor allemande right 1/2',
              '     (6) Neighbor allemande left 1 & 1/4',
            ],
            moves: ['allemande', 'allemande'],
            beats: 10,
            note: 'Catch all eight',
          ),
        };

    families.forEach((label, spec) {
      test('$label decomposes with its name kept verbatim', () async {
        final imported = await _figures(spec.lines);
        final figures = _danced(imported);
        expect(figures.map((f) => f.move), spec.moves);
        expect(figures.any((f) => f.isCustom), isFalse);
        // The children's own beats total the parent's exactly — no drift.
        expect(_totalBeats(figures), spec.beats);
        expect(_totalBeats(imported), spec.beats);
        // The shorthand name is load-bearing now that the rule is general: the
        // qualifier ("Interrupted", "Modified", "Open", …) must survive
        // verbatim, never truncated or normalized away. A block of two to
        // four figures carries it as its sequence's title; one whose
        // figures fold into one (interrupted square through) keeps it as
        // that figure's note.
        if (spec.moves.length == 1) {
          expect(imported.single.note, spec.note);
        } else {
          expect(_named(imported).containerTitle, spec.note);
          expect(figures.every((f) => f.note == null), isTrue);
        }
      });
    });

    test(
      'a MODIFIED revolving door decomposes; the bare one still collapses',
      () async {
        // The sharpest contrast in the corpus (#19305): `revolving_door` is a
        // taxonomy move, so the bare parent collapses; the "Modified …"
        // shorthand is not, so TCB's own children win.
        final group = _named(
          await _figures([
            '(10) Modified revolving door:',
            '     (2) Partner star promenade 1/4 (WR) [with N1]',
            '     (8) Women allemande right 1',
          ]),
        );
        expect(group.containerTitle, 'Modified revolving door');
        final modified = group.subFigures;
        expect(modified.map((f) => f.move), ['star_promenade', 'allemande']);
        // The star promenade's `(WR)` center annotation (the center params
        // since taxonomy v41, #2789; a note from v26) and its `[with N1]`
        // qualifier both survive — the latter was silently dropped before
        // v26. The block's name is the title, not part of it.
        expect(modified.first.params['center'], 'role2s');
        expect(modified.first.params['centerHand'], 'right');
        expect(modified.first.note, 'with N1');
        expect(_totalBeats(modified), 10);
        expect(group.beats, 10);

        final bare = await _figures([
          '(6) Revolving door:',
          '     (4) Partner star promenade 1/2 (WR)',
          '     (2) Women allemande right 1/2',
        ]);
        expect(bare.single.move, 'revolving_door');
        expect(_totalBeats(bare), 6);
      },
    );

    test(
      'a family block with ONE unstructurable child stays whole-custom',
      () async {
        // Same shape as the georgia-rang-tang family, but one child is prose
        // the recognizer cannot account for. All-or-nothing: the block must
        // collapse to a single custom parent, never a half-structured mix.
        final figures = await _figures([
          '(16) Georgia Rang Tang:',
          '     (4) Partner allemande right 3/4',
          '     (4) Women wave at the band',
          '     (4) N2 neighbor allemande left 1',
          '     (4) Women pass right',
        ]);
        expect(figures.length, 1);
        expect(figures.single.isCustom, isTrue);
        expect(figures.single.beats, 16);
        // The full decomposition still rides along in the note.
        expect(figures.single.note, contains('allemande'));
        expect(figures.single.note, contains('wave at the band'));
      },
    );
  });

  // --- Regression: the (START-END) compound-parent beat corruption -----------

  group('a (START-END) compound parent no longer double-counts beats', () {
    // `_beatsPrefix` gained `(START-END)` span support in #555, but
    // `_compoundParent` did not. A compound whose parent carried a span was
    // therefore NOT recognised as a compound at all: the parent became its own
    // figure AND its indented children were emitted alongside it, so the block
    // contributed parent + children beats instead of just the parent's. Both
    // patterns now share the same inclusive `END - START + 1` rule.
    const block = [
      '(7-12) [Top two couples] Neighbor flutterwheel:',
      '     (2) Women allemande right 1/2',
      '     (4) Neighbor star promenade 1/2 (WR) (hand-in-hand with neighbor)',
    ];

    test(
      'the block is consumed as ONE compound, not parent + children',
      () async {
        final figures = _named(await _figures(block)).subFigures;
        // Two figures (the children), NOT three (a custom parent plus them).
        expect(figures.length, 2);
        expect(figures.map((f) => f.move), ['allemande', 'star_promenade']);
        expect(figures.any((f) => f.isCustom), isFalse);
      },
    );

    test('beats total the parent span (6), not the corrupted 12', () async {
      final figures = await _figures(block);
      // The span 7-12 is 6 beats inclusive, which the children (2 + 4) match.
      // The bug produced 6 (parent) + 6 (children) = 12.
      expect(_totalBeats(figures), 6);
    });

    test('section placement is correct for a span parent mid-phrase', () async {
      final figures = await _figures([
        '(1-6) Neighbor balance and swing',
        ...block,
        '(13-16) Circle left 3/4',
      ]);
      // 6 + 6 + 4 = 16 — one clean phrase. The bug inflated this to 22.
      expect(_totalBeats(figures), 16);
    });

    test('a backwards span declines the collapse instead of throwing', () async {
      // OWASP: untrusted input. A `(12-7)` span yields 0 beats, which fails the
      // `parentBeats > 0` guard, so the pre-pass declines safely and the lines
      // flow through the ordinary per-line path (parse-never-fails).
      final figures = await _figures([
        '(12-7) Neighbor flutterwheel:',
        '     (2) Women allemande right 1/2',
        '     (4) Neighbor star promenade 1/2 (WR)',
      ]);
      expect(figures, isNotEmpty);
      // The parent is NOT collapsed away, so its text survives verbatim.
      expect(
        figures.any((f) => f.isCustom && _text(f).contains('flutterwheel')),
        isTrue,
      );
    });
  });

  group('known compound parents are unchanged', () {
    test('revolving door still collapses to the single parent move', () async {
      final figures = await _figures([
        '(6) Revolving door:',
        '     (4) Partner star promenade 1/2 (WR)',
        '     (2) Women allemande right 1/2',
        '(10) Neighbor swing',
      ]);
      expect(figures.map((f) => f.move), ['revolving_door', 'swing']);
      expect(figures.first.beats, 6);
      // Children are subsumed, never emitted, even though BOTH structure.
      expect(figures.where((f) => f.move == 'star_promenade'), isEmpty);
      expect(figures.where((f) => f.move == 'allemande'), isEmpty);
      expect(_totalBeats(figures), 16);
    });

    test(
      'an unknown parent with unstructurable children is still one custom',
      () async {
        final figures = await _figures([
          '(8) Mystery move:',
          '     (4) Do the first thing',
          '     (4) Do the second thing',
        ]);
        expect(figures.length, 1);
        expect(figures.single.isCustom, isTrue);
        expect(figures.single.beats, 8);
      },
    );
  });

  // --- End to end -------------------------------------------------------------

  group('end-to-end: TCB #10042 "334" (Diane Silver)', () {
    late StructuredDraft draft;

    setUp(() async {
      // The dance verbatim from `dance.php?id=10042&format=JSON`, whose
      // ContraDB twin (#3403) writes the same choreography as pull-bys.
      final adapter = CallersBoxAdapter();
      final payload = jsonEncode({
        'ID': '10042',
        'Name': '334',
        'Permission': 'full',
        'Authors': ['Diane Silver'],
        'phrases': [
          {
            'name': 'A1',
            'figures': [
              '(4) N1 neighbor balance (RH)',
              '(4) Grand right and left (N1R;N2L)',
              '(4) N3 neighbor balance (RH)',
              '(4) N3 neighbor box the gnat',
            ],
          },
          {
            'name': 'A2',
            'figures': [
              '(4) Grand right and left (N3R;N2L)',
              '(12) N1 neighbor swing',
            ],
          },
          {
            'name': 'B1',
            'figures': ['(8) Men allemande left 1 & 1/2', '(8) Partner swing'],
          },
          {
            'name': 'B2',
            'figures': [
              '(8) Circle left 3/4',
              '(4) Balance ring',
              '(4) Partner California twirl',
            ],
          },
        ],
      });
      final discovered = await adapter.discover(
        ImportRequest(payload: payload),
      );
      final raw = await adapter.fetch(discovered.single);
      draft = adapter.parse(raw);
    });

    test('both grand-right-and-lefts decompose to 2 pull-bys each', () {
      final grands = figuresOf(
        draft.dance,
      ).where((f) => f.containerTitle == 'Grand right and left').toList();
      expect(grands.map((f) => f.beats), [4, 4]);
      final pullBys = [for (final g in grands) ...g.subFigures];
      expect(pullBys.map((f) => f.move), everyElement('pull_by'));
      expect(pullBys.length, 4);
      expect(pullBys.map((f) => f.params['who']), [
        'neighbors',
        'nextNeighbors',
        'thirdNeighbors',
        'nextNeighbors',
      ]);
      expect(pullBys.map((f) => f.params['hand']), [
        'right',
        'left',
        'right',
        'left',
      ]);
      expect(pullBys.every((f) => f.beats == 2), isTrue);
    });

    test('the dance still totals 64 beats (no drift from the fan-out)', () {
      expect(_totalBeats(figuresOf(draft.dance)), 64);
    });

    test('section placement is unchanged (A1/A2/B1/B2 all land on 16)', () {
      final sections = deriveSections(
        figuresOf(draft.dance),
        PhraseStructure.standard,
      );
      final byLabel = <String, int>{};
      for (final sectioned in sections) {
        byLabel[sectioned.label] =
            (byLabel[sectioned.label] ?? 0) + sectioned.figure.beats;
      }
      expect(byLabel['A1'], 16);
      expect(byLabel['A2'], 16);
      expect(byLabel['B1'], 16);
      expect(byLabel['B2'], 16);
      // The first grand right and left starts mid-A1, at beat 4.
      final firstPullBy = sections.firstWhere(
        (s) => s.figure.containerTitle == 'Grand right and left',
      );
      expect(firstPullBy.startBeat, 4);
      expect(firstPullBy.label, 'A1');
    });

    test('parse never fails and the draft is well structured', () {
      expect(figuresOf(draft.dance), isNotEmpty);
      expect(figuresOf(draft.dance).where((f) => f.isCustom), isEmpty);
      expect(draft.quality.score, greaterThan(0.5));
    });
  });
}
