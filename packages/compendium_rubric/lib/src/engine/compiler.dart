import 'dart:async';

import 'package:meta/meta.dart';

import '../domain/dancer.dart';
import '../domain/formation.dart';
import '../domain/formation_type.dart';
import '../domain/position.dart';
import '../domain/starting_formations.dart';
import '../ops/diagnostics.dart';
import '../ops/operation.dart';
import '../ops/params.dart';
// For the §8.5.4 settler used to compare a dance that ends standing in a wave.
import '../ops/transforms.dart';
import '../ops/who.dart' show withNumberlessNeighbours;
import 'allemande_waves.dart';
import 'compile_result.dart';
import 'end_effects.dart';
import 'end_normalization.dart';
import 'figure_fold.dart';
import 'invocation.dart';
import 'result.dart';
import 'shadow_phase.dart';
import 'sizing.dart';
import 'spin_orbit.dart';
import 'success_criterion.dart';

/// A dance as the compiler takes it: a starting formation, the success
/// condition it claims to achieve, and the ordered figures that should get it
/// there (`docs/architecture.md` §2).
///
/// The formation is a **type**, not a sized matrix. How big the set needs to be
/// is derived, not supplied — see [compile].
@immutable
class Dance {
  const Dance({
    required this.formation,
    required this.success,
    required this.figures,
    this.name = '',
    this.warnings = const [],
  });

  /// The starting formation type.
  final FormationType formation;

  /// What the dance is supposed to achieve.
  final SuccessCriterion success;

  /// The ordered figure list, each with its own progression flag.
  final List<OperationInvocation> figures;

  /// Optional label, used only in diagnostics.
  final String name;

  /// Diagnostics raised before the dance reached the compiler at all.
  ///
  /// Everything else in a compile's warning list is an observation about a
  /// formation — either a figure's own lint or the engine's pre-scan of the
  /// figure list. These come from **reading the record**: an
  /// `unrecognizedFormation` is a fact about the notation, and by the time
  /// there is a [Dance] to compile the fact has already been absorbed. Carrying
  /// them here is what keeps them from being silently dropped between the
  /// parser and the result the caller actually looks at.
  final List<Warning> warnings;

  /// How many hands four this dance needs to be evaluated coherently
  /// (§3.1, D7).
  ///
  /// Contributions are counted **per instance**, so a dance with three
  /// expanding figures gets `+3`.
  ///
  /// Reach is the **largest** any one figure asks for rather than the sum.
  /// A figure reaching three groupings along the set needs three to reach
  /// across, and a later one reaching two dances inside that same room — the
  /// two do not stack, because reaching is transient and hands the set back.
  /// Under the Ring of Power (`docs/fundamentals.md` §10.9) the set stays in
  /// the ring it reached, which is one band phase over, never further along:
  /// the two phases are the whole band grid, so the room needed is the same.
  ///
  /// Each figure's reach is measured against the progressions that run *before*
  /// it, because the distance-named sets are anchored at the start of the dance
  /// and every progression closes the gap by one (see [Operation.reachAfter]).
  /// A dance that progresses and only then names its next neighbours needs no
  /// extra room at all: it is already standing with them.
  int get requiredHandsFour => computeHandsFour([
    success.hands4Contribution,
    for (final figure in figures) figure.operation.hands4Contribution,
    _widestReach,
  ]);

  /// The largest distance any one figure still has to travel at its own point
  /// in the figure list.
  int get _widestReach {
    var widest = 0;
    var progressions = 0;
    for (final figure in figures) {
      final reach = figure.operation.reachAfter(progressions);
      if (reach > widest) widest = reach;
      // Shadows stand one hands four along, and at an end with nobody out they
      // wrap round to the neighbours. A set of two hands four is all ends, so
      // its shadows could never be told from its neighbours: give it a middle.
      if (widest < 1 && figure.operation.dancerSets.contains(WhoSet.shadows)) {
        widest = 1;
      }
      progressions += figure.progressionCount;
    }
    return widest;
  }

  /// The concrete starting matrix, instantiated at [requiredHandsFour].
  Formation instantiate() =>
      startingFormation(formation, handsFour: requiredHandsFour);
}

/// Compiles [dance] (`docs/architecture.md` §3).
///
/// The pipeline is: pre-scan the figure list for size (§3.1) → instantiate the
/// starting matrix → fold the figures over it, short-circuiting on the first
/// refusal (§3.2, §3.3) unless a pair waiting at an end trading places lets
/// the whole dance compile (`docs/fundamentals.md` §10.7) → compare the result
/// against the criterion's independently computed expectation (§3.4, §3.5),
/// and, for a dance that opens and ends by forming short waves and lands
/// elsewhere, against that expectation taken into its opening waves
/// (`docs/fundamentals.md` §10.13).
/// A refusal straight after an allemande, shoulder round or hey, a refusal
/// further on, or a result that lands elsewhere, is first retried from that figure's short
/// waves (`docs/fundamentals.md` §8.5.8), or, after a centre same-role
/// swing, with each pair ending in the other's place (the Spin Orbit
/// Decoupler, §8.5.9), kept only if the whole dance compiles.
/// Then a dance naming the next, third or fourth neighbours that still does
/// not compile is run once more with end crossing (§10.8), and last, a dance
/// naming any distance along the set with the Ring of Power (§10.9), then
/// with both; each is kept only if the whole dance then compiles. Then it is
/// run with a pair that stood out at an end trading before an earlier
/// figure than the one that refuses (`withEarlierEndTrades`, §10.7), then a
/// dance with a top-level weave with every plain Becket weave in it, nested
/// ones included, sending the end couples out (`withWeavesSendingOut`,
/// §8.5.14), then a dance with a ring figure with ring figures where the
/// couples face out of their rings danced one grouping over
/// (`withFacedOutRings`, §10.11), then a dance with a figure
/// naming `neighbors` with such a figure, handed the set one grouping over
/// before any progression, danced back in the starting grouping
/// (`withNeighboursHome`, §10.12, with the earlier end trades too), and
/// after all of those a mixed pair's turn a quarter past a whole or half
/// that refuses straight after a turn of one role, danced as the nearest
/// whole turn (§8.5.6, `extraQuarterWholeTurn`), then a
/// dance with a figure naming shadows with the shadows' grouping kept after
/// it (`withShadowPhaseKept`, §10.15, with the earlier end trades too),
/// then the dance with neighbours told apart without their numbers in a
/// hands four that is not two 1s and two 2s (`withNumberlessNeighbours`,
/// §10.17, with the earlier end trades too), then a dance naming shadows
/// with a shadows figure danced where the first shadows stand
/// (`withFirstShadows`, §10.17: alone, with the earlier end trades, and with
/// neighbours told apart without numbers), and very last the dance with every diagonal pair's quarter allemande turning
/// into the centre column rather than to the corners (§8.5.6,
/// `turnIntoCentre`); each is kept only if the whole dance then compiles.
/// Under the
/// Swingline Stapler (`withSwinglineStapler`, §10.10) the fold starts from
/// the line the dance's last swing leaves rather than the plain start.
///
/// Three outcomes, and the last two stay distinct on purpose: a [Mismatch]
/// means the dance *ran* and landed somewhere else, while a [CompileError]
/// means it could not run at all. Those are different facts about the
/// choreography and collapsing them would hide which one happened.
///
/// Whenever a fold gave a Becket couple that had gone round an end in the
/// lines its new number (`docs/fundamentals.md` §10.2.5) and the dance did
/// not compile, all of the above is run once more with such a couple keeping
/// the number it had ([withEndNumbersAsDanced]), and kept only if the dance
/// then compiles; otherwise the first result stands. That second run is the
/// compile as it was before the number rule, so the rule costs no dance. It
/// comes after everything else, the centre-column turns included, raises no
/// warning, and is not one of the whole-dance retries: it is made even where
/// those are not allowed, so that the rule costs nothing at any step of an
/// importer's ladder of readings *(agent's call, 2026-12-22)*.
///
/// Pure: nothing here mutates [dance] or any formation, and no exception is
/// used for control flow.
CompileResult compile(Dance dance) {
  final (result, renumbered) = watchRoundTheEnds(() => _compileOnce(dance));
  if (result is Compiled || !renumbered) return result;
  final asDanced = withEndNumbersAsDanced(() => _compileOnce(dance));
  return asDanced is Compiled ? asDanced : result;
}

