import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// The Caller's Box's facing and shape lines (the custom-figure survey's
/// family T5): a clause or a 0-count line that only says which way dancers
/// face or what shape they form, after a figure that reads.
///
/// Who decided each reading:
///
/// - The maintainer (2026-12-12): where the figure before already has an
///   `endFacing`, "fold the facing into those as a parameterized value, then
///   fold the rest into the figure note"; `form wave of four` "is an existing
///   figure, form short waves. The others can be notes"; a counted facing
///   line after a hall is #2911, tested in `callersbox_hall_facing_test.dart`.
/// - The maintainer (2026-12-12): "face across is a swing with
///   endfacing=in".
/// - The agent's calls, each named where it is tested: a side of a meanwhile reads a trailing facing
///   only when the whole side is one figure; a wave-of-four clause that does
///   not read stays text; a clause with `and` in it is not a facing.
///
/// Each wording is quoted from the corpus with a dance id that writes it,
/// unless marked "Not corpus wording".

List<Figure> _line(String text, [int beats = 8]) => parseFigureLines(
  text,
  beats: beats,
  frontEnd: tcbFigureFrontEnd,
  laterClausesShareLineCount: true,
);

Figure _one(String text, [int beats = 8]) {
  final figures = _line(text, beats);
  expect(figures, hasLength(1), reason: text);
  return figures.single;
}

void _expectCustom(String text, [int beats = 8]) {
  final figures = _line(text, beats);
  expect(figures, hasLength(1), reason: text);
  expect(figures.single.isCustom, isTrue, reason: '$text: ${figures.single}');
  expect(figures.single.beats, beats);
}

/// A dance of [phrases] (name to lines) imported by the Caller's Box adapter;
/// its top-level figures.
Future<List<Figure>> _import(Map<String, List<String>> phrases) async {
  final adapter = CallersBoxAdapter();
  final payload = jsonEncode({
    'ID': '9003',
    'Name': 'Trailing facings',
    'Permission': 'full',
    'phrases': [
      for (final e in phrases.entries) {'name': e.key, 'figures': e.value},
    ],
  });
  final found = await adapter.discover(ImportRequest(payload: payload));
  return figuresOf(adapter.parse(await adapter.fetch(found.single)).dance);
}

int _total(List<Figure> figures) => figures.fold(0, (sum, f) => sum + f.beats);

