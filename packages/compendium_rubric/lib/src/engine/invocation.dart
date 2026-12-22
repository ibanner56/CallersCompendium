import 'package:meta/meta.dart';

import '../domain/couple_number.dart';
import '../domain/formation.dart';
import '../geometry/geometry.dart';
import '../ops/diagnostics.dart';
import '../ops/operation.dart';
import '../ops/transforms.dart';
import 'end_normalization.dart';
import 'result.dart';

/// One entry in a dance's figure list: a bound [Operation] plus the shared
/// per-invocation `progression` flag (`docs/architecture.md` §8.1, D5).
///
/// The flag lives here rather than on [Operation] because it is *not* a
/// property of the figure — the same figure progresses in one dance and not in
/// another. This type expresses §3.2's ordering: the operation's own transform
/// runs first, and end-normalization runs after it. The one exception is a
/// **held** progression ([applyHolding]), whose change-over `FigureFold` runs
/// after a later figure instead.
/// The dancers of a four-facing-four hands eight a figure is danced by
/// (`docs/fundamentals.md` §13), from the Caller's Box's bracketed group
/// ("[All eight]", "[Center four]").
enum EightGroup {
  /// All eight, around the ring of eight.
  allEight('allEight'),

  /// The four dancers either side of the empty centre column.
  centreFour('centreFour'),

  /// The four dancers at the ends of the lines, c0 and c4.
  endFour('endFour'),

  /// Each group of four on its own, dancing along the set a figure the
  /// Duple Improper reading dances across it: a ladies chain to the opposite
  /// neighbour, from one line of four to the other. It is danced with the
  /// group of four turned a quarter, and turned back after it.
  alongTheSet('alongTheSet'),

  /// The four larks of the hands eight, starring in the middle of it.
  role1s('role1s'),

  /// The four robins of the hands eight, starring in the middle of it.
  role2s('role2s'),

  /// Each dancer with their trail buddy: the centre pair and the end pair of
  /// each row, each danced as the couple they stand as.
  trailBuddies('trailBuddies'),

  /// Each dancer with their first corner, C1: the dancer beside them who is
  /// not their partner. For the ends of the lines that is the dancer in the
  /// same column; for the centre four, their opposite-role trail buddy
  /// *(Hudson, 2026-12-21)*. The figure names them as neighbours.
  firstCorners('firstCorners'),

  /// Each dancer with their opposite, the second corner C2: the dancer of
  /// the other role who is neither their partner, their first corner, nor
  /// their partner's first corner's partner *(Hudson, 2026-12-21)*, read
  /// from where they stand. At the start that is diagonally across the
  /// hands eight; a figure with them needs them side by side.
  /// Named `opposites` as the taxonomy names C2, since its `secondCorners`
  /// is the English country dance's second corner, another relationship.
  opposites('opposites'),

  /// Each dancer with their third corner, C3: their partner's first
  /// corner's partner. For the ends of the lines that is their opposite-role
  /// trail buddy; for the centre four, the dancer in the same column
  /// *(Hudson, 2026-12-21)*. The figure names them as neighbours.
  thirdCorners('thirdCorners');

  const EightGroup(this.key);

  /// The key a dance record carries.
  final String key;

  static EightGroup? fromKey(String key) {
    for (final value in values) {
      if (value.key == key) return value;
    }
    return null;
  }
}

@immutable
class OperationInvocation {
  const OperationInvocation(
    this.operation, {
    this.progression = false,
    this.group,
  });

  /// Which dancers of a four-facing-four hands eight dance this figure
  /// (`docs/fundamentals.md` §13), or `null` for each group of four on its
  /// own. Read only in a four-facing-four dance.
  final EightGroup? group;

  final Operation operation;

  /// When `true`, this is *the* progression: after the figure's own transform,
  /// the §10.2 end-normalization is applied.
  ///
  /// Progression is never inferred from matrix state (§10.1) — only this flag
  /// triggers it.
  final bool progression;

  /// The registry key of the underlying figure.
  String get name => operation.name;

