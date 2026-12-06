import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';
import 'package:compendium_rubric/src/ops/transforms.dart';

/// A two-faced line from a quarter gate stands only in its own hands four
/// (`docs/fundamentals.md` §8.5.12): a figure that would change the set's
/// grouping while it stands is refused, never crashed.
const _gate = Gate(
  pair: WhoSet.neighbors,
  direction: GateDirection.clockwise,
  turn: 0.25,
);

Dance _dance(
  List<OperationInvocation> figures, {
  int count = 1,
  FormationType formation = FormationType.becketCw,
}) => Dance(
  name: 'two-faced regroup',
  formation: formation,
  success: ProgressionCriterion(count: count),
  figures: figures,
);

void main() {
  test('a quarter gate from a ring lands in a two-faced line', () {
    final start = _dance(const []).instantiate();
    final ringed =
        (const Circle(turn: CircleDirection.left, places: 3).apply(start)
                as Ok<Formation, OpError>)
            .value;
    final gated = (_gate.apply(ringed) as Ok<Formation, OpError>).value;
    expect(standsInTwoFacedLine(gated), isTrue);
    expect(standsInTwoFacedLine(ringed), isFalse);
    // Flagged and not held, its change-over would re-group the set under the
    // line ([OperationInvocation.applyHolding] is tested through the compile
    // below).
    const flagged = OperationInvocation(_gate, progression: true);
    expect(flagged.apply(ringed), isA<Err<Formation, OpError>>());
  });

  test('shadows handed back while the line stands are refused', () {
    final result = compile(
      _dance(const [
        OperationInvocation(
          Gate(
            pair: WhoSet.shadows,
            direction: GateDirection.clockwise,
            turn: 0.25,
          ),
        ),
        OperationInvocation(Circle(turn: CircleDirection.left, places: 4)),
        OperationInvocation(Swing(who: WhoSet.partners), progression: true),
      ]),
    );
    expect(result, isA<CompileError>());
  });

  test('a change-over while the line stands is refused', () {
    final result = compile(
      _dance(count: 2, formation: FormationType.dupleImproper, const [
        OperationInvocation(Swing(who: WhoSet.neighbors), progression: true),
        OperationInvocation(_gate, progression: true),
        OperationInvocation(Circle(turn: CircleDirection.left, places: 4)),
        OperationInvocation(Swing(who: WhoSet.partners)),
      ]),
    );
    expect(result, isA<CompileError>());
  });

  test('neighbours do not come home while the line stands', () {
    // The slide leaves the set one grouping over; the partners' gate lands
    // the line there; the neighbours' swing would bring the set back home
    // (§10.12) under it.
    final result = compile(
      _dance(const [
        OperationInvocation(SlideAlongSet()),
        OperationInvocation(
          Gate(
            pair: WhoSet.partners,
            direction: GateDirection.clockwise,
            turn: 0.25,
          ),
        ),
        OperationInvocation(Swing(who: WhoSet.neighbors)),
        OperationInvocation(Swing(who: WhoSet.partners), progression: true),
      ]),
    );
    expect(result, isA<CompileError>());
  });
}
