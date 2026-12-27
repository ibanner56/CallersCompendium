import 'dart:convert';
import 'dart:isolate';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// The Caller's Box's counted facing line after a hall walk (#2911):
/// `(6) In a line of four, go up the hall` then `(2) Face neighbor`.
///
/// Who decided each reading:
///
/// - The maintainer (2026-12-13): the line folds into the hall walk as its
///   `face` ender (contra taxonomy v41) with whom it faces as a dancer param;
///   a line facing one dancer (`Face woman two`) folds too; `Face across` and
///   `Face center` fold; `As couples, ones face out` stays its own figure;
///   `Bend the line; face …` folds as `bendTheLine` with the facing as the
///   note.
/// - The agent's calls, each named where it is tested: only a line where the
///   whole line turns folds; a facing along the hall (`Face up`) stays its
///   own figure; `neighbor N2` reads as `N2`; a line naming no
///   dancer, or saying more than whom, keeps its words as the note; after a
///   bend, every clause must be a facing, not a shape.
///
/// Each line is the source's own wording (before the importer's role
/// canonicalization), quoted with a dance id that writes it after a hall
/// walk, unless marked "Not corpus wording".
Future<List<Figure>> _import(Map<String, List<String>> phrases) async {
  final adapter = CallersBoxAdapter();
  final payload = jsonEncode({
    'ID': '9004',
    'Name': 'Hall facings',
    'Permission': 'full',
    'phrases': [
      for (final e in phrases.entries) {'name': e.key, 'figures': e.value},
    ],
  });
  final found = await adapter.discover(ImportRequest(payload: payload));
  return figuresOf(adapter.parse(await adapter.fetch(found.single)).dance);
}

int _total(List<Figure> figures) => figures.fold(0, (sum, f) => sum + f.beats);

const _up = '(6) In a line of four, go up the hall (W2-M1-W1-M2)';
const _down = '(6) In a line of four, go down the hall (M1-W1-M2-W2)';

/// The order [_up] and [_down] state, as the start of the walk's note.
const _order = {
  _up: 'second role2, first role1, first role2, second role1',
  _down: 'first role1, first role2, second role1, second role2',
};