/// [compile] without its last step, the numbers as danced. The dances
/// `compile` builds to try again (a turn rounded to a whole, turns into the
/// centre column) go through this too, so that step is made once, last.
CompileResult _compileOnce(Dance dance) {
  final warnings = <Warning>[
    ...dance.warnings,
    ..._oneSidedHallWarnings(dance),
  ];

  final unperformed = _unperformedProgression(dance);
  if (unperformed != null) {
    return CompileError(error: unperformed, warnings: warnings);
  }

  CompileResult runFrom(Formation input) => _foldFrom(
    dance,
    input: input,
    state: input,
    fold: FigureFold(),
    from: 0,
    previous: null,
    inherited: warnings,
    spentRows: const {},
  );
  final input = _stapled(dance, dance.instantiate());
  CompileResult run() => runFrom(input);
  final (result, cornered) = watchCornerTurns(
    () => _withLastResorts(dance, run),
  );
  if (result is Compiled ||
      !cornered ||
      !wholeDanceRetriesAllowed ||
      !turnsIntoCentreAllowed) {
    return result;
  }
  // After everything, the dance with every diagonal pair's quarter or
  // three-quarter turn from the sides danced into the centre column, as it
  // was before such a turn went to the corners (§8.5.6): Snake in the Hey
  // says "form long wave in center" after its robins' allemande 3/4. Tried
  // only when some pair did turn to the corners.
  final centred = _withTurnsIntoCentre(dance);
  if (centred is Compiled) return centred;
  return result;
}

/// The neighbour sets [withNumberlessNeighbours] reads without numbers.
const _neighbourSets = {
  WhoSet.neighbors,
  WhoSet.prevNeighbors,
  WhoSet.nextNeighbors,
  WhoSet.thirdNeighbors,
  WhoSet.fourthNeighbors,
};

/// The plain fold [run], its whole-dance retries, and, where they are
/// allowed and nothing has compiled, `compile`'s last resorts but the
/// centre-column turns (see [compile]).
CompileResult _withLastResorts(Dance dance, CompileResult Function() run) {
  final result = _withWholeDanceRetries(dance, run);
  if (result is Compiled || !wholeDanceRetriesAllowed) return result;
  // The last resorts, each kept only if the dance then compiles, so none
  // changes how a dance that compiles any other way gets there. First
  // (fundamentals §10.7, the agent's call from Hudson's note on The Baby
  // Jo): the dance once more with a pair that stood out at an end trading
  // before an earlier figure than the one that refuses.
  final traded = withEarlierEndTrades(run);
  if (traded is Compiled) return traded;
  // After that, a Becket weave sending its end couples out (§8.5.14, the
  // agent's call from Hudson's positions for Sleepy Sam's Late Night Jam):
  // read on every weave it lost four dances that compile without it.
  if (dance.figures.any((f) => f.operation is ZigZag)) {
    final weaved = withWeavesSendingOut(run);
    if (weaved is Compiled) return weaved;
  }
  // Then ring figures where the couples face out of their rings danced
  // with the couple each faces (§10.11, the agent's call from Hudson's
  // positions for Sure Shot): read on every such figure it lost eleven.
  if (dance.figures.any(
    (f) =>
        f.operation is Circle ||
        f.operation is BalanceTheRing ||
        f.operation is Star,
  )) {
    final facedOut = withFacedOutRings(run);
    if (facedOut is Compiled) return facedOut;
  }
  // Last, a figure naming plain neighbours danced before any progression
  // while the set stands one grouping over, read back in the grouping the
  // dance started in (§10.12, the agent's call from Hudson's positions for
  // Song in the Night), with the earlier end trades too, since a set that
  // comes home may leave a pair stranded at an end before it.
  if (dance.figures.any(
    (f) => f.operation.dancerSets.contains(WhoSet.neighbors),
  )) {
    final home = withNeighboursHome(() => withEarlierEndTrades(run));
    if (home is Compiled) return home;
  }
  // Then a pair's turn a quarter past a whole or half that refuses
  // to land in a wave, straight after one role's turn, danced as the nearest
  // whole turn (extraQuarterWholeTurn).
  final rounded = _withExtraQuarterWhole(dance, result);
  if (rounded is Compiled) return rounded;
  // After all of those, a dance with a figure naming shadows with the
  // shadows' grouping kept after it (§10.15, the agent's call from Hudson's
  // notes on Another Slice of Pinewoods, Hidebehind Reel and Petro Swing),
  // with the earlier end trades too: tried among the ordinary readings it
  // changed how eight dances that compile without it get there.
  if (dance.figures.any((f) => namesShadows(f.operation))) {
    final kept = withShadowPhaseKept(() => withEarlierEndTrades(run));
    if (kept is Compiled) return kept;
  }
  // Last, neighbours told apart without their numbers in a hands four that
  // is not two 1s and two 2s (withNumberlessNeighbours, from Hudson's note
  // on Weaving Together, 2026-12-21).
  final namesNeighbours = dance.figures.any(
    (f) => f.operation.dancerSets.any(_neighbourSets.contains),
  );
  if (namesNeighbours) {
    final numberless = withNumberlessNeighbours(run);
    if (numberless is Compiled) return numberless;
    final tradedNumberless = withNumberlessNeighbours(
      () => withEarlierEndTrades(run),
    );
    if (tradedNumberless is Compiled) return tradedNumberless;
  }
  // Then a figure naming shadows danced where the first shadows (S1) stand,
  // when both phases hold shadow pairs (withFirstShadows, from Hudson's note
  // on Happy Jew Queer, 2026-12-21), alone, with the earlier end trades, and
  // with neighbours told apart without their numbers.
  if (dance.figures.any((f) => namesShadows(f.operation))) {
    for (final body in <CompileResult Function()>[
      run,
      () => withEarlierEndTrades(run),
      if (namesNeighbours) ...[
        () => withNumberlessNeighbours(run),
        () => withNumberlessNeighbours(() => withEarlierEndTrades(run)),
      ],
    ]) {
      final first = withFirstShadows(body);
      if (first is Compiled) return first;
    }
  }
  return result;
}