  /// Runs the figure and, when flagged, the end-normalization that follows it.
  ///
  /// The served-round list is read from [formation] — the state *before* the
  /// figure ran — so that a figure which sets waiting-out state itself does not
  /// have that work undone by the change-over it triggers.
  ///
  /// [progressions] is the number the dance has already performed, which the
  /// distance-named dancer sets are measured against (see [Operation.reachAfter]).
  ///
  /// **A figure that reached along the set advances it twice.** Stepping out to
  /// dance with a couple further along the set is itself movement along the
  /// set, and a progression flag on top of that names more, so a flagged
  /// reaching figure finishes one phase past where an ordinary one would.
  /// `slide_along_set` (like `slice` and a single-file `promenade` along the
  /// set) is exempt because the slide *is* the progression
  /// ([Operation.isItsOwnProgression]): its displacement is the movement the
  /// flag names, so counting it twice would undo it. A figure whose reach has
  /// been closed to nothing by earlier progressions did not step out at all,
  /// so it does not qualify either.
  ///
  /// **A figure danced in several progression steps spends one progression per
  /// step** ([Operation.progressionSteps]): a flagged diagonal `slice` runs as
  /// two flagged slides, each with its own change-over *(user-ruled
  /// 2026-11-23)*.
  Result<Formation, OpError> apply(
    Formation formation, {
    int progressions = 0,
  }) {
    if (_steps case final steps?) {
      return _applySteps(steps, formation, progressions);
    }
    return _dancedToChangeOver(
      formation,
      progressions,
    ).map((next) => _finish(formation, next, progressions));
  }

  /// [_danced], refused when the figure is flagged and leaves a gate's
  /// two-faced line standing: its change-over would re-group the set under
  /// the line (`docs/fundamentals.md` §8.5.12). *(Agent's call.)* So is one
  /// that leaves the long wave down the centre (§8.5.17) or a Celtic knot
  /// line (§8.5.18) standing.
  Result<Formation, OpError> _dancedToChangeOver(
    Formation formation,
    int progressions,
  ) => _danced(formation, progressions).flatMap(
    (next) => !progression
        ? Ok<Formation, OpError>(next)
        : standsInTwoFacedLine(next)
        ? Err<Formation, OpError>(
            twoFacedLineRegrouped(
              operation.name,
              'the progression changes the set over',
            ),
          )
        // The change-over would re-band the set under the long wave down
        // the centre, whose cells are read from the bands it was formed in
        // (§8.5.17). *(Agent's call, from review.)*
        : standsInWaveLine(next)
        ? Err<Formation, OpError>(
            OpError(
              ErrorKind.unsupportedParam,
              '${operation.name} as the progression into the long wave down '
              'the centre (§8.5.17) is deferred',
            ),
          )
        // So would a Celtic knot line, read from its bands too (§8.5.18).
        : standsInCelticKnot(next)
        ? Err<Formation, OpError>(
            OpError(
              ErrorKind.unsupportedParam,
              '${operation.name} as the progression into a Celtic knot line '
              '(§8.5.18) is deferred',
            ),
          )
        : Ok<Formation, OpError>(next),
  );

  /// The figure's own transform. A flagged figure is danced knowing its
  /// change-over follows (`docs/fundamentals.md` §10.2.4).
  Result<Formation, OpError> _danced(Formation formation, int progressions) =>
      progression
      ? asChangeOver(
          () => operation.apply(formation, progressions: progressions),
        )
      : operation.apply(formation, progressions: progressions);

  /// How many progressions this entry spends: none unflagged, otherwise
  /// [Operation.progressionsSpent].
  int get progressionCount => progression ? operation.progressionsSpent : 0;

  /// The steps of a flagged figure that spends more than one progression, or
  /// `null` for every other entry.
  List<Operation>? get _steps {
    if (!progression) return null;
    final steps = operation.progressionSteps;
    return steps.length > 1 ? steps : null;
  }

