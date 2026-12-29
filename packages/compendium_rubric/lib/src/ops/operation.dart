import 'dart:async';
import 'dart:math' as math;

import 'package:meta/meta.dart';

import '../domain/couple_number.dart';
import '../domain/dancer.dart';
import '../domain/facing.dart';
import '../domain/formation.dart';
import '../domain/position.dart';
import '../domain/role.dart';
import '../engine/result.dart';
import '../engine/end_normalization.dart';
import '../geometry/geometry.dart';
import 'diagnostics.dart';
import 'params.dart';
import 'transforms.dart';
import 'who.dart';

part 'figures/arch_and_dive.dart';
part 'figures/axis_swaps.dart';
part 'figures/butterfly_whirl.dart';
part 'figures/cast.dart';
part 'figures/celtic_knot.dart';
part 'figures/circle.dart';
part 'figures/containers.dart';
part 'figures/circular_hey.dart';
part 'figures/chain.dart';
part 'figures/contra_corners.dart';
part 'figures/couple_wheel.dart';
part 'figures/do_si_do.dart';
part 'figures/figure_eight.dart';
part 'figures/gate.dart';
part 'figures/give_and_take.dart';
part 'figures/hall.dart';
part 'figures/hey.dart';
part 'figures/mirror_turn.dart';
part 'figures/pair_swaps.dart';
part 'figures/petronella.dart';
part 'figures/promenade.dart';
part 'figures/revolving_door.dart';
part 'figures/right_left_through.dart';
part 'figures/rings.dart';
part 'figures/shift.dart';
part 'figures/slice.dart';
part 'figures/star_promenade_line.dart';
part 'figures/slide_along_set.dart';
part 'figures/stand_still.dart';
part 'figures/star.dart';
part 'figures/stationary.dart';
part 'figures/swing.dart';
part 'figures/turns.dart';
part 'figures/waves.dart';
part 'figures/wave_line.dart';

final Object _endCrossingKey = Object();

/// Runs [body] with **end crossing** on (`docs/fundamentals.md` §10.8): a
/// figure naming the next, third or fourth neighbours dances the dancers at
/// the ends who have nobody at that distance with someone who is there,
/// rather than leaving them standing. `compile` runs a failed dance through
/// this once more and keeps it only if the whole dance then compiles.
T withEndCrossing<T>(T Function() body) =>
    runZoned(body, zoneValues: {_endCrossingKey: true});

bool get _endCrossing => Zone.current[_endCrossingKey] == true;

final Object _ringOfPowerKey = Object();

/// Runs [body] with the **Ring of Power** on (`docs/fundamentals.md` §10.9):
/// a figure that reaches a distance along the set leaves the dancers in the
/// ring it reached, so the figures after it are danced there, until a pass
/// through along the set walks them into the other ring. `compile` runs a
/// failed dance through this once more and keeps it only if the whole dance
/// then compiles.
T withRingOfPower<T>(T Function() body) =>
    runZoned(body, zoneValues: {_ringOfPowerKey: true});

bool get _ringOfPower => Zone.current[_ringOfPowerKey] == true;

/// Whether this code runs under the Ring of Power (§10.9).
bool get ringOfPowerActive => _ringOfPower;

final Object _changingOverKey = Object();

/// Runs [body] as a figure flagged as the progression, whose change-over
/// follows it: a couple waiting out at an end is about to come back in, so
/// its dancer of the role a role allemande turns joins that allemande's
/// centre wave (`docs/fundamentals.md` §10.2.4). `OperationInvocation` runs
/// a flagged figure through this unless its progression is held, when no
/// change-over follows it.
T asChangeOver<T>(T Function() body) =>
    runZoned(body, zoneValues: {_changingOverKey: true});

bool get _changingOver => Zone.current[_changingOverKey] == true;

final Object _earlierEndTradesKey = Object();

/// Runs [body] with end trades **before an earlier figure** on
/// (`docs/fundamentals.md` §10.7): when a figure refuses, a pair that stood
/// out at an end before an earlier figure may trade there, whatever the
/// refusal names. `compile` runs a dance through this once every other way
/// to compile it has failed, before its weave (§8.5.14) and faced-out ring
/// (§10.11) last resorts, then again with the neighbours-home reading
/// (§10.12) and with the shadows' grouping kept (§10.15), and keeps it only
/// if the whole dance then compiles.
T withEarlierEndTrades<T>(T Function() body) =>
    runZoned(body, zoneValues: {_earlierEndTradesKey: true});

/// Whether this code runs with end trades before an earlier figure (§10.7).
bool get earlierEndTradesActive => Zone.current[_earlierEndTradesKey] == true;

final Object _cornerTurnsKey = Object();

/// Runs [body] and says whether any `allemande` in it danced a diagonal pair
/// to the corners (`docs/fundamentals.md` §8.5.6), so that `compile` retries
/// the dance with those pairs turning into the centre column only when one
/// did. A watch nested in another reports to it too.
(T, bool) watchCornerTurns<T>(T Function() body) {
  final seen = [false];
  final result = runZoned(body, zoneValues: {_cornerTurnsKey: seen});
  if (seen.first) _noteCornerTurn();
  return (result, seen.first);
}

void _noteCornerTurn() {
  if (Zone.current[_cornerTurnsKey] case final List<bool> seen) {
    seen[0] = true;
  }
}

final Object _noTurnsIntoCentreKey = Object();

/// Runs [body] with `compile` not making its centre-column last resort
/// (`turnIntoCentre`): the nearest-whole-turn last resort compiles the dance
/// this way, so that the centre column alone is tried before it is tried
/// with the rounded turn.
T withoutTurnsIntoCentre<T>(T Function() body) =>
    runZoned(body, zoneValues: {_noTurnsIntoCentreKey: true});

/// Whether `compile` may make its centre-column last resort here.
bool get turnsIntoCentreAllowed => Zone.current[_noTurnsIntoCentreKey] != true;

final Object _weavesSendOutKey = Object();

/// Runs [body] with a Becket weave the line sending the couples it leaves
/// alone at the ends out (`docs/fundamentals.md` §8.5.14). `compile` runs a
/// dance through this after its earlier end trades and before its faced-out
/// ring and neighbours-home retries, and keeps it only if the whole dance
/// then compiles.
T withWeavesSendingOut<T>(T Function() body) =>
    runZoned(body, zoneValues: {_weavesSendOutKey: true});