/// [dance] compiled again with every quarter or three-quarter allemande
/// that could turn a diagonal pair to the corners
/// ([quarterTurnAcrossToCorners]), containers' children included, landing it
/// in the centre column instead ([Operation.turnedIntoCentre]), with a
/// warning on the first figure holding one (which need not be the one that
/// turned to the corners); `null` when it has no such allemande. *(Agent's call, 2026-12-09: Hudson's note on
/// The Chinese Shoe Breakdown sends a quarter turn from the sides around the
/// corners, but Snake in the Hey and Zoroastrian Contra state that theirs
/// end in the centre, and compiled that way before.)*
CompileResult? _withTurnsIntoCentre(Dance dance) {
  int? first;
  final figures = <OperationInvocation>[];
  for (var i = 0; i < dance.figures.length; i++) {
    final figure = dance.figures[i];
    final centred = figure.operation.turnedIntoCentre;
    if (centred == null) {
      figures.add(figure);
      continue;
    }
    first ??= i;
    figures.add(OperationInvocation(centred, progression: figure.progression));
  }
  if (first == null) return null;
  // `_compileOnce`: the numbers as danced are `compile`'s own last step.
  final retried = _compileOnce(
    Dance(
      formation: dance.formation,
      success: dance.success,
      name: dance.name,
      warnings: dance.warnings,
      figures: figures,
    ),
  );
  if (retried is! Compiled) return null;
  return Compiled(
    retried.finalFormation,
    warnings: [
      ...retried.warnings,
      Warning(
        WarningKind.turnIntoCentre,
        opIndex: first,
        detail:
            'a diagonal quarter or three-quarter allemande danced into the '
            'centre column, not to the corners',
      ),
    ],
  );
}

/// The turn amount of a mixed-pair turn [_withExtraQuarterWhole] rewrites.
double? _turnOf(Operation operation) => switch (operation) {
  Allemande(:final turn) => turn,
  ShoulderRound(:final turn) => turn,
  TwoHandTurn(:final turn) => turn,
  _ => null,
};

/// [dance] compiled again with the turn [result] refused at danced as the
/// nearest whole turn, or `null` when that reading does not apply: the
/// refusal is a quarter-past turn (`allemande`, `shoulder_round` or
/// `two_hand_turn`, of a pair that is not one role) that cannot land in a
/// wave, and the figure straight before it is a turn of one role. The role's
/// turn is then read as leaving its dancers a quarter in, which the next
/// turn's extra quarter takes back to the sides. *(Agent's call, 2026-12-08,
/// from Hudson's Wave Turns sheet notes on A Circle of Friends, The Mad
/// Gypsy, The Joy of Eighteen, Lost and Hopefully Found and For All, There
/// Exists, Such That: "this is just Chris being over-literal about quarter
/// turns".)*
CompileResult? _withExtraQuarterWhole(Dance dance, CompileResult result) {
  if (result is! CompileError) return null;
  final index = result.opIndex;
  if (index == null || index == 0) return null;
  if (result.kind != ErrorKind.unsupportedParam ||
      !(result.error.detail ?? '').contains('lands in a wave')) {
    return null;
  }
  bool oneRole(WhoSet who) => who == WhoSet.role1s || who == WhoSet.role2s;
  final before = dance.figures[index - 1].operation;
  final roleTurn = switch (before) {
    Allemande(:final who) => oneRole(who),
    ShoulderRound(:final who) => oneRole(who),
    TwoHandTurn(:final who) => oneRole(who),
    _ => false,
  };
  if (!roleTurn) return null;
  // The nearest whole turn, read from the quarter count as rotationAmountOf
  // reads it: one quarter past rounds down, three quarters past rounds up.
  double whole(double turn) =>
      turn.floorToDouble() +
      (rotationAmountOf(turn) == RotationAmount.threeQuarter ? 1 : 0);
  final figure = dance.figures[index];
  final Operation? replaced = switch (figure.operation) {
    Allemande(:final who, :final hand, :final turn, :final amongNeighbours)
        when !oneRole(who) =>
      Allemande(
        who: who,
        hand: hand,
        turn: whole(turn),
        amongNeighbours: amongNeighbours,
      ),
    ShoulderRound(:final who, :final shoulder, :final turn)
        when !oneRole(who) =>
      ShoulderRound(who: who, shoulder: shoulder, turn: whole(turn)),
    TwoHandTurn(:final who, :final turn) when !oneRole(who) => TwoHandTurn(
      who: who,
      turn: whole(turn),
    ),
    _ => null,
  };
  if (replaced == null) return null;
  // Without the centre-column last resort: `compile` tries that on the
  // dance as written after this one, and the numbers as danced after both.
  final retried = withoutTurnsIntoCentre(
    () => _compileOnce(
      Dance(
        formation: dance.formation,
        success: dance.success,
        name: dance.name,
        warnings: dance.warnings,
        figures: [
          for (var i = 0; i < dance.figures.length; i++)
            i == index
                ? OperationInvocation(replaced, progression: figure.progression)
                : dance.figures[i],
        ],
      ),
    ),
  );
  if (retried is! Compiled) return null;
  return Compiled(
    retried.finalFormation,
    warnings: [
      ...retried.warnings,
      Warning(
        WarningKind.extraQuarterWholeTurn,
        opIndex: index,
        detail:
            '${figure.operation.name} ${_turnOf(figure.operation)} '
            'danced as ${_turnOf(replaced)}',
      ),
    ],
  );
}

