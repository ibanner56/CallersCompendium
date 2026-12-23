import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

Formation becket(List<String> rows) =>
    parseRolesNotation(rows, type: FormationType.becketCw);

Formation applyOk(Operation op, Formation input) {
  final result = op.apply(input);
  expect(result, isA<Ok<Formation, OpError>>(), reason: '$op failed: $result');
  return (result as Ok<Formation, OpError>).value;
}

void main() {
  group('RightLeftThrough', () {
    test('matches the taxonomy worked example', () {
      final after = applyOk(
        const RightLeftThrough(),
        parseRolesNotation(const [
          'L2-B . . . R2-B',
          'R1-A . . . L1-A',
        ], type: FormationType.dupleImproper),
      );
      expect(after.toRolesNotation(), ['L1-A . . . R1-A', 'R2-B . . . L2-B']);
    });

    test('reproduces The Judge op 3 across all three hands four', () {
      // trace.after_2_swing_neighbor -> trace.after_3_right_left_through
      final after = applyOk(
        const RightLeftThrough(),
        becket(const [
          'L2-B . . . R2-B',
          'R1-A . . . L1-A',
          'L2-D . . . R2-D',
          'R1-C . . . L1-C',
          'L2-F . . . R2-F',
          'R1-E . . . L1-E',
        ]),
      );
      expect(after.toRolesNotation(), [
        'L1-A . . . R1-A',
        'R2-B . . . L2-B',
        'L1-C . . . R1-C',
        'R2-D . . . L2-D',
        'L1-E . . . R1-E',
        'R2-F . . . L2-F',
      ]);
    });

    test('applying it twice returns the set to where it started', () {
      final start = becket(const ['L2-B . . . R2-B', 'R1-A . . . L1-A']);
      const op = RightLeftThrough();
      expect(applyOk(op, applyOk(op, start)).toMatrix(), start.toMatrix());
    });

    test('dancers finish facing into the set', () {
      final after = applyOk(
        const RightLeftThrough(),
        becket(const ['L2-B . . . R2-B', 'R1-A . . . L1-A']),
      );
      expect(
        after.stateOf(after.dancerAt(const Position(0, 0))!).facing,
        Facing.acrossEast,
      );
      expect(
        after.stateOf(after.dancerAt(const Position(0, 4))!).facing,
        Facing.acrossWest,
      );
    });

    test('dir:along is deferred, not approximated', () {
      final result = const RightLeftThrough(
        dir: 'along',
      ).apply(becket(const ['L2-B . . . R2-B', 'R1-A . . . L1-A']));
      expect(
        (result as Err<Formation, OpError>).error.kind,
        ErrorKind.unsupportedParam,
      );
    });
  });

  group('Chain', () {
    // trace.after_3_right_left_through, the input The Judge's chain sees.
    Formation judgeOp4Input() => becket(const [
      'L1-A . . . R1-A',
      'R2-B . . . L2-B',
      'L1-C . . . R1-C',
      'R2-D . . . L2-D',
      'L1-E . . . R1-E',
      'R2-F . . . L2-F',
    ]);

    test('reproduces The Judge op 4 (robins, left_diagonal) exactly', () {
      final after = applyOk(
        const Chain(who: WhoSet.role2s, dir: ChainDirection.leftDiagonal),
        judgeOp4Input(),
      );
      expect(after.toRolesNotation(), [
        'L1-A . . . R2-D',
        'R2-B . . . L2-B',
        'L1-C . . . R2-F',
        'R1-A . . . L2-D',
        'L1-E . . . R1-E',
        'R1-C . . . L2-F',
      ]);
    });

    test('after an across chain, a diagonal chain pairs by where dancers '
        'stand', () {
      // The Glass Goddess (Caller's Box #15677): a ladies chain across, then
      // on the right diagonal to the shadow. The across chain has put the
      // #1 robins on the west line, so pairing by couple number would chain
      // on the other diagonal (user-ruled 2026-11-23).
      final after = applyOk(
        const Chain(who: WhoSet.role2s, dir: ChainDirection.rightDiagonal),
        becket(const [
          'L2-B . . . R2-B',
          'R1-A . . . L1-A',
          'L2-D . . . R2-D',
          'R1-C . . . L1-C',
          'L2-F . . . R2-F',
          'R1-E . . . L1-E',
        ]),
      );
      expect(after.toRolesNotation(), [
        'L2-B . . . R2-B',
        'R2-D . . . L1-A',
        'L2-D . . . R1-A',
        'R2-F . . . L1-C',
        'L2-F . . . R1-C',
        'R1-E . . . L1-E',
      ]);
    });

    test('across pairs by line when the numbers name no pair', () {
      // After a diagonal chain both robins of a hands four can carry one
      // number; facing each other across the set they still chain.
      final after = applyOk(
        const Chain(who: WhoSet.role2s),
        becket(const ['L2-B . . . R1-A', 'R1-C . . . L2-D']),
      );
      expect(after.toRolesNotation(), ['L2-B . . . R1-C', 'R1-A . . . L2-D']);
    });

    test('a diagonal with two chaining dancers on one line is refused', () {
      final result = const Chain(
        who: WhoSet.role2s,
        dir: ChainDirection.leftDiagonal,
      ).apply(becket(const ['R2-B . . . L1-A', 'R1-A . . . L2-B']));
      expect(
        (result as Err<Formation, OpError>).error.kind,
        ErrorKind.unresolvableDancerSet,
      );
    });

    test('the top grouping\'s #2 has nothing above, so it stays put', () {
      final before = judgeOp4Input();
      final after = applyOk(
        const Chain(who: WhoSet.role2s, dir: ChainDirection.leftDiagonal),
        before,
      );
      const seat = Position(1, 0);
      expect(after.dancerAt(seat), before.dancerAt(seat));
    });

    test('no dancer is swapped twice', () {
      final before = judgeOp4Input();
      final after = applyOk(
        const Chain(who: WhoSet.role2s, dir: ChainDirection.leftDiagonal),
        before,
      );
      // Exactly four dancers move: two initiator #2s and their two receivers.
      final moved = before.dancers.keys
          .where(
            (id) => after.stateOf(id).position != before.stateOf(id).position,
          )
          .toList();
      expect(moved.length, 4);
    });

    test('across trades the two chaining dancers within each hands four', () {
      final after = applyOk(const Chain(who: WhoSet.role2s), judgeOp4Input());
      expect(after.toRolesNotation(), [
        'L1-A . . . R2-B',
        'R1-A . . . L2-B',
        'L1-C . . . R2-D',
        'R1-C . . . L2-D',
        'L1-E . . . R2-F',
        'R1-E . . . L2-F',
      ]);
    });

    test('chaining the other role moves the other set of dancers', () {
      final after = applyOk(const Chain(who: WhoSet.role1s), judgeOp4Input());
      // The larks trade, pulling by right, so each ends on the right of the
      // robin who courtesy turns them (Hudson's Summer Time Reel note): on
      // the east line, facing west, right is up the set.
      expect(after.toRolesNotation()[0], 'R2-B . . . L1-A');
    });

    test('the courtesy turn puts the pair who pulled by on the side of '
        'their pull-by hand', () {
      // Hudson's Summer Time Reel note: in a right-hand chain the pair who
      // pull by right end on the right of whoever turns them; in a left-hand
      // chain on the left. Both face into the set.
      final right = applyOk(const Chain(who: WhoSet.role2s), judgeOp4Input());
      expect(right.toRolesNotation().take(2), [
        'L1-A . . . R2-B',
        'R1-A . . . L2-B',
      ]);
      final left = applyOk(
        const Chain(who: WhoSet.role2s, hand: Hand.left),
        judgeOp4Input(),
      );
      expect(left.toRolesNotation().take(2), [
        'R1-A . . . L2-B',
        'L1-A . . . R2-B',
      ]);
      for (final id in left.dancersInRow(0).followedBy(left.dancersInRow(1))) {
        final state = left.stateOf(id);
        expect(
          state.facing,
          state.position.col == 0 ? Facing.acrossEast : Facing.acrossWest,
          reason: '$id',
        );
      }
    });

    test('a diagonal contributes one extra hands four', () {
      expect(
        const Chain(
          who: WhoSet.role2s,
          dir: ChainDirection.leftDiagonal,
        ).hands4Contribution,
        1,
      );
      expect(const Chain(who: WhoSet.role2s).hands4Contribution, 0);
    });

    test('dir:along and non-role who are reported as unsupported', () {
      final along = const Chain(
        who: WhoSet.role2s,
        dir: ChainDirection.along,
      ).apply(judgeOp4Input());
      expect(
        (along as Err<Formation, OpError>).error.kind,
        ErrorKind.unsupportedParam,
      );
      final badWho = const Chain(who: WhoSet.partners).apply(judgeOp4Input());
      expect(
        (badWho as Err<Formation, OpError>).error.kind,
        ErrorKind.unsupportedParam,
      );
    });
  });

  group('Chain across waiting-out ends', () {
    // The case the taxonomy singles out: a waiting couple participates as its
    // own single-couple grouping.
    Formation setWithEndsOut() => markWaitingOut(
      startingFormation(FormationType.dupleImproper, handsFour: 3),
      rows: [0, 5],
    );

    test('waiting rows become single-couple groupings', () {
      final groupings = groupingsDownTheSet(setWithEndsOut());
      expect(groupings.map((g) => g.rows), [
        [0],
        [1, 2],
        [3, 4],
        [5],
      ]);
      expect(groupings.map((g) => g.isWaiting), [true, false, false, true]);
    });

    // In this set the top waiting robin stands on the west line and the
    // bottom one on the east line. A waiting couple takes part from either
    // line (user-ruled 2026-11-23), so both diagonals reach it.
    DancerId waitingRobin(Formation set, int row) =>
        set.dancersInRow(row).firstWhere((id) => id.role == Role.robin);

    test('a waiting couple at the top takes part on a right_diagonal', () {
      final before = setWithEndsOut();
      final robin = waitingRobin(before, 0);
      expect(before.stateOf(robin).position.col, 0);
      final after = applyOk(
        const Chain(who: WhoSet.role2s, dir: ChainDirection.rightDiagonal),
        before,
      );
      expect(
        after.stateOf(robin).position,
        isNot(before.stateOf(robin).position),
        reason: 'the waiting couple must take part as its own grouping',
      );
    });

    test('a waiting couple at the bottom takes part on a right_diagonal', () {
      final before = setWithEndsOut();
      final robin = waitingRobin(before, 5);
      expect(before.stateOf(robin).position.col, kColumnCount - 1);
      final after = applyOk(
        const Chain(who: WhoSet.role2s, dir: ChainDirection.rightDiagonal),
        before,
      );
      expect(
        after.stateOf(robin).position,
        isNot(before.stateOf(robin).position),
      );
    });

    test('a waiting couple takes part from either line '
        '(user-ruled 2026-11-23)', () {
      // The ruling on Ragtime Annie (Caller's Box #10098): on a left diagonal
      // the robin of the couple waiting out at the top still swaps with the
      // west-line robin below it, though she stands on the west line herself.
      final before = setWithEndsOut();
      final top = waitingRobin(before, 0);
      final bottom = waitingRobin(before, 5);
      expect(before.stateOf(top).position.col, 0);
      expect(before.stateOf(bottom).position.col, kColumnCount - 1);
      final westBelowTop = before
          .dancersInRow(2)
          .firstWhere((id) => id.role == Role.robin);
      final eastAboveBottom = before
          .dancersInRow(3)
          .firstWhere((id) => id.role == Role.robin);
      expect(before.stateOf(westBelowTop).position.col, 0);
      expect(before.stateOf(eastAboveBottom).position.col, kColumnCount - 1);
      final after = applyOk(
        const Chain(who: WhoSet.role2s, dir: ChainDirection.leftDiagonal),
        before,
      );
      expect(
        after.stateOf(top).position,
        before.stateOf(westBelowTop).position,
      );
      expect(
        after.stateOf(westBelowTop).position,
        before.stateOf(top).position,
      );
      expect(
        after.stateOf(bottom).position,
        before.stateOf(eastAboveBottom).position,
      );
      expect(
        after.stateOf(eastAboveBottom).position,
        before.stateOf(bottom).position,
      );
      // Three trades in all: both ends and the two hands four between them.
      final moved = before.dancers.keys
          .where(
            (id) => after.stateOf(id).position != before.stateOf(id).position,
          )
          .toList();
      expect(moved.length, 6);
    });

    // docs/taxonomy.md, the `chain` entry: the dancer who chains to a couple
    // waiting out is waiting out afterwards (user-ruled 2026-12-22). That the
    // dancer she trades with is not, and that no number moves, is the
    // agent's reading of the ruling, built as the mark staying with the
    // place.
    // The robins who trade on each diagonal, by where they stand in
    // `setWithEndsOut`: the top waiting robin is on the west line and the
    // bottom one on the east line.
    for (final (dir, inFromTop, inFromBottom) in const [
      (ChainDirection.leftDiagonal, 2, 3),
      (ChainDirection.rightDiagonal, 1, 4),
    ]) {
      test('on a ${dir.name} chain the dancer who chains to a waiting couple '
          'is waiting out, and the one she trades with is not', () {
        final before = setWithEndsOut();
        final top = waitingRobin(before, 0);
        final bottom = waitingRobin(before, 5);
        final toTop = waitingRobin(before, inFromTop);
        final toBottom = waitingRobin(before, inFromBottom);
        final after = applyOk(Chain(who: WhoSet.role2s, dir: dir), before);

        // The trades are the ones the test reads the marks of.
        expect(after.stateOf(toTop).position.row, 0);
        expect(after.stateOf(toBottom).position.row, 5);
        expect(after.stateOf(top).position.row, isNot(0));
        expect(after.stateOf(bottom).position.row, isNot(5));

        expect(after.stateOf(toTop).waitingOut, isTrue, reason: '$toTop');
        expect(after.stateOf(toBottom).waitingOut, isTrue, reason: '$toBottom');
        expect(after.stateOf(top).waitingOut, isFalse, reason: '$top');
        expect(after.stateOf(bottom).waitingOut, isFalse, reason: '$bottom');
        // So the end rows still wait out and the hands fours stand where
        // they stood.
        expect(waitingOutRows(after), [0, 5]);
        expect(groupingsDownTheSet(after).map((g) => g.rows), [
          [0],
          [1, 2],
          [3, 4],
          [5],
        ]);
        // Nobody else's mark moves.
        for (final id in before.dancers.keys) {
          if ({top, bottom, toTop, toBottom}.contains(id)) continue;
          expect(
            after.stateOf(id).waitingOut,
            before.stateOf(id).waitingOut,
            reason: '$id',
          );
        }
      });

      test('a ${dir.name} chain with a waiting couple changes nobody\'s '
          'number', () {
        // The same ruling: being the one now waiting out "might not mean
        // that their number changes". It can only show where the robins
        // who trade are of different numbers and the one waiting carries
        // her end's number, so each diagonal is danced in the numbering
        // that gives it that: the right diagonal in `setWithEndsOut`, and
        // the left in the same set numbered as a progression leaves it, with
        // the #1 couple at the top of each hands four.
        final plain = setWithEndsOut();
        final before = dir == ChainDirection.rightDiagonal
            ? plain
            : plain.withUpdates({
                for (final MapEntry(key: id, value: state)
                    in plain.dancers.entries)
                  if (!state.waitingOut)
                    id: state.copyWith(number: state.number.flipped),
              });
        final type = before.type;
        for (final (row, inFrom, endNumber) in [
          (0, inFromTop, type.topEndNumber),
          (5, inFromBottom, type.bottomEndNumber),
        ]) {
          final out = waitingRobin(before, row);
          final chainsIn = waitingRobin(before, inFrom);
          expect(before.stateOf(out).number, endNumber, reason: 'row $row');
          expect(
            before.stateOf(chainsIn).number,
            isNot(endNumber),
            reason: 'row $row must trade robins of different numbers',
          );
        }
        final after = applyOk(Chain(who: WhoSet.role2s, dir: dir), before);
        expect(after.stateOf(waitingRobin(before, inFromTop)).position.row, 0);
        expect(
          after.stateOf(waitingRobin(before, inFromBottom)).position.row,
          5,
        );
        for (final id in before.dancers.keys) {
          expect(
            after.stateOf(id).number,
            before.stateOf(id).number,
            reason: '$id',
          );
        }
      });
    }

    // The rule is not the robins' alone, nor the right hand's: the code
    // reads neither, and this is what says so.
    for (final dir in const [
      ChainDirection.leftDiagonal,
      ChainDirection.rightDiagonal,
    ]) {
      test('larks chaining by the left hand on a ${dir.name}: the lark who '
          'chains to a waiting couple is waiting out, and the one he trades '
          'with is not', () {
        final before = setWithEndsOut();
        final after = applyOk(
          Chain(who: WhoSet.role1s, hand: Hand.left, dir: dir),
          before,
        );
        DancerId lark(Formation set, int row) =>
            set.dancersInRow(row).singleWhere((id) => id.role == Role.lark);
        for (final row in const [0, 5]) {
          final out = lark(before, row);
          final chainedOut = lark(after, row);
          expect(chainedOut, isNot(out), reason: 'row $row must trade');
          expect(
            after.stateOf(chainedOut).waitingOut,
            isTrue,
            reason: 'row $row',
          );
          expect(after.stateOf(out).waitingOut, isFalse, reason: 'row $row');
        }
        expect(waitingOutRows(after), [0, 5]);
        for (final id in before.dancers.keys) {
          expect(
            after.stateOf(id).number,
            before.stateOf(id).number,
            reason: '$id',
          );
        }
      });
    }

    // docs/fundamentals.md §10.3.2: the couples that have served are read
    // off the marks when the figure that runs the change-over begins. A
    // flagged diagonal chain that trades at both ends leaves no whole couple
    // at an end, so it is held, and the figure that finishes it finds the
    // marks as the chain left them (not ruled: what reading the marks gives).
    for (final dir in const [
      ChainDirection.leftDiagonal,
      ChainDirection.rightDiagonal,
    ]) {
      test('a flagged ${dir.name} chain to waiting couples is held, and the '
          'couples then read as waiting are those of the dancers who stayed '
          'and of the dancers who chained in', () {
        final before = setWithEndsOut();
        final fold = FigureFold();
        final after =
            (fold.step(
                      OperationInvocation(
                        Chain(who: WhoSet.role2s, dir: dir),
                        progression: true,
                      ),
                      before,
                      index: 0,
                    )
                    as Ok<Formation, OpError>)
                .value;
        expect(fold.unfinished, [0]);
        expect(waitingOutRows(after), [0, 5]);
        final atTheEnds = {
          for (final row in const [0, 5])
            for (final id in after.dancersInRow(row)) id.coupleIndex,
        };
        expect(atTheEnds, hasLength(4));
        expect(waitingCouples(before), hasLength(2));
        expect(waitingCouples(after), atTheEnds);
      });
    }

    test('in a Becket set, on a left diagonal, the robin who chains to an '
        'end pair waits out there and keeps her own number, which is not the '
        'number of the robin she trades with', () {
      // The shape The Second Ring has (Caller's Box #10722): an end row of a
      // Becket set holds one dancer of each line, so on the left diagonal
      // the robin waiting there and the robin who chains to her are of
      // different numbers, at both ends. A trade that carried the number
      // with the mark would show here; in the improper set above the left
      // diagonal trades two robins of one number.
      final before = markWaitingOut(
        startingFormation(FormationType.becketCcw, handsFour: 3),
        rows: [0, 5],
      );
      final after = applyOk(
        const Chain(who: WhoSet.role2s, dir: ChainDirection.leftDiagonal),
        before,
      );
      for (final row in const [0, 5]) {
        final out = waitingRobin(before, row);
        final chainedOut = after
            .dancersInRow(row)
            .where((id) => id.role == Role.robin)
            .single;
        expect(chainedOut, isNot(out), reason: 'row $row must trade');
        expect(
          before.stateOf(chainedOut).number,
          isNot(before.stateOf(out).number),
          reason: 'row $row must trade robins of different numbers',
        );
        expect(
          after.stateOf(chainedOut).waitingOut,
          isTrue,
          reason: 'row $row',
        );
        expect(after.stateOf(out).waitingOut, isFalse, reason: 'row $row');
      }
      expect(waitingOutRows(after), [0, 5]);
      for (final id in before.dancers.keys) {
        expect(
          after.stateOf(id).number,
          before.stateOf(id).number,
          reason: '$id',
        );
      }
    });

    test('across, a mark still goes with its dancer', () {
      // The ruling is about the diagonal. Nobody trades with a waiting
      // couple across, so an across trade meets a mark only on a dancer
      // standing in a hands four, and it is left on her (agent's call: the
      // smallest change the ruling asks for).
      final ends = setWithEndsOut();
      final marked = waitingRobin(ends, 1);
      final before = ends.withUpdates({
        marked: ends.stateOf(marked).copyWith(waitingOut: true),
      });
      final after = applyOk(
        const Chain(who: WhoSet.role2s, dir: ChainDirection.across),
        before,
      );
      expect(
        after.stateOf(marked).position,
        isNot(before.stateOf(marked).position),
        reason: 'the marked robin must be one who trades',
      );
      for (final id in before.dancers.keys) {
        expect(
          after.stateOf(id).waitingOut,
          before.stateOf(id).waitingOut,
          reason: '$id',
        );
      }
    });
  });

  test('a diagonal chain whose turners stand in each other\'s way falls '
      'back to the hands-four placement rather than throwing', () {
    // From a fresh-eyes review: the middle hands four is the other way up,
    // so turning in place would land R-D on L-C and R-C on L-D.
    final result =
        const Chain(
          who: WhoSet.role2s,
          dir: ChainDirection.rightDiagonal,
        ).apply(
          becket(const [
            'R1-A . . . L2-B',
            'L1-A . . . R2-B',
            'L1-C . . . R2-D',
            'R1-C . . . L2-D',
            'R1-E . . . L2-F',
            'L1-E . . . R2-F',
          ]),
        );
    expect(result, isA<Ok<Formation, OpError>>(), reason: '$result');
  });

  group('a diagonal chain from beside a neighbour is to a shadow '
      '(user-ruled 2026-11-24)', () {
    DancerId id(String cell) => DancerId(
      cell.codeUnitAt(cell.length - 1) - 0x41,
      cell.startsWith('L') ? Role.lark : Role.robin,
    );

    test('each robin who chains remembers the lark she ends beside', () {
      // Sawdust Liquor (Caller's Box #10027) after the neighbour swing: every
      // robin stands beside a neighbour on her side line.
      final after = applyOk(
        const Chain(who: WhoSet.role2s, dir: ChainDirection.leftDiagonal),
        becket(const [
          'L1-A . . . R1-A',
          'R2-B . . . L2-B',
          'L1-C . . . R1-C',
          'R2-D . . . L2-D',
          'L1-E . . . R1-E',
          'R2-F . . . L2-F',
        ]),
      );
      expect(after.toRolesNotation(), [
        'L1-A . . . R2-D',
        'R2-B . . . L2-B',
        'L1-C . . . R2-F',
        'R1-A . . . L2-D',
        'L1-E . . . R1-E',
        'R1-C . . . L2-F',
      ]);
      final shadows = {
        for (final entry in after.dancers.entries)
          if (entry.value.shadow case final shadow?) '${entry.key}': '$shadow',
      };
      expect(shadows, {
        '${id('R2-D')}': '${id('L2-B')}',
        '${id('L2-B')}': '${id('R2-D')}',
        '${id('R1-A')}': '${id('L1-C')}',
        '${id('L1-C')}': '${id('R1-A')}',
        '${id('R2-F')}': '${id('L2-D')}',
        '${id('L2-D')}': '${id('R2-F')}',
        '${id('R1-C')}': '${id('L1-E')}',
        '${id('L1-E')}': '${id('R1-C')}',
      }, reason: 'the top robin, with nobody on her diagonal, stays put');
    });

    test('a robin who stood beside her partner remembers no shadow', () {
      final after = applyOk(
        const Chain(who: WhoSet.role2s, dir: ChainDirection.leftDiagonal),
        becket(const [
          'L1-A . . . R2-B',
          'R1-A . . . L2-B',
          'L1-C . . . R2-D',
          'R1-C . . . L2-D',
        ]),
      );
      expect(
        after.dancers.values.map((state) => state.shadow),
        everyElement(isNull),
      );
    });

    test('a dancer who already has a shadow keeps the first one', () {
      final start = becket(const [
        'L1-A . . . R1-A',
        'R2-B . . . L2-B',
        'L1-C . . . R1-C',
        'R2-D . . . L2-D',
      ]);
      final remembered = start.withUpdates({
        id('L2-B'): start.stateOf(id('L2-B')).copyWith(shadow: id('R1-C')),
      });
      final after = applyOk(
        const Chain(who: WhoSet.role2s, dir: ChainDirection.leftDiagonal),
        remembered,
      );
      expect(after.stateOf(id('L2-B')).shadow, id('R1-C'));
      expect(after.stateOf(id('R2-D')).shadow, id('L2-B'));
    });

    test('with couples waiting out, nobody remembers a partner or a waiting '
        'dancer', () {
      final start = markWaitingOut(
        startingFormation(FormationType.dupleImproper, handsFour: 3),
        rows: const [0, 5],
      );
      for (final chain in const [
        Chain(who: WhoSet.role2s, dir: ChainDirection.leftDiagonal),
        Chain(who: WhoSet.role2s, dir: ChainDirection.rightDiagonal),
        Chain(who: WhoSet.role1s, dir: ChainDirection.leftDiagonal),
        Chain(who: WhoSet.role1s, dir: ChainDirection.rightDiagonal),
      ]) {
        final after = applyOk(chain, start);
        for (final MapEntry(key: dancer, value: state)
            in after.dancers.entries) {
          final shadow = state.shadow;
          if (shadow == null) continue;
          expect(
            shadow.coupleIndex,
            isNot(dancer.coupleIndex),
            reason: '$chain: $dancer remembers a partner',
          );
          expect(
            start.stateOf(shadow).waitingOut,
            isFalse,
            reason: '$chain: $dancer remembers a waiting dancer',
          );
        }
      }
    });

    test('a chain across remembers nothing', () {
      final after = applyOk(
        const Chain(who: WhoSet.role2s),
        becket(const ['L1-A . . . R1-A', 'R2-B . . . L2-B']),
      );
      expect(
        after.dancers.values.map((state) => state.shadow),
        everyElement(isNull),
      );
    });

    test('a robin turned in place across a hands-four boundary remembers '
        'the lark who turned her', () {
      // From a fresh-eyes review of the Temporal Insanity change: each robin
      // who chains stands beside a neighbour with no shadow yet, and ends
      // beside her turner a row outside the hands four she chained in.
      final after = applyOk(
        const Chain(who: WhoSet.role2s, dir: ChainDirection.rightDiagonal),
        becket(const [
          'R2-A . . . L1-E',
          'L1-B . . . R1-B',
          'R1-C . . . L2-D',
          'L2-A . . . R2-D',
          'R1-E . . . L1-F',
          'L2-C . . . R2-F',
        ]),
      );
      expect(after.stateOf(id('R2-A')).position, const Position(1, 4));
      expect(after.stateOf(id('L2-D')).position, const Position(2, 4));
      expect(after.stateOf(id('R2-A')).shadow, id('L2-D'));
      expect(after.stateOf(id('L2-D')).shadow, id('R2-A'));
      expect(after.stateOf(id('R1-C')).shadow, id('L1-F'));
      expect(after.stateOf(id('L1-F')).shadow, id('R1-C'));
    });
  });
}
