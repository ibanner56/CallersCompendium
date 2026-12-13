import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// A Becket weave can send the end couples out (`docs/fundamentals.md`
/// §8.5.14), from Hudson's positions for Sleepy Sam's Late Night Jam
/// (Caller's Box #18026, 2026-12-05).
final _sleepySam = {
  'ID': '18026',
  'Name': "Sleepy Sam's Late Night Jam",
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Becket',
  'FormationDetail': '',
  'Progression': 'Single',
  'phrases': [
    {
      'name': 'A1',
      'figures': [
        '(4) Slice left; women give-and-take neighbor',
        '(12) Neighbor swing',
      ],
    },
    {
      'name': 'A2',
      'figures': [
        '(6) Neighbor promenade across',
        '(2) Shift right',
        '(8) Right and left through with neighbor',
      ],
    },
    {
      'name': 'B1',
      'figures': [
        '(8) Circle right 3/4 [with shadow]',
        '(8) Weave the line with neighbor (R;L to partner)',
      ],
    },
    {
      'name': 'B2',
      'figures': ['(6) Neighbor poussette clockwise 1/2', '(10) Partner swing'],
    },
  ],
};

Formation _weave(Formation start) =>
    (const ZigZag().perform(start) as Ok<Formation, OpError>).value;

void main() {
  final becket = startingFormation(FormationType.becketCw, handsFour: 2);

  test('a plain Becket weave marks nobody out', () {
    expect(waitingOutRows(_weave(becket)), isEmpty);
  });

  test('as the last resort it marks the end rows out, like a slide', () {
    final woven = withWeavesSendingOut(() => _weave(becket));
    expect(waitingOutRows(woven), [0, woven.lastRow]);
    // Brought back in from the shifted phase.
    expect(waitingOutRows(withWeavesSendingOut(() => _weave(woven))), isEmpty);
  });

  test('a couple alone at an end turns back in and normalizes', () {
    // Couples A and B across from each other in the top two rows, so the
    // weave leaves B alone in the top row.
    DancerState at(DancerId id, int col) => becket
        .stateOf(id)
        .copyWith(
          position: Position(id.coupleIndex == 0 ? 0 : 1, col),
          facing: col == 0 ? Facing.acrossEast : Facing.acrossWest,
        );
    const la = DancerId(0, Role.lark), ra = DancerId(0, Role.robin);
    const lb = DancerId(1, Role.lark), rb = DancerId(1, Role.robin);
    final across = becket.withUpdates({
      la: at(la, 0),
      ra: at(ra, kColumnCount - 1),
      rb: at(rb, 0),
      lb: at(lb, kColumnCount - 1),
    });
    final woven = withWeavesSendingOut(() => _weave(across));
    expect(woven.dancersInRow(0).toSet(), {lb, rb});
    for (final id in [lb, rb]) {
      expect(woven.stateOf(id).waitingOut, isTrue, reason: '$id');
      expect(woven.stateOf(id).facing, Facing.down, reason: '$id');
    }
    // Plain, the weave leaves them facing across.
    expect(_weave(across).stateOf(lb).facing, Facing.acrossWest);
  });

  test('couples it sends out stay out at the next change-over', () async {
    // Sleepy Sam folded through its weave, with the poussette after it
    // flagged: B and G, sent out by the weave mid-round, are re-marked where
    // they stand (§10.3.2), as a slide's would be. The weave is found by its
    // kind, not its index, which moves when an import reads an earlier line
    // as fewer figures (its slice and give and take became one modifier).
    final payload = jsonEncode(_sleepySam);
    final adapter = core.CallersBoxAdapter();
    final records = await adapter.discover(
      core.ImportRequest(payload: payload),
    );
    final draft = adapter.parse(await adapter.fetch(records.single));
    final dance =
        (parseDance(bridgeCoreDance(danceAsDanced(draft)).record)
                as Ok<Dance, DanceParseError>)
            .value;
    final weave = dance.figures.indexWhere((f) => f.operation is ZigZag);
    expect(weave, greaterThan(0));
    expect(dance.figures[weave + 1].operation, isA<Poussette>());
    withWeavesSendingOut(() {
      final fold = FigureFold();
      var state = dance.instantiate();
      for (var i = 0; i <= weave + 1; i++) {
        final figure = i == weave + 1
            ? OperationInvocation(dance.figures[i].operation, progression: true)
            : OperationInvocation(dance.figures[i].operation);
        state = (fold.step(figure, state, index: i) as Ok<Formation, OpError>)
            .value;
      }
      expect(waitingOutRows(state), [0, state.lastRow]);
    });
  });

  test('a Duple Improper weave is left alone', () {
    final duple = startingFormation(FormationType.dupleImproper, handsFour: 2);
    expect(waitingOutRows(withWeavesSendingOut(() => _weave(duple))), isEmpty);
  });

  test(
    "Sleepy Sam's Late Night Jam compiles with B and G waiting out",
    () async {
      final runs = await runCallersBoxPayload(jsonEncode(_sleepySam));
      expect(
        runs.single.outcome,
        DanceOutcome.compiled,
        reason: '${runs.single.detail}',
      );
    },
  );
}