/// [run] (the plain fold), then, for a dance that reaches and where they are
/// allowed, the whole-dance retries: end crossing, the Ring of Power, and
/// both. The plain result when none compiles.
CompileResult _withWholeDanceRetries(
  Dance dance,
  CompileResult Function() run,
) {
  final first = run();
  if (first is Compiled || !_reaches(dance)) return first;
  if (!wholeDanceRetriesAllowed) return first;
  // End crossing (fundamentals §10.8, user-ruled 2026-12-01): the whole dance
  // again with the end dancers of each N2, N3 or N4 figure dancing with each
  // other, kept only if it then compiles. It answers a dance that refuses and
  // one that lands elsewhere alike. It raises no warning: the couples at the
  // ends dancing with each other is expected *(user-ruled 2026-12-02)*.
  final forward = _reachesForward(dance);
  if (forward) {
    final crossed = withEndCrossing(run);
    if (crossed is Compiled) return crossed;
  }
  // The Ring of Power (fundamentals §10.9, user-ruled 2026-12-02, The
  // Hobbit): the whole dance again with every reach left in the ring it
  // reached, then with end crossing as well, kept only if it then compiles.
  // No warning, as for end crossing *(agent's call)*.
  final ring = withRingOfPower(run);
  if (ring is Compiled || !forward) return ring is Compiled ? ring : first;
  final both = withRingOfPower(() => withEndCrossing(run));
  return both is Compiled ? both : first;
}

/// The end [dance] must reach: its success criterion's expectation from
/// [input], except under the Swingline Stapler (`docs/fundamentals.md`
/// §10.10), where a dance that starts in a line of four ends in those lines
/// progressed *(user-ruled 2026-12-04, Hudson: "for dances which start in a
/// line of 4, the expected end positions are those progressed lines of
/// four")*: the plain start is progressed as usual and then taken into its
/// lines the way the start was ([Swing.staplerStart]); [input], the stapled
/// line, is not used there, and is not handed to the criterion at all: the
/// criterion is written for the plain start, and a second round of
/// progression from some stapled lines (the ones swinging in a line facing
/// down, or the twos in one facing up) puts two dancers in one cell (Penguin
/// Quits!, Caller's Box #2109, a Double whose ones swing facing down). A
/// couple waiting out at an end is in no hands four and stays where the
/// progression leaves it *(agent's call)*.
Formation _expectedEnd(Dance dance, Formation input) {
  final start = dance.instantiate();
  if (identical(_stapled(dance, start), start)) {
    return dance.success.expected(input);
  }
  final last = dance.figures.last.operation as Swing;
  final swing = Swing(
    who: last.who,
    where: last.where,
    face: swinglineStaplerFacing!,
  );
  final progressed = dance.success.expected(start);
  // Should the progressed set not take its lines, expect it as it stands
  // rather than progress the stapled line, which the criterion is not
  // written for *(agent's call)*.
  return switch (swing.staplerStart(progressed)) {
    Ok(:final value) => value,
    _ => progressed,
  };
}

/// [start] as the Swingline Stapler (`docs/fundamentals.md` §10.10) leaves it
/// when [swinglineStaplerFacing] is set and [dance] ends with a swing: where
/// the dance's last swing, finishing facing that way, leaves it, a line of
/// four in every hands four ([Swing.staplerStart]), which is where
/// the dance begins each time through *(user-ruled 2026-12-04, Hudson's
/// "Swingline Stapler" on Ups and Downs)*. Otherwise, or when that swing
/// cannot leave [start] in a line, [start] unchanged.
Formation _stapled(Dance dance, Formation start) {
  final facing = swinglineStaplerFacing;
  if (facing == null || !facing.isAlongHall) return start;
  if (dance.figures.isEmpty || dance.figures.last.operation is! Swing) {
    return start;
  }
  final last = dance.figures.last.operation as Swing;
  final swing = Swing(who: last.who, where: last.where, face: facing);
  return switch (swing.staplerStart(start)) {
    Ok(:final value) => value,
    _ => start,
  };
}

/// Whether [dance] names a set any distance along the set, the only figures
/// the Ring of Power changes.
///
/// It asks whether the set carries a distance at all, not whether that
/// distance is other than zero: none is zero as written, but with the
/// neighbours counted after the opening progression (`docs/fundamentals.md`
/// §10.18) the previous neighbours stand no grouping from the start, and
/// are still a grouping back from where that progression left the dancers.
bool _reaches(Dance dance) => dance.figures.any(
  (figure) => figure.operation.dancerSets.any((who) => who?.distance != null),
);

/// Whether [dance] names a set a distance on along the set (the next, third
/// or fourth neighbours), the only figures end crossing changes.
bool _reachesForward(Dance dance) => dance.figures.any(
  (figure) =>
      figure.operation.dancerSets.any((who) => (who?.distance ?? 0) > 0),
);

/// Another way the set a figure left can be read, for the retries
/// [_foldFrom] makes: the state, the warning it raises, and what it is, for
/// that warning's text.
typedef _Reading = ({
  Formation state,
  WarningKind kind,
  String Function(String figure) what,
});

/// The readings of the set [operation], danced from [handed], left as
/// [state], in the order the retries try them: the short waves an
/// allemande, shoulder round or hey can leave ([waveReadingAfter]), a
/// centre same-role swing ended with each pair in the other's place
/// ([spinOrbitReadingAfter]), a `pass_through` out of short waves read
/// on the side lines ([settledReadingAfter]), and, under
/// `withShadowPhaseKept`, the shadows' grouping a figure naming shadows can
/// leave ([shadowPhaseReadingAfter], §10.15).
List<_Reading> _readingsAfter(
  Operation operation,
  Formation handed,
  Formation state, {
  required bool flagged,
}) {
  final waves = waveReadingAfter(operation, handed, state);
  final flipped = spinOrbitReadingAfter(operation, handed, state);
  final settled = settledReadingAfter(operation, handed, state);
  final shadowPhase = shadowPhaseReadingAfter(
    operation,
    handed,
    state,
    flagged: flagged,
  );
  return [
    if (waves != null)
      (
        state: waves,
        kind: WarningKind.allemandeWaveRetry,
        what: (figure) => 'the short waves $figure can leave',
      ),
    if (flipped != null)
      (
        state: flipped,
        kind: WarningKind.spinOrbitRetry,
        what: (figure) => '$figure ended with each pair in the other\'s place',
      ),
    if (settled != null)
      (
        state: settled,
        kind: WarningKind.passThroughSettledRetry,
        what: (figure) => 'the side lines $figure can leave',
      ),
    if (shadowPhase != null)
      (
        state: shadowPhase,
        kind: WarningKind.shadowPhaseRetry,
        what: (figure) => 'the shadows\' grouping $figure can leave',
      ),
  ];
}

