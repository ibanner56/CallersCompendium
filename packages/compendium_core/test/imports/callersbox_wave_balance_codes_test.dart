import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/imports/callersbox_figure_dialect.dart'
    show tcbLongWaveHolds;
import 'package:test/test.dart';
import '../figures_support.dart';

/// Survey family T2 (issue #3023): The Caller's Box's wave balances that name
/// who holds which hand. Every wording below is a line the survey quotes.
///
/// A line is read through the real [CallersBoxAdapter] (`discover`, `fetch`,
/// `parse`), the path an import takes, and never through a fake.
Future<List<Figure>> _figuresFor(List<String> lines) async {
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

Future<Figure> _one(String line) async {
  final figures = await _figuresFor(['(4) $line']);
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

const _unspecified = ParamVocab.unspecified;

/// Short waves: `(<sides code><hand>,<centre code><hand>)`.
const _shortWaves = <(String, Map<String, Object?>)>[
  (
    'Balance wave of four (SRNL,1R)',
    {'sides': 'sameRoles', 'center': 'ones', 'centerHand': 'right'},
  ),
  (
    'Balance wave of four (SRNR,1CL)',
    {'sides': 'sameRoles', 'center': 'firstCorners', 'centerHand': 'left'},
  ),
  (
    'Balance wave of four (SRNL,2CR)',
    {'sides': 'sameRoles', 'center': 'secondCorners', 'centerHand': 'right'},
  ),
  (
    'Balance wave of four (PL,1CR)',
    {'sides': 'partners', 'center': 'firstCorners', 'centerHand': 'right'},
  ),
];

/// Long waves: who faces in, or a couple holding a hand.
const _longWaves = <(String, Map<String, Object?>)>[
  ('Balance long wave (twos face in)', {'who': 'twos'}),
  ('Balance long wave (ones face in)', {'who': 'ones'}),
  (
    'Balance long wave (1R)',
    {'whom': 'ones', 'whomHand': 'right', 'who': _unspecified},
  ),
  (
    'Balance long wave (2R)',
    {'whom': 'twos', 'whomHand': 'right', 'who': _unspecified},
  ),
  // Not in the survey's table: a couple's hold with a facing, by the same
  // decoder (the agent's call, noted in docs/design/imports.md).
  (
    'Balance long wave (1R, twos face in)',
    {'whom': 'ones', 'whomHand': 'right', 'who': 'twos'},
  ),
];

/// A wave of two is a balance by that pair with the code's hand (maintainer,
/// 2026-12-13); the line's own words stay as the note.
const _wavesOfTwo = <(String, String, String, String)>[
  ('Balance wave of two (PR)', 'partners', 'right', 'wave of two'),
  ('Balance wave of two (PL)', 'partners', 'left', 'wave of two'),
  (
    'Balance wave of two (P1R, role2s face cw)',
    'partners',
    'right',
    'wave of two; role2s face cw',
  ),
  (
    'Balance wave of two (P1L, role2s face cw)',
    'partners',
    'left',
    'wave of two; role2s face cw',
  ),
  (
    'Balance wave of two (P2L, role2s face cw)',
    'nextPartners',
    'left',
    'wave of two; role2s face cw',
  ),
  (
    'Balance wave of two (P3R, role2s face cw)',
    'thirdPartners',
    'right',
    'wave of two; role2s face cw',
  ),
  ('Balance wave of two (OL)', 'oppositeNeighbors', 'left', 'wave of two'),
];

/// What no reading holds yet: each stays custom text, whole.
const _stayCustom = <String>[
  // An unknown dancer, a mixer partner, `ON2`, a phantom.
  'Balance wave of four (PL,?R)',
  'Balance wave of four (PR,?L)',
  'Balance wave of four (NR,?L)',
  'Balance wave of four (ON2R,WL)',
  'Balance long wave (P9R,P10L, role2s face in)',
  'Balance long wave (P0L,P-1R, role2s face in)',
  'Balance wave of two (PhR)',
  // A shape the move lacks an axis or a name for.
  'Balance circular wave of four (PR,NL, role1s face in)',
  'Balance circular wave of four (PR,NL, role2s face in)',
  'Balance diagonal wave of four (N1/N2L,1R)',
  'Balance diagonal wave of four (2CCL,1R)',
  'Balance diagonal wave of four (SRNL,1R) [with ones, M2, and N2 W2]',
  // `1CC` and `2CC` (contra corners): the maintainer will rule (2026-12-14).
  'Balance wave of four (SRNR,1CCL)',
  'Balance wave of four (SRNL,2CCR)',
  'Balance long wave (1CCR, twos face in)',
  // `for all in center`: the 2026-11-23 ruling, re-affirmed 2026-12-11.
  'Balance long wave for all in center',
  'Balance long wave for all in center (PR)',
  // A role's code is a wave's centre, never a hold along the side.
  'Balance long wave (PR,WL)',
  'Balance long wave (PR,ML)',
  // `SRN` is read as a wave of four's sides only.
  'Balance long wave (SRNR,C2L)',
  // A second parenthetical: not ruled.
  'Balance wave of four (N2L,MR) (L;R)',
  'Balance long wave (P1R, role2s face in) (L;R)',
  // A bare balance names nothing.
  'Balance long wave',
  // `TB` names a dancer by the dance's formation, which these records state
  // none of (a stated one reads: see the trail buddy group).
  'Balance wave of two (TBL)',
];

void main() {
  group('wave of four: codes that name the sides and the centre', () {
    for (final (line, params) in _shortWaves) {
      test('"$line" is a balanced short wave', () async {
        final f = await _one(line);
        expect(f.move, 'form_short_waves');
        expect(f.params, {...params, 'balance': true, 'beats': 4});
        expect(f.note, isNull);
      });
    }

    test(
      'a stated hand of the centre pair opposes the sides, or it is text',
      () async {
        // `SRNL` and `1L` hold the same hand: not a wave of four.
        expect((await _one('Balance wave of four (SRNL,1L)')).isCustom, isTrue);
      },
    );

    test('the same pair after a formed wave folds into it', () async {
      final figures = await _figuresFor([
        '(8) Circle right 3/4; form wave of four',
        '(4) Balance wave of four (SRNL,1R)',
      ]);
      expect(figures.map((f) => f.move), ['circle', 'form_short_waves']);
      expect(figures.last.params['balance'], isTrue);
      expect(figures.last.params['sides'], 'sameRoles');
      expect(figures.last.params['center'], 'ones');
      expect(figures.last.params['centerHand'], 'right');
    });
  });

  group('long wave: who faces in, or a couple\'s hold', () {
    for (final (line, params) in _longWaves) {
      test('"$line" is a balanced long wave', () async {
        final f = await _one(line);
        expect(f.move, 'form_long_waves');
        expect(f.params, {...params, 'balance': true, 'beats': 4});
        expect(f.note, isNull);
      });
    }

    test('a facing-only balance folds into a bare long wave', () async {
      final figures = await _figuresFor([
        '(4) Form long wave',
        '(4) Balance long wave (twos face in)',
      ]);
      expect(figures, hasLength(1));
      expect(figures.single.move, 'form_long_waves');
      expect(figures.single.params['who'], 'twos');
      expect(figures.single.params['balance'], isTrue);
    });

    test('a couple\'s hold folds into a bare long wave', () async {
      final figures = await _figuresFor([
        '(8) Neighbor do-si-do; form long wave',
        '(4) Balance long wave (1R)',
      ]);
      expect(figures.map((f) => f.move), ['do_si_do', 'form_long_waves']);
      expect(figures.last.params, {
        'whom': 'ones',
        'whomHand': 'right',
        'who': _unspecified,
        'balance': true,
        'beats': 4,
      });
    });

    test(
      'a couple\'s hold joins the wave\'s other hold, by the other hand',
      () async {
        final figures = await _figuresFor([
          '(8) Neighbor do-si-do; form long wave (P2L)',
          '(4) Balance long wave (1R)',
        ]);
        expect(figures, hasLength(2));
        expect(figures.last.params['whom'], 'nextPartners');
        expect(figures.last.params['whomHand'], 'left');
        expect(figures.last.params['whom2'], 'ones');
      },
    );

    test('a couple\'s hold by the wave\'s own hand is not folded in', () async {
      final figures = await _figuresFor([
        '(8) Neighbor do-si-do; form long wave (P2R)',
        '(4) Balance long wave (1R)',
      ]);
      expect(figures, hasLength(3));
      expect(figures.last.isCustom, isTrue);
      expect(figures.last.params['text'], 'Balance long wave (1R)');
    });

    test(
      'a facing that disagrees with the wave\'s keeps the balance as text',
      () async {
        final figures = await _figuresFor([
          '(4) Form long wave (P2L, role2s face in)',
          '(4) Balance long wave (twos face in)',
        ]);
        expect(figures.last.isCustom, isTrue);
      },
    );

    // The forming line shares `tcbLongWaveHolds`. A balance's wider reading
    // must not reach it: these are the forming lines' readings before #3023.
    test('a forming line keeps its facing as the note', () async {
      final f = (await _figuresFor([
        '(0) Form long wave (twos face in)',
      ])).single;
      expect(f.move, 'form_long_waves');
      expect(f.params['who'], _unspecified);
      expect(f.params.containsKey('whom'), isFalse);
      expect(f.note, 'twos face in');
    });

    test('a forming line with a couple code stays text', () async {
      expect(
        (await _figuresFor(['(0) Form long wave (1R)'])).single.isCustom,
        isTrue,
      );
    });
  });

  group('tcbLongWaveHolds reads the wider balance shapes only on request', () {
    // The forming line's only caller screens a field for a letter first, so
    // no line of text reaches the difference: the default is held here.
    test('a facing alone is no hold unless it is a balance reading', () {
      expect(tcbLongWaveHolds('twos face in'), isNull);
      expect(tcbLongWaveHolds('twos face in', facingRequired: false), isNull);
      expect(tcbLongWaveHolds('twos face in', balanceReading: true), {
        'who': 'twos',
      });
    });

    test('a couple code is no hold unless it is a balance reading', () {
      expect(tcbLongWaveHolds('1r', facingRequired: false), isNull);
      expect(tcbLongWaveHolds('1r, twos face in'), isNull);
      expect(tcbLongWaveHolds('1r', balanceReading: true), {
        'whom': 'ones',
        'whomHand': 'right',
        'who': _unspecified,
      });
    });

    test('a couple code beside a second hold, and M or W, stay refused', () {
      expect(tcbLongWaveHolds('1r, n2l', balanceReading: true), isNull);
      expect(tcbLongWaveHolds('n2l, 1r', balanceReading: true), isNull);
      expect(tcbLongWaveHolds('mr', balanceReading: true), isNull);
      expect(
        tcbLongWaveHolds('wl, twos face in', balanceReading: true),
        isNull,
      );
    });

    test('a pair with no facing still needs one on a balance', () {
      expect(tcbLongWaveHolds('nr', balanceReading: true), isNull);
    });
  });

  group('wave of two: a balance by the pair the code names', () {
    for (final (line, who, hand, note) in _wavesOfTwo) {
      test('"$line" is partners\' balance, $who $hand', () async {
        final f = await _one(line);
        expect(f.move, 'balance');
        expect(f.params, {'who': who, 'hand': hand, 'beats': 4});
        expect(f.note, note);
      });
    }

    test('it stays a balance of its own before a swing', () async {
      final figures = await _figuresFor([
        '(4) Balance wave of two (PR)',
        '(12) Partner swing',
      ]);
      expect(figures.map((f) => f.move), ['balance', 'swing']);
      expect(figures.first.params['who'], 'partners');
      expect(figures.first.params['hand'], 'right');
    });

    test('before a Rory O\'More it folds in as it did before #3023', () async {
      // The fold (not this reading) claims the line first and keeps only the
      // Rory's own who / slide, as it does for every balance wave; the pair
      // the code names is not kept there (agent's call, the maintainer's
      // 2026-12-14 answer to Q1(a): inherit the fold).
      final figures = await _figuresFor([
        '(4) Balance wave of two (PR)',
        '(8) Rory O\'More right',
      ]);
      expect(figures.map((f) => f.move), ['rory_o_more']);
      expect(figures.single.params['balance'], isTrue);
      expect(figures.single.params['beats'], 12);
    });

    test('a subject\'s wave of two is read as before', () async {
      final f = await _one('Men balance wave of two (L;R)');
      expect(f.move, 'balance');
      expect(f.params['who'], 'role1s');
      expect(f.note, 'wave of two; (L;R)');
    });
  });

  group('a wave of two named by TB reads by the dance\'s formation', () {
    Future<Figure> inFormation(String? base) async {
      final payload = jsonEncode({
        'ID': '42',
        'Name': 'Test Dance',
        'Permission': 'full',
        'FormationBase': ?base,
        'phrases': [
          {
            'name': 'A1',
            'figures': ['(4) Balance wave of two (TBL)'],
          },
        ],
      });
      final adapter = CallersBoxAdapter();
      final discovered = await adapter.discover(
        ImportRequest(payload: payload),
      );
      final raw = await adapter.fetch(discovered.single);
      return figuresOf(adapter.parse(raw).dance).single;
    }

    for (final (base, who) in const [
      ('Four facing four', 'trailBuddies'),
      ('Duple Minor - Improper', 'shadows'),
    ]) {
      test('"$base" makes the trail buddies $who', () async {
        final f = await inFormation(base);
        expect(f.move, 'balance');
        expect(f.params['who'], who);
        expect(f.params['hand'], 'left');
        expect(f.note, 'wave of two');
      });
    }

    test('no stated formation keeps the line text', () async {
      expect((await inFormation(null)).isCustom, isTrue);
    });
  });

  group('everything the taxonomy cannot hold yet stays whole text', () {
    for (final line in _stayCustom) {
      test('"$line"', () async {
        final f = await _one(line);
        expect(f.isCustom, isTrue);
        expect(f.params['text'], line);
      });
    }
  });

  group('a figure reads back from its own display', () {
    final renderer = FigureRenderer(contraTaxonomy);
    Map<String, Object?> without(Figure f, Set<String> keys) => {
      for (final e in f.params.entries)
        if (!keys.contains(e.key)) e.key: e.value,
    };

    for (final line in [
      for (final (l, _) in _shortWaves) l,
      for (final (l, _) in _longWaves) l,
      for (final (l, _, _, _) in _wavesOfTwo) l,
    ]) {
      test('"$line"', () async {
        final read = await _one(line);
        expect(read.isCustom, isFalse, reason: 'read before it can read back');
        final shown = renderer.render(read, Dialect.canonical);
        final again = parseFreeTextFigureEntry(
          shown,
          taxonomy: contraTaxonomy,
          danceForm: DanceForm.contra,
        );
        expect(again, hasLength(1), reason: shown);
        expect(again.single.move, read.move, reason: shown);
        expect(
          without(again.single, {'beats'}),
          without(read, {'beats'}),
          reason: shown,
        );
      });
    }
  });
}
