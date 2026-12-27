import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// T6 batch D of the Caller's Box custom-figure survey (family P11): either-or
/// lines, `Modified …`, formation prefixes, and trailing clauses.
///
/// Who decided each reading:
///
/// - The maintainer: a contra corners' trailing clause is a second figure
///   when it reads, otherwise "parse to a note"; an either-or line `A // B
///   (dancer's choice)`: "Read the first, second as a note"; ruling 1, a
///   formation prefix on a move with no formation param is "a note on the
///   move"; ruling 2, "'Modified' on any move … becomes a note, as on contra
///   corners"; intersecting waves, `Person one and person five …` and `P-1
///   partner` stay custom.
/// - The coordinator's proposed readings, approved for the batch: the do si
///   do, star and allemande tail notes; a right and left through in a
///   triangle; `<role> balance while <move>` as a meanwhile; a grand right
///   and left's trailing facing as its note.
/// - The maintainer's answers of 2026-12-11: a `for all` long wave stays
///   custom ("agreed"); forming a facing star is a note on the figure before
///   it, but a forming line with its own count stays custom ("Leave these
///   custom"); `In a line of four,` before a hall is dropped, as it already
///   was.
/// - The agent's calls, each named where it is tested: the other hall
///   prefixes and the held moves keep their line custom; an either-or figure
///   takes part in no fold; `(continued)` and a trailing `modified` stay
///   custom.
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
    'ID': '9002',
    'Name': 'Trailing clauses',
    'Permission': 'full',
    'phrases': [
      for (final e in phrases.entries) {'name': e.key, 'figures': e.value},
    ],
  });
  final found = await adapter.discover(ImportRequest(payload: payload));
  return figuresOf(adapter.parse(await adapter.fetch(found.single)).dance);
}

int _total(List<Figure> figures) => figures.fold(0, (sum, f) => sum + f.beats);

/// Typed entry (`demoteNoteTails`), CSV import, and Re-check's single-line
/// reader, for [line] of [beats].
({List<Figure> typed, List<Figure> csv, Figure? recheck}) _paths(
  String line,
  int beats,
) => (
  typed: parseFigureLinesFanOut(line, beats: beats, demoteNoteTails: true),
  csv: parseFigureLinesFanOut(line, beats: beats),
  recheck: parseFigureLineFanOut(line, beats: beats, demoteNoteTails: true),
);