/// Folds [dance]'s figures from figure [from] over [state], then checks the
/// result against the oracle computed from the dance's start ([_expectedEnd]:
/// [input], or under the Swingline Stapler the plain start).
///
/// [previous] is the set the figure before [from] was danced from, if there
/// was one: the end-effect retry reads it to tell who stood still and who was
/// standing out.
///
/// **End effects** (`docs/fundamentals.md` §10.7, user-ruled 2026-11-24).
/// When a figure refuses and the error names a dancer waiting at an end, the
/// fold is re-run from that figure with the two dancers standing alone in that
/// end row traded in place ([endEffectCandidates], [tradeInPlace]). Whatever
/// the error names, it is then re-run from each earlier figure of this fold,
/// in order, with a pair that stood out at an end there traded before it
/// (agent's call, 2026-12-05, from Hudson's note on The Baby Jo; only under
/// [withEarlierEndTrades], which `compile` runs among its last resorts). The
/// retried fold is kept only if the **whole** dance then compiles; otherwise
/// the original refusal is reported, so a retry never turns one failure into
/// another or touches a dance that compiles without it. Each end trades at
/// most once along one path ([spentRows]; [maxEndEffectSwaps]).
///
/// **Short waves after an allemande** (`docs/fundamentals.md` §8.5.8,
/// user-ruled 2026-11-24), **a shoulder round or a hey** (Hudson's notes,
/// 2026-11-25). When the figure straight after one of them refuses (and no
/// end-effect trade rescued it), the fold is re-run from that figure with the
/// set in its short-wave reading ([waveReadingAfter]). When a figure further
/// on refuses, or every figure runs but the dance lands elsewhere, it is
/// re-run from the figure after each earlier figure of this fold that has a
/// reading, in order. A refusal straight after
/// a whole-turn allemande is also re-run from the allemande with the set in
/// the short-wave reading of the figure before it (§8.5.8). Each is kept only
/// if the whole dance compiles.
///
/// **Spin Orbit Decoupler** (`docs/fundamentals.md` §8.5.9, user-ruled
/// 2026-12-03). A role1s or role2s swing danced in the centre of the set
/// ([Swing.centrePairs]) may end with each pair on either side. It is first
/// read as each dancer ending on their own side; the retries above then also
/// try the other reading ([spinOrbitReadingAfter]), after the short-wave one,
/// on the same terms.
///
/// [waveRetried] holds the figures already retried with either reading along
/// one path, so none is retried twice; a fold that is itself such a retry
/// makes no retry after a mismatch.
CompileResult _foldFrom(
  Dance dance, {
  required Formation input,
  required Formation state,
  required FigureFold fold,
  required int from,
  required Formation? previous,
  required List<Warning> inherited,
  required Set<int> spentRows,
  Set<int> waveRetried = const {},
}) {
  final warnings = [...inherited];
  var previousState = previous;
  final readings =
      <
        ({
          int index,
          Formation handed,
          _Reading reading,
          FigureFold fold,
          List<Warning> warnings,
        })
      >[];
  // The set each figure of this fold was handed, for an end trade read in
  // before an earlier figure than the one that refuses (§10.7).
  final checkpoints =
      <
        ({
          int index,
          Formation state,
          Formation? previous,
          FigureFold fold,
          List<Warning> warnings,
        })
      >[];
  for (var index = from; index < dance.figures.length; index++) {
    final figure = dance.figures[index];
    checkpoints.add((
      index: index,
      state: state,
      previous: previousState,
      fold: fold.copy(),
      warnings: [...warnings],
    ));
    // Linted against the state the figure is handed, before it runs -- a
    // state-dependent observation is only meaningful about its own input.
    // A figure following a reach is danced one phase over, so that is its
    // input.
    final handed = fold.dancedFrom(figure, state);
    final lints = figure.operation
        .lint(handed)
        .map(
          (warning) =>
              Warning(warning.kind, opIndex: index, detail: warning.detail),
        )
        .toList();
    final foldBefore = fold.copy();
    final outcome = fold.step(figure, state, index: index);
    switch (outcome) {
      case Ok(:final value):
        warnings.addAll(lints);
        // Kept for the retry after a mismatched end, below. A fold that is
        // already a retry records none, so a mismatch is retried from one
        // figure's reading at most (a refusal inside it still may be).
        if (waveRetried.isEmpty) {
          for (final reading in _readingsAfter(
            figure.operation,
            handed,
            value,
            flagged: figure.progression,
          )) {
            readings.add((
              index: index,
              handed: handed,
              reading: reading,
              fold: fold.copy(),
              warnings: [...warnings],
            ));
          }
        }
        // As danced, so the end rows it left out read as waiting.
        previousState = handed;
        state = value;
      case Err(:final error):
        if (spentRows.length < maxEndEffectSwaps) {
          for (final (row, pair) in endEffectCandidates(
            state,
            previous: previousState,
            error: error,
            spentRows: spentRows,
          )) {
            final retry = _foldFrom(
              dance,
              input: input,
              state: tradeInPlace(state, pair),
              fold: foldBefore.copy(),
              from: index,
              previous: previousState,
              inherited: [
                ...warnings,
                Warning(
                  WarningKind.endEffectSwap,
                  opIndex: index,
                  detail:
                      '${pair.$1} and ${pair.$2}, waiting at an end, trade '
                      'places before ${figure.name} so the dance can go on',
                ),
              ],
              spentRows: {...spentRows, row},
              waveRetried: waveRetried,
            );
            if (retry is Compiled) return retry;
          }
        }
        final before = index > 0 ? dance.figures[index - 1].operation : null;
        if (before != null &&
            previousState != null &&
            !waveRetried.contains(index)) {
          for (final reading in _readingsAfter(
            before,
            previousState,
            state,
            flagged: dance.figures[index - 1].progression,
          )) {
            final retry = _foldFrom(
              dance,
              input: input,
              state: reading.state,
              fold: foldBefore.copy(),
              from: index,
              previous: previousState,
              inherited: [
                ...warnings,
                Warning(
                  reading.kind,
                  opIndex: index,
                  detail:
                      '${figure.name} refused straight after '
                      '${dance.figures[index - 1].name}, and is danced from '
                      '${reading.what('that figure')}',
                ),
              ],
              spentRows: spentRows,
              waveRetried: {...waveRetried, index},
            );
            if (retry is Compiled) return retry;
          }
        }
        // A whole-turn allemande leaves the set where it found it, so a
        // figure refusing straight after one is also retried from the short
        // waves the figure before the allemande can leave: Renewal's
        // "Hey 1/2 (WR;NL;MR)", "Partner allemande left 2", "Balance wave of
        // four (PL,MR)" (agent's call, 2026-12-03).
        if (index >= 2 && !waveRetried.contains(index - 1)) {
          final turn = dance.figures[index - 1].operation;
          if (turn is Allemande && turn.turn % 1 == 0) {
            for (final reading in readings) {
              if (reading.index != index - 2) continue;
              if (reading.reading.kind != WarningKind.allemandeWaveRetry) {
                continue;
              }
              final retry = _foldFrom(
                dance,
                input: input,
                state: reading.reading.state,
                fold: reading.fold.copy(),
                from: index - 1,
                previous: reading.handed,
                inherited: [
                  ...reading.warnings,
                  Warning(
                    WarningKind.allemandeWaveRetry,
                    opIndex: index,
                    detail:
                        '${figure.name} refused after a whole-turn '
                        '${turn.name}, and is danced from the short waves the '
                        '${dance.figures[index - 2].name} before it can leave',
                  ),
                ],
                spentRows: spentRows,
                waveRetried: {...waveRetried, index - 1},
              );
              if (retry is Compiled) return retry;
            }
          }
        }
        // A refusal further on is also retried from each earlier figure's
        // reading, in order, as a mismatched end is: Missing Duck's women's
        // allemande 1/2 leaves the short wave its slides need two figures
        // later (Hudson's note, 2026-12-05: the 1/2 gets the same retry as
        // 1 and 1 1/2; reaching past the figure straight after is the agent's
        // call). A fold that is itself a retry records no readings, so this
        // runs once along one path.
        final pastWholeTurn =
            index >= 2 &&
            !waveRetried.contains(index - 1) &&
            dance.figures[index - 1].operation is Allemande &&
            (dance.figures[index - 1].operation as Allemande).turn % 1 == 0;
        for (final reading in readings) {
          if (reading.index + 1 >= index) continue;
          // The retry past a whole-turn allemande, above, has just re-folded
          // from this reading with the same arguments (from review).
          if (pastWholeTurn &&
              reading.index == index - 2 &&
              reading.reading.kind == WarningKind.allemandeWaveRetry) {
            continue;
          }
          final retry = _foldFrom(
            dance,
            input: input,
            state: reading.reading.state,
            fold: reading.fold.copy(),
            from: reading.index + 1,
            previous: reading.handed,
            inherited: [
              ...reading.warnings,
              Warning(
                reading.reading.kind,
                opIndex: reading.index + 1,
                detail:
                    '${figure.name} (figure ${index + 1}) refused, and the '
                    'dance is danced on from '
                    '${reading.reading.what('the ${dance.figures[reading.index].name} before')}',
              ),
            ],
            spentRows: spentRows,
            waveRetried: {...waveRetried, reading.index + 1},
          );
          if (retry is Compiled) return retry;
        }
        // Before an earlier figure: the last resort, made only under
        // [withEarlierEndTrades], which `compile` runs once every other way
        // to compile the dance has failed, before its other last resorts,
        // and again inside the neighbours-home reading, the last of them
        // (§10.7, §10.12).
        if (spentRows.length < maxEndEffectSwaps && earlierEndTradesActive) {
          // A pair that could still trade straight before the refusing
          // figure is the same-figure retry's to answer, which asks the
          // refusal to name them: trading it earlier would only relabel that
          // trade.
          final stillHere = {
            for (final (_, pair) in endEffectCandidates(
              state,
              previous: previousState,
              error: null,
              spentRows: spentRows,
            ))
              pair,
          };
          for (final cp in checkpoints) {
            if (cp.index >= index) continue;
            for (final (row, pair) in endEffectCandidates(
              cp.state,
              previous: cp.previous,
              error: null,
              spentRows: spentRows,
            )) {
              if (stillHere.contains(pair)) continue;
              final retry = _foldFrom(
                dance,
                input: input,
                state: tradeInPlace(cp.state, pair),
                fold: cp.fold.copy(),
                from: cp.index,
                previous: cp.previous,
                inherited: [
                  ...cp.warnings,
                  Warning(
                    WarningKind.endEffectSwap,
                    opIndex: cp.index,
                    detail:
                        '${pair.$1} and ${pair.$2}, waiting at an end, trade '
                        'places before ${dance.figures[cp.index].name} so the '
                        'dance can go on',
                  ),
                ],
                spentRows: {...spentRows, row},
                waveRetried: waveRetried,
              );
              if (retry is Compiled) return retry;
            }
          }
        }
        // Partners rejoining at the ends, before this figure or an earlier
        // one: the last resort, too (§10.7.2).
        if (earlierEndTradesActive && spentRows.isEmpty) {
          for (final cp in checkpoints) {
            final rejoined = partnersRejoinAtEnds(cp.state);
            if (rejoined == null) continue;
            final retry = _foldFrom(
              dance,
              input: input,
              state: rejoined,
              fold: cp.fold.copy(),
              from: cp.index,
              previous: cp.previous,
              inherited: [
                ...cp.warnings,
                Warning(
                  WarningKind.endEffectSwap,
                  opIndex: cp.index,
                  detail:
                      'the dancers waiting at the ends trade places to stand '
                      'beside their partners, and come back in for '
                      '${dance.figures[cp.index].name}',
                ),
              ],
              spentRows: {0, cp.state.lastRow},
              waveRetried: waveRetried,
            );
            if (retry is Compiled) return retry;
          }
        }
        warnings.addAll(lints);
        // Short-circuit (§3.3): no expected/actual comparison is performed
        // once a figure refuses, so there is no final state to report.
        return CompileError(
          opIndex: index,
          opName: figure.name,
          error: error,
          warnings: warnings,
        );
    }
  }
  state = fold.finished(state);
  warnings.addAll([
    for (final index in fold.unfinished)
      Warning(WarningKind.heldProgressionUnfinished, opIndex: index),
  ]);
  // A dance that ends in the compressed long line down the centre
  // (§8.5.16) is deferred, like any figure danced from it: the end check
  // settles wave offsets first, and settling would read the line's centre
  // couples as offsets from the sides. So is one that ends in a Celtic
  // knot line (§8.5.18), which settling would also misread.
  if (standsInCentreLine(state) ||
      standsInWaveLine(state) ||
      standsInCelticKnot(state)) {
    final last = dance.figures.length - 1;
    return CompileError(
      opIndex: last,
      opName: dance.figures[last].name,
      error: const OpError(
        ErrorKind.unsupportedParam,
        'ending in the long line down the centre or a Celtic knot line '
        '(§8.5.16, §8.5.17, §8.5.18) is deferred',
      ),
      warnings: warnings,
    );
  }

  // Computed from the dance's start (the *input*, or under the Stapler the
  // plain start, see [_expectedEnd]), never from `state` — that independence
  // is what makes this a check rather than a restatement (§3.4).
  final expected = _expectedEnd(dance, input);
  // The oracle walks the set from a settled input, so it never predicts a wave
  // offset. A dance may legitimately *end* standing in one — Apples and
  // Caramel's last figure is a quarter-turn do-si-do "to short waves" — and
  // the offsets are a sub-position within the side columns rather than a
  // different grid state (§8.5.1, §8.5.4). So the comparison is made against
  // the settled projection, exactly as the next figure would see it; the dance
  // that loops back to its own A1 is judged on where it left the set, not on
  // whether the dancers had already stepped into the wave.
  //
  // The reported state is the **real** one, offsets and all. Settling is how
  // the two are compared, not a claim about where the dancers are standing.
  final judged = judgeEnd(state, expected, warnings: warnings);
  if (judged is! Compiled) {
    for (final reading in readings) {
      if (reading.index + 1 >= dance.figures.length) continue;
      final retry = _foldFrom(
        dance,
        input: input,
        state: reading.reading.state,
        fold: reading.fold.copy(),
        from: reading.index + 1,
        previous: reading.handed,
        inherited: [
          ...reading.warnings,
          Warning(
            reading.reading.kind,
            opIndex: reading.index + 1,
            detail:
                'the dance landed elsewhere, and is danced on from '
                '${reading.reading.what('the ${dance.figures[reading.index].name} before')}',
          ),
        ],
        spentRows: spentRows,
        waveRetried: {...waveRetried, reading.index + 1},
      );
      if (retry is Compiled) return retry;
    }
  }
  // A dance that opens by forming short waves from its start and ends by
  // forming them again comes back to those waves, progressed, not to the
  // start's lines: forming the wave can move dancers between rows. So, once
  // nothing else has compiled it, it is also judged against the expected end
  // taken into the opening waves the way the start was
  // (`docs/fundamentals.md` §10.13). *(From Hudson's note on Ad Vielle,
  // 2026-12-05: "look at the initial short waves that are formed in figure 1
  // and see that dancers have progressed one couple into a new short wave
  // with the expected neighbors". Limiting it to a dance whose first and last
  // figures both form short waves, and checking it after the readings, are
  // the agent's calls.)*
  if (judged is! Compiled && _endsInOpeningWaves(dance)) {
    final waved = _intoOpeningWaves(dance, expected);
    if (waved != null) {
      final again = judgeEnd(state, waved, warnings: warnings);
      if (again is Compiled) return again;
    }
  }
  return judged;
}