/// Whether a Becket weave sends its end couples out (§8.5.14).
bool get weavesSendOutActive => Zone.current[_weavesSendOutKey] == true;

final Object _facedOutRingsKey = Object();

/// Runs [body] with a ring figure danced where every couple faces out of its
/// ring read one grouping over, with the couple each faces
/// (`docs/fundamentals.md` §10.11). `compile` runs a dance with a ring figure
/// this way after its earlier end trades and weave retry, on its own (never
/// with end crossing or the Ring of Power), and keeps it only if the whole
/// dance then compiles.
T withFacedOutRings<T>(T Function() body) =>
    runZoned(body, zoneValues: {_facedOutRingsKey: true});

/// Whether faced-out ring figures are read one grouping over (§10.11).
bool get facedOutRingsActive => Zone.current[_facedOutRingsKey] == true;

final Object _firstShadowsKey = Object();

/// Runs [body] with a figure naming shadows, where shadow pairs stand
/// together in both band phases, danced in the phase holding more first
/// shadows (S1, couples that started one grouping apart) before the shadows
/// the dance has named decide. Caller's Box calls the first shadow S1 and
/// the one beyond it S2; from Hudson's positioning-sheet note on Happy Jew
/// Queer (Caller's Box #18425, 2026-12-21): "The roll away is with shadow
/// S1, not S2". `compile` runs a dance this way only after its other last
/// resorts, and keeps it only if the whole dance then compiles: the
/// rulings that both phases is a guess and that remembered shadows decide
/// (user-ruled 2026-11-22 and 2026-11-23) still hold everywhere else.
/// Reading it as a last resort is the agent's call.
T withFirstShadows<T>(T Function() body) =>
    runZoned(body, zoneValues: {_firstShadowsKey: true});

/// Whether shadows figures prefer the first shadows' phase
/// ([withFirstShadows]).
bool get firstShadowsActive => Zone.current[_firstShadowsKey] == true;

final Object _neighboursHomeKey = Object();

/// Runs [body] with a figure naming `neighbors`, danced while the set stands
/// one grouping over before any progression, read back in the grouping the
/// dance started in (`docs/fundamentals.md` §10.12). `compile` runs a dance
/// with a top-level figure naming `neighbors` this way after its other last
/// resorts but the extra quarter turn (§8.5.6) and the shadows' grouping
/// (§10.15), together
/// with the earlier end trades (§10.7), and keeps it only if the whole dance
/// then compiles.
T withNeighboursHome<T>(T Function() body) =>
    runZoned(body, zoneValues: {_neighboursHomeKey: true});

/// Whether `neighbors` figures are read in the starting grouping (§10.12).
bool get neighboursHomeActive => Zone.current[_neighboursHomeKey] == true;

final Object _shadowPhaseKey = Object();

/// Runs [body] with the shadows' grouping reading on
/// (`docs/fundamentals.md` §10.15): after a figure naming shadows, the
/// retries `compile` makes from a figure's readings also try the set kept in
/// the shadows' grouping (`shadowPhaseReadingAfter`). `compile` runs a dance
/// with such a figure this way after the earlier last resorts, together
/// with the earlier end trades (§10.7), and before the ones of §10.17, and
/// keeps it only if the whole dance then compiles.
T withShadowPhaseKept<T>(T Function() body) =>
    runZoned(body, zoneValues: {_shadowPhaseKey: true});

/// Whether the shadows' grouping reading is on (§10.15).
bool get shadowPhaseKeptActive => Zone.current[_shadowPhaseKey] == true;

final Object _noWholeDanceRetriesKey = Object();

/// Runs [body] with `compile` making neither of its whole-dance retries, end
/// crossing (§10.8) and the Ring of Power (§10.9), nor its last resorts, an
/// end trade before an earlier figure than the one that refused (§10.7), a
/// Becket weave sending its ends out (§8.5.14), the faced-out ring
/// reading (§10.11), the neighbours-home reading (§10.12), the shadows'
/// grouping reading (§10.15), the nearest whole turn
/// (`extraQuarterWholeTurn`) and the turns into the centre column
/// (`turnIntoCentre`): the Caller's Box import tries every reading of a
/// dance without them first.
T withoutWholeDanceRetries<T>(T Function() body) =>
    runZoned(body, zoneValues: {_noWholeDanceRetriesKey: true});

final Object _swinglineStaplerKey = Object();

/// Runs [body] with the **Swingline Stapler** on (`docs/fundamentals.md`
/// §10.10), set to the way the starting line of four faces: `compile` starts
/// a dance whose last figure is a swing from where that swing, finishing
/// facing [facing], leaves the dancers of its improper start, a line of four
/// across the hall. The Caller's Box import tries a failed dance that starts
/// in a line of four through this once more, keeping it only if it then
/// compiles.
T withSwinglineStapler<T>(FaceDirection facing, T Function() body) =>
    runZoned(body, zoneValues: {_swinglineStaplerKey: facing});

/// The way the starting line faces when this code runs under the Swingline
/// Stapler (§10.10), or `null` when it does not.
FaceDirection? get swinglineStaplerFacing =>
    Zone.current[_swinglineStaplerKey] as FaceDirection?;

/// Whether `compile` may make its whole-dance retries here.
bool get wholeDanceRetriesAllowed =>
    Zone.current[_noWholeDanceRetriesKey] != true;

/// One figure from the taxonomy, with its parameters bound.
///
/// **Sealed** (`docs/architecture.md` §8.1, D5): the taxonomy is a closed set,
/// so no code outside this library may define a figure. Concrete figures live
/// in `lib/src/ops/figures/` as `part` files of this library — that is the only
/// way Dart permits a sealed hierarchy to span files, and the cost (their
/// imports must be declared here) is worth the guarantee that the operation set
/// cannot be extended behind the compiler's back.
///
/// Every figure is a **pure function of state**: [apply] never mutates its
/// input and never consults anything but the formation it is handed.
@immutable
sealed class Operation {
  const Operation();

  /// The registry key — the `move` field in the external JSON (§9).
  String get name;

  /// Extra hands four this *instance* requires beyond the base (§3.1, D7).
  ///
  /// Counted **per instance**, not per figure type: three expanding
  /// occurrences contribute `+3`. Most figures contribute `0`.
  int get hands4Contribution => 0;