void main() {
  group('contra corners: a trailing clause is a note', () {
    for (final (id, line, who, note) in const [
      (
        '4119',
        'Ones turn contra corners; ones face first contra corner',
        'ones',
        'ones face first contra corner',
      ),
      (
        '689',
        'Women turn contra corners; finish on other side',
        'role2s',
        'finish on other side',
      ),
      (
        '2933',
        'Ones turn contra corners; form long wave without hands (twos face in)',
        'ones',
        'form long wave without hands (twos face in)',
      ),
    ]) {
      test('dance $id: "$line"', () {
        final f = _one(line, 16);
        expect(f.move, 'contra_corners');
        expect(f.params['who'], who);
        expect(f.note, note);
        expect(f.beats, 16);
      });
    }

    test('half a contra corners keeps its trailing clause as a note', () {
      // Dance 11753 writes it after `Center people` (below); `Ones` is not
      // corpus wording on this line.
      final f = _one('Ones turn contra corners 1/2; return to place');
      expect(f.move, 'contra_corners');
      expect(f.params[contraCornersFractionParam], 'half');
      expect(f.note, 'return to place');
      expect(f.beats, 8);
    });
  });

  group('half a contra corners (taxonomy v41, #2847)', () {
    // The maintainer's shape (2026-12-12): `1/2` is the `half` fraction,
    // 8 beats. The wordings are the issue's corpus table.
    for (final (line, who, note) in const [
      ('Ones turn contra corners 1/2', 'ones', null),
      ('Twos turn contra corners 1/2', 'twos', null),
      ('role1s turn contra corners 1/2', 'role1s', null),
      // Dance 12273.
      ('Ones turn contra corners 1/2 (same-role)', 'ones', 'same-role'),
      (
        'Ones turn contra corners 1/2 [with second contra corners]',
        'ones',
        'with second contra corners',
      ),
      ('Ones modified turn contra corners 1/2', 'ones', 'modified'),
    ]) {
      test('"$line"', () {
        final f = _one(line);
        expect(f.move, 'contra_corners');
        expect(f.params['who'], who);
        expect(f.params[contraCornersFractionParam], 'half');
        expect(f.note, note);
        expect(f.beats, 8);
        expect(contraTaxonomy.validateFigure(f), isEmpty);
      });
    }

    test('a full one stores no fraction', () {
      final f = _one('Ones turn contra corners', 16);
      expect(f.move, 'contra_corners');
      expect(f.params, isNot(contains(contraCornersFractionParam)));
    });

    test('any other amount stays custom', () {
      // Not corpus wording: the corpus writes no other fraction, and the move
      // holds only half and full.
      _expectCustom('Ones turn contra corners 3/4');
      _expectCustom('Ones turn contra corners 1/4');
    });

    test('"Center people" turn half a contra corners (#2893)', () {
      // Dance 11753.
      final f = _one('Center people turn contra corners 1/2; return to place');
      expect(f.move, 'contra_corners');
      expect(f.params['who'], 'centers');
      expect(f.params[contraCornersFractionParam], 'half');
      expect(f.note, 'return to place');
      expect(f.beats, 8);
    });
  });

  group('"Center people" is the centers (#2893)', () {
    // The Caller's Box writes `Center people` where the display writes
    // `centers`, the centre dancers as a group; the issue's acceptance
    // criterion is that it reads wherever `Centers` does.
    // Each with the dance's own count.
    for (final (id, line, beats, move) in const [
      ('9860', 'Center people swing; return to place', 8, 'swing'),
      ('12198', 'Center people allemande right 1 & 1/2', 8, 'allemande'),
      ('12198', 'Center people pass right', 2, 'pass_by'),
      ('17957', 'Center people balance (RH)', 4, 'balance'),
      ('6570', 'Center people do-si-do', 8, 'do_si_do'),
    ]) {
      test('dance $id: "$line"', () {
        final f = _one(line, beats);
        expect(f.move, move);
        expect(f.params['who'], 'centers');
        expect(contraTaxonomy.validateFigure(f), isEmpty);
      });
    }

    test('with another dancer, the line stays custom', () {
      // Dances 12196 and 3585. The pair is a centre dancer with one end, which
      // `centers` does not name, so the end is not dropped from the figure.
      _expectCustom('Center people and right-end partner swing');
      _expectCustom('Center people and left-diagonal neighbor balance');
    });
  });

  test('the tail notes are the Caller\'s Box\'s alone', () {
    // Not corpus wording for another source: the shared grammar keeps its
    // all-or-nothing rule.
    for (final line in const [
      'Partner do si do; finish back-to-back with partner',
      'Ones turn contra corners; ones face first contra corner',
    ]) {
      final figures = parseFigureLines(line, beats: 8);
      expect(figures.single.isCustom, isTrue, reason: line);
    }
  });

  group('do si do: a trailing clause is a note', () {
    test('dance 16955: finish back-to-back', () {
      final f = _one('Partner do-si-do; finish back-to-back with partner');
      expect(f.move, 'do_si_do');
      expect(f.params['who'], 'partners');
      expect(f.note, 'finish back-to-back with partner');
    });

    test('dance 5232: a dancer facing out', () {
      final f = _one('Ones do-si-do; woman one face out');
      expect(f.move, 'do_si_do');
      expect(f.params['who'], 'ones');
      expect(f.note, 'role2 one face out');
    });

    test('a long wave "for all" stays custom (the maintainer)', () {
      // Dance 11492. The maintainer's ruling of 2026-11-23 says neither
      // long-wave move can say "for all"; asked again on 2026-12-11 whether
      // it stays custom: "agreed".
      _expectCustom(
        'Partner do-si-do 1 & 1/4 (across); form long wave for all in center',
      );
    });

    test('any other trailing clause after a do si do stays custom', () {
      // Not corpus wording.
      _expectCustom('Partner do-si-do; partner gets dizzy');
    });
  });

  group('star: a trailing clause is a note or a long wave', () {
    test('dance 10535: form arches', () {
      final f = _one('Hands-across star right 1; form arches');
      expect(f.move, 'star');
      expect(f.params['grip'], 'handsAcross');
      expect(f.note, 'form arches');
    });

    test('dance 2518: a long wave of one role in the centre', () {
      final figures = _line(
        'Hands-across star right 5/8; form long wave of women in center',
        6,
      );
      expect(figures.map((f) => f.move), ['star', 'form_a_long_wave']);
      expect(figures.last.params['who'], 'role2s');
      expect(figures.last.note, isNull);
      expect(_total(figures), 6);
    });

    test('a long wave of one role holding hands stays custom', () {
      // Dance 4379's line ends without one; this is Not corpus wording.
      _expectCustom(
        'Star left 1; form long wave of men in center, holding left hands',
      );
    });

    test('"Form facing star" on its own line stays custom', () {
      // The maintainer (2026-12-11): "forming a facing star could just be a
      // note on the preceding figure". On its own there is no preceding
      // figure, so the line, typed or stored, stays custom; the importer
      // moves a 0-count one onto the figure before it (below). Not a
      // facing_star of its own.
      _expectCustom('Form facing star [with N2]', 0);
    });

    test('intersecting waves stay custom (the maintainer)', () {
      // Dance 10672.
      _expectCustom(
        'Men hands-across star left 1; form intersecting waves of four',
      );
    });

    test('"finish on original side" after a star stays custom', () {
      // Not corpus wording after a star (dance 10400 writes it after a
      // two-hand turn).
      _expectCustom('Star right 1; finish on original side');
    });
  });

  group('allemande: a diagonal wave is a note', () {
    test('dance 184', () {
      final f = _one(
        'Neighbor allemande right 3/4; form diagonal wave of four '
        '[M1 with N0, W1 with N1]',
        4,
      );
      expect(f.move, 'allemande');
      expect(f.params['hand'], 'right');
      expect(f.params['travel'], 0.75);
      expect(f.note, 'form diagonal wave of four [M1 with N0, W1 with N1]');
    });

    test('a diagonal wave after another move stays custom', () {
      // Not corpus wording.
      _expectCustom('Partner swing; form diagonal wave of four');
    });
  });

  group('either-or: the first alternative, the rest as a note', () {
    for (final (id, line, move, note) in const [
      (
        '16897',
        "Partner allemande left 1 // Partner allemande left 1 & 1/2 "
            "(dancer's choice)",
        'allemande',
        "or Partner allemande left 1 & 1/2 (dancer's choice)",
      ),
      (
        '19514',
        'Circle left 3/4 // Circle right 3/4',
        'circle',
        'or Circle '
            'right 3/4',
      ),
      (
        '8144',
        "Turn alone // Turn as couples (dancer's choice)",
        'turn_alone',
        "or Turn as couples (dancer's choice)",
      ),
      (
        '6818',
        'Women allemande left 1 & 1/2 // Women allemande left (1 or 2)',
        'allemande',
        'or role2s allemande left (1 or 2)',
      ),
    ]) {
      test('dance $id: "$line"', () {
        final f = _one(line);
        expect(f.move, move);
        expect(f.note, note);
      });
    }

    test('stays custom unless the first alternative reads cleanly', () {
      // Dance 14882 and the P-1 lines (10681) stay custom: the maintainer.
      _expectCustom(
        'Person one and person five arm left 1 & 1/2 // Neighbor swing',
      );
      _expectCustom('P-1 partner allemande left 1/2 // Partner swing', 4);
      // The first alternative reads only with a note of its own. Not corpus
      // wording.
      _expectCustom('Partner swing (in center) // Neighbor swing');
    });

    test('an alternative that is only a bracket keeps the line custom', () {
      // Dance 4389.
      _expectCustom(
        'In a line of four, go down the hall (M1-W2-M2-W1) // (M1-W1-M2-W2)',
        6,
      );
    });

    test(
      'an either-or figure folds into no line beside it (agent\'s call)',
      () async {
        // Dance 6818: on its own line a balance would fold into the swing
        // after it, moving "or Neighbor balance" onto the swing.
        final figures = await _import({
          'B2': [
            '(4) Partner balance // Neighbor balance',
            '(12) Partner swing // Neighbor swing',
          ],
        });
        expect(figures.map((f) => f.move), ['balance', 'swing']);
        expect(figures.first.note, 'or Neighbor balance');
        expect(figures.last.note, 'or Neighbor swing');
        expect(figures.last.params['prefix'], isNull);
        expect(_total(figures), 16);
      },
    );
  });

  group('either-or lines share no clause or fold', () {
    test('dance 10157: a `//` on a side of a `||` keeps the sides custom '
        '(agent\'s call)', () {
      // Reading each side's first alternative would pair them, which the
      // source does not mean. The line reads as it did before batch D.
      const line =
          "Women allemande left 1 // Men allemande right 1 || Women star "
          "left 3/4 // Men star right 3/4 (caller's choice)";
      final f = _one(line, 6);
      expect(f.move, 'meanwhile');
      expect(f.subFigures.every((s) => s.isCustom), isTrue);
      final p = _paths(line, 6);
      expect(p.csv.single.subFigures.every((s) => s.isCustom), isTrue);
      expect(p.recheck!.subFigures.every((s) => s.isCustom), isTrue);
    });

    test('dance 327: a `//` on one side of a `||` keeps that side custom', () {
      final f = _one(
        'Men allemande left 1 || Women left shoulder round 1 // Women '
        'allemande left 1 [with woman from another major set]',
        6,
      );
      expect(f.subFigures.first.move, 'allemande');
      expect(f.subFigures.last.isCustom, isTrue);
    });

    test('a `//` before a `;` keeps the line custom (agent\'s call)', () {
      // Not corpus wording. The facing may belong to either alternative.
      const line = 'Partner swing // Neighbor swing; face across';
      _expectCustom(line);
      final p = _paths(line, 8);
      expect(p.csv.single.isCustom, isTrue);
      expect(p.typed.single.isCustom, isTrue);
      expect(p.recheck!.isCustom, isTrue);
    });

    test('a `//` beside a `while` keeps the line custom', () {
      // Not corpus wording.
      const line = 'Partner balance while men cross by left // Swing';
      _expectCustom(line, 4);
      // The fan-out also tries ContraDB, whose own `while` reading (a
      // meanwhile with the unread side custom) predates batch D; no side
      // may read by the either-or.
      final p = _paths(line, 4);
      for (final f in [...p.csv, p.recheck!]) {
        expect(
          f.subFigures.where((s) => s.note?.startsWith('or ') ?? false),
          isEmpty,
        );
        expect(f.subFigures.where((s) => s.isCustom), isNotEmpty);
      }
    });

    test('a `//` in a modifier\'s part keeps the line custom', () {
      // Not corpus wording.
      const line =
          'Long lines forward and back while partner roll away // Neighbor '
          'roll away';
      _expectCustom(line);
      expect(_paths(line, 8).recheck!.isCustom, isTrue);
    });

    test('a three-line fold takes no either-or line (agent\'s call)', () async {
      // Not corpus wording: the meltdown set-up and shoulder round would fold
      // into the swing, which is one choice of two.
      final figures = await _import({
        'B1': [
          '(2) Women cast back || Men go forward',
          '(6) N2 neighbor right shoulder round',
          "(8) N2 neighbor swing // Partner swing (dancer's choice)",
        ],
      });
      expect(figures.last.move, 'swing');
      expect(figures.last.params['prefix'], isNull);
      expect(figures.last.beats, 8);
      expect(figures.last.note, "or Partner swing (dancer's choice)");
      expect(_total(figures), 16);
    });
  });

  group('either-or lines fold across no phrase boundary', () {
    test(
      'a structured either-or wave takes no balance from the next phrase',
      () async {
        // Not corpus wording (a review's probe, 2026-12-11).
        final figures = await _import({
          'A1': ['(8) Partner swing', '(0) Form long wave // Form short waves'],
          'A2': ['(4) Balance long wave', '(4) Partner swing'],
        });
        expect(figures[1].move, 'form_long_waves');
        expect(figures[1].beats, 0);
        expect(figures[1].note, 'or Form short waves');
        expect(figures[2].isCustom, isTrue);
        expect(_total(figures), 16);
      },
    );

    test(
      'a custom either-or balance is not taken into a centre wave',
      () async {
        // Not corpus wording (a review's probe, 2026-12-11).
        final figures = await _import({
          'A1': [
            '(8) Partner allemande left 1 & 1/4; form long wave of women in '
                'center',
          ],
          'A2': [
            '(4) Women balance long wave in center // Partner balance',
            '(4) Partner swing',
          ],
        });
        expect(figures[1].move, 'form_a_long_wave');
        expect(figures[1].beats, 0);
        expect(figures[2].isCustom, isTrue);
        expect(_total(figures), 16);
      },
    );

    test('nor into a wave in its own phrase', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': [
          '(8) Partner swing',
          '(0) Form long wave',
          '(4) Balance long wave // Partner balance',
          '(4) Partner swing',
        ],
      });
      expect(figures[2].isCustom, isTrue);
      expect(_total(figures), 16);
    });
  });

  group('a batch D note stays on its own move through the folds', () {
    test('dance 12702: a modified shoulder round does not fold into the swing '
        '(agent\'s call)', () async {
      final figures = await _import({
        'A2': [
          "(8) Neighbor modified right shoulder round (keep men's left, "
              "women's right handhold)",
          '(8) Neighbor swing',
        ],
      });
      expect(figures.map((f) => f.move), ['shoulder_round', 'swing']);
      expect(figures.first.note, startsWith('modified; '));
      expect(figures.last.note, isNull);
      expect(_total(figures), 16);
    });

    test('dance 2573: a prefixed petronella still takes the balance before '
        'it', () async {
      final figures = await _import({
        'A1': ['(4) Balance ring', '(4) As couples, petronella turn'],
      });
      expect(figures.single.move, 'petronella');
      expect(figures.single.params['balance'], isTrue);
      expect(figures.single.note, 'as couples');
      expect(figures.single.beats, 8);
    });

    test('a prefixed line is not folded into a hall before it', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': [
          '(6) In a line of four, go down the hall',
          '(2) As couples, turn alone',
        ],
      });
      expect(figures.map((f) => f.move), ['down_the_hall', 'turn_alone']);
      expect(figures.last.note, 'as couples');
      expect(_total(figures), 8);
    });
  });

  group('forming a facing star is a note on the figure before it', () {
    // The maintainer, 2026-12-11: "I imagine the next figure *is* the facing
    // star, so forming a facing star could just be a note on the preceding
    // figure".
    // The maintainer, 2026-12-11, on a forming line with its own count:
    // "Leave these custom". Only a 0-count line takes part.
    test('a 0-count line is a note on the figure before it', () async {
      // Not corpus wording: every corpus forming line has a count.
      final figures = await _import({
        'A2': [
          '(4) Partner star promenade 1/2 (ML)',
          '(0) Form facing star',
          '(4) Facing star clockwise 1/2 (ML, WR, free hand to partner)',
        ],
      });
      expect(figures.map((f) => f.move), ['star_promenade', 'facing_star']);
      expect(figures.first.beats, 4);
      expect(figures.first.note, endsWith('form facing star'));
      expect(_total(figures), 8);
    });

    test('with its bracket', () async {
      // Not corpus wording; the bracket is dance 11400's.
      final figures = await _import({
        'A1': [
          '(8) Slice left',
          '(0) Form facing star (MR, WL, free hand to neighbor)',
          '(8) Balance facing star',
        ],
      });
      expect(figures.first.move, 'slice');
      expect(figures.first.beats, 8);
      expect(
        figures.first.note,
        'form facing star (MR, WL, free hand to neighbor)',
      );
      expect(_total(figures), 16);
    });

    test('dance 7595: a counted line stays custom (the maintainer)', () async {
      final figures = await _import({
        'A2': [
          '(4) Partner star promenade 1/2 (ML)',
          '(1) Form facing star',
          '(3) Facing star clockwise 1/2 (ML, WR, free hand to partner)',
        ],
      });
      expect(figures, hasLength(3));
      expect(figures.first.move, 'star_promenade');
      expect(figures.first.beats, 4);
      expect(figures.first.note ?? '', isNot(contains('facing star')));
      expect(figures[1].isCustom, isTrue);
      expect(figures[1].beats, 1);
      expect(_total(figures), 8);
    });

    test('dance 11400: a counted line stays custom (the maintainer)', () async {
      final figures = await _import({
        'A1': [
          '(8) Slice left',
          '(4) Form facing star (MR, WL, free hand to neighbor)',
          '(4) Balance facing star',
        ],
      });
      expect(figures, hasLength(3));
      expect(figures.first.move, 'slice');
      expect(figures.first.beats, 8);
      expect(figures.first.note, isNull);
      expect(figures[1].isCustom, isTrue);
      expect(figures[1].beats, 4);
      expect(_total(figures), 16);
    });

    test('with no figure before it in the phrase it stays custom', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': ['(8) Slice left'],
        'A2': ['(0) Form facing star', '(8) Balance facing star'],
      });
      expect(figures[1].isCustom, isTrue);
      expect(figures[1].beats, 0);
      expect(_total(figures), 16);
    });

    test('after a line that does not read it stays custom', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': ['(8) Ones wobble about', '(0) Form facing star'],
      });
      expect(figures.map((f) => f.isCustom), [true, true]);
      expect(_total(figures), 8);
    });

    test('after a group of figures it stays custom (agent\'s call)', () async {
      // Not corpus wording. A sequence's count is its parts'.
      final figures = await _import({
        'A1': [
          '(8) Grand right and left (N1R;N2L)',
          '(0) Form facing star',
          '(8) Facing star clockwise 1',
        ],
      });
      expect(figures.first.isSequence, isTrue);
      expect(figures.first.beats, 8);
      expect(figures[1].isCustom, isTrue);
      expect(_total(figures), 16);
    });

    test('after a meanwhile it stays custom (agent\'s call)', () async {
      // Not corpus wording. A container's count is its parts'.
      final figures = await _import({
        'A1': [
          '(8) Partner balance while men cross by left',
          '(0) Form facing star',
          '(8) Balance facing star',
        ],
      });
      expect(figures.first.isContainer, isTrue);
      expect(figures.first.note, isNull);
      expect(figures[1].isCustom, isTrue);
      expect(_total(figures), 16);
    });

    test('after an either-or figure it stays custom', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': ['(8) Partner swing // Neighbor swing', '(0) Form facing star'],
      });
      expect(figures.last.isCustom, isTrue);
      expect(figures.first.note, 'or Neighbor swing');
    });

    for (final line in const [
      '(0) Form facing star; balance facing star',
      '(0) Form facing star || Men balance',
      '(0) Form facing star // Partner swing',
      '(0) Form facing star while men balance',
      '(0) Form facing star (MR, WL) (free hand to neighbor)',
      '(0) Form facing star, then pass through',
    ]) {
      test(
        '"$line" is more than the forming, so it stays its own line',
        () async {
          // Not corpus wording (a review's probe, 2026-12-11).
          final figures = await _import({
            'A1': ['(8) Neighbor swing', line],
          });
          expect(figures.first.move, 'swing');
          expect(figures.first.beats, 8);
          expect(figures.first.note, isNull);
          expect(figures.length, greaterThan(1));
          expect(_total(figures), 8);
        },
      );
    }

    test('a square through keeps its own handling (agent\'s call)', () async {
      // Not corpus wording. A copy of the square through would lose the
      // handling the importer keeps for it by identity.
      final figures = await _import({
        'A1': ['(8) Square through 4 (PR;NL;PR;NL)', '(0) Form facing star'],
      });
      expect(figures.first.move, 'square_through');
      expect(figures.first.note, isNull);
      expect(figures.last.isCustom, isTrue);
    });

    test('a bare long wave keeps its own handling (agent\'s call)', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': [
          '(8) Partner swing',
          '(0) Form long wave',
          '(0) Form facing star',
        ],
        'A2': ['(4) Balance long wave', '(4) Partner swing'],
      });
      expect(figures[1].move, 'form_long_waves');
      expect(figures[1].note, isNull);
      expect(figures[2].isCustom, isTrue);
      expect(_total(figures), 16);
    });

    test('dance 6871: after a `;` it is the line\'s note (agent\'s call)', () {
      final f = _one('Pass through across (PR); form facing star', 4);
      expect(f.move, 'pass_through');
      expect(f.note, endsWith('form facing star'));
      expect(f.beats, 4);
    });
  });

  group('a formation prefix is a note on a move with no formation', () {
    for (final (id, line, move, note) in const [
      (
        '433',
        'In lines of three, neighbor do-si-do 1 & 1/2',
        'do_si_do',
        'in lines of three',
      ),
      ('3366', 'As couples, partner seesaw', 'see_saw', 'as couples'),
      (
        '18780',
        'In long lines, shift left (grapevine step)',
        'slide_along_set',
        'in long lines; grapevine step',
      ),
      (
        '3558',
        'As couples, neighbor allemande right 1',
        'allemande',
        'as couples',
      ),
    ]) {
      test('dance $id: "$line"', () {
        final f = _one(line);
        expect(f.move, move);
        expect(f.note, note);
      });
    }

    test('a balance, star or circle stays custom (no param holds the shape; a '
        'group is no balance formation, #2809)', () {
      // Not corpus wording.
      _expectCustom('As couples, partner balance', 4);
      _expectCustom('In lines of four, circle left 1');
    });

    test('a move that takes a formation stays custom', () {
      // Not corpus wording: the prefix would contradict the move's own
      // formation.
      _expectCustom('In a line of two, long lines forward and back');
    });

    test('"In a line of four," before a hall is dropped (the maintainer)', () {
      // Dance 1 and others: about 2,500 lines in about 1,300 dances write
      // `In a line of four, go down|up the hall` (2,477 lines in 1,269
      // dances counting every permission; 2,275 in 1,103 with full
      // permission, 2026-12-11). Already read so before batch D; the
      // maintainer, 2026-12-11: "Just drop the 'In a line of four' - it's
      // understood and standard for contra dance".
      final f = _one('In a line of four, go down the hall (M1-W2-M2-W1)');
      expect(f.move, 'down_the_hall');
      expect(f.note, 'first role1, second role2, second role1, first role2');
    });

    test('another hall prefix keeps its reading (the coordinator)', () {
      // Dance 1308 writes the line; the prefix is how the corpus names the
      // hall's line, and reading it here folds the turn after it differently.
      final plain = parseTcbFigureLinesWithoutQualifierNotes(
        'In a line of two, go down the hall',
        beats: 4,
      );
      expect(_line('In a line of two, go down the hall', 4), plain);
    });
  });

  group('"modified" is a note', () {
    for (final (id, line, move, note) in const [
      ('18809', 'Modified men chain', 'chain', 'modified'),
      (
        '18235',
        'Partner modified right shoulder round',
        'shoulder_round',
        'modified',
      ),
      (
        '16918',
        'Partner modified figure eight 1/2 down (ricochet against partner) '
            '[with phantoms]',
        'figure_8',
        'modified; ricochet against partner; with phantoms',
      ),
    ]) {
      test('dance $id: "$line"', () {
        final f = _one(line);
        expect(f.move, move);
        expect(f.note, note);
      });
    }

    test('a line marked "(continued)" stays custom (agent\'s call)', () {
      // Not corpus wording (the corpus marks a split contra corners header).
      _expectCustom('Ones modified turn contra corners (continued)', 16);
    });

    test('"modified" twice stays custom', () {
      // Not corpus wording.
      _expectCustom('Modified partner modified swing');
      _expectCustom('Modified role2s chain (modified)');
    });

    test('"modified" followed by no word stays custom (agent\'s call)', () {
      // Not corpus wording.
      _expectCustom('Hey modified (WR;PL;MR;NL)');
    });

    test('"modified" after a formation prefix reads both notes', () {
      // Not corpus wording. Each reader re-reads the line through the other,
      // so this guards against the two calling each other without end.
      final f = _one('As couples, partner modified swing');
      expect(f.move, 'swing');
      expect(f.note, 'modified; as couples');
    });

    test('a header whose steps all read keeps its titled sequence', () async {
      // Dance 18465: the steps read, so the sequence of them keeps them.
      final figures = await _import({
        'A1': [
          '(6) Modified right and left through with partner:',
          '     (3) Pass through across (NR)',
          '     (3) Partner courtesy turn',
          '(10) Partner swing',
        ],
      });
      expect(figures.first.isSequence, isTrue);
      expect(figures.first.subFigures.map((f) => f.move), [
        'pass_through',
        'courtesy_turn',
      ]);
      expect(_total(figures), 16);
    });

    test('a header whose steps do not all read is the move, the steps its '
        'note', () async {
      // Dance 18465 (its courtesy turn is "without hands", which does not
      // read).
      final figures = await _import({
        'A1': [
          '(6) Modified right and left through with partner:',
          '     (3) Pass through across (NR)',
          '     (3) Partner courtesy turn without hands',
          '(10) Partner swing',
        ],
      });
      expect(figures.first.move, 'right_left_through');
      expect(
        figures.first.note,
        'modified — (3) Pass through across (NR); (3) Partner courtesy '
        'turn without hands',
      );
      expect(_total(figures), 16);
    });
  });

  group('the coordinator\'s calls', () {
    test('dance 15575: right and left through in a triangle', () {
      final f = _one(
        'Right and left through in a triangle (pull right by current corner; '
        'courtesy turn next)',
      );
      expect(f.move, 'right_left_through');
      expect(
        f.note,
        'in a triangle (pull right by current corner; courtesy turn next)',
      );
    });

    test('dance 4000: a balance while a move is a meanwhile', () {
      final f = _one('Partner balance while men cross by left', 4);
      expect(f.move, 'meanwhile');
      expect(f.beats, 4);
      expect(f.subFigures.map((s) => s.move), ['balance', 'pass_by']);
      expect(f.subFigures.last.params['who'], 'role1s');
    });

    test('a balance while a move that does not read stays custom', () {
      // Not corpus wording.
      _expectCustom('Partner balance while men wander off', 4);
      // Not a balance: unchanged.
      _expectCustom('Partner swing while men cross by left', 4);
    });

    test('dance 5319: a grand right and left keeps its facing as a note', () {
      final f = _one(
        'Grand right and left (PR;C3L;C2R;C1L); face opposite neighbor',
        12,
      );
      expect(f.containerTitle, 'Grand right and left');
      expect(f.note, 'face opposite neighbor');
      expect(f.subFigures, hasLength(4));
      expect(f.beats, 12);
    });

    test('any other trailing clause keeps the line custom', () {
      // Not corpus wording.
      _expectCustom('Grand right and left (PR;C3L;C2R;C1L); separate', 12);
    });

    test('a grand right and left too long for a sequence keeps the line '
        'custom', () {
      // Not corpus wording.
      _expectCustom(
        'Grand right and left (PR;C2L;C1R;PL;C2R;C1L); face across',
        12,
      );
    });

    test('a grand right and left that does not read keeps the line custom', () {
      // Dance 6940.
      _expectCustom('Grand right and left (R;L;R;L); face across', 10);
    });
  });

  group('a long wave of one role in the centre', () {
    test('dance 2498: as a meanwhile side', () {
      final f = _one(
        'Form long wave of women in center || Men stand behind partner',
        1,
      );
      expect(f.subFigures.first.move, 'form_a_long_wave');
      expect(f.subFigures.first.params['who'], 'role2s');
    });

    test('dance 4379: the role balance after it keeps its reading', () async {
      // Read on its own, the wave would leave the next line's role balance
      // with no centre wave to read against, and it would go custom; the
      // line is put back as it read before *(agent's call)*.
      final figures = await _import({
        'A2': [
          '(8) N3 neighbor do-si-do (in center)',
          '(8) Hands-across star left 7/8 [with N3]; form long wave of men in '
              'center',
        ],
        'B1': [
          '(4) Men balance long wave in center || Women balance wave of two',
          '(4) N4 men allemande right 1/2',
          '(8) Star left 7/8 [with N4, shadow]',
        ],
      });
      final meanwhile = figures.firstWhere((f) => f.move == 'meanwhile');
      expect(meanwhile.subFigures.where((s) => s.isCustom), isEmpty);
      expect(_total(figures), 32);
    });
  });

  // CSV import reads a line as the importer does. Typed entry and Re-check
  // keep the leftover rule (#1971): a line whose note names a move or a turn
  // amount stays custom there. Of the corpus's 66 distinct wordings with a
  // top-level `//` (beat count removed, 2026-12-11), the import reads 38
  // with no custom part, and that rule keeps 11 of those 38 custom on typed
  // entry and Re-check. One of the 11 is tested below; the others are the
  // same rule. Re-check also reads one stored line and
  // never splits it at a `;`, so it leaves a `;` tail's custom as it is. The
  // lines tested for all three here read as the import does everywhere.
  group('typed entry, CSV import and Re-check', () {
    for (final (line, beats) in const [
      ("Partner allemande left 1 // Partner swing (dancer's choice)", 8),
      ('Modified men chain', 8),
      ('As couples, partner seesaw', 8),
      ('Partner balance while men cross by left', 4),
      ('Grand right and left (PR;C3L;C2R;C1L); face opposite neighbor', 12),
      ('Right and left through in a triangle', 8),
    ]) {
      test('"$line" reads the same on all three', () {
        final imported = parseFigureLines(
          scrubFigureText(line),
          beats: beats,
          frontEnd: tcbFigureFrontEnd,
        );
        expect(imported, hasLength(1));
        expect(imported.single.isCustom, isFalse);
        final p = _paths(line, beats);
        expect(p.typed, imported);
        expect(p.csv, imported);
        expect(p.recheck, imported.single);
      });
    }

    for (final (line, beats) in const [
      ('Partner do-si-do; finish back-to-back with partner', 8),
      ('Ones turn contra corners; ones face first contra corner', 16),
    ]) {
      test('"$line": typed and CSV read it, Re-check leaves it', () {
        final p = _paths(line, beats);
        expect(p.typed.single.isCustom, isFalse);
        expect(p.csv, p.typed);
        expect(p.recheck!.isCustom, isTrue);
      });
    }

    test('a "//" note naming a turn amount is demoted where typed', () {
      // The leftover rule: a typed line whose note names a move or a turn
      // amount is kept custom, so nothing unread passes as read.
      const line =
          "Partner allemande left 1 // Partner allemande left 1 & 1/2 "
          "(dancer's choice)";
      final p = _paths(line, 8);
      expect(p.csv.single.move, 'allemande');
      expect(p.typed.single.isCustom, isTrue);
      expect(p.recheck!.isCustom, isTrue);
    });

    // ContraDB reads these as the first move with `// …` as its note; the
    // Caller's Box reading, which keeps the hand and the subject, must win
    // on every path.
    for (final (id, line) in const [
      ('17541', "Ones balance (RH) // Ones box the gnat (dancer's choice)"),
      ('180', "Women swing // Men swing (caller's choice)"),
      ('4389', 'Neighbors turn alone // Partners turn as couples'),
      ('Not corpus wording', 'Turn alone // Turn as couples'),
    ]) {
      test('dance $id: "$line" reads as import does on every path', () {
        final imported = parseFigureLines(
          scrubFigureText(line),
          beats: 4,
          frontEnd: tcbFigureFrontEnd,
        );
        expect(imported.single.isCustom, isFalse);
        expect(imported.single.note, startsWith('or '));
        final p = _paths(line, 4);
        expect(p.csv, imported);
        expect(p.typed, imported);
        expect(p.recheck, imported.single);
      });
    }

    test('Re-check upgrades a stored custom either-or line', () {
      final stored = Figure(
        move: 'custom',
        params: const {'text': 'Circle left 3/4 // Swing', 'beats': 8},
        customOrigin: CustomOrigin.importGap,
      );
      final outcome = reparseImportGapFigures([stored]);
      expect(outcome.upgradedCount, 1);
      expect(outcome.figures.single.move, 'circle');
      expect(outcome.figures.single.note, 'or Swing');
    });
  });
}
