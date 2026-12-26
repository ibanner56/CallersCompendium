import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// #2967: the ECD grammar reads hole-in-the-wall, loop and draw as figures the
/// ECD taxonomy already has. Every line here is our own.
void main() {
  final ecd = shippedTaxonomies.forForm(DanceForm.ecd);
  final contra = shippedTaxonomies.forForm(DanceForm.contra);

  Figure read(String line, {int beats = 8}) {
    final f = parseEcdFigureLine(line, beats: beats);
    expect(f, isNotNull, reason: line);
    return f!;
  }

  Map<String, Object?> one(Figure f) => {'move': f.move, ...f.params};

  void reads(
    String line,
    String move,
    Map<String, Object?> params, {
    String? note,
  }) {
    final f = read(line);
    expect(one(f), {'move': move, ...params, 'beats': 8}, reason: line);
    expect(f.note, note, reason: line);
  }

  void staysCustom(String line) =>
      expect(read(line).isCustom, isTrue, reason: line);

  group('hole-in-the-wall', () {
    /// [line] as contra's trade is shaped: a titled modifier of [core] and a
    /// turn alone.
    void readsTrade(String line, String move, Map<String, Object?> core) {
      final f = read(line);
      expect(f.move, modifierMove, reason: line);
      expect(f.containerTitle, 'Hole-in-the-wall trade', reason: line);
      expect(f.beats, 8, reason: line);
      expect(f.subFigures.map(one).toList(), [
        {'move': move, ...core},
        {'move': 'ecd_turn_alone'},
      ], reason: line);
    }

    const across = {'where': 'across', 'shoulder': 'right'};

    test('with no movement word it is a pass through across by the right', () {
      readsTrade('hole-in-the-wall', 'ecd_pass_through', across);
      readsTrade('Hole in the wall', 'ecd_pass_through', across);
      readsTrade('hole-in-the-wall trade', 'ecd_pass_through', across);
      readsTrade('hole-in-the-wall pass through', 'ecd_pass_through', across);
    });

    test('a line that says cross holds a cross', () {
      readsTrade('1st corners hole-in-the-wall cross', 'ecd_cross', {
        'who': ['firstCorners'],
        ...across,
      });
      readsTrade('cross hole-in-the-wall', 'ecd_cross', across);
    });

    test('`with` names who trade, as in contra', () {
      readsTrade('hole-in-the-wall trade with partner', 'ecd_pass_through', {
        'who': ['partners'],
        ...across,
      });
      readsTrade('1s hole-in-the-wall with partner', 'ecd_pass_through', {
        'who': ['ones'],
        ...across,
      });
      // Two pairs.
      staysCustom('1s hole-in-the-wall with neighbor');
    });

    test('a stated shoulder and destination are kept', () {
      readsTrade('hole-in-the-wall by the left shoulder', 'ecd_pass_through', {
        'where': 'across',
        'shoulder': 'left',
      });
      readsTrade('hole-in-the-wall cross by left', 'ecd_cross', {
        'where': 'across',
        'shoulder': 'left',
      });
      readsTrade('hole-in-the-wall to progressed places', 'ecd_pass_through', {
        ...across,
        'destination': 'progressedPlace',
      });
    });

    test('a later step takes the first step\'s dancers', () {
      final f = read('1s set and hole-in-the-wall');
      expect(f.move, sequenceMove);
      expect(f.subFigures.map((c) => c.move), ['ecd_set', modifierMove]);
      expect(f.subFigures.last.containerTitle, 'Hole-in-the-wall trade');
      expect(f.subFigures.last.subFigures.first.params['who'], ['ones']);
    });

    test('it is named in the dance\'s words', () {
      final f = read('1st corners hole-in-the-wall');
      expect(
        FigureRenderer(ecd).render(f, Dialect.canonical),
        'Hole-in-the-wall trade - first corners pass through right '
        'shoulders across, turning alone',
      );
    });

    test('what the trade cannot hold keeps the line', () {
      // ECD's pass through has no left or right diagonal.
      staysCustom('hole-in-the-wall on right diagonal');
      staysCustom('hole-in-the-wall up');
      staysCustom('modified hole-in-the-wall');
      staysCustom('hole-in-the-wall and zork');
      // Its turn alone faces the pair back in, so it holds no end facing,
      // and it is no core for a bend.
      staysCustom('hole-in-the-wall face up');
      staysCustom('hole-in-the-wall, bending the line');
      final faced = read('hole-in-the-wall and face up');
      expect(faced.subFigures.map((c) => c.move), [modifierMove, 'ecd_face']);
      expect(faced.subFigures.first.subFigures.first.params, {
        'where': 'across',
        'shoulder': 'right',
      });
    });
  });

  group('loop', () {
    test('a loop is a turn single to the side named', () {
      reads('role1s loop right', 'ecd_turn_single', {
        'who': ['role1s'],
        'shoulder': 'right',
      });
      reads('M loop left', 'ecd_turn_single', {
        'who': ['role1s'],
        'shoulder': 'left',
      });
      reads('W1 loop clockwise', 'ecd_turn_single', {
        'who': ['onesRole2'],
        'shoulder': 'right',
      });
      reads('loop counterclockwise', 'ecd_turn_single', {'shoulder': 'left'});
      reads('1st corners loops right', 'ecd_turn_single', {
        'who': ['firstCorners'],
        'shoulder': 'right',
      });
    });

    test('a dancer\'s place is the note, as contra\'s loop keeps it', () {
      reads("role1s loop right to neighbor's place", 'ecd_turn_single', {
        'who': ['role1s'],
        'shoulder': 'right',
      }, note: "to neighbor's place");
    });

    test('a loop is a step of a sequence or a side of a meanwhile', () {
      final sequence = read('1s loop right, 2s lead up');
      expect(sequence.subFigures.map((c) => c.move), [
        'ecd_turn_single',
        'ecd_lead',
      ]);
      final meanwhile = read('1st corners cross while 2nd corners loop right');
      expect(meanwhile.move, meanwhileMove);
      expect(meanwhile.subFigures.map((c) => c.move), [
        'ecd_cross',
        'ecd_turn_single',
      ]);
    });

    test('a bracketed loop stays its figure\'s note', () {
      final f = read('1s turn alone (loop right)');
      expect(f.move, 'ecd_turn_alone');
      expect(f.note, 'loop right');
    });

    test('anything else keeps the line', () {
      staysCustom('1s loop');
      staysCustom('1s loop to the right');
      staysCustom('half loop right');
      staysCustom('loop around partner');
      staysCustom('1s loop clockwise around partner');
      staysCustom('1s loop right around partner');
      staysCustom('zorks loop right');
      staysCustom('1s loop right to the top');
      staysCustom('1s loop right back to place');
    });

    // invalid-fixture: a 0-place ECD cast must stay invalid, which this asserts
    test('cast is not changed', () {
      reads('1s cast left', 'ecd_cast', {
        'who': ['ones'],
        'direction': 'left',
      });
      expect(
        ecd
            .validateFigure(
              Figure(move: 'ecd_cast', params: const {'places': 0}),
            )
            .any((i) => i.severity == ValidationSeverity.error),
        isTrue,
      );
    });
  });

  group('draw', () {
    test('a draw is a draw poussette by the drawers of the drawn', () {
      reads('1s draw 2s', 'ecd_poussette', {
        'who': ['ones'],
        'whom': 'twos',
        'style': 'draw',
      });
      reads('role2s draw partners halfway', 'ecd_poussette', {
        'who': ['role2s'],
        'whom': 'partners',
        'fraction': 'half',
        'style': 'draw',
      });
      reads('W draws M', 'ecd_poussette', {
        'who': ['role2s'],
        'whom': 'role1s',
        'style': 'draw',
      });
      reads('draw your partner to place', 'ecd_poussette', {
        'whom': 'partners',
        'style': 'draw',
        'destination': 'place',
      });
    });

    test('draw poussette reads as before', () {
      reads('draw poussette', 'ecd_poussette', {'style': 'draw'});
      reads('draw half poussette', 'ecd_poussette', {
        'style': 'draw',
        'fraction': 'half',
      });
      reads('poussette, 1s draw', 'ecd_poussette', {
        'who': ['ones'],
        'style': 'draw',
      });
      staysCustom('1s draw poussette');
    });

    test('a draw is a step after a comma too', () {
      // The step before it must not take its dancers as who pushes or draws.
      for (final line in [
        '1s cast, 2s draw 1s',
        '1s cross, 2s draw partners halfway',
      ]) {
        expect(read(line).subFigures.last.move, 'ecd_poussette', reason: line);
      }
    });

    test('what a poussette cannot hold keeps the line', () {
      staysCustom('1s draw');
      staysCustom('partners draw');
      staysCustom('M draw W back');
      staysCustom('1s draw 2s down');
      staysCustom('1s draw 2s with both hands');
      // Only a cast or a lead reads a bare `to the top` as where it ends.
      staysCustom('draw partner to the top');
    });
  });

  group('a figure named again is not danced again', () {
    /// [line] as the dance editor and a spreadsheet read it: one line of text.
    void keptEverywhere(String line) {
      staysCustom(line);
      final typed = parseFreeTextFigureEntry(line, taxonomy: ecd);
      expect(typed.map((f) => f.isCustom), [true], reason: 'typed $line');
      final imported = readEcdLineFigures(line);
      expect(imported.map((f) => f.isCustom), [true], reason: 'import $line');
    }

    test('a hole-in-the-wall beside its own movements', () {
      for (final line in [
        '1st corners cross, hole-in-the-wall',
        'partners pass through and hole-in-the-wall',
        '1s hole-in-the-wall and turn alone',
        'hole-in-the-wall, cross',
        'hole-in-the-wall and pass through',
        'hole-in-the-wall, cross by right shoulder and turn alone',
        'hole-in-the-wall. Turn alone.',
        'hole-in-the-wall. Cross by the right and turn alone.',
        '1s cross. Hole-in-the-wall.',
        'pass through. Hole-in-the-wall.',
        'pass through; hole-in-the-wall',
        'hole-in-the-wall; turn alone',
        '1s cross, 1s hole-in-the-wall',
      ]) {
        keptEverywhere(line);
      }
    });

    test('a draw beside the poussette it is', () {
      for (final line in [
        'half poussette, 1s draw 2s',
        'half poussette. draw 2s',
        'half poussette; 1s draw 2s',
        '1s draw 2s, half poussette',
        '1s draw 2s and poussette',
        '1s draw 2s. Poussette.',
      ]) {
        keptEverywhere(line);
      }
    });

    test('other dancers, or another poussette, are a second figure', () {
      expect(read('1s cross, 2s hole-in-the-wall').subFigures, hasLength(2));
      expect(read('1s draw 2s, 2s draw 1s').subFigures, hasLength(2));
      expect(read('1s draw 2s, push poussette').subFigures, hasLength(2));
      // As before: two plain poussettes are two.
      expect(read('poussette. Poussette.').subFigures, hasLength(2));
    });
  });

  group('a contra dance keeps its own reading of a loop', () {
    // Control: contra's grammar leaves the line, and ECD's reads it as a figure
    // contra has no counterpart for, so only the loop rule keeps it out.
    const line = '1s and 2s loop right';

    test('controls', () {
      expect(
        parseFreeTextFigureEntry(line, taxonomy: contra).single.isCustom,
        isTrue,
      );
      expect(read(line).move, 'ecd_turn_single');
      expect(
        shippedCounterparts.isShadowed('ecd_turn_single', DanceForm.contra),
        isFalse,
      );
    });

    test('typed entry and the importers borrow nothing', () {
      expect(
        parseFreeTextFigureEntry(
          line,
          taxonomy: contra,
          danceForm: DanceForm.contra,
        ).single.isCustom,
        isTrue,
      );
      expect(
        readTcbBorrowedFigures(line, beats: 8, danceForm: DanceForm.contra),
        isNull,
      );
      expect(
        readContraDbBorrowedFigures(
          line,
          beats: 8,
          progression: false,
          danceForm: DanceForm.contra,
        ),
        isNull,
      );
    });

    test('an aside naming a loop still borrows the figure before it', () {
      final f = parseFreeTextFigureEntry(
        'turn single (loop right)',
        taxonomy: contra,
        danceForm: DanceForm.contra,
      ).single;
      expect(f.move, 'ecd_turn_single');
    });
  });
}