  /// Whether this figure may carry the shared `progression` flag (§8.1).
  ///
  /// Tracked per the taxonomy's *progression-eligible* line. Enforcement — what
  /// the compiler should do when a dance flags a non-eligible figure — is not
  /// yet ruled on, so nothing currently reads this beyond diagnostics.
  bool get progressionEligible => false;

  /// Whether this figure **is** the dance's progression rather than merely
  /// carrying its flag.
  ///
  /// `slide_along_set` is one; `slice`, which dances one or two slides, a
  /// single-file `promenade` along the set, which dances one, and a diagonal
  /// `right_left_through`, which trades couples with the next hands four, as
  /// a diagonal half `hey` and a diagonal `pass_through` do, are the others: the figure's own displacement is what carries
  /// dancers on to the next couple, so flagging it as the progression names
  /// the movement that has already happened. Every other figure that
  /// re-bands the set — a figure danced with the next neighbours — is *not* a
  /// progression, so a progression flag on top of it advances the set a second
  /// time (§8.1). See [OperationInvocation.apply], which is where the
  /// difference is applied.
  bool get isItsOwnProgression => false;

  /// The steps this figure is danced in when it carries the progression flag,
  /// one per progression the flag spends.
  ///
  /// Almost every figure is one step, itself, so a flag on it is one
  /// progression. A `slice` back on the diagonal is two slides, and as the
  /// progression it is **two progressions** *(user-ruled 2026-11-23: "diagonal
  /// is double, straight back is single")*: [OperationInvocation] runs each
  /// step with its own change-over, exactly as two flagged slides would be,
  /// and the progression count advances once per step.
  List<Operation> get progressionSteps => [this];

  /// How many progressions a flag on this figure spends: what the distance
  /// count (`reachAfter`) advances by. One per [progressionSteps], except
  /// where a single step carries the set further, as a diagonal
  /// `right_left_through` does.
  int get progressionsSpent => progressionSteps.length;

  /// Whether this figure reads the wave offsets rather than needing them
  /// settled away first (`docs/fundamentals.md` §8.5.4).
  ///
  /// The test is the figure's **premise**, not its effect: a figure preserves
  /// the offsets only if it is danceable *while standing in a wave*. That is
  /// `balance` — balancing a wave is the ordinary thing to do in one —
  /// `stand_still`, `rory_o_more`, which has no meaning outside a wave at
  /// all, and an `allemande` or `shoulder_round` of a quarter or
  /// three-quarter amount, which turns a pair from the wave it stands in
  /// (§8.5.7). A [MirrorTurn] of such an amount keeps them only to refuse a
  /// short wave (§8.5.20). [ForwardAndBack] and [EnglishInPlace] leave the offsets for the
  /// next figure to settle, since they move nobody and name no shape the
  /// matrix holds. Others decide from the set they are handed
  /// ([keepsWaveOffsetsIn]).
  ///
  /// Moving nobody is not sufficient. `balance_the_ring` needs a ring of four
  /// with hands joined all the way round and `long_lines` is danced in the two
  /// side lines; neither shape is a wave, so the dancers must come out of one
  /// before either can begin, and both settle like any other figure.
  ///
  /// Every other figure is defined over the side columns and gets them — the
  /// wave figures included, since re-forming a wave from settled columns is
  /// what keeps two in a row from compounding their offsets.
  bool get preservesWaveOffsets => false;

  /// Whether [apply] keeps [formation]'s wave offsets for this figure rather
  /// than settling them first. [preservesWaveOffsets] for every figure but
  /// those whose premise depends on the set they are handed: a `pass_through`
  /// along the set from short waves walks forward out of them and keeps its
  /// columns, so it lands in short waves with the next couple (see
  /// [PassThrough]); a half `allemande` by the centres of a two-faced line
  /// turns where they stand (see [Allemande], `docs/fundamentals.md`
  /// §8.5.12), as do pairs already holding hands in short waves (§8.5.15);
  /// a `circle` of an odd number of eighths from centre long
  /// waves counts from them, settling them itself (see [Circle], §8.5.13);
  /// an odd-quarter `star_promenade` keeps the centre line it stands in
  /// (see [StarPromenade], §8.5.16); and a `right_left_through` across
  /// reads the long wave down the centre it stands in (see
  /// [RightLeftThrough], §8.5.17); and a `swing` that refuses from the
  /// settled set walks a dancer in the centre column forward to the side
  /// line it faces (see [Swing], §8.5.19).
  bool keepsWaveOffsetsIn(Formation formation) => preservesWaveOffsets;

  /// This figure with every quarter or three-quarter `allemande` in it that
  /// could turn a diagonal pair to the corners turning it into the centre
  /// column instead (`docs/fundamentals.md` §8.5.6), or `null` when it holds
  /// none: [Allemande.acrossIntoCentre], read through containers. `compile`'s
  /// last resort.
  Operation? get turnedIntoCentre => null;

  /// Whether this figure is danced from the long line down the centre
  /// (`docs/fundamentals.md` §8.5.16) or the long wave down the centre
  /// (§8.5.17) when the set stands in it. Only an odd-quarter
  /// [StarPromenade] from the line, and an odd-quarter [Allemande] by the
  /// wave's row pairs and a [RightLeftThrough] across when they hold right
  /// hands, are (a [Meanwhile] trading the wave's middle role, or turning
  /// each hands four into the wave or back out of it, is handled in its own
  /// [apply]); every
  /// other figure is refused there,
  /// since settling would read the line as wave offsets and strand the
  /// dancers in c2.
  bool readsCentreLine(Formation formation) => false;

  /// Whether the set stays grouped as this figure found the shadows, when it
  /// is danced with them one band phase over, rather than being handed back
  /// the phase it was given (see [_applyWithShadows]).
  ///
  /// Only [RollAway] does: the shadows trade places and stand side by side as
  /// the couples the next figures are danced with, so the hands fours follow
  /// them *(user's note on Roadkill, 2026-11-23: "after the roll-away,
  /// dancers are already standing with their shadows", rows 1 and 2 are a
  /// hands four with row 0 waiting out; the hands fours follow the dancers,
  /// user-ruled 2026-11-24)*. *(Agent's call, 2026-12-04: limited to the roll
  /// away. Keeping the phase after every shadows figure gained the same 13
  /// dances and 5 more but lost 39; after any shadows figure that leaves the
  /// side lines one lark and one robin only in its own phase, +17/-6.)*
  bool get keepsShadowPhase => false;