/// [expected] taken into the waves [dance]'s first figure forms, settled,
/// or `null` when the figure refuses there (§10.13). The figure is applied
/// on its own, unflagged and outside any fold, so no retry the compile is
/// making (the neighbours-home reading re-bands a fold's shifted set,
/// §10.12) and no change-over reaches the oracle: it is taken only into the
/// formation the dance starts in each time through.
Formation? _intoOpeningWaves(Dance dance, Formation expected) =>
    switch (dance.figures.first.operation.apply(expected)) {
      Ok(:final value) => normalizeWaveOffsets(value),
      _ => null,
    };

/// The end check [compile] makes once every figure has run: [state], the
/// dancers' real final positions, against [expected], the oracle's
/// prediction from the dance's start ([_expectedEnd]). [warnings] are those gathered so far, carried
/// into the result.
///
/// An exact match after [normalizeWaveOffsets] is [Compiled]. So is a near
/// miss [endsWithinOneColumn] accepts, with an added
/// [WarningKind.endedColumnOffset] naming the dancers off their column. So
/// is an end where the only difference is a couple waiting out alone at an
/// end with its partners in each other's places ([_endCouplesAsExpected]),
/// with an added [WarningKind.endCoupleChangedOver]. So is an end where
/// every dancer is in place and only 1/2 numbers differ
/// ([onlyNumbersDiffer]), with no warning added. Anything else is a
/// [Mismatch].
CompileResult judgeEnd(
  Formation state,
  Formation expected, {
  List<Warning> warnings = const [],
}) {
  final settled = normalizeWaveOffsets(state);
  if (settled == expected) return Compiled(state, warnings: warnings);
  // A dance may also end with every dancer in the right row but up to one
  // column to the side, in a wave the settling above does not recognise
  // rather than on the side line (user-ruled 2026-11-24). It compiles, and
  // says so.
  if (endsWithinOneColumn(settled, expected)) {
    return Compiled(
      state,
      warnings: [
        ...warnings,
        Warning(
          WarningKind.endedColumnOffset,
          detail:
              'one column off: '
              '${[for (final MapEntry(:key, :value) in settled.dancers.entries)
                if (value.position.col != expected.stateOf(key).position.col) '$key'].join(', ')}',
        ),
      ],
    );
  }
  // A couple alone at an end, the same couple the oracle expects there, may
  // stand changed over or not: it is waiting out, and changes over there
  // while it waits *(Hudson's failure-sheet note on Moments of Transition,
  // Caller's Box #10596, 2026-12-08: "they're *out*, that's *fine*")*.
  final atEnds = _endCouplesAsExpected(settled, expected);
  if (atEnds != null && atEnds.formation == expected) {
    return Compiled(
      state,
      warnings: [
        ...warnings,
        Warning(
          WarningKind.endCoupleChangedOver,
          detail: 'changed over at an end: ${atEnds.dancers.join(', ')}',
        ),
      ],
    );
  }
  // Every lettered dancer is where the oracle has them, and only 1/2
  // numbers differ: that is a pass, not a near miss *(user-ruled
  // 2026-12-22, see [onlyNumbersDiffer])*.
  if (onlyNumbersDiffer(settled, expected) && !exactEndsActive) {
    return Compiled(state, warnings: warnings);
  }
  return Mismatch(actual: state, expected: expected, warnings: warnings);
}

