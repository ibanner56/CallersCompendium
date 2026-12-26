import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// A role's or couple's `balance long wave in center` and `balance wave of
/// two`, in the two places the whole-dance reading of those lines did not
/// reach on the 2026-12-10 corpus dump: inside a `||` meanwhile, and after a
/// `; form long wave in center` clause that names no dancers of its own.
/// Each line is corpus wording unless it says otherwise; the corpus writes
/// `Men` and `Women`, which the scrubber reads as `role1s` and `role2s`.

/// The figures of one line read on its own through the Caller's Box front end
/// (a `;` line is split as the importer splits it).
List<Figure> _parse(String line) =>
    parseFigureLines(line, beats: 8, frontEnd: tcbFigureFrontEnd);

/// The figures of [phrases], each a list of lines, read through the whole
/// Caller's Box importer, so its cross-line passes run.
Future<List<Figure>> _importPhrases(List<List<String>> phrases) async {
  final payload = jsonEncode({
    'ID': '42',
    'Name': 'Test Dance',
    'Permission': 'full',
    'phrases': [
      for (final (i, lines) in phrases.indexed)
        {
          'name': const ['A1', 'A2', 'B1', 'B2'][i],
          'figures': lines,
        },
    ],
  });
  final adapter = CallersBoxAdapter();
  final discovered = await adapter.discover(ImportRequest(payload: payload));
  final raw = await adapter.fetch(discovered.single);
  return figuresOf(adapter.parse(raw).dance);
}

Future<List<Figure>> _import(List<String> lines) => _importPhrases([lines]);

/// The one meanwhile in [figures].
Figure _meanwhile(List<Figure> figures) =>
    figures.singleWhere((f) => f.move == meanwhileMove);