  /// Runs each step as its own flagged figure, the distance count advancing
  /// after each one.
  static Result<Formation, OpError> _applySteps(
    List<Operation> steps,
    Formation formation,
    int progressions,
  ) {
    Result<Formation, OpError> state = Ok(formation);
    for (var i = 0; i < steps.length; i++) {
      final step = OperationInvocation(steps[i], progression: true);
      state = state.flatMap(
        (current) => step.apply(current, progressions: progressions + i),
      );
    }
    return state;
  }

  /// [apply], except that a progression with nobody to step out yet is
  /// **held** rather than spent.
  ///
  /// The end-normalization a progression runs (`docs/fundamentals.md` §10.2)
  /// needs a whole couple standing in an end row. A Becket dance that
  /// progresses on a diagonal `chain` or a `pass_through` along the set has
  /// not brought one there yet: the robins have moved on, but the couples
  /// only stand together at the ends a figure or two later. Run there, the
  /// change-over would mark nobody and the progression would be lost. Held,
  /// it finishes on the first later figure that leaves a whole couple at an
  /// end; see [finishHeldProgression] and `FigureFold`. *(User-ruled
  /// 2026-11-23, in every formation: the test is only whether a whole couple
  /// stands at an end.)*
  ///
  /// When the result's `held` is `true`, its formation is the figure's own
  /// transform with no change-over applied, and the caller owes one
  /// progression. Otherwise this is exactly [apply].
  ///
  /// Only an ordinary figure is held. A figure that is its own progression
  /// decides its own waiting-out state, and a figure that reached along the
  /// set finishes a phase further on, which a later change-over could not
  /// reproduce; both finish where they are, as before. *(Agent's call,
  /// 2026-11-23: neither shape needed holding in the corpus measured.)*
  ///
  /// A figure danced in several progression steps is never held: each step is
  /// its own progression, run as [apply] runs it.
  ///
  /// Nor is a flagged `petronella` in a Becket set whose end rows hold a
  /// lark and a robin of two couples: its change-over marks that pair
  /// waiting out instead (`docs/fundamentals.md` §10.2.3).
  Result<({Formation formation, bool held}), OpError> applyHolding(
    Formation formation, {
    int progressions = 0,
    // Couples an unflagged figure re-banding the set sent out since the last
    // change-over: they have not served a round (fundamentals §10.3.2).
    Set<int> notServed = const {},
    // A change-over that sends nobody out (fundamentals §10.14).
    bool staysIn = false,
    // Whether the figure is danced one grouping over, where the caller read
    // that off the set rather than from its reach (fundamentals §10.14).
    bool? reached,
  }) {
    final reaches = reached ?? _reached(progressions);
    if (_steps case final steps?) {
      return _applySteps(
        steps,
        formation,
        progressions,
      ).map((next) => (formation: next, held: false));
    }
    // An unflagged figure has no change-over to see and is never held.
    if (!progression) {
      return operation
          .apply(formation, progressions: progressions)
          .map((next) => (formation: next, held: false));
    }
    // Whether the transform is held. Read from the figure danced without
    // its change-over in view: a held figure has none to follow it, so no
    // end dancer may join a wave for one (§10.2.4).
    bool holds(Formation next) =>
        progression &&
        !operation.isItsOwnProgression &&
        !reaches &&
        !endHasWholeCouple(next) &&
        !(_endPairs &&
            changesOverBecketEndPair(next, exempt: waitingCouples(formation)));
    return operation.apply(formation, progressions: progressions).flatMap((
      plain,
    ) {
      if (holds(plain)) {
        return Ok((formation: plain, held: true));
      }
      return _dancedToChangeOver(formation, progressions).map(
        (next) => (
          formation: _finish(
            formation,
            next,
            progressions,
            notServed: notServed,
            staysIn: staysIn,
            reached: reaches,
          ),
          held: false,
        ),
      );
    });
  }

