import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import '../figures_support.dart';
import 'wave_balance_lines.dart';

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

void main() {
  group('wave of four: codes that name the sides and the centre', () {
    for (final (line, params) in shortWaveLines) {
      test('"$line" is a balanced short wave', () async {
        final f = await _one(line);
        expect(f.move, 'form_short_waves');
        expect(f.params, {...params, 'balance': true, 'beats': 4});
        expect(f.note, isNull);
      });
    }

    test(
      'a stated hand of the centre pair opposes the sides, or it is a note',
      () async {
        // `SRNL` and `1L` hold the same hand: not a wave of four, so its codes
        // are a balance's note. Not corpus wording.
        final f = await _one('Balance wave of four (SRNL,1L)');
        expect(f.move, 'balance');
        expect(f.note, 'wave of four (SRNL,1L)');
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
    for (final (line, params) in longWaveLines) {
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

    // A fold that would drop what the balance states does not happen: the
    // wave keeps its own params and the balance keeps its own line (read as
    // its own figure, or text), so no word is lost. These were text before
    // #3023.
    for (final pair in const [
      ['(4) Form long wave in center', '(4) Balance long wave (twos face in)'],
      ['(4) Form long wave in center', '(4) Balance long wave (1R)'],
      ['(4) Form long wave in center', '(4) Balance wave of four (SRNL,1R)'],
      ['(4) Form a wave', '(4) Balance long wave (twos face in)'],
      ['(4) Form a wave', '(4) Balance long wave (1R)'],
      ['(8) Pass the ocean', '(4) Balance long wave (twos face in)'],
      ['(8) Pass the ocean', '(4) Balance long wave (1R)'],
      [
        '(8) Pass the ocean (to wave of four (NR,WL))',
        '(4) Balance wave of four (SRNR,WL)',
      ],
      [
        '(4) Form long wave (twos face in)',
        '(4) Balance long wave (women face in)',
      ],
      [
        '(4) Form long wave (twos face in)',
        '(4) Balance long wave (twos face in)',
      ],
    ]) {
      test('"${pair[1]}" after "${pair[0]}" is not folded and lost', () async {
        final figures = await _figuresFor(pair);
        expect(figures, hasLength(2));
        expect(figures.first.params['balance'], isNot(isTrue));
        expect(figures.first.beats, 4 * (pair[0].startsWith('(8)') ? 2 : 1));
        final balance = figures.last;
        expect(balance.beats, 4);
        if (balance.isCustom) {
          expect(
            balance.params['text'],
            pair[1].substring(4).replaceAll('women', 'role2s'),
          );
        } else {
          expect(balance.params['balance'], isTrue);
        }
      });
    }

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
    for (final (line, who, hand, note) in waveOfTwoLines) {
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
      // the code names is not kept there. Proposed by the agent and approved
      // by the maintainer in the plan review of this change (chat,
      // 2026-12-14; the issue does not record it). Within a phrase only: a
      // wave of two across a phrase boundary stays its own balance.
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

  group('a wave figure holds what it has a field for, and notes the rest', () {
    for (final (line, move, params, note) in waveInPartLines) {
      test('"$line"', () async {
        final f = await _one(line);
        expect(f.move, move);
        expect(f.params, {...params, 'balance': true, 'beats': 4});
        expect(f.note, note);
      });
    }

    test('twice in a row, it is that wave balanced twice', () async {
      // Dance 11168.
      const line = '(4) Balance long wave (P1R, women face in) (L;R)';
      final figures = await _figuresFor([line, line]);
      expect(figures.map((f) => f.move), [
        'form_long_waves',
        'form_long_waves',
      ]);
      expect(figures.last, figures.first);
    });
  });

  group("a wave of four whose dancers don't all read is everyone's balance", () {
    for (final line in waveBalanceNoteLines) {
      test('"$line"', () async {
        final f = await _one(line);
        expect(f.move, 'balance');
        expect(f.params, {'who': 'everyone', 'beats': 4});
        expect(f.note, line.substring('Balance '.length));
      });
    }

    test('a big ring is a balance of the ring', () async {
      // Dances 12265 and 17485.
      for (final line in const [
        'Balance big ring (forward; back)',
        'Balance big ring',
      ]) {
        final f = await _one(line);
        expect(f.move, 'balance_the_ring', reason: line);
        expect(f.note, line.substring('Balance '.length), reason: line);
      }
    });

    test("with the slide after it, it is one Rory O'More", () async {
      // Dance 4571, then dance 10052, where the wave is formed first.
      final pair = await _figuresFor([
        '(4) Balance wave of four (PR,?L)',
        '(4) Slide right (past P)',
      ]);
      expect(pair.single.move, 'rory_o_more');
      expect(pair.single.params, {
        'balance': true,
        'slide': 'right',
        'beats': 8,
      });
      expect(pair.single.note, 'past P; PR,?L');
      final formed = await _figuresFor([
        '(4) Pass the ocean',
        '(4) Balance wave of four (N-1R,WL)',
        '(4) Slide right, men slide two places (W past N-1, M past (N-1;M))',
      ]);
      expect(formed.map((f) => (f.move, f.params['balance'], f.beats)), [
        ('pass_the_ocean', null, 4),
        ('rory_o_more', true, 8),
      ]);
      expect(formed.first.params, {
        'center': 'role2s',
        'centerHand': 'left',
        'beats': 4,
      });
      expect(formed.last.note, 'W past N-1, M past (N-1;M); N-1R,WL');
    });

    test(
      'straight after the wave it names, it is that wave balanced',
      () async {
        for (final (lines, move, params, note, beats) in const [
          // Dances 2609, 3691 and 17830.
          (
            [
              '(2) [Ones] Shadow allemande right 1/2 (in center); form wave of '
                  'four',
              '(4) Balance wave of four (SRNL,1SR) [M1 with N2, W1 with N1]',
            ],
            'form_short_waves',
            {'sides': 'sameRoles', 'centerHand': 'right'},
            '1SR; M1 with N2, W1 with N1',
            6,
          ),
          (
            [
              '(16) Ones turn contra corners; form long wave',
              '(4) Balance long wave (1CCR, twos face in)',
            ],
            'form_long_waves',
            {'who': 'twos'},
            '1CCR',
            20,
          ),
          (
            [
              '(2) Form wave of four [with N2]',
              '(4) Balance wave of four (ON2R,WL)',
            ],
            'form_short_waves',
            {'center': 'role2s', 'centerHand': 'left'},
            'with N2; ON2R',
            6,
          ),
        ]) {
          final figures = await _figuresFor(lines);
          expect(figures.last.move, move, reason: '$lines');
          expect({...figures.last.params}..remove('beats'), {
            ...params,
            'balance': true,
          }, reason: '$lines');
          expect(figures.last.note, note, reason: '$lines');
          expect(
            figures.map((f) => f.move),
            isNot(contains('balance')),
            reason: '$lines',
          );
          expect(figures.fold<num>(0, (n, f) => n + f.beats), beats);
        }
      },
    );

    test('a wave of another shape before it keeps it as text', () async {
      // Dance 494: a balance here would be the wave a second time, and joined,
      // the wave of four would lose the word "long".
      final figures = await _figuresFor([
        '(4) Pass the ocean',
        '(4) Balance long wave (PR,WL)',
      ]);
      expect(figures.map((f) => f.move), ['pass_the_ocean', 'custom']);
      expect(figures.first.params['balance'], isNot(isTrue));
    });
  });

  group('everything the taxonomy cannot hold yet stays whole text', () {
    for (final line in waveBalanceTextLines) {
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
      for (final (l, _) in shortWaveLines) l,
      for (final (l, _) in longWaveLines) l,
      for (final (l, _, _, _) in waveOfTwoLines) l,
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