  /// The dancer sets this figure names, for the cross-hands-four resolution.
  ///
  /// Every figure carrying a `who` / `whom` / `who2` / `pair` parameter lists
  /// it here. [apply] uses them to decide whether the set has to be re-banded
  /// before the figure can run, and to check that the dancers the caller named
  /// really are standing where the figure needs them.
  ///
  /// `null` entries are ignored, so a figure with an optional set can list it
  /// without unwrapping.
  Iterable<WhoSet?> get dancerSets => const [];

  /// The distance this figure really reaches once [progressions] have run.
  ///
  /// A figure danced with the next neighbours reaches one grouping past its
  /// own, exactly as a diagonal `chain` does, so the set has to be sized with
  /// somewhere for it to reach (§3.1, D7). Counted separately from
  /// [hands4Contribution] so that a subclass overriding that one for its own
  /// reasons cannot accidentally drop it.
  ///
  /// The distance-named sets (`nextNeighbors`, `thirdNeighbors`, …) are
  /// **absolute**: they are fixed at the start of the dance and do not
  /// re-anchor as the set advances, so the couple a dancer called their next
  /// neighbours is still that same couple after a progression has carried the
  /// dancer to them. What changes is how far away they are — each progression
  /// closes the gap by one grouping, hence `distance - progressions`. Pass `0`
  /// for the reach measured from the start of the dance. (Read under
  /// `withNeighboursCountedAfterOpening`, each set's distance is one grouping
  /// more, for the whole dance.)
  ///
  /// `neighbors` is the single exception in the vocabulary, and it needs no
  /// arithmetic here because it carries no distance at all: it always means
  /// whoever is in the current hands four.
  ///
  /// A figure whose effective distance falls to zero is not reaching any more
  /// — the progression already delivered it — so it is danced in place.
  int reachAfter(int progressions) {
    var reach = 0;
    for (final set in dancerSets) {
      final distance = set?.distance;
      if (distance == null) continue;
      final effective = (distance - progressions).abs();
      if (effective > reach) reach = effective;
    }
    return reach;
  }

  /// Non-fatal observations this figure makes about [formation].
  ///
  /// The state-dependent counterpart to the engine's dance-level lints: an
  /// operation sees exactly one formation, which is enough for "this will do
  /// something the caller probably did not intend" but never for "this figure
  /// list is unbalanced". Returned warnings carry no `opIndex` — the engine
  /// stamps that, because only it knows where in the list this figure sits.
  ///
  /// Warnings never change the outcome, so this is not consulted by [apply]:
  /// a figure that has something to warn about still runs, unchanged.
  Iterable<Warning> lint(Formation formation) => const [];

  /// Checks whether this figure can run against [formation].
  ///
  /// Returns `null` when the figure may proceed, or the [OpError] explaining
  /// the refusal. Preconditions short-circuit the execution fold (§3.3): no
  /// `expected`/`actual` comparison is performed once one fails.
  OpError? checkPreconditions(Formation formation) => null;

  /// The figure's own transformation, run only after preconditions pass.
  ///
  /// Returns a [Result] rather than a bare [Formation] because some figures
  /// only discover an unresolvable dancer set part-way through the transform.
  @protected
  Result<Formation, OpError> perform(Formation formation);

  /// Runs this figure against [formation]: preconditions, then the transform.
  ///
  /// A figure naming only partners that is refused because they are not
  /// standing together is tried once more one band phase over, and on
  /// success the set is left in that phase (see the comment in the body).
  ///
  /// This does **not** apply progression end-normalization — that is the
  /// engine's job, driven by the per-invocation flag rather than by the figure
  /// (§3.2, §8.1).
  ///
  /// [progressions] is how many progressions the dance has already performed
  /// when this figure runs. It matters only to the distance-named dancer sets,
  /// which are anchored at the start of the dance rather than to the current
  /// hands four — see [reachAfter]. A figure that hands the set to a delegate
  /// naming its own distance set, after this method has stepped out for it,
  /// passes that set's distance here so that the delegate has none left to
  /// travel ([PassTheOcean]).
  ///
  /// A figure naming a **cross-hands-four** dancer set runs against the
  /// re-banded set rather than the one it was handed; see [_applyReaching].
  ///
  /// Wave offsets are settled first unless this figure [preservesWaveOffsets],
  /// so a figure defined over the side columns never has to know that the
  /// previous one left dancers standing between them (§8.5.4).
  Result<Formation, OpError> apply(
    Formation formation, {
    int progressions = 0,
  }) =>
      // A figure applied inside another's transform answers only for itself:
      // the shadow pairings it probes are not the enclosing figure's
      // ([watchShadowStrands]).
      unwatchedShadowStrands(
        () => _apply(formation, progressions: progressions),
      );

  /// The refusal of a figure danced while the set stands in the long line
  /// or wave down the centre (§8.5.16, §8.5.17), or `null` when it may run: settling would
  /// read the line as wave offsets and strand dancers in c2. Every override
  /// of [apply] that does not reach [_apply] before settling must ask it.
  Err<Formation, OpError>? _refusedInCentreLine(Formation formation) =>
      !readsCentreLine(formation) &&
          (standsInCentreLine(formation) || standsInWaveLine(formation))
      ? Err<Formation, OpError>(
          OpError(
            ErrorKind.unsupportedParam,
            '$name from the long line down the centre (§8.5.16, §8.5.17) is deferred',
          ),
        )
      : null;

  /// A refusal for any figure but a `pass_by` danced from the Celtic knot's
  /// line down the set (§8.5.18), which no rule settles; `null` otherwise.
  /// The knot's quarters are read in [Meanwhile.apply], and its line across
  /// the set settles onto the sides ([settleCelticKnot]).
  Err<Formation, OpError>? _inCelticKnot(Formation formation) =>
      this is! PassBy && standsInCelticKnotDown(formation)
      ? Err<Formation, OpError>(
          OpError(
            ErrorKind.unsupportedParam,
            '$name from the Celtic knot line down the set (§8.5.18) is '
            'deferred',
          ),
        )
      : null;

