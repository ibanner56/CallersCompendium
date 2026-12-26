import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// Caller's Box wordings whose move, dancers and values the contra taxonomy
/// already holds, which the maintainer marked "Parser fix" on the 2026-12-10
/// custom-figure survey (rows 11, 13, 27, 29, 37, 40, 44, 50, 52 and 56).
/// Each line is corpus wording unless it says otherwise; the corpus writes
/// `Men` and `Women`, which the scrubber reads as `role1s` and `role2s`.

/// The figures of one line read on its own through the Caller's Box front end
/// (a `;` line is split as the importer splits it).
List<Figure> _parse(String line) =>
    parseFigureLines(line, beats: 8, frontEnd: tcbFigureFrontEnd);

Figure _one(String line) {
  final figures = _parse(line);
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

/// The figures of [lines], one phrase, read through the whole Caller's Box
/// importer, so its cross-line passes run.
Future<List<Figure>> _import(List<String> lines) async {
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

Future<Figure> _importOne(String line) async {
  final figures = await _import(['(4) $line']);
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

void main() {
  group('row 11: a role or couple balancing the long wave in the centre', () {
    for (final (line, who, hand) in const [
      ('Ones balance long wave in center (1R)', 'ones', 'right'),
      ('Ones balance long wave in center (1L)', 'ones', 'left'),
      ('Twos balance long wave in center (2R)', 'twos', 'right'),
      ('Twos balance long wave in center (2L)', 'twos', 'left'),
      ('Women balance long wave in center (WL)', 'role2s', 'left'),
      ('Women balance long wave in center (WR)', 'role2s', 'right'),
      ('Men balance long wave in center (ML)', 'role1s', 'left'),
    ]) {
      test('"$line" is a balance with its hand', () async {
        final f = await _importOne(line);
        expect(f.move, 'balance');
        expect(f.params['who'], who);
        expect(f.params['hand'], hand);
        expect(f.note, 'long wave in center');
      });
    }

    test('a hand code with no dancer is the subject\'s hand', () async {
      // Not corpus wording: the code may leave the dancer out.
      final f = await _importOne('Women balance long wave in center (R)');
      expect(f.move, 'balance');
      expect(f.params['who'], 'role2s');
      expect(f.params['hand'], 'right');
    });

    test('a role with no code reads as it did before', () async {
      final f = await _importOne('Men balance long wave in center');
      expect(f.move, 'balance');
      expect(f.params['who'], 'role1s');
      expect(f.params.containsKey('hand'), isFalse);
      expect(f.note, 'long wave in center');
    });

    test('a code naming other dancers than the subject stays custom', () async {
      // Not corpus wording: the twos' hand cannot be the ones' balance.
      expect(
        (await _importOne('Ones balance long wave in center (2R)')).isCustom,
        isTrue,
      );
      expect(
        (await _importOne('Men balance long wave in center (WR)')).isCustom,
        isTrue,
      );
    });

    for (final line in const [
      // A numbered neighbour on the code: not one of 1, 2, M or W.
      'Women balance long wave in center (N1WL)',
      'Men balance long wave in center (N1MR)',
      // Forward and back: not a hand.
      'Women balance long wave in center (F;B)',
    ]) {
      test('"$line" stays custom', () async {
        expect((await _importOne(line)).isCustom, isTrue);
      });
    }

    // Two hands: no `hand` holds them, so the code is kept after the note, as
    // on a wave of two (maintainer, 2026-12-10).
    for (final (line, who, note) in const [
      (
        'Women balance long wave in center (R;L)',
        'role2s',
        'long wave in center; (R;L)',
      ),
      (
        'Men balance long wave in center (L;R)',
        'role1s',
        'long wave in center; (L;R)',
      ),
    ]) {
      test('"$line" is a balance with its hands in the note', () async {
        final f = await _importOne(line);
        expect(f.move, 'balance');
        expect(f.params['who'], who);
        expect(f.params.containsKey('hand'), isFalse);
        expect(f.note, note);
      });
    }
  });

  group('row 56: a role or couple balancing a wave of two', () {
    // The maintainer: "the specified dancers balance, with hand set if
    // specified".
    for (final (line, who, hand, note) in const [
      ('Women balance wave of two', 'role2s', null, 'wave of two'),
      ('Men balance wave of two', 'role1s', null, 'wave of two'),
      ('Ones balance wave of two (1R)', 'ones', 'right', 'wave of two'),
      ('Women balance wave of two (WR)', 'role2s', 'right', 'wave of two'),
      ('Women balance wave of two (WL)', 'role2s', 'left', 'wave of two'),
      ('Men balance wave of two (L;R)', 'role1s', null, 'wave of two; (L;R)'),
      ('Women balance wave of two (R;L)', 'role2s', null, 'wave of two; (R;L)'),
    ]) {
      test('"$line" is a balance', () async {
        final f = await _importOne(line);
        expect(f.move, 'balance');
        expect(f.params['who'], who);
        expect(f.params['hand'], hand);
        expect(f.note, note);
      });
    }

    test('a code naming other dancers than the subject stays custom', () async {
      // Not corpus wording.
      expect(
        (await _importOne('Men balance wave of two (WR)')).isCustom,
        isTrue,
      );
    });

    test('a wave of two with no subject is the pair its code names', () async {
      // Since #3023 `Balance wave of two (PR)` is partners' balance, right
      // hand (the maintainer, 2026-12-13); it was custom text before.
      final f = await _importOne('Balance wave of two (PR)');
      expect(f.move, 'balance');
      expect(f.params['who'], 'partners');
      expect(f.params['hand'], 'right');
    });
  });

  group('row 13: one role\'s slide is that role\'s Rory O\'More', () {
    // The maintainer's ruling, 2026-12-10: a one-role slide reads as that
    // role's Rory O'More.
    for (final (line, who, slide, note) in const [
      ('Women slide right (past W)', 'role2s', 'right', 'past W'),
      ('Men slide right (past M)', 'role1s', 'right', 'past M'),
      ('Women slide left (past W)', 'role2s', 'left', 'past W'),
      ('Ones slide right (past P)', 'ones', 'right', 'past P'),
      ('Twos slide left (past P)', 'twos', 'left', 'past P'),
    ]) {
      test('"$line" on its own is a Rory O\'More', () async {
        final f = await _importOne(line);
        expect(f.move, 'rory_o_more');
        expect(f.params['who'], who);
        expect(f.params['slide'], slide);
        // Stated, because the move's own default is a balance.
        expect(f.params['balance'], isFalse);
        expect(f.beats, 4);
        expect(f.note, note);
      });
    }

    test('what the dancers face or form after the slide is its note', () async {
      // Dance 150: the men's slide is into the diamond the next line
      // balances.
      final figures = await _import([
        '(4) Men balance long wave in center',
        '(4) Men slide right (past M); face next; form diamond',
        '(4) Balance diamond [with N3, partner]',
      ]);
      expect(figures, hasLength(3));
      final slide = figures[1];
      expect(slide.move, 'rory_o_more');
      expect(slide.params['who'], 'role1s');
      expect(slide.params['slide'], 'right');
      expect(slide.params['balance'], isFalse);
      expect(slide.beats, 4);
      expect(slide.note, 'past M; face next; form diamond');
    });

    test('after a balance wave, the balanced fold still wins', () async {
      final figures = await _import([
        '(4) Balance wave of four (NL,WR)',
        '(4) Women slide right (past W)',
      ]);
      expect(figures, hasLength(1));
      final f = figures.single;
      expect(f.move, 'rory_o_more');
      expect(f.params['balance'], isTrue);
      expect(f.params['who'], 'role2s');
      expect(f.params['slide'], 'right');
      expect(f.beats, 8);
      expect(f.note, 'past W');
    });

    test('a slide past another role stays custom', () async {
      // Not corpus wording: the bracket names a dancer the slide does not.
      expect((await _importOne('Women slide right (past M)')).isCustom, isTrue);
      expect((await _importOne('Ones slide right (past N)')).isCustom, isTrue);
    });
  });

  group('row 27: a shoulder round by all four or by contra corners', () {
    for (final (line, who, shoulder, travel) in const [
      ('All four right shoulder round 1', 'everyone', 'right', 1.0),
      ('All four left shoulder round 1 & 1/4', 'everyone', 'left', 1.25),
      ('All four right shoulder round 1 & 1/4', 'everyone', 'right', 1.25),
      (
        'First contra corner right shoulder round 1',
        'firstCorners',
        'right',
        1.0,
      ),
      (
        'Second contra corner left shoulder round 1',
        'secondCorners',
        'left',
        1.0,
      ),
    ]) {
      test('"$line" is a shoulder round by $who', () {
        final f = _one(line);
        expect(f.move, 'shoulder_round');
        expect(f.params['who'], who);
        expect(f.params['shoulder'], shoulder);
        expect(f.params['travel'], travel);
        expect(f.assumedSubject, isFalse);
      });
    }

    for (final (line, note) in const [
      ('Ones right shoulder round 1; woman one face out', 'role2 one face out'),
      ('Twos right shoulder round 1; woman two face out', 'role2 two face out'),
    ]) {
      test('"$line" keeps the facing as the note', () {
        final f = _one(line);
        expect(f.move, 'shoulder_round');
        expect(f.note, note);
      });
    }

    test('a facing after any other move is its note too', () {
      // Not corpus wording. This stayed custom until the maintainer's ruling
      // on the survey's T5 lines (2026-12-12): a clause that only says which
      // way dancers face is a note on the figure before it, whatever it is.
      final f = _one('Partner allemande right 1; woman one face out');
      expect(f.move, 'allemande');
      expect(f.note, 'role2 one face out');
    });

    test('a facing after a line that does not read stays custom', () {
      // Not corpus wording.
      expect(
        _one('Ones wobbly right shoulder round; woman one face out').isCustom,
        isTrue,
      );
    });

    test('a shoulder round that names its own dancer stays custom', () {
      // Not corpus wording. The line's own `partner` would be overwritten by
      // the group's dancers and lost.
      expect(
        _one('First contra corner left shoulder round partner').isCustom,
        isTrue,
      );
      expect(
        _one('All four right shoulder round partner 1 & 1/2').isCustom,
        isTrue,
      );
    });

    test('"All four" before another move stays custom', () {
      // Not corpus wording.
      expect(_one('All four allemande right 1').isCustom, isTrue);
    });

    test('a line that says more after the shoulder round stays custom', () {
      expect(
        _one(
          'All four right shoulder round 1 (men behind neighbor); women drop '
          'out at home',
        ).isCustom,
        isTrue,
      );
    });
  });

  group('row 29: a chain with a trailer', () {
    test('a shift after a comma is kept as the note', () {
      final f = _one('Women chain to partner, shifting right to N2');
      expect(f.move, 'chain');
      expect(f.params['who'], 'role2s');
      expect(f.params['hand'], 'right');
      expect(f.note, 'to partner; shifting right to N2');
    });

    test('a shift to someone after another move stays custom', () {
      // Not corpus wording. A swing's `shifting right` alone is its note.
      expect(_one('Partner swing, shifting right to N2').isCustom, isTrue);
    });

    for (final line in const [
      // chain.who holds only the roles, so `ones` cannot be the chain's who.
      'Ones do a right-hand Women chain to neighbor',
      'Eight chain through 4:',
      'Right-hand people do a right-hand Women chain to partner',
    ]) {
      test('"$line" stays custom', () {
        expect(_one(line).isCustom, isTrue);
      });
    }
  });

  group('row 37: twirl to swap is turn as couples', () {
    // The maintainer: "turn as couples".
    for (final (line, who, note) in const [
      (
        'Partner twirl to swap (ML,WR) (arky star through)',
        'partners',
        'ML,WR; arky star through',
      ),
      (
        'Ones twirl to swap (ML,WR) (arky star through)',
        'ones',
        'ML,WR; arky star through',
      ),
      (
        'Neighbor twirl to swap (ML,WR) (arky star through)',
        'neighbors',
        'ML,WR; arky star through',
      ),
      ('Neighbor twirl to swap', 'neighbors', null),
      ('Partner twirl to swap', 'partners', null),
      ('Threes twirl to swap', 'threes', null),
      ('Twos twirl to swap', 'twos', null),
      ('N2 neighbor twirl to swap', 'nextNeighbors', null),
    ]) {
      test('"$line" is turn as couples by $who', () {
        final f = _one(line);
        expect(f.move, 'turn_as_couples');
        expect(f.params['who'], who);
        expect(f.note, note);
      });
    }

    test('"Partner modified twirl to swap" keeps "modified" as a note', () {
      // The maintainer's ruling 2 for T6 batch D.
      final f = _one('Partner modified twirl to swap');
      expect(f.move, 'turn_as_couples');
      expect(f.params['who'], 'partners');
      expect(f.note, 'modified');
    });
  });

  group('row 40: give and take with a numbered neighbour', () {
    // The maintainer: "we have numbered neighbors in the whom parameter for
    // this reason".
    for (final (line, who, whom) in const [
      ('Men give-and-take neighbor N2', 'role1s', 'nextNeighbors'),
      ('Women give-and-take neighbor N2', 'role2s', 'nextNeighbors'),
      ('Men give-and-take neighbor N3', 'role1s', 'thirdNeighbors'),
      ('Women give-and-take neighbor N3', 'role2s', 'thirdNeighbors'),
      ('Men give-and-take neighbor N1', 'role1s', 'neighbors'),
    ]) {
      test('"$line" gives and takes $whom', () {
        final f = _one(line);
        expect(f.move, 'give_and_take');
        expect(f.params['who'], who);
        expect(f.params['whom'], whom);
        expect(f.note, isNull);
      });
    }

    test('a code of another relationship stays custom', () {
      // Not corpus wording: a neighbour is not a numbered partner. The
      // shared grammar refuses `P2 neighbor`, so this guards that reading.
      expect(_one('Men give-and-take neighbor P2').isCustom, isTrue);
    });

    for (final line in const [
      'Someone give-and-take partner to progressed place',
      'Women give-and-take other neighbor',
    ]) {
      test('"$line" stays custom', () {
        expect(_one(line).isCustom, isTrue);
      });
    }
  });

  test(
    '"Women modified give-and-take neighbor" keeps "modified" as a note',
    () {
      // The maintainer's ruling 2 for T6 batch D.
      final f = _one('Women modified give-and-take neighbor');
      expect(f.move, 'give_and_take');
      expect(f.params['who'], 'role2s');
      expect(f.params['whom'], 'neighbors');
      expect(f.note, 'modified');
    },
  );

  group('row 44: arky is a note', () {
    // The maintainer: "arky turns into a note \"robin on the left, lark on the
    // right\" on the parsed figure". Stored in canonical role words, as every
    // note is, so each dialect shows its own.
    const arky = 'role2 on the left, role1 on the right';

    // `right_left_through` has no `who`, so the line's `with neighbor` is
    // kept in the note: the line was lossless custom text before it read.
    for (final (line, withWhom) in const [
      ('Arky right and left through with neighbor', 'with neighbor'),
      ('Arky right and left through with partner', 'with partner'),
    ]) {
      test('"$line" keeps "$withWhom"', () {
        final f = _one(line);
        expect(f.move, 'right_left_through');
        expect(f.note, '$arky; $withWhom');
      });
    }

    test('an arky right and left through keeps its other note', () {
      final f = _one('Arky right and left through with neighbor N2');
      expect(f.move, 'right_left_through');
      expect(f.note, '$arky; with N2');
    });

    for (final (line, move, who) in const [
      ('Neighbor arky promenade across', 'promenade', 'neighbors'),
      ('Partner arky courtesy turn', 'courtesy_turn', 'partners'),
      ('Partner arky California twirl', 'california_twirl', 'partners'),
    ]) {
      test('"$line" is $move by $who', () {
        final f = _one(line);
        expect(f.move, move);
        expect(f.params['who'], who);
        expect(f.note, arky);
      });
    }

    test('a line whose rest does not read stays custom', () {
      expect(_one('Partner arky courtesy turn without hands').isCustom, isTrue);
      expect(
        _one(
          'Arky right and left through with neighbor; ones shift down, twos '
          'move up',
        ).isCustom,
        isTrue,
      );
    });
  });

  group('row 50: a starburst with its arc', () {
    for (final (line, direction, travel, note) in const [
      (
        'Starburst counterclockwise 1 (arc past N1)',
        'counterclockwise',
        1,
        'arc past N1',
      ),
      (
        'Starburst clockwise 2 (arc past N1;N2)',
        'clockwise',
        2,
        'arc past N1;N2',
      ),
      (
        'Starburst clockwise 1 (arc past partner)',
        'clockwise',
        1,
        'arc past partner',
      ),
    ]) {
      test('"$line" is a starburst', () {
        final f = _one(line);
        expect(f.move, 'starburst');
        expect(f.params['direction'], direction);
        expect(f.params['travel'], travel);
        expect(f.note, note);
        // Who leads whom is not stated, so the defaults are marked assumed.
        expect(f.params.containsKey('who'), isFalse);
        expect(f.assumedSubject, isTrue);
      });
    }

    for (final line in const [
      // A starburst counts couples passed; half of one is no count.
      'Starburst counterclockwise 1/2 (arc past N1)',
      'Modified starburst clockwise 1 (arc past N1) (arc is a v-shape, and '
          'you always face the same direction)',
    ]) {
      test('"$line" stays custom', () {
        expect(_one(line).isCustom, isTrue);
      });
    }

    test('a trailing [with shadow] is kept as a second note', () {
      // Corpus wording; the maintainer, 2026-12-10: read the bracket as a note.
      final f = _one(
        'Starburst counterclockwise 2 (arc past N1;N2) [with shadow]',
      );
      expect(f.move, 'starburst');
      expect(f.params['direction'], 'counterclockwise');
      expect(f.params['travel'], 2);
      expect(f.note, 'arc past N1;N2; with shadow');
    });

    for (final line in const [
      // Not corpus wording: a bracket naming no dancer, and one with text
      // after it.
      'Starburst clockwise 1 (arc past N1) [with phantom]',
      'Starburst clockwise 1 (arc past N1) [with shadow] twice',
    ]) {
      test('"$line" stays custom', () {
        expect(_one(line).isCustom, isTrue);
      });
    }

    test('a later clause reads on its own, as after any figure', () {
      final figures = _parse(
        'Starburst clockwise 2 (arc past N1;N2); form long wave',
      );
      expect(figures.map((f) => f.move), ['starburst', 'form_long_waves']);
      expect(figures.first.note, 'arc past N1;N2');
    });
  });

  group('row 52: a pass whose dancer has a token', () {
    test('"Partner P2" is the next partners', () {
      final figures = _parse(
        'Partner P2 pass right (men into middle, women out); turn alone',
      );
      expect(figures.map((f) => f.move), ['pass_by', 'turn_alone']);
      expect(figures.first.params['who'], 'nextPartners');
      expect(figures.first.params['shoulder'], 'right');
      expect(figures.first.note, 'role1s into middle, role2s out');
    });

    for (final line in const [
      // Negative partners and an unknown neighbour have no token.
      'P-1 partner pass left',
      'P-2 partner pass left',
      'P-3 partner pass right',
      'N? men pass left',
      // A side's or head's role has no token.
      'Side men pass through across (MR), trading places',
      'Head men pass through along (MR)',
      // The centres pass their first corners: two dancer sets for one who.
      'Center four pass through across (C1R)',
      'New centers pass through across',
    ]) {
      test('"$line" stays custom', () {
        expect(_one(line).isCustom, isTrue);
      });
    }
  });
}
