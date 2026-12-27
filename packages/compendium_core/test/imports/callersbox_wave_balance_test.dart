import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import '../figures_support.dart';

/// Issue #295 — The Caller's Box balance-a-wave lines.
///
/// TCB writes "balance an existing wave" as its own figure line
/// (`(4) Balance wave of four (NR,WL)`), the single largest custom bucket in
/// the 24k-dance corpus. Such a line maps onto the wave-FORMATION move carrying
/// its `balance` flag — a 1-line → 1-figure mapping that never emits an extra
/// 0-beat form figure and never steals a balance the existing cross-line folds
/// should claim.
///
/// Wordings and annotation shapes below are verbatim corpus samples.
Future<List<Figure>> _figuresFor(List<String> lines) =>
    _figuresOfPhrases({'A1': lines});

Future<List<Figure>> _figuresOfPhrases(
  Map<String, List<String>> phrases,
) async {
  final payload = jsonEncode({
    'ID': '42',
    'Name': 'Test Dance',
    'Permission': 'full',
    'phrases': [
      for (final MapEntry(key: name, value: lines) in phrases.entries)
        {'name': name, 'figures': lines},
    ],
  });
  final adapter = CallersBoxAdapter();
  final discovered = await adapter.discover(ImportRequest(payload: payload));
  final raw = await adapter.fetch(discovered.single);
  return figuresOf(adapter.parse(raw).dance);
}

int _totalBeats(List<Figure> figures) => figures.fold(0, (a, f) => a + f.beats);