final Object _exactEndsKey = Object();

/// What one [withExactEnds] run saw.
final class _ExactEndsRun {
  bool refused = false;
}

/// Runs [body] with [judgeEnd] not accepting an end that differs only in
/// 1/2 numbers ([onlyNumbersDiffer]), and says whether any end was refused
/// for that alone, so a caller need run again only then.
/// The Caller's Box bridge reads every placement this way first, so that a
/// reading matching exactly keeps its progression placement over one that
/// passes only on the numbers (agent's call, 2026-12-22: without it
/// about 30 dances that compiled moved their progression to another figure).
({T result, bool refusedNumbersOnly}) withExactEnds<T>(T Function() body) {
  final run = _ExactEndsRun();
  final result = runZoned(body, zoneValues: {_exactEndsKey: run});
  return (result: result, refusedNumbersOnly: run.refused);
}

/// Whether [withExactEnds] is in force.
bool get exactEndsActive => Zone.current[_exactEndsKey] is _ExactEndsRun;

/// Whether [actual] differs from [expected] only in 1/2 numbers: every
/// dancer stands where [expected] has them, and some number differs.
/// Facing and waiting out are not compared, as [Formation]'s equality, the
/// exact match, does not compare them.
///
/// The lettered couples are in the right places, which is a plain pass
/// whatever their numbers *(user-ruled 2026-12-22, Hudson: "If all the
/// lettered couples are in the right place I don't care what their numbers
/// are. Their 1/2-ness is meant to be assistive to you in forming
/// hands-four, not a validation rule"; from Happy Jew Queer, Caller's Box
/// #18425. It replaces his earlier answers of the same day: a near miss,
/// then only the two end rows)*.
@visibleForTesting
bool onlyNumbersDiffer(Formation actual, Formation expected) {
  if (actual.rowCount != expected.rowCount ||
      actual.dancers.length != expected.dancers.length) {
    return false;
  }
  var differs = false;
  for (final MapEntry(:key, :value) in actual.dancers.entries) {
    final want = expected.dancers[key];
    if (want == null || value.position != want.position) return false;
    if (value.number != want.number) differs = true;
  }
  final hit = Zone.current[_exactEndsKey];
  if (differs && hit is _ExactEndsRun) hit.refused = true;
  return differs;
}