void main() {
  group('a role\'s balance inside a meanwhile', () {
    test('dance 2478: both sides read, with their two-hand codes', () async {
      final figures = await _import([
        '(4) Women balance long wave in center (L;R) || Men balance wave of '
            'two (R;L)',
      ]);
      final sides = _meanwhile(figures).subFigures;
      expect(sides, hasLength(2));
      expect(sides[0].move, 'balance');
      expect(sides[0].params['who'], 'role2s');
      expect(sides[0].note, 'long wave in center; (L;R)');
      expect(sides[1].move, 'balance');
      expect(sides[1].params['who'], 'role1s');
      expect(sides[1].note, 'wave of two; (R;L)');
      // The container keeps its beats; its sides state none.
      expect(_meanwhile(figures).beats, 4);
      expect(sides[0].params.containsKey('beats'), isFalse);
    });

    test(
      'dance 16333: a one-hand code on the wave of two is its hand',
      () async {
        final figures = await _import([
          '(4) Men balance long wave in center || Women balance wave of two '
              '(WR)',
        ]);
        final sides = _meanwhile(figures).subFigures;
        expect(sides[0].move, 'balance');
        expect(sides[0].params['who'], 'role1s');
        expect(sides[0].note, 'long wave in center');
        expect(sides[1].move, 'balance');
        expect(sides[1].params['who'], 'role2s');
        expect(sides[1].params['hand'], 'right');
      },
    );

    test(
      'dance 11689: the side that balances reads, the shift is kept',
      () async {
        final figures = await _import([
          '(4) Women balance long wave in center || Men shift left',
        ]);
        final sides = _meanwhile(figures).subFigures;
        expect(sides[0].move, 'balance');
        expect(sides[0].params['who'], 'role2s');
        expect(sides[1].move, 'shift');
      },
    );

    test('a side the readings do not cover stays custom', () async {
      // Dance 4572.
      final figures = await _import([
        '(4) Women balance long wave in center || Men balance long wave '
            'between sets',
      ]);
      final sides = _meanwhile(figures).subFigures;
      expect(sides[0].move, 'balance');
      expect(sides[1].isCustom, isTrue);
    });

    test('after the same role\'s centre wave it stays custom, as at the top '
        'level', () async {
      // Dance 11689 B1: the figure before the meanwhile is the wave, and the
      // balance is the one that wave's own balance would state.
      final figures = await _import([
        '(2) Men walk forward; form long wave in center',
        '(4) Men balance long wave in center || Women shift left',
      ]);
      expect(figures.first.move, 'form_a_long_wave');
      final sides = _meanwhile(figures).subFigures;
      expect(sides[0].isCustom, isTrue);
      expect(sides[1].move, 'shift');
    });

    test(
      'a sibling is not the figure before: the sides happen together',
      () async {
        // Not corpus wording: a wave formed on one side of the meanwhile would
        // keep the other side's balance custom if a sibling counted as the
        // figure before it.
        final figures = await _import([
          '(4) Men form long wave in center || Women balance long wave in '
              'center',
        ]);
        final sides = _meanwhile(figures).subFigures;
        expect(sides[0].move, 'form_a_long_wave');
        expect(sides[1].move, 'balance');
        expect(sides[1].params['who'], 'role2s');
      },
    );
  });

  group('a centre wave formed after a role\'s or couple\'s clause', () {
    test(
      'dance 135: the men who allemande form the wave and balance it',
      () async {
        final figures = await _import([
          '(8) Men allemande left 1 & 3/4; form long wave in center',
          '(4) Men balance long wave in center',
        ]);
        expect(figures, hasLength(2));
        expect(figures[0].move, 'allemande');
        expect(figures[0].params['who'], 'role1s');
        expect(figures[1].move, 'form_a_long_wave');
        expect(figures[1].params['who'], 'role1s');
        expect(figures[1].params['balance'], isTrue);
        expect(figures[1].assumedSubject, isFalse);
        // 8 + 0 for the line, then the balance's 4.
        expect(figures.fold(0, (sum, f) => sum + f.beats), 12);
      },
    );

    for (final (line, who) in const [
      // Dance 4014.
      ('Ones do-si-do 1 & 1/4; form long wave in center', 'ones'),
      // Dance 5741.
      ('Women allemande left 3/4; form long wave in center', 'role2s'),
      // Dance 7032.
      ('Men allemande right 3/4; form long wave in center', 'role1s'),
    ]) {
      test('"$line": the wave is $who\'s', () {
        final figures = _parse(line);
        expect(figures, hasLength(2));
        expect(figures[1].move, 'form_a_long_wave');
        expect(figures[1].params['who'], who);
      });
    }

    test('a balance by the other role still stays custom', () async {
      // Not corpus wording: the women balance a wave the men formed.
      final figures = await _import([
        '(8) Men allemande left 1 & 3/4; form long wave in center',
        '(4) Women balance long wave in center',
      ]);
      expect(figures, hasLength(3));
      expect(figures[1].move, 'form_a_long_wave');
      expect(figures[1].params['who'], 'role1s');
      expect(figures[2].isCustom, isTrue);
    });

    for (final (line, who) in const [
      // Dance 292.
      ('N2 men allemande left 3/4; form long wave in center', 'role1s'),
      // Dance 14622.
      ('N2 women allemande right 3/4; form long wave in center', 'role2s'),
    ]) {
      test('"$line": the next neighbours\' role is the wave\'s', () {
        final figures = _parse(line);
        expect(figures[1].move, 'form_a_long_wave');
        expect(figures[1].params['who'], who);
      });
    }

    test(
      'dance 292: the men\'s balance after the N2 men\'s wave folds',
      () async {
        final figures = await _import([
          '(4) N2 men allemande left 3/4; form long wave in center',
          '(4) Men balance long wave in center',
        ]);
        expect(figures, hasLength(2));
        expect(figures[1].move, 'form_a_long_wave');
        expect(figures[1].params['who'], 'role1s');
        expect(figures[1].params['balance'], isTrue);
      },
    );

    test('a subject that is not a role or couple gives the wave none', () {
      // Not corpus wording: partners are not one role.
      final figures = _parse(
        'Partner allemande right 3/4; form long wave in center',
      );
      expect(figures[1].move, 'form_a_long_wave');
      expect(figures[1].params.containsKey('who'), isFalse);
    });

    test('a subject the wave clause states is kept', () {
      // Not corpus wording.
      final figures = _parse(
        'Women allemande right 3/4; men form long wave in center',
      );
      expect(figures[1].move, 'form_a_long_wave');
      expect(figures[1].params['who'], 'role1s');
    });

    test('the canonical front end keeps the wave\'s own reading', () {
      // Dance 135's wording: the reading belongs to the Caller's Box front
      // end, not to the shared clause split.
      final figures = parseFigureLines(
        'Men allemande left 1 & 3/4; form long wave in center',
        beats: 8,
      );
      final wave = figures.singleWhere((f) => f.move == 'form_a_long_wave');
      expect(wave.params.containsKey('who'), isFalse);
    });

    test('typed text reads it too, through the Caller\'s Box front end', () {
      // Dance 135's wording. Free-text entry fans out across the front ends,
      // and only the Caller's Box one reads this line cleanly.
      final figures = parseFigureLinesFanOut(
        'Men allemande left 1 & 3/4; form long wave in center',
        beats: 8,
        demoteNoteTails: true,
      );
      final wave = figures.singleWhere((f) => f.move == 'form_a_long_wave');
      expect(wave.params['who'], 'role1s');
    });

    for (final line in const [
      'Ones swing; form long wave in center',
      'Women chain; form long wave in center',
    ]) {
      test('"$line": only an allemande or do si do gives its subject', () {
        // Not corpus wording: these moves do not leave their dancers in the
        // centre, so the wave keeps its default.
        final figures = _parse(line);
        final wave = figures.singleWhere((f) => f.move == 'form_a_long_wave');
        expect(wave.params.containsKey('who'), isFalse);
      });
    }

    test('Re-check reads a line whole, so it does not give the subject', () {
      // Dance 135's wording. Re-check (parseFigureLineFanOut) never splits a
      // line at ";", so the docs do not claim this reading for it.
      final figure = parseFigureLineFanOut(
        'Men allemande left 1 & 3/4; form long wave in center',
        beats: 8,
        demoteNoteTails: true,
      );
      expect(figure?.move, isNot('form_a_long_wave'));
      expect(figure?.params['who'], isNot('role1s'));
    });

    test('only the clause straight before the wave gives it a subject', () {
      // Not corpus wording: a clause the line keeps as a note stands
      // between the allemande and the wave.
      final figures = _parse(
        'Men allemande left 3/4; face out; form long wave in center',
      );
      final wave = figures.singleWhere((f) => f.move == 'form_a_long_wave');
      expect(wave.params.containsKey('who'), isFalse);
    });
  });

  group('a centre wave that ends a phrase, balanced at the next', () {
    /// The beats of [figures] before the first `form_a_long_wave`.
    int beatsBeforeWave(List<Figure> figures) => figures
        .takeWhile((f) => f.move != 'form_a_long_wave')
        .fold(0, (sum, f) => sum + f.beats);

    test('dance 953: the wave joins the balance in the next phrase', () async {
      final figures = await _importPhrases([
        [
          '(8) In long lines, go forward and back',
          '(8) Men allemande right 1 & 1/4; form long wave in center',
        ],
        ['(4) Men balance long wave in center'],
      ]);
      expect(figures.map((f) => f.move), [
        'long_lines',
        'allemande',
        'form_a_long_wave',
      ]);
      final wave = figures.last;
      expect(wave.params['who'], 'role1s');
      expect(wave.params['balance'], isTrue);
      expect(wave.beats, 4);
      // The allemande ends the first phrase; the wave opens the second.
      expect(beatsBeforeWave(figures), 16);
    });

    test('dance 4014: a one-hand code crosses with it, as the note', () async {
      final figures = await _importPhrases([
        [
          '(8) In long lines, go forward and back',
          '(8) Ones do-si-do 1 & 1/4; form long wave in center',
        ],
        ['(4) Ones balance long wave in center (1R)'],
      ]);
      final wave = figures.last;
      expect(wave.move, 'form_a_long_wave');
      expect(wave.params['who'], 'ones');
      expect(wave.params['balance'], isTrue);
      expect(wave.beats, 4);
      expect(wave.note, '(1R)');
      expect(beatsBeforeWave(figures), 16);
    });

    test('a balance by the other role leaves both where they are', () async {
      // Not corpus wording.
      final figures = await _importPhrases([
        ['(8) Men allemande right 1 & 1/4; form long wave in center'],
        ['(4) Women balance long wave in center'],
      ]);
      expect(figures[1].move, 'form_a_long_wave');
      expect(figures[1].params['who'], 'role1s');
      expect(figures[1].beats, 0);
      expect(figures[2].isCustom, isTrue);
    });

    test('a balance that names no role leaves both where they are', () async {
      // Not corpus wording: only the wave's own role's balance moves it.
      final figures = await _importPhrases([
        ['(8) Men allemande right 1 & 1/4; form long wave in center'],
        ['(4) Balance long wave in center'],
      ]);
      expect(figures[1].move, 'form_a_long_wave');
      expect(figures[1].beats, 0);
      expect(figures[2].isCustom, isTrue);
    });

    test('a wave with beats of its own stays in its phrase', () async {
      // Dance 15285 A2/B1.
      final figures = await _importPhrases([
        [
          '(14) Ricochet hey (M ricochet;NR;W ricochet;NR;M ricochet;NR;W '
              'ricochet;NR)',
          '(2) Men walk forward; form long wave in center',
        ],
        ['(4) Men balance long wave in center'],
      ]);
      final wave = figures.singleWhere((f) => f.move == 'form_a_long_wave');
      expect(wave.beats, 2);
      expect(wave.params['balance'], isFalse);
      expect(figures.last.isCustom, isTrue);
    });

    test('a wave already balanced takes no second balance', () async {
      // Not corpus wording: a 0-beat balance balances the wave in its own
      // phrase.
      final figures = await _importPhrases([
        [
          '(8) Men allemande right 1 & 1/4; form long wave in center',
          '(0) Men balance long wave in center',
        ],
        ['(4) Men balance long wave in center'],
      ]);
      final waves = figures.where((f) => f.move == 'form_a_long_wave');
      expect(waves, hasLength(1));
      expect(waves.single.beats, 0);
      expect(figures.indexOf(waves.single), 1);
    });

    test(
      'only across one boundary: an empty phrase between stops it',
      () async {
        // Not corpus wording.
        final figures = await _importPhrases([
          ['(8) Men allemande right 1 & 1/4; form long wave in center'],
          [],
          ['(4) Men balance long wave in center'],
        ]);
        expect(figures[1].move, 'form_a_long_wave');
        expect(figures[1].beats, 0);
        expect(figures[2].isCustom, isTrue);
      },
    );
  });

  group('a same-role balance with a one-hand code after the wave', () {
    test('dance 18022: it folds, the code kept as the note', () async {
      final figures = await _import([
        '(4) Women walk forward; form long wave in center',
        '(4) Women balance long wave in center (WL)',
      ]);
      expect(figures, hasLength(1));
      final wave = figures.single;
      expect(wave.move, 'form_a_long_wave');
      expect(wave.params['who'], 'role2s');
      expect(wave.params['balance'], isTrue);
      expect(wave.beats, 8);
      expect(wave.note, '(WL)');
    });

    test(
      'dance 4483: a second balance is the role\'s own, as before',
      () async {
        final figures = await _import([
          '(8) Ones allemande right 1 & 3/4; form long wave in center',
          '(4) Ones balance long wave in center (1R)',
          '(4) Ones balance long wave in center (1R)',
        ]);
        expect(figures.map((f) => f.move), [
          'allemande',
          'form_a_long_wave',
          'balance',
        ]);
        expect(figures[1].params['balance'], isTrue);
        expect(figures[1].note, '(1R)');
        expect(figures[2].params['who'], 'ones');
        expect(figures[2].params['hand'], 'right');
      },
    );

    test('a code naming other dancers stays custom', () async {
      // Not corpus wording.
      final figures = await _import([
        '(4) Men walk forward; form long wave in center',
        '(4) Men balance long wave in center (WL)',
      ]);
      expect(figures[0].params['balance'], isFalse);
      expect(figures[1].isCustom, isTrue);
    });

    test('a two-hand code stays custom', () async {
      // Not corpus wording: only the one-hand codes were ruled on.
      final figures = await _import([
        '(4) Men walk forward; form long wave in center',
        '(4) Men balance long wave in center (R;L)',
      ]);
      expect(figures[0].params['balance'], isFalse);
      expect(figures[1].isCustom, isTrue);
    });

    test('after the other role\'s balanced wave it stays custom', () async {
      // Not corpus wording.
      final figures = await _import([
        '(4) Men walk forward; form long wave in center',
        '(4) Men balance long wave in center',
        '(4) Women balance long wave in center',
      ]);
      expect(figures[0].params['balance'], isTrue);
      expect(figures[1].isCustom, isTrue);
    });
  });
  group('a side of a meanwhile that nothing else reads', () {
    test('is what the same words are on a line of their own', () async {
      // Dances 244, 331, 1235, 10158 and 18770, each side with one that reads
      // or stays text beside it.
      for (final (line, moves) in [
        (
          '(4) Men slide right (past M) || Women slide left (past W)',
          ['rory_o_more', 'rory_o_more'],
        ),
        (
          '(4) Men walk forward; form long wave in center || Women stay',
          ['form_a_long_wave', 'custom'],
        ),
        (
          '(4) Ones cast down || Twos lead up; turn as couples',
          ['cast', 'up_the_hall'],
        ),
        (
          '(6) Women allemande left 1 // Men allemande right 1 || Women star '
              'left 3/4 // Men star right 3/4',
          ['allemande', 'star'],
        ),
        (
          '(4) Ones arch, fours dive || Threes cast down to bottom, following '
              'twos',
          ['arch_and_dive', 'cast'],
        ),
      ]) {
        final sides = (await _import([line])).single.subFigures;
        expect([for (final side in sides) side.move], moves, reason: line);
        for (final (i, text) in line.substring(4).split(' || ').indexed) {
          if (sides[i].isCustom) continue;
          final alone = (await _import([text])).single;
          expect(sides[i].move, alone.move, reason: text);
          expect(sides[i].note, alone.note, reason: text);
          expect(
            {...sides[i].params}..remove('beats'),
            {...alone.params}..remove('beats'),
            reason: text,
          );
        }
      }
    });

    test('balances a centre wave only on the line that says so', () async {
      // Dance 331's second half of A2, then dance 135's A1 into A2.
      final sides = await _import([
        '(4) Men walk forward; form long wave in center || Women stay',
        '(4) Balance interlocking long waves in center',
      ]);
      expect(sides.first.subFigures.first.params['balance'], isFalse);
      expect(sides.last.params['balance'], isTrue);
      final lines = await _import([
        '(4) Men balance long wave in center',
        '(4) Women walk forward; form long wave in center || Men fall back',
      ]);
      expect(lines.last.move, 'form_a_long_wave');
      expect(lines.last.params['balance'], isFalse);
      // A balance on the next line is the wave's own (dance 331).
      final joined = await _import([
        '(4) Women walk forward; form long wave in center',
        '(4) Women balance long wave in center',
      ]);
      expect(joined.single.params['balance'], isTrue);
    });

    test('stays text where that is more than one figure', () async {
      // Dance 317's side of two steps, and dance 1834's list of passes.
      for (final (line, text) in [
        (
          '(2) Women allemande left 1/4 || Men cast clockwise; form wave of four',
          'role1s cast clockwise; form wave of four',
        ),
        (
          '(10) Square through 4 (PR;NL;PR;NL) || Grand right and left '
              '(PR;C3L;C2R;C1L)',
          'Grand right and left (PR;C3L;C2R;C1L)',
        ),
      ]) {
        final sides = (await _import([line])).single.subFigures;
        expect(sides.first.isCustom, isFalse, reason: line);
        expect(sides.last.params['text'], text);
      }
    });
  });

  group('a `while` line', () {
    test(
      'is its two sides where both read, in the import and in Re-check',
      () async {
        // Dances 19804, 1340, 19679, 2504 and 5817.
        for (final (line, container, sides, note) in [
          (
            '(8) Neighbor do-si-do while ones arch',
            meanwhileMove,
            ['do_si_do', 'ecd_arch'],
            null,
          ),
          (
            '(4) Women fall back while men turn alone; face P1',
            meanwhileMove,
            ['ecd_fall_back', 'turn_alone'],
            'face P1',
          ),
          (
            '(8) In long lines, go forward and back while ones trade places',
            meanwhileMove,
            ['long_lines', 'ecd_change_places'],
            null,
          ),
          // A roll away changes the lines it is danced in, with or without a
          // facing after it.
          (
            '(8) In long lines, go forward and back while partner roll away (W '
                'roll L, M side-step R); face left diagonal with shadow',
            modifierMove,
            ['long_lines', 'roll_away'],
            'face left diagonal with shadow',
          ),
          (
            '(8) In long lines, go forward and back while N3 neighbor roll away '
                '(W roll L, M side-step R); form line of four (ones in center)',
            modifierMove,
            ['long_lines', 'roll_away'],
            'form line of four (ones in center)',
          ),
        ]) {
          final read = (await _import([line])).single;
          expect(read.move, container, reason: line);
          expect(
            [for (final s in read.subFigures) s.move],
            sides,
            reason: line,
          );
          expect(read.note, note, reason: line);
          final count = int.parse(line[1]);
          expect(read.params['beats'], count, reason: line);

          final stored = customFigure(
            scrubFigureText(line.substring(4)),
            beats: count,
            origin: CustomOrigin.importGap,
          );
          final again = reparseImportGapFigures(
            [stored],
            source: ProvenanceSource.callersbox,
            taxonomy: contraTaxonomy,
          );
          expect(again.figures.single, read, reason: line);
        }
      },
    );

    test('is one line of text where a side does not read', () async {
      // Dances 10175, 11452, 14988, 17498 and 6871.
      for (final line in [
        '"Tag the line": as couples, trade while facing down; individually, '
            'turn alone',
        'Partner right shoulder round 1 & 3/4, while falling back from center',
        'In long lines, go forward and back while men roll partner into '
            'cuddle position',
        'Bouquet waltz: Partners basket swing while rings orbit '
            'counterclockwise 1/2; face next',
        'Turn alone while single file promenade clockwise 1/4; form facing '
            'star facing partner',
      ]) {
        final read = (await _import(['(8) $line'])).single;
        expect(read.isCustom, isTrue, reason: line);
        expect(read.params['text'], scrubFigureText(line));
      }
    });
  });
}