  Result<Formation, OpError> _apply(
    Formation formation, {
    required int progressions,
  }) {
    if (_inCelticKnot(formation) case final refused?) return refused;
    // A pass by in a knot line passes the line's own pairs where they stand
    // (§8.5.18): no reach, shadow grouping or retry one band phase over,
    // which would hand it the set in a phase where the line is not read.
    if (this is PassBy && standsInCelticKnot(formation)) {
      return perform(formation);
    }
    formation = settleCelticKnot(formation) ?? formation;
    if (_refusedInCentreLine(formation) case final refused?) return refused;
    final settled = keepsWaveOffsetsIn(formation)
        ? formation
        : normalizeWaveOffsets(formation);
    final reaching = _reachingSets();
    if (reaching.length > 1) {
      // Re-banding puts the set into one phase, so it can satisfy one distance.
      // A figure naming two would have to be danced in two places at once.
      return Err<Formation, OpError>(
        OpError(
          ErrorKind.unresolvableDancerSet,
          '$name names ${reaching.map((set) => set.key).join(' and ')}, which '
          'reach different groupings; a figure can only be danced in one',
        ),
      );
    }
    // A figure naming a distance set and shadows (a square through with the
    // shadows, then the next neighbours): where you meet your shadows depends
    // on the progression, so there is no rule tying the two sets together to
    // refuse on *(user-ruled 2026-11-22)*. The agent's call, following from
    // that: the distance picks the phase, the shadows phase rule is not
    // applied, and the figure's own `who` checks still are.
    if (reaching.isNotEmpty) {
      return _applyReaching(settled, reaching.single, progressions);
    }
    if (dancerSets.contains(WhoSet.shadows)) {
      return _applyWithShadows(settled);
    }

    // A figure naming partners finds its hands fours by where they stand: if
    // they are not together in the grouping the set is in, it is danced one
    // band phase over, and the set stays grouped that way for the figures
    // after it *(user-ruled 2026-11-24: the hands fours follow the dancers,
    // and the grouping is found by where they stand, never by moving
    // anyone)*. The agent's calls: the current grouping is tried first, and
    // its refusal is the one reported when neither works; only a pairing
    // refusal (`whoMismatch`) is retried; and only a figure naming partners
    // and nothing else. `neighbors` is read from couple numbers, so one
    // phase over it would accept the next neighbours in their place, and
    // allowing it gained no dance.
    final here = _tryIn(settled);
    // Under the Ring of Power a pass through along the set walks everyone
    // into the other ring, so the set changes phase after it (§10.9,
    // Elevenses: after "Pass through along" with the neighbours, the ends
    // are out and the next circle is with N2).
    if (here is Ok<Formation, OpError>) {
      if (!(_ringOfPower && _walksOn)) return here;
      // A pass that kept a wave's columns leaves the couples it walked out
      // to an end of the set in its offsets; outside every hands four in the
      // new phase, they settle back to the side lines (from review).
      return here.map(
        (walked) => keepsWaveOffsetsIn(formation)
            ? settleOutsideBands(toggleBandPhase(walked))
            : toggleBandPhase(walked),
      );
    }
    if (!_namesPartners || !_isPairingRefusal(here)) return here;
    final otherPhase = toggleBandPhase(settled);
    // With no hands four in the other phase, nothing would be danced there.
    if (handsFourBands(otherPhase).isEmpty) return here;
    final over = _tryIn(otherPhase);
    return over is Ok<Formation, OpError> ? over : here;
  }

  /// Whether this figure is a pass through along the set, which under the
  /// Ring of Power (§10.9) walks the dancers into the other ring.
  bool get _walksOn =>
      this is PassThrough && (this as PassThrough).dir == Direction.along;

  /// Whether partners are the only set this figure names (stated, or the
  /// parser's default when the record names no one): the one pairing that is
  /// the same two dancers whichever grouping they stand in. A figure that
  /// also names another set is not retried, since that set would be read in
  /// a grouping nobody chose for it.
  bool get _namesPartners {
    final named = dancerSets.whereType<WhoSet>().toSet();
    return named.length == 1 && named.single == WhoSet.partners;
  }

  /// Whether [result] is a refusal because the named dancers are not the
  /// ones standing together, the only refusal another grouping can answer.
  static bool _isPairingRefusal(Result<Formation, OpError> result) =>
      result is Err<Formation, OpError> &&
      result.error.kind == ErrorKind.whoMismatch;

  /// Checks and dances this figure with [phase]'s hands fours, as they stand.
  Result<Formation, OpError> _tryIn(Formation phase) {
    final failure = checkPreconditions(phase);
    if (failure != null) return Err<Formation, OpError>(failure);
    return perform(phase);
  }