/// [actual] with each end row that holds one couple alone, the same couple
/// [expected] holds alone there waiting out, with the partners in each
/// other's places and each with the number [expected] gives it, moved to
/// [expected]'s places and facings; with the dancers moved. `null` when no
/// end row differs that way. Accepting it only for a couple waiting out at
/// an end, with its numbers as expected, is the agent's call (from review).
({Formation formation, List<DancerId> dancers})? _endCouplesAsExpected(
  Formation actual,
  Formation expected,
) {
  if (actual.rowCount != expected.rowCount) return null;
  final updates = <DancerId, DancerState>{};
  for (final row in {0, actual.lastRow}) {
    final here = actual.dancersInRow(row).toSet();
    final there = expected.dancersInRow(row).toSet();
    if (here.length != 2 || here.length != there.length) continue;
    if (!here.containsAll(there)) continue;
    final [a, b] = here.toList();
    if (a.coupleIndex != b.coupleIndex) continue;
    // Only a couple the oracle has waiting out at that end.
    if (!expected.stateOf(a).waitingOut || !expected.stateOf(b).waitingOut) {
      continue;
    }
    // Only the change-over itself: each partner in the other's place, with
    // the number expected.
    if (actual.stateOf(a).position != expected.stateOf(b).position ||
        actual.stateOf(b).position != expected.stateOf(a).position ||
        actual.stateOf(a).number != expected.stateOf(a).number ||
        actual.stateOf(b).number != expected.stateOf(b).number) {
      continue;
    }
    updates[a] = expected.stateOf(a);
    updates[b] = expected.stateOf(b);
  }
  return updates.isEmpty
      ? null
      : (
          formation: actual.withUpdates(updates),
          dancers: updates.keys.toList(),
        );
}

/// Whether [dance] opens by forming short waves and ends by forming them
/// again (§10.13).
bool _endsInOpeningWaves(Dance dance) =>
    dance.figures.first.operation is FormShortWaves &&
    dance.figures.last.operation is FormShortWaves;

/// Whether [actual] holds exactly [expected]'s dancers, each with the
/// expected couple number, in the expected row and at most one column away
/// from their expected place, and with every row in the expected order from
/// west to east: the near miss [compile] accepts, with
/// [WarningKind.endedColumnOffset].
///
/// Only the column is relaxed. Here a wrong number (a couple at an end whose
/// change-over never ran) or two dancers trading places in a row is still a
/// mismatch; [judgeEnd] accepts the trade separately for a couple waiting
/// out at an end, and, as a pass, wrong numbers with every dancer in place
/// ([onlyNumbersDiffer]).
bool endsWithinOneColumn(Formation actual, Formation expected) {
  if (actual.rowCount != expected.rowCount) return false;
  if (actual.dancers.length != expected.dancers.length) return false;
  for (final MapEntry(key: id, value: state) in actual.dancers.entries) {
    final want = expected.dancers[id];
    if (want == null) return false;
    if (want.number != state.number) return false;
    if (want.position.row != state.position.row) return false;
    if ((want.position.col - state.position.col).abs() > 1) return false;
  }
  List<DancerId> order(Formation formation, int row) => [
    for (var col = 0; col < kColumnCount; col++)
      ?formation.dancerAt(Position(row, col)),
  ];
  for (var row = 0; row < actual.rowCount; row++) {
    final got = order(actual, row);
    final want = order(expected, row);
    if (got.length != want.length) return false;
    for (var i = 0; i < got.length; i++) {
      if (got[i] != want[i]) return false;
    }
  }
  return true;
}

/// Refuses a dance that claims a progression its figure list never performs.
///
/// Progression is never inferred from matrix state (§10.1): a figure advances
/// the set only when its invocation carries the flag. So a dance declaring a
/// [ProgressionCriterion] with nothing flagged cannot possibly land where the
/// criterion says, and every figure would run before the mismatch was
/// reported — pointing at the choreography rather than at the missing flag.
///
/// Refusing up front names the real fault. It is deliberately **not** inferred
/// onto the last eligible figure: which figure progresses is choreography, and
/// guessing it would turn a data gap into a silently different dance.
OpError? _unperformedProgression(Dance dance) {
  final criterion = dance.success;
  if (criterion is! ProgressionCriterion) return null;
  if (dance.figures.any((figure) => figure.progression)) return null;

  return OpError(
    ErrorKind.unperformedProgression,
    'the dance claims '
    '${criterion.count == 1 ? 'a single progression' : '${criterion.count} progressions'}, '
    'but none of its ${dance.figures.length} figures is flagged as the '
    'progression; progression is never inferred from the matrix, so the set '
    'would never advance',
  );
}

/// The dance-level `oneSidedHall` lint (`docs/taxonomy.md`, `down_the_hall`).
///
/// A hall figure that travels one way and never comes back leaves the set
/// displaced along the hall. That is a **warning**, not an error: the return
/// need not be adjacent to the departure, and the compiler has no business
/// insisting on a particular arrangement of the figure list.
///
/// The pairing is positional rather than a bare count so the warning can point
/// at the specific figure that has no partner. A figure whose `facing` is
/// `forwardThenBackward` completes the round trip inside itself and is excluded
/// from the pairing entirely.
///
/// This is the first diagnostic in the taxonomy that is not a single state
/// transition, which is exactly why it lives here: an operation only ever sees
/// one formation, so it could not detect this if it wanted to.
///
/// A hall figure inside a container (`modifier`, `meanwhile`, nested
/// `sequence`) is paired like one on its own line, and a warning about it
/// points at the container's position, which is where it is danced.
List<Warning> _oneSidedHallWarnings(Dance dance) {
  final outbound = <(int, HallFigure)>[];
  final inbound = <(int, HallFigure)>[];
  for (var index = 0; index < dance.figures.length; index++) {
    for (final hall in _hallFiguresIn(dance.figures[index].operation)) {
      if (hall.facing == HallFacing.forwardThenBackward) continue;
      (hall is DownTheHall ? outbound : inbound).add((index, hall));
    }
  }

  final matched = outbound.length < inbound.length
      ? outbound.length
      : inbound.length;
  return [
    for (final (index, hall) in [
      ...outbound.skip(matched),
      ...inbound.skip(matched),
    ]..sort((a, b) => a.$1.compareTo(b.$1)))
      Warning(
        WarningKind.oneSidedHall,
        opIndex: index,
        detail:
            '${hall.name} has no matching return; the set may be left '
            'off-balance',
      ),
  ];
}

/// The hall figures [operation] dances: itself, or those inside it.
Iterable<HallFigure> _hallFiguresIn(Operation operation) => switch (operation) {
  HallFigure() => [operation],
  FiguresInOrder(:final figures) || Meanwhile(:final figures) => [
    for (final child in figures) ..._hallFiguresIn(child),
  ],
  _ => const [],
};