void main() {
  group('a facing or shape clause after any move is its note', () {
    for (final (id, line, beats, move, note) in const [
      ('10369', 'C1 corner swing; form square', 8, 'swing', 'form square'),
      (
        '10804',
        'Partner swing; ones face down, others face up',
        12,
        'swing',
        'ones face down, others face up',
      ),
      (
        '11212',
        'Ladies chain to neighbor; form diamond (women in center)',
        8,
        'chain',
        'to neighbor; form diamond (role2s in center)',
      ),
      (
        '11430',
        'Partner butterfly whirl counterclockwise; form diamond with N2',
        4,
        'butterfly_whirl',
        'form diamond with N2',
      ),
      (
        '10346',
        'Partner allemande right 3/4; form wave of six, face away from '
            'partner',
        4,
        'allemande',
        'form wave of six, face away from partner',
      ),
      ('3920', 'Ones cast off; all face up', 4, 'cast', 'all face up'),
      (
        '17863',
        'Neighbor butterfly whirl counterclockwise; individually, face N2',
        4,
        'butterfly_whirl',
        'individually, face N2',
      ),
      // A swing's facing toward a dancer is not one its `endFacing` holds.
      ('10171', 'Partner swing; face N2', 8, 'swing', 'face N2'),
    ]) {
      test('dance $id: "$line"', () {
        final f = _one(line, beats);
        expect(f.move, move);
        expect(f.note, note);
        expect(f.beats, beats);
      });
    }

    test('a dolphin hey keeps its shape clause as a note', () {
      // The T6 heys survey's wording; it stayed custom until this ruling.
      final f = _one(
        'Dolphin hey 1 & 3/12 (twos pass M1R to begin); form ring of four',
      );
      expect(f.move, 'dolphin_hey');
      expect(f.note, '1 & 3/12; form ring of four');
    });
  });

  group('a bare facing the figure has a param for is that param', () {
    for (final (id, line, beats, facing) in const [
      ('dance 10119', 'Ones swing; face up', 8, 'up'),
      ('dance 10095', 'Ones swing; face down', 8, 'down'),
      ('Not corpus wording', 'Partner swing; face along', 8, 'along'),
      ('Not corpus wording', 'Partner swing; face out', 8, 'out'),
    ]) {
      test('$id: "$line"', () {
        final f = _one(line, beats);
        expect(f.move, 'swing');
        expect(f.params['endFacing'], facing);
        expect(f.note, isNull);
      });
    }

    // The maintainer (2026-12-12): "face across is a swing with
    // endfacing=in"; `face in` the same (agent's call).
    for (final (id, line, beats) in const [
      ('dance 10809', 'Partner swing; face across', 12),
      ('Not corpus wording', 'Partner swing; face in', 8),
    ]) {
      test('$id: "$line" is endFacing in', () {
        final f = _one(line, beats);
        expect(f.move, 'swing');
        expect(f.params['endFacing'], 'in');
        expect(f.note, isNull);
      });
    }

    test('dance 15233: the facing is the param, the second clause a note', () {
      final f = _one('Twos swing; face up; individually, face out');
      expect(f.move, 'swing');
      expect(f.params['endFacing'], 'up');
      expect(f.note, 'individually, face out');
    });

    test('a gate holds a cardinal facing, not a dancer', () {
      // Not corpus wording.
      final up = _one('Partner gate clockwise 1/2; face up', 4);
      expect(up.move, 'gate');
      expect(up.params['endFacing'], 'up');
      // Not corpus wording.
      final n2 = _one('Partner gate clockwise 1/2; face N2', 4);
      expect(n2.move, 'gate');
      expect(n2.params['endFacing'], anyOf(isNull, ParamVocab.unspecified));
      expect(n2.note, contains('face N2'));
      // Not corpus wording. A gate's `in` is shown (` to face in`), and
      // `across` is `in` as for the swing (agent's call, after the
      // maintainer's ruling on the swing).
      for (final line in const [
        'Partner gate clockwise 1/2; face in',
        'Partner gate clockwise 1/2; face across',
      ]) {
        final f = _one(line, 4);
        expect(f.move, 'gate', reason: line);
        expect(f.params['endFacing'], 'in', reason: line);
        expect(f.note, isNull, reason: line);
      }
    });

    test('dance 18756: a courtesy turn holds a dancer', () {
      final f = _one('Partner courtesy turn (in center); face N3', 4);
      expect(f.move, 'courtesy_turn');
      expect(f.params['endFacing'], 'thirdNeighbors');
      expect(f.note, 'in center');
    });

    test('dance 13440: a courtesy turn keeps a cardinal facing as a note', () {
      // Its `endFacing` is a dancer, never a direction.
      final f = _one('Ones courtesy turn; face down', 4);
      expect(f.move, 'courtesy_turn');
      expect(f.params['endFacing'], anyOf(isNull, ParamVocab.unspecified));
      expect(f.note, 'face down');
    });

    test('a figure that already states its facing keeps it', () {
      final swing = _one('Ones swing; face up');
      expect(tcbWithEndFacing(swing, 'face down'), isNull);
      expect(tcbWithEndFacing(swing, 'face up'), isNull);
    });

    test('only a move with the param takes one', () {
      // Not corpus wording.
      final f = _one('Partner allemande right 1; face up');
      expect(f.move, 'allemande');
      expect(f.params.containsKey('endFacing'), isFalse);
      expect(f.note, 'face up');
    });
  });

  group('form wave of four is form short waves', () {
    test('a clause of its own is the figure, as on main', () {
      // Not corpus wording (dance 10634 writes it on a side of a meanwhile).
      final figures = _line('Men allemande left 3/4; form wave of four');
      expect(figures.map((f) => f.move), ['allemande', 'form_short_waves']);
    });

    // The agent's call: a wave of four the figure cannot read stays text
    // rather than a note, which would hide the figure the maintainer named.
    for (final (id, line) in const [
      (
        'dance 161',
        'Partner allemande left 1 & 1/4; form wave of four with couple from '
            'another square',
      ),
      ('Not corpus wording', 'Ones swing; form wave of four without hands'),
    ]) {
      test('$id: "$line" stays custom', () => _expectCustom(line));
    }

    test('a wave of four joined to others is not one, and is a note', () {
      // Not corpus wording; the corpus has `form wave of four+, joining with
      // waves from other major sets` on a side of a meanwhile.
      final f = _one('Partner swing; form wave of four+, joining with waves');
      expect(f.move, 'swing');
      expect(f.note, 'form wave of four+, joining with waves');
    });
  });

  group('what is not a facing or a shape keeps the line custom', () {
    test('dance 12634: a clause with "and" is a move', () {
      _expectCustom(
        'Partner swing (in center); face neighbor; twos face each other and '
        'fall back',
      );
    });

    for (final text in const [
      'form square',
      'ones face down, others face up',
      'role1s face down, role2s face up',
      'individually, face N2',
      'all face up',
      'form lines at sides (ones in center)',
      'form wave of six',
      'form wave of four+, joining with waves',
    ]) {
      test('"$text" is a facing or a shape', () {
        expect(isTcbFacingOrFormingStatement(text), isTrue);
      });
    }

    for (final text in const [
      'form wave of four',
      'form waves of four with N2',
      'twos face each other and fall back',
      'form long wave',
      'bend the line',
      'face',
      '',
    ]) {
      test('"$text" is not', () {
        expect(isTcbFacingOrFormingStatement(text), isFalse);
      });
    }

    test('an over-long clause is not one', () {
      expect(
        isTcbFacingOrFormingStatement('form square ${'x' * 300}'),
        isFalse,
      );
    });
  });

  group('a side of a meanwhile', () {
    test('dance 11879: a side with a trailing facing is one figure', () {
      final f = _one(
        'Ones swing; face up || [Groups of four] Sides star right 1',
      );
      expect(f.move, 'meanwhile');
      final swing = f.subFigures.first;
      expect(swing.move, 'swing');
      expect(swing.params['who'], 'ones');
      expect(swing.params['endFacing'], 'up');
    });

    test('dance 10156: a side with a trailing shape takes it as its note', () {
      final f = _one('Partner swing || Partner swing; form square');
      expect(f.move, 'meanwhile');
      expect(f.subFigures.last.move, 'swing');
      expect(f.subFigures.last.note, 'form square');
    });

    test('dance 12011: a side may also end with a note-allowlist clause', () {
      final f = _one(
        'Twos swing; finish proper || [Ones and threes] Square through 4 '
        '(PR;NL;PR;NL)',
        12,
      );
      expect(f.move, 'meanwhile');
      expect(f.subFigures.first.move, 'swing');
      expect(f.subFigures.first.note, 'finish proper');
    });

    test('dance 12519: a side that would read as two figures stays text', () {
      // The agent's call: a side holds one figure.
      final f = _one(
        'Women allemande left 3/4 || Men orbit clockwise 1/4; form wave of '
        'four',
      );
      expect(f.move, 'meanwhile');
      expect(f.subFigures.last.isCustom, isTrue);
    });

    test('a side whose `;` is a walk into a wave reads as on main', () {
      // Dance 10's wording, read the way Re-check reads a line: the side is
      // left to the walk-forward reading's own rules.
      final read = parseFigureLineFanOut(
        'Women walk forward; form long wave in center || Women fall back',
        beats: 4,
      );
      expect(read, isNotNull);
      expect(read!.subFigures.first.isCustom, isTrue);
    });

    test('Re-check upgrades a side stored as text', () {
      final stored = Figure.meanwhile(
        figures: [
          Figure(move: 'swing', params: const {'who': 'ones'}),
          customFigure('Twos swing; face up', origin: CustomOrigin.importGap),
        ],
        beats: 8,
      );
      final result = reparseImportGapFigures([stored]);
      expect(result.upgradedCount, 1);
      final side = result.figures.single.subFigures.last;
      expect(side.move, 'swing');
      expect(side.params['endFacing'], 'up');
      expect(reparseImportGapFigures(result.figures).upgradedCount, 0);
    });
  });

  group('Re-check reads a stored line as an import now does', () {
    for (final (line, move, facing, note) in const [
      ('C1 corner swing; form square', 'swing', null, 'form square'),
      ('Ones swing; face up', 'swing', 'up', null),
      (
        'Partner swing; ones face down, others face up',
        'swing',
        null,
        'ones face down, others face up',
      ),
    ]) {
      test('"$line"', () {
        final stored = customFigure(
          line,
          beats: 8,
          origin: CustomOrigin.importGap,
        );
        final result = reparseImportGapFigures([stored]);
        expect(result.upgradedCount, 1);
        final f = result.figures.single;
        expect(f.move, move);
        expect(f.params['endFacing'], facing);
        expect(f.note, note);
        expect(f.beats, 8);
        expect(reparseImportGapFigures(result.figures).upgradedCount, 0);
      });
    }

    test('a move that typing leaves custom stays custom', () {
      // Not corpus wording. Typed entry demotes a reading whose note names a
      // move or `and back`; Re-check must not undo that.
      for (final line in const [
        'Partner swing (and back); face up',
        'Ones cast off (swing); face up',
      ]) {
        expect(
          parseFigureLinesFanOut(
            line,
            beats: 8,
            demoteNoteTails: true,
          ).every((f) => f.isCustom),
          isTrue,
          reason: line,
        );
        final stored = customFigure(
          line,
          beats: 8,
          origin: CustomOrigin.importGap,
        );
        expect(
          reparseImportGapFigures([stored]).upgradedCount,
          0,
          reason: line,
        );
      }
    });

    test('a line whose clause is not a facing is left to its reader', () {
      final stored = customFigure(
        'Partner swing (in center); face neighbor; twos face each other and '
        'fall back',
        beats: 8,
        origin: CustomOrigin.importGap,
      );
      expect(reparseImportGapFigures([stored]).upgradedCount, 0);
    });
  });

  group('a 0-count line of its own folds into the figure before it', () {
    test('dance 19455: "Face neighbor" is the promenade\'s note', () async {
      final figures = await _import({
        'A2': [
          '(7) Neighbor promenade counterclockwise around the major set',
          '(0) Face neighbor',
          '(9) Neighbor swing',
        ],
      });
      expect(figures.map((f) => f.move), ['promenade', 'swing']);
      expect(figures.first.note, 'around the major set; face neighbor');
      expect(_total(figures), 16);
    });

    test('dance 10505: a shape is the circle\'s note', () async {
      final figures = await _import({
        'A2': ['(8) Circle left', '(0) Form lines at sides (ones in center)'],
      });
      expect(figures, hasLength(1));
      expect(figures.single.move, 'circle');
      expect(figures.single.note, 'form lines at sides (ones in center)');
    });

    test('dance 4181: a wave of two is the do si do\'s note', () async {
      final figures = await _import({
        'B2': [
          '(8) P1 partner do-si-do 1 & 1/2',
          '(0) Form wave of two with P2',
        ],
      });
      expect(figures, hasLength(1));
      expect(figures.single.move, 'do_si_do');
      expect(figures.single.note, 'form wave of two with P2');
    });

    test('a bare facing a swing holds is its param', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': ['(8) Partner swing', '(0) Face up'],
      });
      expect(figures, hasLength(1));
      expect(figures.single.params['endFacing'], 'up');
      expect(figures.single.note, isNull);
    });

    test(
      'dance 10090: a counted facing after a hall is its face ender (#2911)',
      () async {
        final figures = await _import({
          'A2': [
            '(6) In a line of four, go up the hall (W2-M1-W1-M2)',
            '(2) Face neighbor',
          ],
        });
        expect(figures.map((f) => f.move), ['up_the_hall']);
        expect(figures.single.params['ender'], hallEnderFace);
        expect(_total(figures), 8);
      },
    );

    test('a facing that starts a phrase stays custom', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': ['(8) Partner swing'],
        'A2': ['(0) Face partner', '(8) Partner balance and swing'],
      });
      expect(figures[1].isCustom, isTrue);
    });

    test('a facing after a meanwhile stays custom', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': ['(8) Ones swing || Twos swing', '(0) Face across'],
      });
      expect(figures.map((f) => f.move), ['meanwhile', 'custom']);
    });

    // Not corpus wording. Each line is a shape by itself
    // (`isTcbFacingOrFormingStatement`), so only the separator keeps it
    // from folding. (A well-formed `||` line is a meanwhile, never custom
    // text, so the malformed one is what reaches the fold; a `//` line is an
    // either-or figure, which no fold takes, so the adapter's own `//` guard
    // is a second line of defence this test does not isolate.)
    for (final line in const [
      '(0) Form square; ones cast off',
      '(0) Form square ||',
      '(0) Form square // form ring',
      '(0) Form square while ones cast off',
    ]) {
      test('"$line" is not folded', () async {
        final figures = await _import({
          'A1': ['(8) Partner swing', line],
        });
        expect(figures.first.move, 'swing');
        expect(figures.first.note, isNull);
      });
    }
  });
}