  /// Runs a figure that names dancers a stated distance along the set.
  ///
  /// Reaching is **transient**: the figure steps out into the band phase where
  /// the named couples stand together, dances there, and hands back the phase
  /// it was given. Every band-scoped resolver inside it then pairs the right
  /// dancers without knowing anything about it. Under the Ring of Power
  /// (`docs/fundamentals.md` §10.9) it is not: the set stays in the phase it
  /// reached, and only a pass through along the set changes it.
  ///
  /// **Which phase is fixed by the parity of the distance**, not by toggling
  /// from wherever the set happens to be. The band grid has exactly two phases,
  /// so each grouping travelled along the set moves the boundaries once and
  /// only the parity survives: an odd distance is danced one phase over, an
  /// even one in the phase the figure was handed. Deriving it from the distance
  /// rather than from the set's history is what lets a figure list *retrace* —
  /// a grand right and left goes out to the fourth neighbours and comes back
  /// past the third and the second, and each of those figures has to land in
  /// the phase its own label names rather than one further on.
  ///
  /// The distance left after [progressions] have been taken off it sizes the
  /// reach and picks the phase, because the named couples never move in the
  /// labelling — the dancer does. The couples met must still have started the
  /// named distance apart, counted from original places
  /// (`crossHandsFourRefusal`, user-ruled 2026-12-02). When that leaves
  /// nothing to travel the figure is danced in place, with no phase shift and
  /// no cross-hands-four check, because the couples it names are the ones
  /// already standing there.
  Result<Formation, OpError> _applyReaching(
    Formation formation,
    WhoSet who,
    int progressions,
  ) {
    final distance = who.distance! - progressions;
    var stepsOut = distance.isOdd;
    var shifted = stepsOut ? toggleBandPhase(formation) : formation;

    if (distance != 0) {
      var unreachable = crossHandsFourRefusal(
        formation,
        shifted,
        who,
        name,
        distance: distance,
      );
      // Under the Ring of Power the set may already stand in the ring a
      // reach found, so the parity from the phase it was handed can point
      // at the wrong one. The figure is then danced in the other phase when
      // the couples it names stand together there, as the hands fours follow
      // the dancers *(agent's call, 2026-12-02)*. There the couples must have
      // started the set's own distance apart, counted from their original
      // places *(user-ruled 2026-12-02: N2, N3 and N4 are always indexed from
      // dancers' original places)*, so a set already progressed past can
      // never stand in for the one named.
      if (unreachable != null &&
          _ringOfPower &&
          unreachable.kind == ErrorKind.whoMismatch) {
        final other = toggleBandPhase(shifted);
        if (handsFourBands(other).isNotEmpty &&
            crossHandsFourRefusal(
                  formation,
                  other,
                  who,
                  name,
                  distance: who.distance,
                ) ==
                null) {
          shifted = other;
          stepsOut = !stepsOut;
          unreachable = null;
        }
      }
      if (unreachable != null) return Err<Formation, OpError>(unreachable);
    }
    // Under the Ring of Power the set stays in the ring it reached *(user-
    // ruled 2026-12-02, The Hobbit: after the N0 allemande the women's
    // allemande, partner swing and circle are danced with N0)*. A pass
    // through along the set walks everyone into the other ring, so after one
    // the set changes phase, which hands it back after a reach ("Dancers
    // only return to their true original neighbors after figure 7, when they
    // pass through").
    final handBack = _ringOfPower ? _walksOn : stepsOut;

    // End crossing (§10.8) reaches forward only: the end dancers in an N0
    // figure stand, as they always have *(agent's call, 2026-12-01: crossing
    // them too lost 4 dances and gained none)*.
    final atEnds = distance > 0 && _endCrossing
        ? _endCrossingPairs(formation, shifted, who)
        : const <DancerPair>[];
    return _tryGuardingShadowMemory(shifted)
        .map((next) => next.withUpdates(_danceAtEnds(next, atEnds)))
        .flatMap(
          (next) => handBack && standsInTwoFacedLine(next)
              ? Err<Formation, OpError>(
                  twoFacedLineRegrouped(
                    name,
                    'the set is handed back to its own hands fours',
                  ),
                )
              : Ok<Formation, OpError>(next),
        )
        .map((next) => handBack ? toggleBandPhase(next) : next)
        .map(
          // A swing with the couples at a distance is where the end couples
          // leave the dance: they go out and change over there, as at a
          // progression *(user-ruled 2026-12-01, Vote With Your Feet: "B and
          // I are waiting out at this point")*.
          (next) => this is Swing && _crossesAtAnEnd(next, atEnds)
              ? applyEndNormalization(next, servedRound: const {})
              : next,
        );
  }

  /// The pairs of dancers who, under end crossing (§10.8), dance this figure
  /// with each other because nobody stands at its distance from them: every
  /// dancer [who] names in [shifted], the set as the figure is danced, is
  /// already paired. Only [formation]'s dancer keys are read.
  ///
  /// - An end row outside every hands four, whether the re-banding left it
  ///   there or its couple is waiting out, holds a **couple**: they dance
  ///   with each other, across the set *(user-ruled
  ///   2026-12-01: "next neighbors are your partner while you're waiting
  ///   out"; Vote With Your Feet, "Couple B pulls by at the top")*.
  /// - Inside a hands four, an unpaired dancer dances with the unpaired dancer
  ///   of the other role on the **same side**, along it *(user-ruled
  ///   2026-12-01, Vote With Your Feet's third pass: "Couples B and D then
  ///   pull by at the top")*.
  ///
  /// Each pair is listed lark first.
  static List<DancerPair> _endCrossingPairs(
    Formation formation,
    Formation shifted,
    WhoSet who,
  ) {
    final paired = {
      for (final pair in whoPairsInSet(shifted, who)) ...[pair.a, pair.b],
    };
    final unpaired = [
      for (final id in formation.dancers.keys)
        if (!paired.contains(id)) id,
    ];
    final left = unpaired.toSet();
    final pairs = <DancerPair>[];
    void take(DancerId lark, DancerId robin) {
      pairs.add((a: lark, b: robin));
      left
        ..remove(lark)
        ..remove(robin);
    }

    for (final lark in unpaired.where((id) => id.role == Role.lark)) {
      final row = shifted.stateOf(lark).row;
      if (handsFourBandContaining(shifted, row) != null) continue;
      final partner = DancerId(lark.coupleIndex, Role.robin);
      if (left.contains(partner) && shifted.stateOf(partner).row == row) {
        take(lark, partner);
      }
    }
    for (final lark in unpaired.where((id) => id.role == Role.lark)) {
      if (!left.contains(lark)) continue;
      final at = shifted.stateOf(lark);
      final band = handsFourBandContaining(shifted, at.row);
      if (band == null) continue;
      for (final robin in left.where((id) => id.role == Role.robin).toList()) {
        final there = shifted.stateOf(robin);
        if (there.col != at.col) continue;
        if (handsFourBandContaining(shifted, there.row) != band) continue;
        take(lark, robin);
        break;
      }
    }
    return pairs;
  }

  /// Whether [pairs] holds a couple standing together in an end row of
  /// [formation]: the couples a reaching swing sends out.
  static bool _crossesAtAnEnd(Formation formation, List<DancerPair> pairs) =>
      pairs.any((pair) {
        final row = formation.stateOf(pair.a).row;
        return pair.a.coupleIndex == pair.b.coupleIndex &&
            formation.stateOf(pair.b).row == row &&
            (row == 0 || row == formation.lastRow);
      });

  /// The new states of [pairs] (from [_endCrossingPairs]) after dancing this
  /// figure with each other, or none for a figure that leaves them where
  /// they stand. `pull_by`, an allemande of a half turn, `box_the_gnat` and
  /// `pass_through` move them (`docs/fundamentals.md` §10.8).
  Map<DancerId, DancerState> _danceAtEnds(
    Formation formation,
    List<DancerPair> pairs,
  ) => const {};