void main() {
  group('a counted facing line folds into the hall walk as its face ender', () {
    // (dance id, hall line, facing line, move, whom, note)
    for (final (id, hall, line, move, whom, note) in const [
      ('10090', _up, '(2) Face neighbor', 'up_the_hall', 'neighbors', null),
      ('10088', _down, '(2) Face partner', 'down_the_hall', 'partners', null),
      // The agent's call: `neighbor N2` is the second neighbor, `N2`.
      (
        '10477',
        _up,
        '(2) Face neighbor N2',
        'up_the_hall',
        'nextNeighbors',
        null,
      ),
      // One dancer facing another (the maintainer: fold).
      ('12777', _up, '(2) Face woman two', 'up_the_hall', 'twosRole2', null),
      ('15653', _up, '(2) Face woman one', 'up_the_hall', 'onesRole2', null),
      ('15811', _up, '(2) Face man one', 'up_the_hall', 'onesRole1', null),
      ('15811', _up, '(2) Face man two', 'up_the_hall', 'twosRole1', null),
      // The parser's own token for the same-role neighbor.
      (
        '18917',
        _up,
        '(2) Face same-role neighbor',
        'up_the_hall',
        'sameRoles',
        null,
      ),
      // No dancer named: whom unstated, the words the note.
      (
        '10495',
        _down,
        '(2) Face center of line of four',
        'down_the_hall',
        null,
        'face center of line of four',
      ),
      ('11767', _up, '(2) Face across', 'up_the_hall', null, 'face across'),
      ('16102', _up, '(2) Face center', 'up_the_hall', null, 'face center'),
      (
        '11456',
        _up,
        '(2) Individually, face across',
        'up_the_hall',
        null,
        'individually, face across',
      ),
    ]) {
      test('dance $id: $line', () async {
        final figures = await _import({
          'A2': [hall, line],
        });
        expect(figures, hasLength(1), reason: '$figures');
        final walk = figures.single;
        expect(walk.move, move);
        expect(walk.params['ender'], hallEnderFace);
        expect(walk.params[hallFaceWhomParam], whom);
        expect(walk.note, [_order[hall]!, ?note].join('; '));
        expect(walk.beats, 8);
        expect(contraTaxonomy.validateFigure(walk), isEmpty);
      });
    }
  });

  group('the beats add up whatever the facing line counts', () {
    for (final (id, hall, line, beats) in const [
      ('14623', '(6) In a line of four, go up the hall', '(1) Face partner', 7),
      ('19557', '(5) In a line of four, go up the hall', '(3) Face partner', 8),
      ('12432', '(4) In a line of four, go up the hall', '(4) Face partner', 8),
    ]) {
      test('dance $id: $line', () async {
        final figures = await _import({
          'B1': [hall, line],
        });
        expect(figures.single.params['ender'], hallEnderFace);
        expect(figures.single.beats, beats);
      });
    }
  });

  group('stays its own figure', () {
    test('dance 11453: only some of the line turns (the maintainer)', () async {
      final figures = await _import({
        'A1': [
          '(6) [Ones] In a line of four, go up the hall',
          '(2) As couples, ones face out',
        ],
      });
      expect(figures.last.isCustom, isTrue);
      expect(_total(figures), 8);
    });

    test('a facing that names who turns (agent\'s call)', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': [_up, '(2) Ones face down, others face up'],
      });
      expect(figures.map((f) => f.move), ['up_the_hall', 'custom']);
    });

    test('a facing with "and" in it is a move', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': [_up, '(2) Face neighbor and fall back'],
      });
      // Not folded into the walk. Nor is it left as text: the whole line
      // reads as English dances' face then fall back, neither shadowed in a
      // contra dance, so it is borrowed from them (ADR-010 §4.4).
      expect(figures.map((f) => f.move), ['up_the_hall', 'sequence']);
      expect(figures.first.params['ender'], isNot(hallEnderFace));
      expect(figures.last.subFigures.map((f) => f.move), [
        'ecd_face',
        'ecd_fall_back',
      ]);
    });

    test('a facing with a second clause', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': [_up, '(2) Face neighbor; balance'],
      });
      expect(figures.last.isCustom, isTrue);
    });

    test('a facing that starts the next phrase', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': ['(8) In a line of four, go up the hall'],
        'A2': ['(2) Face neighbor', '(6) Neighbor balance and swing'],
      });
      expect(figures.first.move, 'up_the_hall');
      expect(figures.first.params['ender'], isNot(hallEnderFace));
      expect(figures[1].isCustom, isTrue);
    });

    // A facing along the hall's own axis can mean the dancers turn around,
    // which `turnAlone` or `turnCouple` says, not that they turn to face
    // someone (agent's call; no ruling covers it). Mutation caught: dropping
    // the along-the-hall check, which files these under `face`.
    for (final line in [
      '(2) Face up',
      '(2) Face down the hall',
      '(2) Face the music',
      '(2) Everyone face away from the music',
      '(2) Face up (W2-M1-W1-M2)',
      '(2) Face up the hall,',
      '(2) Face back up',
      '(2) Face upward',
      '(2) Face toward the music',
      '(2) Face the top',
      '(2) Face down, toward partner',
      '(2) Face the other way',
    ]) {
      test('a facing along the hall: $line (agent\'s call)', () async {
        // Not corpus wording.
        final figures = await _import({
          'A1': [_down, line],
        });
        expect(figures.map((f) => f.move), ['down_the_hall', 'custom']);
        expect(figures.first.params['ender'], isNot(hallEnderFace));
        expect(_total(figures), 8);
      });
    }

    test('a facing after a figure other than a hall walk', () async {
      // Not corpus wording.
      final figures = await _import({
        'A1': ['(6) Neighbor balance', '(2) Face neighbor'],
      });
      expect(figures.last.isCustom, isTrue);
    });
  });

  // The fold never overwrites an ender the hall line states (agent's call).
  // Each line is a corpus line (the walk is dance 4564's, the facing dance
  // 10090's), but no corpus dance writes the second after the first.
  test('a facing after a walk whose own line states an ender', () async {
    final figures = await _import({
      'A1': [
        '(4) In a line of four, go up the hall; bend the line',
        '(2) Face neighbor',
      ],
    });
    expect(figures.map((f) => f.move), ['up_the_hall', 'custom']);
    expect(figures.first.params['ender'], 'bendTheLine');
    expect(figures.last.params['text'], 'Face neighbor');
    expect(_total(figures), 6);
  });

  group('a bend the line with a facing after it folds as bendTheLine', () {
    for (final (id, line, note) in const [
      ('10086', '(2) Bend the line; face up', 'face up'),
      ('982', '(2) Bend the line; face N3', 'face N3'),
    ]) {
      test('dance $id: $line', () async {
        final figures = await _import({
          'B1': [_up, line],
        });
        expect(figures, hasLength(1));
        expect(figures.single.params['ender'], 'bendTheLine');
        expect(figures.single.note, '${_order[_up]}; $note');
        expect(figures.single.beats, 8);
      });
    }

    test('dance 8239: something other than a facing after the bend', () async {
      final figures = await _import({
        'B2': [
          '(4) In a line of four, go down the hall (M2-W1-M1-W2)',
          '(4) Bend the line; pass through across (PR); face up',
        ],
      });
      expect(figures.last.isCustom, isTrue);
      expect(_total(figures), 8);
    });

    test('a shape after the bend (agent\'s call)', () async {
      // Not corpus wording.
      final figures = await _import({
        'B1': [_up, '(2) Bend the line; form ring'],
      });
      expect(figures.last.isCustom, isTrue);
    });
  });

  // The maintainer, 25 December 2026: "Lines of four up or down the hall are the
  // standard down/up the hall. Lines of three stay custom."
  group("a line of four's walk ending with the bend or how it goes", () {
    for (final (id, line, move, ender, facing, note) in const [
      (
        '1421',
        '(4) In a line of four, go up the hall (backwards); bend the line',
        'up_the_hall',
        'bendTheLine',
        'backward',
        null,
      ),
      (
        '4564',
        '(4) In a line of four, go up the hall; bend the line',
        'up_the_hall',
        'bendTheLine',
        null,
        null,
      ),
      (
        '16274',
        '(4) In a line of four, go up the hall (M1-W1-M2-W2) [with N2]; bend '
            'the line',
        'up_the_hall',
        'bendTheLine',
        null,
        'first role1, first role2, second role1, second role2; with N2',
      ),
      (
        '3258',
        '(4) In a line of four, go down the hall (backwards); bend the line',
        'down_the_hall',
        'bendTheLine',
        'backward',
        null,
      ),
      (
        '3540',
        '(6) [Ones] In a line of four, go up the hall (backwards) to new '
            'neighbors',
        'up_the_hall',
        'none',
        'backward',
        'to new neighbors',
      ),
      (
        '3543',
        '(16) [Top two couples only] In a line of four, go down the hall to '
            'bottom',
        'down_the_hall',
        'none',
        null,
        'Top two couples only; to bottom',
      ),
      (
        '3673',
        '(4) In a line of four, go down the hall (M1-W1-M2-W2), in '
            'shoulder/waist position with partner',
        'down_the_hall',
        'none',
        null,
        'first role1, first role2, second role1, second role2; in '
            'shoulder/waist position with partner',
      ),
    ]) {
      test('dance $id: $line', () async {
        final figures = await _import({
          'B1': [line],
        });
        expect(figures, hasLength(1));
        expect(figures.single.move, move);
        expect(figures.single.params['ender'], ender);
        expect(figures.single.params['facing'], facing);
        expect(figures.single.note, note);
      });
    }

    test('dance 7477: a bend on the next line still ends the walk', () async {
      final figures = await _import({
        'A2': [
          '(6) In a line of four, go up the hall (W2-M1-W1-M2), hopping',
          '(2) Bend the line',
        ],
      });
      expect(figures, hasLength(1));
      expect(figures.single.params['ender'], 'bendTheLine');
      expect(figures.single.note, '${_order[_up]}; hopping');
      expect(figures.single.beats, 8);
    });

    for (final (id, line) in const [
      ('1431', '(6) In a line of three, go down the hall (W2-M1-W1)'),
      // What the ends and centers do is another step.
      (
        '11965',
        '(4) In a line of four, go up the hall (backwards); ends cast up, '
            'centers walk forward',
      ),
    ]) {
      test('dance $id stays text: $line', () async {
        final figures = await _import({
          'A2': [line],
        });
        expect(figures.single.isCustom, isTrue);
      });
    }
  });

  // The maintainer, 27 December 2026, on the order in a line of four: "This
  // detail should not be lost", then that it is kept in words every dialect shows
  // as its own.
  group('the order the dancers stand in is the note, in role words', () {
    for (final (id, line, note) in const [
      (
        '1',
        '(6) In a line of four, go down the hall (M1-W2-M2-W1)',
        'first role1, second role2, second role1, first role2',
      ),
      // Beside another bracket, first as written.
      (
        '1004',
        '(4) In a line of four, go down the hall (W2-M1-W1-M2) [with N2]',
        'second role2, first role1, first role2, second role1; with N2',
      ),
      (
        '10802',
        '(4) [Ones and threes] In a line of four, go down the hall '
            '(W3-M1-W1-M3)',
        'third role2, first role1, first role2, third role1; Ones and threes',
      ),
    ]) {
      test('dance $id: $line', () async {
        final figures = await _import({
          'A1': [line],
        });
        expect(figures.single.move, 'down_the_hall');
        expect(figures.single.note, note);
      });
    }

    test('shown as each dialect names the roles', () async {
      final note = (await _import({
        'A1': [_up],
      })).single.note!;
      final renderer = FigureRenderer(contraTaxonomy);
      for (final (dialect, shown) in [
        (
          Dialect.larksRobins,
          'second robin, first lark, first robin, second lark',
        ),
        (
          Dialect.leadsFollows,
          'second follow, first lead, first follow, second lead',
        ),
      ]) {
        expect(renderer.renderFreeText(note, dialect), shown);
      }
    });

    test('whatever the number of dancers', () {
      // Not corpus wording: every line there with another number stays text.
      for (final (line, note) in const [
        (
          'Ones go up the hall (M1-W1); bend the line',
          'first role1, first role2',
        ),
        (
          'In a line of four, go down the hall (M1-W1-M4-W4), hopping',
          'first role1, first role2, fourth role1, fourth role2; hopping',
        ),
      ]) {
        expect(parseFreeTextFigureEntry(line).single.note, note, reason: line);
      }
    });

    for (final (how, brackets) in [
      ('repeats', '(M1-W1-M2-W2) (backwards) ' * 6),
      ('nests', '${'(M1' * 18}(M1-W1)${'-W1)' * 18}'),
      ('alternates', '${'(back(M1' * 8}(M1-W1)${'-W1)wards)' * 8}'),
    ]) {
      test('a line that $how its brackets is read once', () async {
        // Not corpus wording. With a reader for each kind, taking one bracket off at
        // a time, each of these lines takes longer than the deadline. Read once, it
        // takes well under a second.
        final done = ReceivePort();
        final reader = await Isolate.spawn(_readHostileLine, (
          'In a line of four, modified zork $brackets',
          done.sendPort,
        ));
        addTearDown(() {
          reader.kill(priority: Isolate.immediate);
          done.close();
        });
        expect(await done.first.timeout(const Duration(seconds: 25)), 'custom');
      });
    }

    test('a line that stays text keeps its own words', () async {
      for (final line in const [
        // Dance 1431.
        'In a line of three, go up the hall (W1-M1-W2)',
        // Dance 10818.
        'In a line of six, go down the hall (M3-W3-M1-W1-M2-W2)',
      ]) {
        final figures = await _import({
          'A1': ['(6) $line'],
        });
        expect(figures.single.isCustom, isTrue, reason: line);
        expect(figures.single.params['text'], line);
      }
    });

    test('typed too, and by Re-check', () {
      const line = 'In a line of four, go up the hall (W2-M1-W1-M2)';
      final typed = parseFreeTextFigureEntry(line).single;
      expect(typed.note, _order[_up]);
      final read = reparseImportGapFigures([
        customFigure(line, beats: 6, origin: CustomOrigin.importGap),
      ], taxonomy: contraTaxonomy).figures.single;
      expect(read.move, 'up_the_hall');
      expect(read.note, _order[_up]);
    });
  });

  // The walk has a field for it, as `up the hall backward` fills when typed.
  group("a walk's `(backwards)` is its facing, not a note", () {
    for (final (id, line, params, note) in const [
      (
        '1013',
        '(4) In a line of four, go up the hall (backwards)',
        {'ender': 'none', 'facing': 'backward'},
        null,
      ),
      (
        '13901',
        '(4) In a line of four, go down the hall (W1-M1-W2-M2) (backwards); '
            'turn alone',
        {'ender': 'turnAlone', 'facing': 'backward'},
        'first role2, first role1, second role2, second role1',
      ),
      (
        '13900',
        '(4) In a line of four, go up the hall (M2-W2-M1-W1) (backwards) '
            '[with N2]',
        {'ender': 'none', 'facing': 'backward'},
        'second role1, second role2, first role1, first role2; with N2',
      ),
      (
        '17271',
        '(4) Go down outside (backwards)',
        {'moving': 'outsides', 'ender': 'none', 'facing': 'backward'},
        null,
      ),
      // Only some of them go backwards, which the field can't say.
      (
        '11584',
        '(6) Partner lead up (ones backwards, twos forwards)',
        {'who': 'partners', 'moving': 'center', 'ender': 'none'},
        'ones backwards, twos forwards',
      ),
    ]) {
      test('dance $id: $line', () async {
        final figures = await _import({
          'A1': [line],
        });
        expect(figures, hasLength(1));
        expect({...figures.single.params}..remove('beats'), params);
        expect(figures.single.note, note);
      });
    }

    test('on a promenade it is still the note', () async {
      final figures = await _import({
        'A1': [
          '(4) Neighbor promenade clockwise around the major set (backwards)',
        ],
      });
      expect(figures.single.move, 'promenade');
      expect(figures.single.params.containsKey('facing'), isFalse);
      expect(figures.single.note, contains('backwards'));
    });

    test('dance 1013, typed', () {
      final typed = parseFreeTextFigureEntry(
        'In a line of four, go up the hall (backwards)',
      ).single;
      expect(typed.move, 'up_the_hall');
      expect(typed.params['facing'], 'backward');
      expect(typed.note, isNull);
    });
  });
}

void _readHostileLine((String, SendPort) message) =>
    message.$2.send(parseFreeTextFigureEntry(message.$1).single.move);
