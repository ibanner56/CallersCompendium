import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

Formation di(List<String> rows) =>
    parseRolesNotation(rows, type: FormationType.dupleImproper);

Formation applyOk(Operation op, Formation input) {
  final result = op.apply(input);
  expect(result, isA<Ok<Formation, OpError>>(), reason: '$op failed: $result');
  return (result as Ok<Formation, OpError>).value;
}

OpError applyErr(Operation op, Formation input) {
  final result = op.apply(input);
  expect(result, isA<Err<Formation, OpError>>(), reason: '$op passed: $result');
  return (result as Err<Formation, OpError>).error;
}

/// The standard Duple Improper hands four a hey is called from.
///
/// The Robins (`role2s`, the default `pass1`) are diagonally opposite here, so
/// they are the pair standing one on each side of the set — the centres.
const _start = ['R1-A . . . L1-A', 'L2-B . . . R2-B'];

void main() {
  group('HeyForFour permutation', () {
    test('a half hey reverses the line: both pairs exchange', () {
      final after = applyOk(const HeyForFour(), di(_start));
      expect(after.toRolesNotation(), ['R2-B . . . L2-B', 'L1-A . . . R1-A']);
    });

    test('a full hey is the identity', () {
      final start = di(_start);
      final after = applyOk(const HeyForFour(length: HeyLength.full), start);
      expect(after.toMatrix(), start.toMatrix());
    });

    test('three passes stopping at a meetTarget cross each couple over', () {
      // Hudson ruled 2026-11-24 that "Hey 1/2 (WR;PL;MR); face N2" stops
      // before its last pass. The Robins cross in the centre, the partners
      // pass on the sides, and the Larks cross in the centre: each centre
      // ends in the place of the end on the far side, so every dancer has
      // crossed the set in their own row, facing their neighbour on the side.
      final after = applyOk(
        const HeyForFour(
          length: HeyLength.lessThanHalf,
          meetTarget: WhoSet.nextNeighbors,
        ),
        di(_start),
      );
      expect(after.toRolesNotation(), ['L1-A . . . R1-A', 'R2-B . . . L2-B']);
    });

    test('three passes run in every hands four of a longer set', () {
      final after = applyOk(
        const HeyForFour(
          length: HeyLength.lessThanHalf,
          meetTarget: WhoSet.nextNeighbors,
        ),
        parseRolesNotation(const [
          'R1-A . . . L1-A',
          'L2-B . . . R2-B',
          'R1-C . . . L1-C',
          'L2-D . . . R2-D',
        ], type: FormationType.dupleImproper),
      );
      expect(after.toRolesNotation(), [
        'L1-A . . . R1-A',
        'R2-B . . . L2-B',
        'L1-C . . . R1-C',
        'R2-D . . . L2-D',
      ]);
    });

    test('two half heys compose to a full hey', () {
      final start = di(_start);
      const half = HeyForFour();
      expect(applyOk(half, applyOk(half, start)).toMatrix(), start.toMatrix());
    });

    test('the rule is state-dependent, not a fixed same-role swap', () {
      // Same figure, a rank-mate pair named as the centres. The `ones` are
      // partners across a row here, so reversing the line exchanges columns
      // within each rank rather than across the diagonal. A hard-coded Duple
      // Improper permutation could not produce this.
      final after = applyOk(const HeyForFour(pass1: WhoSet.ones), di(_start));
      expect(after.toRolesNotation(), ['L1-A . . . R1-A', 'R2-B . . . L2-B']);
    });

    test('runs in every hands four of a longer set', () {
      final after = applyOk(
        const HeyForFour(),
        parseRolesNotation(const [
          'R1-A . . . L1-A',
          'L2-B . . . R2-B',
          'R1-C . . . L1-C',
          'L2-D . . . R2-D',
        ], type: FormationType.dupleImproper),
      );
      expect(after.toRolesNotation(), [
        'R2-B . . . L2-B',
        'L1-A . . . R1-A',
        'R2-D . . . L2-D',
        'L1-C . . . R1-C',
      ]);
    });

    test('dancers finish flexible, for the next figure to resolve', () {
      final after = applyOk(const HeyForFour(), di(_start));
      for (final state in after.dancers.values) {
        expect(state.facing, Facing.flexible);
      }
    });
  });

  group('HeyForFour ricochets', () {
    test('rico1 suppresses the centres, leaving the ends to exchange', () {
      final after = applyOk(const HeyForFour(rico1: true), di(_start));
      expect(after.toRolesNotation(), ['R1-A . . . L2-B', 'L1-A . . . R2-B']);
    });

    test('rico2 suppresses the ends, leaving the centres to exchange', () {
      final after = applyOk(const HeyForFour(rico2: true), di(_start));
      expect(after.toRolesNotation(), ['R2-B . . . L1-A', 'L2-B . . . R1-A']);
    });

    test('rico1 and rico2 together leave everybody at home', () {
      final start = di(_start);
      final after = applyOk(const HeyForFour(rico1: true, rico2: true), start);
      expect(after.toMatrix(), start.toMatrix());
    });

    test('which pair a ricochet suppresses follows pass1, not the role', () {
      // Naming the Larks as the centres moves the *first* centre meeting onto
      // them, so rico1 now suppresses the pair that rico2 suppressed above.
      final after = applyOk(
        const HeyForFour(pass1: WhoSet.role1s, rico1: true),
        di(_start),
      );
      expect(after.toRolesNotation(), ['R2-B . . . L1-A', 'L2-B . . . R1-A']);
    });

    test('a full hey with one suppressed meeting leaves that pair swapped', () {
      // Centres meet twice; suppressing one leaves an odd number of exchanges.
      final after = applyOk(
        const HeyForFour(length: HeyLength.full, rico1: true),
        di(_start),
      );
      expect(after.toRolesNotation(), ['R2-B . . . L1-A', 'L2-B . . . R1-A']);
    });

    test('a full hey with both of a pair suppressed is the identity', () {
      final start = di(_start);
      final after = applyOk(
        const HeyForFour(length: HeyLength.full, rico1: true, rico3: true),
        start,
      );
      expect(after.toMatrix(), start.toMatrix());
    });

    test('the end pair carry the same parity, on rico2 and rico4', () {
      final start = di(_start);
      expect(
        applyOk(
          const HeyForFour(length: HeyLength.full, rico2: true),
          start,
        ).toRolesNotation(),
        ['R1-A . . . L2-B', 'L1-A . . . R2-B'],
      );
      expect(
        applyOk(
          const HeyForFour(length: HeyLength.full, rico2: true, rico4: true),
          start,
        ).toMatrix(),
        start.toMatrix(),
      );
    });

    test('rico3 has no meeting to name below a full hey', () {
      final error = applyErr(const HeyForFour(rico3: true), di(_start));
      expect(error.kind, ErrorKind.unsupportedParam);
      expect(error.message, contains('rico3'));
    });

    test('rico4 has no meeting to name below a full hey', () {
      final error = applyErr(const HeyForFour(rico4: true), di(_start));
      expect(error.kind, ErrorKind.unsupportedParam);
      expect(error.message, contains('rico4'));
    });
  });

  group('HeyForFour refusals', () {
    test('the partial lengths are deferred, not approximated', () {
      for (final hey in [
        const HeyForFour(length: HeyLength.betweenHalfAndFull),
        const HeyForFour(
          length: HeyLength.betweenHalfAndFull,
          meetTarget: WhoSet.nextNeighbors,
        ),
        // Three passes are modelled only stopping at the next neighbours, not
        // as any other "hey until X meet".
        const HeyForFour(length: HeyLength.lessThanHalf),
        const HeyForFour(
          length: HeyLength.lessThanHalf,
          meetTarget: WhoSet.partners,
        ),
      ]) {
        final error = applyErr(hey, di(_start));
        expect(error.kind, ErrorKind.unsupportedParam, reason: '$hey');
        expect(error.message, contains(hey.length.key));
      }
    });

    test('three passes with a ricochet are refused', () {
      for (final hey in [
        const HeyForFour(
          length: HeyLength.lessThanHalf,
          meetTarget: WhoSet.nextNeighbors,
          rico1: true,
        ),
        const HeyForFour(
          length: HeyLength.lessThanHalf,
          meetTarget: WhoSet.nextNeighbors,
          rico2: true,
        ),
      ]) {
        final error = applyErr(hey, di(_start));
        expect(error.kind, ErrorKind.unsupportedParam, reason: '$hey');
        expect(error.message, contains('ricochet'));
      }
    });

    test('dir along is deferred', () {
      final error = applyErr(
        const HeyForFour(dir: Direction.along),
        di(_start),
      );
      expect(error.kind, ErrorKind.unsupportedParam);
    });

    group('on a diagonal (user-ruled 2026-12-05)', () {
      final becket = parseRolesNotation([
        'L2-B . . . R1-A',
        'R2-B . . . L1-A',
        'L2-D . . . R1-C',
        'R2-D . . . L1-C',
        'L2-F . . . R1-E',
        'R2-F . . . L1-E',
      ], type: FormationType.becketCw);

      test('a half hey lands as the diagonal right and left through', () {
        for (final dir in [Direction.leftDiagonal, Direction.rightDiagonal]) {
          final hey = HeyForFour(dir: dir);
          final trade = RightLeftThrough(dir: dir.key);
          expect(
            applyOk(hey, becket).toRolesNotation(),
            applyOk(trade, becket).toRolesNotation(),
            reason: dir.key,
          );
          expect(applyOk(hey, becket), isNot(becket), reason: dir.key);
          expect(hey.isItsOwnProgression, isTrue);
          expect(hey.progressionsSpent, trade.progressionsSpent);
          expect(hey.hands4Contribution, trade.hands4Contribution);
        }
      });

      test('a full hey leaves everyone where they stood', () {
        for (final dir in [Direction.leftDiagonal, Direction.rightDiagonal]) {
          final hey = HeyForFour(dir: dir, length: HeyLength.full);
          expect(applyOk(hey, becket), becket, reason: dir.key);
          expect(hey.isItsOwnProgression, isFalse);
        }
      });

      test('its pass list chooses nothing, and it leaves no short waves', () {
        // The trade and the no-op are danced whoever passes first, so the
        // pass list must not move the hey to another phase or reach, nor be
        // checked as an anchor, and the short-wave retry must not walk it as
        // an across hey (the review of 2026-12-05).
        for (final length in [HeyLength.half, HeyLength.full]) {
          final hey = HeyForFour(
            dir: Direction.rightDiagonal,
            length: length,
            pass1: WhoSet.shadows,
            pass2: WhoSet.neighbors,
          );
          expect(hey.dancerSets, isEmpty, reason: length.key);
          expect(hey.lint(becket), isEmpty, reason: length.key);
          expect(hey.shortWaveEnding(becket), isNull, reason: length.key);
        }
      });

      test('a ricochet or a part hey on a diagonal is deferred', () {
        for (final hey in [
          const HeyForFour(dir: Direction.leftDiagonal, rico1: true),
          const HeyForFour(
            dir: Direction.leftDiagonal,
            length: HeyLength.betweenHalfAndFull,
          ),
        ]) {
          final error = applyErr(hey, becket);
          expect(error.kind, ErrorKind.unsupportedParam, reason: '$hey');
        }
      });
    });

    test('a pass1 naming more than one pair is unresolvable', () {
      final error = applyErr(
        const HeyForFour(pass1: WhoSet.partners),
        di(_start),
      );
      expect(error.kind, ErrorKind.unresolvableDancerSet);
      expect(error.message, contains('2 pairs'));
    });

    test('centres standing in the same line have no centre to meet in', () {
      // Duple *proper*: both Robins are in the east column, so the pair named
      // cannot form the middle of an across-the-set line of four.
      final error = applyErr(
        const HeyForFour(),
        di(const ['L1-A . . . R1-A', 'L2-B . . . R2-B']),
      );
      expect(error.kind, ErrorKind.unresolvableDancerSet);
      expect(error.message, contains('same line'));
    });

    test('one same-side pair names only half a side pass', () {
      // Duple *proper* again, with a full hey. Both Robins stand east with nobody
      // named opposite them, so neither reading of the opening pass applies.
      final error = applyErr(
        const HeyForFour(length: HeyLength.full),
        di(const ['L1-A . . . R1-A', 'L2-B . . . R2-B']),
      );
      expect(error.kind, ErrorKind.unresolvableDancerSet);
      expect(error.message, contains('nobody named opposite'));
    });
  });

  group('HeyForFour pass2 anchor', () {
    test('a pass2 that names the derived side pass is silent', () {
      // The Robins meet in the centre and cross, so each comes out beside the
      // Lark who was standing on the far side -- and in Duple Improper the
      // dancer across the set is the partner. The second pass is a partner
      // pass, and naming it as one asserts nothing new.
      const op = HeyForFour(pass2: WhoSet.partners);
      expect(op.lint(di(_start)), isEmpty);
    });

    test('naming the ends pair instead of the side pass warns', () {
      // `role1s` is the pair standing at the ends, which is what this anchor
      // used to be read as. It is not who dances the second pass: the passes
      // alternate centre and side, and the side pass crosses the line rather
      // than joining the two ends to each other.
      const op = HeyForFour(pass2: WhoSet.role1s);
      final start = di(_start);
      final warnings = op.lint(start).toList();
      expect(warnings, hasLength(1));
      expect(warnings.single.kind, WarningKind.anchorMismatch);
      // The anchor corroborates; it never selects. The permutation is
      // unchanged by the contradiction.
      expect(applyOk(op, start).toRolesNotation(), [
        'R2-B . . . L2-B',
        'L1-A . . . R1-A',
      ]);
    });

    test(
      'a ricochet on the first meeting keeps the side pass on its own side',
      () {
        // The Robins meet and ricochet back to the side they came from, so each
        // passes the Lark standing on their own side: in Duple Improper, the
        // neighbour ("Ricochet hey (W ricochet;NL;…)"). Naming it is silent and
        // naming the partner, whom they never meet on this pass, warns.
        const neighbours = HeyForFour(pass2: WhoSet.neighbors, rico1: true);
        expect(neighbours.lint(di(_start)), isEmpty);
        const partners = HeyForFour(pass2: WhoSet.partners, rico1: true);
        expect(
          partners.lint(di(_start)).single.kind,
          WarningKind.anchorMismatch,
        );
      },
    );

    test('an absent pass2 asserts nothing', () {
      expect(const HeyForFour().lint(di(_start)), isEmpty);
    });

    test('a pass2 on a formation the hey refuses does not also warn', () {
      const op = HeyForFour(pass2: WhoSet.partners);
      expect(
        op.lint(di(const ['L1-A . . . R1-A', 'L2-B . . . R2-B'])),
        isEmpty,
      );
    });
  });

  group('HeyForFour metadata', () {
    test('may carry the progression flag', () {
      expect(const HeyForFour().progressionEligible, isTrue);
    });

    test('stays inside its own hands four', () {
      expect(const HeyForFour().hands4Contribution, 0);
    });

    test('names pass1 as its dancer set', () {
      expect(const HeyForFour().dancerSets, [WhoSet.role2s]);
    });

    test('describes itself', () {
      expect(const HeyForFour().toString(), 'hey(role2s first, half, across)');
    });

    test('HeyLength round-trips its wire keys', () {
      for (final length in HeyLength.values) {
        expect(HeyLength.fromKey(length.key), length);
      }
      expect(HeyLength.fromKey('sideways'), isNull);
    });
  });

  group('HeyForFour opening on the side', () {
    // The Carousel (Caller's Box 10324) reaches its hey through a Robins'
    // allemande left 1½, which swaps a diagonal and leaves each couple standing
    // together on one side of the set. Its record calls the hey
    // `pass1: partners, pass2: role1s` — and here the partners are exactly the
    // two same-side pairs, while the Larks are the pair standing across. The
    // record and the floor agree, which is what identifies the opening pass as
    // a side pass rather than a centre one.
    const carousel = ['R2-B . . . L1-A', 'L2-B . . . R1-A'];

    test('partners stand along the sides here, and the Larks across', () {
      final start = di(carousel);
      // Guards the premise the rest of this group rests on: if this state ever
      // stops being side-on, the tests below would pass for the wrong reason.
      int col(int couple, Role role) =>
          start.stateOf(DancerId(couple, role)).position.col;
      expect(
        col(0, Role.robin),
        col(0, Role.lark),
        reason: 'the A partners share a side',
      );
      expect(
        col(1, Role.robin),
        col(1, Role.lark),
        reason: 'the B partners share a side',
      );
      expect(
        col(0, Role.lark),
        isNot(col(1, Role.lark)),
        reason: 'the Larks stand across the set',
      );
    });

    test('three passes opening on the side trade only the centres', () {
      // Walking the line `a b c d` with the side passes first: `b a d c`, then
      // `a, d` (the pass2 pair) cross in the centre for `b d a c`, then the
      // sides again for `d b c a`. The centres have exchanged and the ends
      // are back where they started.
      final after = applyOk(
        const HeyForFour(
          pass1: WhoSet.partners,
          pass2: WhoSet.role1s,
          length: HeyLength.lessThanHalf,
          meetTarget: WhoSet.nextNeighbors,
        ),
        di(carousel),
      );
      expect(after.toRolesNotation(), ['R2-B . . . L2-B', 'L1-A . . . R1-A']);
    });

    test('a full hey opening on the side is still the identity', () {
      final start = di(carousel);
      const hey = HeyForFour(
        pass1: WhoSet.partners,
        pass2: WhoSet.role1s,
        length: HeyLength.full,
      );
      expect(applyOk(hey, start).toMatrix(), start.toMatrix());
    });

    test('pass2 selects the centres, so naming the wrong pair is refused', () {
      const hey = HeyForFour(
        pass1: WhoSet.partners,
        pass2: WhoSet.partners,
        length: HeyLength.full,
      );
      final error = applyErr(hey, di(carousel));
      expect(error.kind, ErrorKind.unresolvableDancerSet);
      expect(error.message, contains('across the set'));
    });

    test('without pass2 there is nothing to name the centre pass', () {
      const hey = HeyForFour(pass1: WhoSet.partners, length: HeyLength.full);
      final error = applyErr(hey, di(carousel));
      expect(error.kind, ErrorKind.unresolvableDancerSet);
      expect(error.message, contains('pass2 is needed'));
    });

    test('a side-opening hey raises no anchorMismatch on its own pass2', () {
      const hey = HeyForFour(
        pass1: WhoSet.partners,
        pass2: WhoSet.role1s,
        length: HeyLength.full,
      );
      expect(hey.lint(di(carousel)), isEmpty);
    });

    test('a half hey opening on the side exchanges each pair', () {
      // The Larks meet first in the middle (pass2), so they exchange, and so
      // do the Robins: each couple ends on the other side of the set.
      const hey = HeyForFour(pass1: WhoSet.partners, pass2: WhoSet.role1s);
      expect(applyOk(hey, di(carousel)).toRolesNotation(), [
        'R1-A . . . L2-B',
        'L1-A . . . R2-B',
      ]);
    });

    test(
      'a side-opening half hey with a ricochet keeps that pair in place',
      () {
        // rico1 names the pass2 pair's one centre meeting (the Larks); rico2
        // the other pair's (the Robins). Each suppressed meeting leaves that
        // pair where it stood while the other pair still exchanges.
        expect(
          applyOk(
            const HeyForFour(
              pass1: WhoSet.partners,
              pass2: WhoSet.role1s,
              rico1: true,
            ),
            di(carousel),
          ).toRolesNotation(),
          ['R1-A . . . L1-A', 'L2-B . . . R2-B'],
        );
        expect(
          applyOk(
            const HeyForFour(
              pass1: WhoSet.partners,
              pass2: WhoSet.role1s,
              rico2: true,
            ),
            di(carousel),
          ).toRolesNotation(),
          ['R2-B . . . L2-B', 'L1-A . . . R1-A'],
        );
      },
    );

    test('rico1 suppresses the meeting of whichever pair meets first', () {
      // User ruling: rico1..rico4 always name centre passes. Opening on the
      // side moves the first centre meeting from pass 1 to pass 2, but it does
      // not renumber the meetings -- so rico1 still names the first one, which
      // here belongs to the pass2 pair (the Larks) rather than the pass1 pair.
      const hey = HeyForFour(
        pass1: WhoSet.partners,
        pass2: WhoSet.role1s,
        length: HeyLength.full,
        rico1: true,
      );
      expect(applyOk(hey, di(carousel)).toRolesNotation(), [
        'R2-B . . . L2-B',
        'L1-A . . . R1-A',
      ]);
    });

    test(
      'rico2 suppresses the other pair instead, and they are not the same',
      () {
        const hey = HeyForFour(
          pass1: WhoSet.partners,
          pass2: WhoSet.role1s,
          length: HeyLength.full,
          rico2: true,
        );
        expect(applyOk(hey, di(carousel)).toRolesNotation(), [
          'R1-A . . . L1-A',
          'L2-B . . . R2-B',
        ]);
      },
    );

    test('rico1 and rico3 cancel, because an exchange is an involution', () {
      // Both of the Larks' meetings suppressed is an even count, same as none.
      const hey = HeyForFour(
        pass1: WhoSet.partners,
        pass2: WhoSet.role1s,
        length: HeyLength.full,
        rico1: true,
        rico3: true,
      );
      final start = di(carousel);
      expect(applyOk(hey, start).toMatrix(), start.toMatrix());
    });

    test('a centre-opening hey is untouched by any of this', () {
      final start = di(_start);
      final after = applyOk(const HeyForFour(), start);
      expect(after.toRolesNotation(), ['R2-B . . . L2-B', 'L1-A . . . R1-A']);
    });
  });
}