  /// [pairs] with their places traded and their facing kept, as a pull by or
  /// a half turn leaves them.
  static Map<DancerId, DancerState> _traded(
    Formation formation,
    List<DancerPair> pairs,
  ) {
    final swapped = swapPairs(formation, pairs);
    return {
      for (final pair in pairs) ...{
        pair.a: swapped.stateOf(pair.a),
        pair.b: swapped.stateOf(pair.b),
      },
    };
  }

  /// Runs a figure that names `shadows`.
  ///
  /// A dancer's shadows stand in a neighbouring hands four, so whether they
  /// are together depends on the dance so far, not on a fixed distance. The
  /// rule is to pair whoever is standing next to you, and refuse if there is
  /// no one or more than one choice *(user-ruled 2026-11-22)*, which is how
  /// `swing` already treats every set.
  ///
  /// How that is carried out is the agent's call (`docs/taxonomy.md`,
  /// "Shadows"): the choices are the two **band phases**, the figure is danced
  /// in the one in which **every** hands four holds a shadow pair, and the
  /// phase it was given is handed back, as [_applyReaching] does, unless the
  /// figure [keepsShadowPhase] (a roll away with the shadows). Neither
  /// phase is `whoMismatch`; both is `unresolvableDancerSet`, unless the
  /// shadows the dance has already named pick one ([_identityPicksCurrent]).
  /// The pairs danced are remembered on each dancer that has no shadow yet.
  Result<Formation, OpError> _applyWithShadows(Formation formation) {
    final over = toggleBandPhase(formation);
    final here = _shadowsStandTogether(formation);
    final there = _shadowsStandTogether(over);
    if (here && there) {
      // Both phases have shadow pairs. Under the first-shadows last resort
      // the phase holding more first shadows (S1) is danced
      // ([withFirstShadows]).
      if (firstShadowsActive) {
        final firstHere = _firstShadowPairs(formation);
        final firstOver = _firstShadowPairs(over);
        if (firstHere != firstOver) {
          final pickHere = firstHere > firstOver;
          return _danceShadows(
            pickHere ? formation : over,
            handBack: !pickHere,
          );
        }
      }
      // Otherwise the shadows the dance has already named decide, when they
      // pick one *(user-ruled 2026-11-23)*.
      final current = _identityPicksCurrent(formation, over);
      if (current != null) {
        return _danceShadows(current ? formation : over, handBack: !current);
      }
      return Err<Formation, OpError>(
        OpError(
          ErrorKind.unresolvableDancerSet,
          '$name names shadows, and shadow pairs stand together in both band '
          'phases; which pairs dance would be a guess',
        ),
      );
    }
    if (!here && !there) {
      return Err<Formation, OpError>(
        OpError(
          ErrorKind.whoMismatch,
          '$name names shadows, but no band phase has a shadow pair standing '
          'together in every hands four',
        ),
      );
    }
    return _danceShadows(here ? formation : over, handBack: !here);
  }

  /// How many shadow pairs this figure would dance in [formation] that are
  /// first shadows (S1): couples that started one grouping apart.
  int _firstShadowPairs(Formation formation) => _shadowPairsDanced(formation)
      .where((pair) => (homeGrouping(pair.a) - homeGrouping(pair.b)).abs() == 1)
      .length;

  /// Whether this figure, handed [formation], dances its shadows one band
  /// phase over and hands the set back ([_applyWithShadows]): it names
  /// shadows and no distance set, does not keep the shadows' phase
  /// ([keepsShadowPhase]), and the shadows stand together only one phase
  /// over, or in both with the remembered shadows picking that one. Read by
  /// the shadows' grouping retry (`docs/fundamentals.md` §10.15). Settled as
  /// [apply] settles it, apart from a Celtic knot, which no shadows figure
  /// dances from.
  bool handsBackShadowPhase(Formation formation) {
    if (!dancerSets.contains(WhoSet.shadows) || keepsShadowPhase) return false;
    if (_reachingSets().isNotEmpty) return false;
    final settled = keepsWaveOffsetsIn(formation)
        ? formation
        : normalizeWaveOffsets(formation);
    final over = toggleBandPhase(settled);
    final here = _shadowsStandTogether(settled);
    final there = _shadowsStandTogether(over);
    if (here && there) return _identityPicksCurrent(settled, over) == false;
    return there && !here;
  }

  /// Dances a shadows figure in [phase], remembering who danced as shadows,
  /// and toggles the phase back afterwards when [handBack].
  Result<Formation, OpError> _danceShadows(
    Formation phase, {
    required bool handBack,
  }) {
    final pairs = _shadowPairsDanced(phase);
    final danced = _tryGuardingShadowMemory(
      phase,
    ).map((next) => _remember(next, pairs));
    // A roll away with the shadows leaves them standing as the new couples
    // across the set from each other, so the set stays grouped with them
    // (see [keepsShadowPhase]).
    if (!handBack || keepsShadowPhase) return danced;
    return danced
        .flatMap(
          (next) => standsInTwoFacedLine(next)
              ? Err<Formation, OpError>(
                  twoFacedLineRegrouped(
                    name,
                    'the set is handed back from the shadows\' grouping',
                  ),
                )
              : Ok<Formation, OpError>(next),
        )
        .map(toggleBandPhase);
  }

  /// Which band phase holds the shadows the dance has already named, when
  /// shadow pairs stand together in both: the one in which no dancer stands
  /// in a hands four apart from their remembered [DancerState.shadow], given
  /// that some remembered pair stands together in it. `null` when that does
  /// not pick exactly one phase, or nobody has a shadow yet.
  static bool? _identityPicksCurrent(Formation here, Formation over) {
    final fitsHere = _keepsShadowsTogether(here);
    final fitsOver = _keepsShadowsTogether(over);
    if (fitsHere == fitsOver) return null;
    return fitsHere;
  }