void main() {
  group('wave-forming recognizer (TCB "form wave of four")', () {
    List<Figure> parse(String text, {int beats = 0}) =>
        parseFigureLines(text, beats: beats, frontEnd: tcbFigureFrontEnd);

    for (final wording in const [
      'form wave of four',
      'Form a wave of four',
      'form a wave',
      'form short waves',
    ]) {
      test('"$wording" structures as form_short_waves', () {
        final figures = parse(wording, beats: 4);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'form_short_waves');
      });
    }

    test('a "with <dancer>" tail sets the sides pair', () {
      final figure = parse('form wave of four with N2', beats: 4).single;
      expect(figure.move, 'form_short_waves');
      expect(figure.params['sides'], 'nextNeighbors');
    });

    test('a "with <unknown>" tail stays custom rather than guessing', () {
      expect(
        parse('form wave of four with phantom shadow').single.isCustom,
        isTrue,
      );
    });

    for (final wording in const [
      'form wave of two',
      'form wave of six',
      'form new wave, all facing other direction',
      'form diagonal wave of four',
      'form intersecting waves of four',
      'form interlocking long waves',
    ]) {
      test('"$wording" stays custom (unmodeled formation)', () {
        expect(parse(wording).single.isCustom, isTrue);
      });
    }

    test('a `;` compound with a wave-forming clause now structures both', () {
      final figures = parse('Circle right 3/4; form wave of four', beats: 8);
      expect(figures.map((f) => f.move), ['circle', 'form_short_waves']);
      // Option A beats distribution: the source total rides on clause 1.
      expect(_totalBeats(figures), 8);
    });
  });

  group('implicit prior forming — the balance line becomes the form figure', () {
    test('Balance wave of four (NR,WL) decodes centre/sides/hands', () async {
      final figures = await _figuresFor([
        '(6) Neighbor allemande right 1/2',
        '(4) Balance wave of four (NR,WL)',
      ]);
      expect(figures, hasLength(2));
      expect(figures[1].move, 'form_short_waves');
      expect(figures[1].params['balance'], isTrue);
      // The relationship code is the SIDES pair, the role code the CENTRE, and
      // the stated hands are opposite (centerHand tracks the role code).
      expect(figures[1].params['sides'], 'neighbors');
      expect(figures[1].params['center'], 'role2s');
      expect(figures[1].params['centerHand'], 'left');
      // The balance line keeps its own beats: nothing is summed or invented.
      expect(figures[1].params['beats'], 4);
      expect(_totalBeats(figures), 10);
    });

    test(
      'Balance long wave (NL, women face in) decodes whom/hand/who',
      () async {
        final figures = await _figuresFor([
          '(6) Neighbor allemande left 1 & 1/4',
          '(4) Balance long wave (NL, women face in)',
        ]);
        expect(figures, hasLength(2));
        expect(figures[1].move, 'form_long_waves');
        expect(figures[1].params['balance'], isTrue);
        expect(figures[1].params['whom'], 'neighbors');
        expect(figures[1].params['whomHand'], 'left');
        // `who` is the facing-IN role, matching ContraDB's own subject.
        expect(figures[1].params['who'], 'role2s');
        expect(figures[1].params['beats'], 4);
        expect(_totalBeats(figures), 10);
      },
    );

    test(
      'Balance long wave (N2R,N1L, women face in) decodes both hands (#2331)',
      () async {
        // Maintainer ruling: next neighbors by the right, neighbors by the
        // left, women facing in. The second pair is `whom2`, held by the
        // hand opposite `whomHand`.
        final figures = await _figuresFor([
          '(6) Neighbor allemande left 1 & 1/4',
          '(4) Balance long wave (N2R,N1L, women face in)',
        ]);
        expect(figures, hasLength(2));
        expect(figures[1].move, 'form_long_waves');
        expect(figures[1].params['whom'], 'nextNeighbors');
        expect(figures[1].params['whomHand'], 'right');
        expect(figures[1].params['whom2'], 'neighbors');
        expect(figures[1].params['who'], 'role2s');
        expect(figures[1].params['balance'], isTrue);
        expect(_totalBeats(figures), 10);
      },
    );

    test('the N-suffixed and shadow codes decode too', () async {
      final figures = await _figuresFor([
        '(6) Women allemande left 1/2',
        '(4) Balance wave of four (N2R,WL)',
        '(6) Men allemande left 1/2',
        '(4) Balance long wave (SR, men face in)',
      ]);
      expect(figures[1].params['sides'], 'nextNeighbors');
      expect(figures[3].move, 'form_long_waves');
      expect(figures[3].params['whom'], 'shadows');
      expect(figures[3].params['whomHand'], 'right');
      expect(figures[3].params['who'], 'role1s');
    });

    test('an unannotated balance falls back to the MoveDef defaults', () async {
      final figures = await _figuresFor([
        '(6) Neighbor allemande right 1/2',
        '(4) Balance wave of four',
      ]);
      expect(figures[1].move, 'form_short_waves');
      expect(figures[1].params['balance'], isTrue);
      expect(figures[1].params.containsKey('center'), isFalse);
    });

    test(
      'a bracketed relation is retained as a note in the source\'s words',
      () async {
        final figures = await _figuresFor([
          '(4) Balance wave of four (PR,WL) [with N2]',
        ]);
        expect(figures, hasLength(1));
        final figure = figures.single;
        expect(figure.move, 'form_short_waves');
        expect(figure.params['balance'], isTrue);
        expect(figure.params['sides'], 'partners');
        expect(figure.params['center'], 'role2s');
        expect(figure.params['centerHand'], 'left');
        expect(figure.params['beats'], 4);
        expect(figure.note, 'with N2');
      },
    );

    test("a phantom's bracket is the wave's note", () async {
      // Dance 16542.
      final figures = await _figuresFor([
        '(4) Balance wave of four (SL,MR) [with phantoms]',
      ]);
      expect(figures.single.move, 'form_short_waves');
      expect(figures.single.note, 'with phantoms');
    });

    // Not corpus wording.
    for (final line in const [
      '(4) Balance wave of four (PR,WL) [with N2] trailing',
      '(4) Balance wave of four (PR,WL) [with N2] [with N3] [with N4]',
      '(4) Balance wave of four (PR,WL) [[with N2]',
      '(4) Balance wave of four (PR,WL) [with N2]]',
    ]) {
      test('"$line" remains custom', () async {
        final figures = await _figuresFor([line]);
        expect(figures, hasLength(1));
        expect(figures.single.isCustom, isTrue);
      });
    }
  });

  group('explicit prior forming — exactly ONE form figure results', () {
    test('a formed wave + its balance merge, summing beats', () async {
      final figures = await _figuresFor([
        '(8) Circle right 3/4; form wave of four',
        '(4) Balance wave of four (NL,MR)',
      ]);
      // circle + ONE form figure — never two form figures.
      expect(figures.map((f) => f.move), ['circle', 'form_short_waves']);
      expect(figures[1].params['balance'], isTrue);
      expect(figures[1].params['beats'], 4); // 0 (form clause) + 4 (balance)
      // The balance line's annotation enriches the merged figure rather than
      // being discarded.
      expect(figures[1].params['sides'], 'neighbors');
      expect(figures[1].params['center'], 'role1s');
      expect(figures[1].params['centerHand'], 'right');
      expect(_totalBeats(figures), 12);
    });

    test(
      'the forming line\'s own params win over the balance annotation',
      () async {
        final figures = await _figuresFor([
          '(8) Circle right 3/4; form wave of four with N2',
          '(4) Balance wave of four (NR,WL)',
        ]);
        expect(figures, hasLength(2));
        // `sides` came from the forming line and is NOT overwritten.
        expect(figures[1].params['sides'], 'nextNeighbors');
        expect(figures[1].params['center'], 'role2s');
        expect(_totalBeats(figures), 12);
      },
    );

    test(
      'pass the ocean + a balance wave still merges, now with hands',
      () async {
        final figures = await _figuresFor([
          '(4) Pass the ocean',
          '(4) Balance wave of four (NR,WL)',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'pass_the_ocean');
        expect(figures.single.params['balance'], isTrue);
        expect(figures.single.params['beats'], 8);
        expect(figures.single.params['centerHand'], 'left');
        expect(_totalBeats(figures), 8);
      },
    );

    test('an UNSTRUCTURED forming line blocks the promotion', () async {
      // The source already states a forming we could not model; promoting the
      // balance beside it would double the formation, so both stay custom.
      final figures = await _figuresFor([
        '(4) form new wave, all facing other direction',
        '(4) Balance wave of four (NR,WL)',
      ]);
      expect(figures, hasLength(2));
      expect(figures.every((f) => f.isCustom), isTrue);
      expect(_totalBeats(figures), 8);
    });
  });

  group('an unmodeled formation qualifier is never folded away', () {
    // `_isBalanceWaveLine` used to accept ANY "balance … wave …" line, so a
    // balance naming a formation the taxonomy cannot represent folded into a
    // preceding wave move and the qualifier ("interlocking" / "intersecting" /
    // "circular") was silently dropped — the merged figure then asserted a
    // balance of a wave that is not the one the source named. 33 corpus lines
    // hit this. The fold and the promotion now refuse the same wordings.
    // Interlocking long waves have a reading since 2026-12-09
    // (`form_a_long_wave`), but their balance still never folds into the wave
    // before it, and after one it keeps its text.
    test(
      'the real TCB case: Gypsy Star B1 keeps its interlocking text',
      () async {
        // Verbatim from dance 2463 — the ONLY plural "form long waves" line in
        // the whole corpus, and the reason this guard exists.
        final figures = await _figuresFor([
          '(6) Facing star clockwise 1/2 (MR, WL, free hand to partner); '
              'form long waves in center',
          '(4) Balance interlocking long waves in center',
        ]);
        expect(figures, hasLength(3));
        expect(figures[1].move, 'form_long_waves');
        expect(figures[1].params.containsKey('balance'), isFalse);
        expect(figures[2].isCustom, isTrue);
        expect(
          figures[2].params['text'],
          contains('interlocking'),
          reason: 'the unmodeled formation word must survive verbatim',
        );
        expect(_totalBeats(figures), 10);
      },
    );

    for (final line in const [
      '(4) Balance interlocking long waves',
      '(4) Balance intersecting waves of four (C2R,ML)',
      '(4) Balance circular wave',
    ]) {
      test('"$line" does not fold into a preceding pass the ocean', () async {
        final figures = await _figuresFor(['(4) Pass the ocean', line]);
        expect(figures, hasLength(2));
        expect(figures[0].move, 'pass_the_ocean');
        expect(figures[0].params.containsKey('balance'), isFalse);
        // A circular wave is a balance's custom shape since taxonomy v41
        // (#2809), which keeps the qualifier; the others stay custom.
        if (line.contains('circular')) {
          expect(figures[1].move, 'balance');
          expect(figures[1].params['formationText'], 'circular wave');
        } else {
          expect(figures[1].isCustom, isTrue);
        }
        // Beats are untouched either way — the fold summed them, and not
        // folding leaves the same two counts in place.
        expect(_totalBeats(figures), 8);
      });
    }

    // A code that names nobody the app knows would be lost in the fold, so it is
    // the wave's note, and the code beside it is in the wave's own fields. Dances
    // 10052 (where a slide follows and takes the balance) and 14181.
    for (final (pair, center, code) in const [
      (
        ['(4) Pass the ocean', '(4) Balance wave of four (N-1R,WL)'],
        'role2s',
        'N-1R',
      ),
      (
        [
          '(4) Walk forward; form wave of four with N3',
          '(4) Balance wave of four (SRN3R,2CL)',
        ],
        'secondCorners',
        'SRN3R',
      ),
    ]) {
      test('"${pair[1]}" after "${pair[0]}" does not fold away its '
          'undecodable annotation', () async {
        final figures = await _figuresFor(pair);
        expect(figures.last.params['balance'], isTrue);
        expect(figures.last.params['center'], center);
        expect(figures.last.params['centerHand'], 'left');
        expect(figures.last.note, code);
        expect(figures.map((f) => f.move), isNot(contains('balance')));
      });
    }

    test(
      'an ordinary balance wave still folds (the guard is narrow)',
      () async {
        final figures = await _figuresFor([
          '(4) Pass the ocean',
          '(4) Balance wave of four (NR,WL)',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.params['balance'], isTrue);
        expect(_totalBeats(figures), 8);
      },
    );
  });

  group('the existing forward balance-merge keeps its balances', () {
    // Only a WAVE move claims a preceding balance-wave line: its balance is the
    // wave's. Subject and ring moves do not — see the group below.
    const forwardCases = <String, String>{
      '(4) Rory O\'More right': 'rory_o_more',
      '(4) Circulate: women cross, men loop right': 'box_circulate',
    };
    forwardCases.forEach((line, move) {
      test('a balance wave before "$line" folds FORWARD into $move', () async {
        final figures = await _figuresFor([
          '(4) Balance wave of four (NR,WL)',
          line,
        ]);
        expect(
          figures,
          hasLength(1),
          reason: 'the balance must be claimed by the following move',
        );
        expect(figures.single.move, move);
        expect(figures.single.isCustom, isFalse);
        // No wave-formation figure was fabricated in its place.
        expect(figures.single.move, isNot(startsWith('form_')));
      });
    });

    test(
      'a balanced circulate retains decoded params, note, and beats',
      () async {
        final figures = await _figuresFor([
          '(4) Balance wave of four (NR,WL)',
          '(4) Circulate: women cross, men loop right',
        ]);
        final figure = figures.single;
        expect(figure.move, 'box_circulate');
        expect(figure.params['who'], 'role2s');
        expect(figure.params['hand'], 'right');
        expect(figure.params['balance'], isTrue);
        expect(figure.params['beats'], 8);
        expect(
          figure.note,
          'role2s cross, role1s loop right; '
          'wave of four; neighbors by the right, role2s by the left',
        );
      },
    );

    // #2160: TCB 18065's exact line pair, with the circulate's trailing
    // bracket. Runs the real adapter, so the balance merge is exercised too.
    const bracketNotes = <String, String>{
      '[with N2]': 'with N2; next neighbors by the right',
      '[with shadow]': 'with shadow; next neighbors by the right',
    };
    for (final MapEntry(key: bracket, value: note) in bracketNotes.entries) {
      test('a long-wave balance folds into "Circulate: … $bracket"', () async {
        final figures = await _figuresFor([
          '(4) Balance long wave (N2R, women face in)',
          '(4) Circulate: Women cross, men loop right $bracket',
        ]);
        expect(figures, hasLength(1));
        final figure = figures.single;
        expect(figure.move, 'box_circulate');
        expect(figure.isCustom, isFalse);
        expect(figure.params['who'], 'role2s');
        expect(figure.params['hand'], 'right');
        expect(figure.params['balance'], isTrue);
        expect(figure.params['beats'], 8);
        expect(figure.note, note);
      });
    }

    // A box circulate has a hand and who crosses, and no field for the pair whose
    // hands the balance holds.
    const holds = <(String, String), String>{
      // Dance 10630.
      (
        'Balance long wave (NR, women face in)',
        'Circulate: Women cross, men loop right',
      ): 'role2s cross, role1s loop right; neighbors by the right',
      // Dance 16014: the left hand.
      (
        'Balance long wave (PL, women face in)',
        'Circulate: Women cross, men loop left',
      ): 'role2s cross, role1s loop left; partners by the left',
      // Dance 19312: both hands.
      (
        'Balance long wave (N2R,N1L, women face in)',
        'Circulate: Women cross, men loop right [with N2]',
      ): 'with N2; next neighbors by the right, neighbors by the left',
      // Dance 17275: a wave of two.
      (
        'Balance wave of two (NR, women face in)',
        'Circulate: Women cross, men loop right',
      ): 'role2s cross, role1s loop right; wave of two; neighbors by the right',
      // Dance 17394: a wave of four.
      (
        'Balance wave of four (OR, women face in)',
        'Circulate: Women cross, men loop right',
      ): 'role2s cross, role1s loop right; '
          'wave of four; opposite neighbors by the right',
      // Dance 961: the ones who face in are not the ones who cross.
      (
        'Balance long wave (PR, men face in)',
        'Circulate: Women cross, men loop right [with N2]',
      ): 'with N2; partners by the right, role1s face in',
      // Dance 18635: a code no pair is known by.
      (
        'Balance long wave (SRN2R, twos face in)',
        'Circulate: Twos cross, ones loop right',
      ): 'Twos cross, ones loop right; SRN2R',
    };
    for (final MapEntry(key: (balance, circulate), value: note)
        in holds.entries) {
      test('"$balance" before "$circulate" keeps who holds hands', () async {
        final figure = (await _figuresFor([
          '(4) $balance',
          '(4) $circulate',
        ])).single;
        expect(figure.move, 'box_circulate');
        expect(figure.params['balance'], isTrue);
        expect(figure.params['beats'], 8);
        expect(figure.note, note);
      });
    }

    test('a circulate hand overrides the preceding balance hand', () async {
      final figures = await _figuresFor([
        '(4) Women balance (LH)',
        '(4) Circulate: women cross, men loop right',
      ]);
      final figure = figures.single;
      expect(figure.move, 'box_circulate');
      expect(figure.params['hand'], 'right');
      expect(figure.params['balance'], isTrue);
      expect(figure.params['beats'], 8);
    });
  });

  group('a balance wave never folds into a subject or ring move', () {
    // Folding `(4) Balance wave of four (NR,WL)` into a following swing /
    // box the gnat / swat the flea would render `<who> balance & <move>`: the
    // wave's sides, centre and hands are lost and the balance is claimed by
    // the move's pair alone (for `Ones swing`, the twos' balance vanishes).
    // Into a petronella it would turn the wave into a ring. The wave line
    // stays its own figure — promoted to the balanced wave formation — and
    // the following move is untouched.
    const separateCases = <String, String>{
      '(12) Neighbor swing': 'swing',
      '(12) Ones swing': 'swing',
      '(12) Partner swing': 'swing',
      '(4) Petronella': 'petronella',
      '(4) Neighbor box the gnat': 'box_the_gnat',
      '(4) Neighbor swat the flea': 'swat_the_flea',
    };
    separateCases.forEach((line, move) {
      test('a balance wave before "$line" stays its own figure', () async {
        final figures = await _figuresFor([
          '(4) Balance wave of four (NR,WL)',
          line,
        ]);
        expect(figures, hasLength(2));
        final wave = figures[0];
        expect(wave.move, 'form_short_waves');
        expect(wave.params['balance'], isTrue);
        expect(wave.params['sides'], 'neighbors');
        expect(wave.params['center'], 'role2s');
        expect(wave.params['centerHand'], 'left');
        expect(wave.beats, 4);
        expect(figures[1].move, move);
        expect(figures[1].params['prefix'], isNull);
        // A petronella states it has no balance (contra v41: the flag
        // defaults to true); the other moves leave it out.
        if (move == 'petronella') {
          expect(figures[1].params['balance'], isFalse);
        } else {
          expect(figures[1].params.containsKey('balance'), isFalse);
        }
      });
    });

    test('a long-wave balance stays its own figure before a swing', () async {
      final figures = await _figuresFor([
        '(4) Balance long wave (NR, women face in)',
        '(12) Partner swing',
      ]);
      expect(figures, hasLength(2));
      expect(figures[0].move, 'form_long_waves');
      expect(figures[0].params['balance'], isTrue);
      expect(figures[0].params['whom'], 'neighbors');
      expect(figures[0].params['who'], 'role2s');
      expect(figures[1].move, 'swing');
      expect(figures[1].params['prefix'], isNull);
      expect(figures[1].params['beats'], 12);
    });
  });

  group('dancer-qualified balance folds when who agrees, stays custom when not', () {
    // Issue #872: "Men balance long wave in center" (dancer-qualified) must fold
    // into the preceding wave exactly like the bare form does.
    test('dance 18878 A1: Men walk forward → form long wave + Men balance → '
        'single form_a_long_wave beats=8, no trailing custom', () async {
      final figures = await _figuresFor([
        '(4) Men walk forward; form long wave in center',
        '(4) Men balance long wave in center',
      ]);
      // One wave figure — NO trailing custom balance.
      expect(figures, hasLength(1));
      expect(figures.single.move, 'form_a_long_wave');
      expect(figures.single.params['balance'], isTrue);
      // Beats are summed: 4 (form) + 4 (balance).
      expect(figures.single.params['beats'], 8);
      expect(_totalBeats(figures), 8);
    });

    test(
      'a threes- or fours-qualified balance folds too (taxonomy v40)',
      () async {
        for (final couple in ['Threes', 'Fours']) {
          final figures = await _figuresFor([
            '(4) Pass the ocean',
            '(4) $couple balance wave of four',
          ]);
          expect(figures, hasLength(1), reason: couple);
          expect(figures.single.move, 'pass_the_ocean', reason: couple);
          expect(figures.single.params['balance'], isTrue, reason: couple);
        }
      },
    );

    test(
      'a dancer-qualified balance folds when the wave has no who (null waveWho)',
      () async {
        // pass_the_ocean has no `who` param (waveWho is null), so the mismatch
        // guard short-circuits and the fold proceeds regardless of the balance
        // line's dancer prefix. The figure cannot state the dancer, so the
        // word is kept as its note (decision sheet question 66).
        final figures = await _figuresFor([
          '(4) Pass the ocean',
          '(4) Women balance wave of four',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'pass_the_ocean');
        expect(figures.single.params['balance'], isTrue);
        expect(figures.single.params['beats'], 8);
        expect(figures.single.note, 'role2s');
        expect(_totalBeats(figures), 8);
      },
    );

    test('the dancer word kept as a note shows in the reader\'s dialect '
        '(decision sheet question 66)', () async {
      final figures = await _figuresFor([
        '(4) Pass the ocean',
        '(4) Women balance wave of four, then slide left',
      ]);
      final note = figures.single.note!;
      expect(note, 'role2s; then slide left');
      final renderer = FigureRenderer(contraTaxonomy);
      expect(
        renderer.renderFreeText(note, Dialect.larksRobins),
        'robins; then slide left',
      );
      expect(
        renderer.renderFreeText(note, Dialect.leadsFollows),
        'follows; then slide left',
      );
    });

    test('a couple word is kept as a note the same way', () async {
      final figures = await _figuresFor([
        '(4) Pass the ocean',
        '(4) Ones balance the wave',
      ]);
      expect(figures.single.move, 'pass_the_ocean');
      expect(figures.single.note, 'Ones');
    });

    test('a dancer the wave states adds no note', () async {
      final figures = await _figuresFor([
        '(4) Form long wave in center',
        '(4) Women balance long wave in center',
      ]);
      expect(figures.single.move, 'form_a_long_wave');
      expect(figures.single.note, isNull);
    });

    test('a dancer-qualified balance whose prefix DISAGREES with the wave who '
        'does NOT fold, stays custom', () async {
      // form_a_long_wave{who: role1s} followed by "Women balance long wave":
      // balance prefix is role2s, wave who is role1s — mismatch → no fold.
      final figures = await _figuresFor([
        '(4) Men walk forward; form long wave in center',
        '(4) Women balance long wave in center',
      ]);
      expect(figures, hasLength(2));
      expect(figures[0].move, 'form_a_long_wave');
      expect(figures[0].params['balance'], isFalse);
      expect(figures[1].isCustom, isTrue);
      expect(
        figures[1].params['text'],
        contains('balance'),
        reason: 'the balance line must survive as-is',
      );
      expect(_totalBeats(figures), 8);
    });

    test('a dancer-qualified balance whose prefix disagrees with the TAXONOMY '
        'DEFAULT who does NOT fold, stays custom', () async {
      // A bare "form long wave in center" (no walk-forward prefix) yields
      // form_a_long_wave with no explicit `who` param; the taxonomy default
      // is `role2s`. A "Men balance long wave" (role1s) disagrees with that
      // default — the mismatch guard must check the effective who, not only
      // the explicit param, so the fold is refused.
      final figures = await _figuresFor([
        '(4) form long wave in center',
        '(4) Men balance long wave in center',
      ]);
      expect(figures, hasLength(2));
      expect(figures[0].move, 'form_a_long_wave');
      expect(figures[0].params['balance'], isFalse);
      expect(figures[1].isCustom, isTrue);
      expect(
        figures[1].params['text'],
        contains('balance'),
        reason: 'the balance line must survive as-is',
      );
      expect(_totalBeats(figures), 8);
    });

    test('a dancer-qualified balance whose prefix AGREES with the taxonomy '
        'default who folds', () async {
      // Same bare "form long wave" wave (taxonomy default who = role2s)
      // followed by "Women balance long wave" (role2s): prefix agrees with
      // the effective who → fold proceeds.
      final figures = await _figuresFor([
        '(4) form long wave in center',
        '(4) Women balance long wave in center',
      ]);
      expect(figures, hasLength(1));
      expect(figures.single.move, 'form_a_long_wave');
      expect(figures.single.params['balance'], isTrue);
      expect(figures.single.params['beats'], 8);
      expect(_totalBeats(figures), 8);
    });

    test(
      'bare Balance long wave … still folds unchanged (predicate not narrowed)',
      () async {
        final figures = await _figuresFor([
          '(4) Pass the ocean',
          '(4) Balance long wave (NL, women face in)',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.params['balance'], isTrue);
        expect(figures.single.params['beats'], 8);
      },
    );

    test(
      'a dancer-qualified balance with an unmodeled qualifier stays custom',
      () async {
        final figures = await _figuresFor([
          '(4) Pass the ocean',
          '(4) Men balance interlocking long waves in center',
        ]);
        expect(figures, hasLength(2));
        expect(figures[0].params.containsKey('balance'), isFalse);
        expect(figures[1].isCustom, isTrue);
        expect(figures[1].params['text'], contains('interlocking'));
        expect(_totalBeats(figures), 8);
      },
    );
  });

  // The maintainer, 27 December 2026: "These should be one figure, included in
  // the phrase where the balance happens".
  group('a wave of four formed as one phrase ends and balanced as the next '
      'begins', () {
    List<String> labels(List<Figure> figures) => [
      for (final s in deriveSections(figures, PhraseStructure.standard))
        s.label,
    ];

    test('is one figure, in the phrase of its balance (dance 10434)', () async {
      final figures = await _figuresOfPhrases({
        'A1': [
          '(4) Balance ring',
          '(4) Petronella turn',
          '(4) Balance ring',
          '(4) Petronella turn; form wave of four',
        ],
        'A2': [
          '(4) Balance wave of four (NR,WL)',
          '(2) Neighbor allemande right 1/2',
          '(2) Men allemande left 1/2',
          '(8) Hey 1/2 (PR;WL;NR;ML)',
        ],
      });
      expect(figures.map((f) => f.move), [
        'petronella',
        'petronella',
        'form_short_waves',
        'allemande',
        'allemande',
        'hey',
      ]);
      expect(figures[2].params, {
        'sides': 'neighbors',
        'center': 'role2s',
        'centerHand': 'left',
        'balance': true,
        'beats': 4,
      });
      expect(labels(figures), ['A1', 'A1', 'A2', 'A2', 'A2', 'A2']);
      expect(_totalBeats(figures), 32);
    });

    test('keeps the pair its forming line names (dance 18416)', () async {
      final figures = await _figuresOfPhrases({
        'A1': ['(4) Walk forward; form wave of four with N2'],
        'A2': ['(4) Balance wave of four (N2L,MR)', '(6) N2 neighbor swing'],
      });
      final waves = figures.where((f) => f.move == 'form_short_waves');
      expect(waves.single.params['sides'], 'nextNeighbors');
      expect(waves.single.params['center'], 'role1s');
      expect(waves.single.params['balance'], isTrue);
    });

    test('takes the codes a balance alone could not read, as it does within a '
        'phrase (dance 14181)', () async {
      const formed = '(6) Circle left 3/4 [with N2]; form wave of four';
      const balance = '(4) Balance wave of four (SRN2R,2CL)';
      final across = await _figuresOfPhrases({
        'A1': [formed],
        'A2': [balance],
      });
      expect(across.map((f) => f.move), ['circle', 'form_short_waves']);
      expect(across.last.params, {
        'center': 'secondCorners',
        'centerHand': 'left',
        'balance': true,
        'beats': 4,
      });
      expect(across.last.note, 'SRN2R');
      expect(await _figuresFor([formed, balance]), across);
    });

    test('names who is in the center once (dance 1000)', () async {
      final figures = await _figuresOfPhrases({
        'A1': [
          '(8) Neighbor allemande right; form wave of four (men in center)',
        ],
        'A2': ['(4) Balance wave of four (NR,ML)'],
      });
      expect(figures.map((f) => f.move), ['allemande', 'form_short_waves']);
      expect(figures.last.params['center'], 'role1s');
      expect(figures.last.note, isNull);
    });

    test(
      'leaves a titled block whose last step formed it (dance 6417)',
      () async {
        final figures = await _figuresOfPhrases({
          'A1': [
            '(8) In long lines, go forward and back',
            '(8) Right and left by:',
            '     (6) Right and left through with partner',
            '     (2) Women pass left; form wave of four',
          ],
          'A2': [
            '(4) Balance wave of four (NR,WL)',
            '(2) Walk forward to N2',
            '(10) N2 neighbor swing',
          ],
        });
        expect(figures.map((f) => f.move), [
          'long_lines',
          'sequence',
          'form_short_waves',
          'pass_through',
          'swing',
        ]);
        final block = figures[1];
        expect(block.params['title'], 'Right and left by');
        expect(block.beats, 8);
        expect(block.subFigures.map((f) => f.move), [
          'right_left_through',
          'pass_by',
        ]);
        expect(figures[2].params, {
          'sides': 'neighbors',
          'center': 'role2s',
          'centerHand': 'left',
          'balance': true,
          'beats': 4,
        });
        expect(labels(figures), ['A1', 'A1', 'A2', 'A2', 'A2']);
      },
    );

    test('stays two with an empty phrase between them', () async {
      // Not corpus wording: no dance has an empty phrase after a wave line.
      final figures = await _figuresOfPhrases({
        'A1': ['(4) Petronella turn; form wave of four'],
        'A2': [],
        'B1': ['(4) Balance wave of four (NR,WL)'],
      });
      expect(figures.map((f) => f.move), [
        'petronella',
        'form_short_waves',
        'form_short_waves',
      ]);
    });

    test('stays two when the wave has beats of its own (dance 6161)', () async {
      final figures = await _figuresOfPhrases({
        'A2': ['(2) Form wave of four with N2'],
        'B1': ['(4) Balance wave of four (N2L,WR)'],
      });
      expect(figures.map((f) => f.move), [
        'form_short_waves',
        'form_short_waves',
      ]);
      expect(figures.map((f) => f.beats), [2, 4]);
    });
  });

  group('conservative negatives — these stay custom', () {
    const negatives = <String>[
      // Wave sizes with no faithful model. (A wave of two is a balance by
      // the pair its code names since #3023:
      // callersbox_wave_balance_codes_test.dart.)
      '(4) Balance wave of three (twos+threes face in)',
      '(4) Balance wave of six (PR,NL)',
      '(4) Balance wave of eight (OR,SRNL)',
      // Exotic formations. (Interlocking long waves read as
      // `form_a_long_wave` since 2026-12-09:
      // callersbox_interlocking_diagonal_waves_test.dart.)
      '(4) Balance intersecting waves of four (C2R,ML)',
      '(4) Balance circular wave',
      // Ambiguous / undecodable annotations.
      '(4) Balance wave of four (PL,?R)',
      '(4) Balance long wave for all in center',
      '(4) Balance long wave',
      // A bare dancer balance is not a wave balance at all.
      '(4) Neighbor balance',
    ];
    for (final line in negatives) {
      test('"$line" is not promoted', () async {
        final figures = await _figuresFor([
          line,
          '(12) Long lines forward & back',
        ]);
        expect(figures.first.move, isNot(startsWith('form_')));
      });
    }
  });

  group('beat totals never drift', () {
    test('sections land identically for both adjacency cases', () async {
      final figures = await _figuresFor([
        // A1: implicit case (allemande leaves the dancers in a wave).
        '(6) Neighbor allemande left 1 & 1/4',
        '(4) Balance long wave (NL, women face in)',
        '(6) Partner swing',
        // A2: explicit case (a formed wave then its balance).
        '(8) Circle right 3/4; form wave of four',
        '(4) Balance wave of four (NL,MR)',
        '(4) Neighbor swing',
        '(16) Long lines forward & back',
        '(16) Ladies chain',
      ]);
      final issues = <ValidationIssue>[];
      final sections = deriveSections(
        figures,
        PhraseStructure.standard,
        issues: issues,
      );
      expect(_totalBeats(figures), 64);
      expect(issues, isEmpty);
      expect(sections, hasLength(figures.length));
    });
  });

  test('a square corner on a balance line folds since taxonomy v38', () async {
    // #1975: C2 decodes to the opposites, so the annotation is carried.
    final figures = await _figuresFor([
      '(4) Pass the ocean',
      '(4) Balance wave of four (C2R,WL)',
    ]);
    expect(figures, hasLength(1));
    expect(figures.single.move, 'pass_the_ocean');
    expect(figures.single.params['sides'], 'opposites');
    expect(figures.single.params['balance'], isTrue);
  });

  group('pass the ocean to a stated wave, then a balance (2026-11-24)', () {
    test('an agreeing balance folds in', () async {
      final figures = await _figuresFor([
        '(4) Pass the ocean (to wave of four (NR,WL))',
        '(4) Balance wave of four (NR,WL)',
      ]);
      expect(figures, hasLength(1));
      expect(figures.single.move, 'pass_the_ocean');
      expect(figures.single.params['balance'], isTrue);
      expect(figures.single.params['centerHand'], 'left');
      expect(figures.single.beats, 8);
    });

    test('a balance naming a different wave is not folded', () async {
      final figures = await _figuresFor([
        '(4) Pass the ocean (to wave of four (NR,WL))',
        '(4) Balance wave of four (NL,WR)',
      ]);
      expect(figures, hasLength(2));
      expect(figures.first.move, 'pass_the_ocean');
      expect(figures.first.params['centerHand'], 'left');
      expect(figures.first.params['balance'], isNot(true));
      expect(figures.last.params['centerHand'], 'right');
    });
  });
}