  /// The change-over that follows a flagged figure, given the state it
  /// started in ([before]) and the state its transform produced ([next]).
  ///
  /// With [staysIn] it sends nobody out: the couples it would newly mark
  /// waiting stay in the set (`docs/fundamentals.md` §10.14).
  Formation _finish(
    Formation before,
    Formation next,
    int progressions, {
    Set<int> notServed = const {},
    bool staysIn = false,
    bool? reached,
  }) {
    if (!progression) return next;
    // A figure that reached along the set re-bands it once more after the
    // change-over ([toggleBandPhase]), which would clear the re-marked
    // couples again and bring them in; there the couples stay exempt, as
    // before, and the toggle keeps the end rows out (agent's call).
    final reaches = reached ?? _reached(progressions);
    final normalized = applyEndNormalization(
      next,
      servedRound: reaches
          ? waitingCouples(before)
          : waitingCouples(before).difference(notServed),
      endPairs: _endPairs,
    );
    final finished = reaches ? toggleBandPhase(normalized) : normalized;
    if (!staysIn) return finished;
    // Only the couples this change-over newly marked are brought back in.
    // A couple waiting out before it is treated as at any change-over by the
    // normalization above: a served couple comes in, and one in [notServed]
    // may be marked again.
    final waitingBefore = waitingCouples(before);
    return finished.withUpdates({
      for (final MapEntry(:key, :value) in finished.dancers.entries)
        if (value.waitingOut && !waitingBefore.contains(key.coupleIndex))
          key: value.copyWith(waitingOut: false),
    });
  }

  /// Whether this figure's change-over marks a Becket end pair waiting out
  /// (`applyEndNormalization`, `docs/fundamentals.md` §10.2.3): only a
  /// flagged `petronella`, whose dancers turn away from one ring to face the
  /// next *(Hudson, 2026-12-03, Pigtown Petronella; limiting it to the
  /// petronella was the agent's call, ratified by Hudson that day: allowing it for every Becket figure
  /// dropped 126 dances that hold their diagonal-chain progression)*.
  bool get _endPairs => operation is Petronella;

  /// Whether this figure's own change-over, run by [applyHolding] after
  /// [progressions] earlier ones, re-marks the couples passed as
  /// `notServed`: not when it reached along the set, nor when it is danced
  /// in several progression steps (`docs/fundamentals.md` §10.3.2).
  ///
  /// [reached], when given, says whether it was danced one grouping over, in
  /// place of reading that from its reach (an allemande naming the next or
  /// previous neighbours' of a role, read off the set: [Allemande.dancesOver]).
  bool reMarksNotServed(int progressions, {bool? reached}) =>
      _steps == null && !(reached ?? _reached(progressions));

  /// Whether the figure names dancers a distance along the set, and so has
  /// already moved the set once before the flag asks for more.
  bool _reached(int progressions) =>
      !operation.isItsOwnProgression && operation.reachAfter(progressions) > 0;

  @override
  bool operator ==(Object other) =>
      other is OperationInvocation &&
      other.operation == operation &&
      other.progression == progression;

  @override
  int get hashCode => Object.hash(operation, progression);

  @override
  String toString() => progression ? '$name (progression)' : name;
}

/// The couple standing alone at each end of [formation], both its dancers
/// in that end's two rows and no other couple whole there, mapped to the
/// number a couple takes at that end (`docs/fundamentals.md` §10.14). That
/// is a Becket shape, as in Half Nelson; in an improper set each row holds a
/// whole couple, so an end's two rows hold two and nothing is found.
Map<int, CoupleNumber> endCouplesAlone(Formation formation) {
  final found = <int, CoupleNumber>{};
  for (final (rows, number) in [
    ({0, 1}, formation.type.topEndNumber),
    (
      {formation.lastRow - 1, formation.lastRow},
      formation.type.bottomEndNumber,
    ),
  ]) {
    final byCouple = <int, int>{};
    for (final row in rows) {
      for (final id in formation.dancersInRow(row)) {
        byCouple.update(id.coupleIndex, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    final whole = [
      for (final e in byCouple.entries)
        if (e.value == 2) e.key,
    ];
    if (whole.length == 1) found[whole.single] = number;
  }
  return found;
}