  /// Whether [formation]'s hands fours keep every remembered shadow pair
  /// together, with at least one such pair in them.
  static bool _keepsShadowsTogether(Formation formation) {
    final bandOf = <DancerId, int>{};
    final bands = handsFourBands(formation);
    for (var i = 0; i < bands.length; i++) {
      for (final row in [bands[i].topRow, bands[i].bottomRow]) {
        for (final id in formation.dancersInRow(row)) {
          bandOf[id] = i;
        }
      }
    }
    var together = 0;
    for (final MapEntry(key: id, value: band) in bandOf.entries) {
      final shadow = formation.stateOf(id).shadow;
      if (shadow == null) continue;
      final shadowBand = bandOf[shadow];
      if (shadowBand == null) continue;
      if (shadowBand != band) return false;
      together++;
    }
    return together > 0;
  }

  /// Checks and dances this figure in [phase], refusing it when any shadows
  /// pairing it asks for leaves dancers stranded by the remembered pairs
  /// ([watchShadowStrands], [shadowMemoryStrandsDancers]).
  ///
  /// *(User-ruled 2026-11-24, for a remembered pair beside each other at an
  /// end with partners across: refuse, rather than break the pair or leave the
  /// couple idle.)* The agent's calls: it is checked only where a remembered
  /// pair stands beside each other ([shadowMemoryStrandsDancers]), and only
  /// for figures that ask for shadow pairs, so `swing` and `promenade`, which
  /// pair by side column, and figures that only read positions are not
  /// refused by it. The stranding refusal is reported ahead of the figure's
  /// own refusal, since a figure's count check would otherwise report it as a
  /// shortfall, but never ahead of a deferral (`unsupportedParam`).
  Result<Formation, OpError> _tryGuardingShadowMemory(Formation phase) {
    ({int topRow, int bottomRow})? stranded;
    final result = watchShadowStrands(
      () => _tryIn(phase),
      (topRow, bottomRow) =>
          stranded ??= (topRow: topRow, bottomRow: bottomRow),
    );
    final band = stranded;
    if (band == null) return result;
    // A deferral stays a deferral: the stranding refusal replaces a success or
    // the figure's own refusal, never an unsupported parameter.
    if (result case Err(error: OpError(kind: ErrorKind.unsupportedParam))) {
      return result;
    }
    return Err<Formation, OpError>(
      OpError(
        ErrorKind.unresolvableDancerSet,
        '$name names shadows, but in the hands four at rows '
        '${band.topRow}-${band.bottomRow} keeping the shadows the dance '
        'remembers together would leave dancers with no one to dance with',
      ),
    );
  }

  /// The shadow pairs this figure dances in [formation]'s hands fours, which
  /// are the pairs it remembers.
  ///
  /// The figures that pair by side column (`swing`, `promenade`) take a pair
  /// side by side in a column first, then pair the rest first match first;
  /// every other figure pairs as [resolveWhoPairs] does, which is how it
  /// chooses who dances. At an end with nobody out the shadow wraps to the
  /// neighbour, so a dancer can match someone across the set as well as the
  /// dancer beside them, and the two readings differ there; each figure
  /// remembers the pairs it actually danced *(agent's call, 2026-11-24)*.
  List<({DancerId a, DancerId b})> _shadowPairsDanced(Formation formation) =>
      switch (this) {
        Swing() || Promenade() => _shadowPairs(formation),
        RollAway(whom: WhoSet.shadows) when firstShadowsActive =>
          RollAway.firstShadowRollPairs(formation) ??
              _bandShadowPairs(formation),
        _ => _bandShadowPairs(formation),
      };

  /// The shadow pairs standing in each hands four of [formation].
  List<({DancerId a, DancerId b})> _bandShadowPairs(Formation formation) => [
    for (final band in handsFourBands(formation))
      ...resolveWhoPairs(
        formation,
        WhoSet.shadows,
        topRow: band.topRow,
        bottomRow: band.bottomRow,
      ),
  ];

  /// The shadow pairs standing together in [formation]'s hands fours, side
  /// columns first.
  static List<({DancerId a, DancerId b})> _shadowPairs(Formation formation) {
    final pairs = <({DancerId a, DancerId b})>[];
    for (final band in handsFourBands(formation)) {
      final taken = <DancerId>{};
      for (final col in const [0, kColumnCount - 1]) {
        final a = formation.dancerAt(Position(band.topRow, col));
        final b = formation.dancerAt(Position(band.bottomRow, col));
        if (a == null || b == null) continue;
        if (!whoMatches(formation, a, b, WhoSet.shadows)) continue;
        pairs.add((a: a, b: b));
        taken.addAll([a, b]);
      }
      final rest = [
        for (final row in [band.topRow, band.bottomRow])
          for (final id in formation.dancersInRow(row))
            if (!taken.contains(id)) id,
      ];
      for (var i = 0; i < rest.length; i++) {
        if (taken.contains(rest[i])) continue;
        for (var j = i + 1; j < rest.length; j++) {
          if (taken.contains(rest[j])) continue;
          if (!whoMatches(formation, rest[i], rest[j], WhoSet.shadows)) {
            continue;
          }
          pairs.add((a: rest[i], b: rest[j]));
          taken.addAll([rest[i], rest[j]]);
          break;
        }
      }
    }
    return pairs;
  }

  /// [formation] with each dancer in [pairs] remembering the other as their
  /// shadow, unless they already have one: the first shadow a dance names is
  /// the one it keeps *(user-ruled 2026-11-23)*.
  static Formation _remember(
    Formation formation,
    List<({DancerId a, DancerId b})> pairs,
  ) {
    final changes = <DancerId, DancerState>{};
    for (final pair in pairs) {
      for (final (id, other) in [(pair.a, pair.b), (pair.b, pair.a)]) {
        final state = formation.stateOf(id);
        if (state.shadow == null) changes[id] = state.copyWith(shadow: other);
      }
    }
    return formation.withUpdates(changes);
  }

  /// Whether every hands four of [formation] holds at least one shadow pair.
  static bool _shadowsStandTogether(Formation formation) {
    final bands = handsFourBands(formation);
    return bands.isNotEmpty &&
        bands.every(
          (band) => resolveWhoPairs(
            formation,
            WhoSet.shadows,
            topRow: band.topRow,
            bottomRow: band.bottomRow,
          ).isNotEmpty,
        );
  }

  /// The distinct cross-hands-four sets this figure names, empty for a figure
  /// that stays inside its own hands four.
  Set<WhoSet> _reachingSets() => {
    for (final set in dancerSets)
      if (set != null && set.isCrossHandsFour) set,
  };

  @override
  String toString() => name;
}
