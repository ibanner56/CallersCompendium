import 'dart:convert';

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
