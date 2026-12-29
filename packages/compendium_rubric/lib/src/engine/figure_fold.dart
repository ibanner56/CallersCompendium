import '../domain/couple_number.dart';
import '../domain/dancer.dart';
import '../domain/formation.dart';
import '../domain/facing.dart';
import '../geometry/geometry.dart';
import '../ops/diagnostics.dart';
import '../ops/operation.dart';
import '../ops/params.dart';
import '../ops/transforms.dart';
import 'end_effects.dart';
import 'end_normalization.dart';
import 'invocation.dart';
import 'result.dart';

/// Threads a dance's figures over a formation one at a time, exactly as
/// `compile` does: the distance count, and the progressions **held** until a
/// couple reaches an end.
///
/// Anything that steps through a dance figure by figure (a trace, a probe, a
/// golden test's failure report) goes through this, so it cannot disagree
/// with the compile it is explaining. What it does not do is the compiler's
/// retries: the end-effect retry (`docs/fundamentals.md` §10.7), the
/// short-wave retry after an allemande, shoulder round or hey (§8.5.8), the
/// Spin Orbit Decoupler (§8.5.9), end crossing (§10.8), the Ring of Power
/// (§10.9), and the earlier end trades last resort (§10.7). The other
/// last resorts, weaves sending the ends out (§8.5.14), faced-out ring
/// figures (§10.11) and neighbours back home (§10.12), it follows when their
/// zones are set; the shadows' grouping retry (§10.15) it never makes. A dance that compiled only through one of the first three says so
/// with an `endEffectSwap`, `allemandeWaveRetry` or `spinOrbitRetry` warning;
/// end crossing raises none *(user-ruled 2026-12-02)*, nor does the Ring of
/// Power *(agent's call)*. A plain step-through of such a dance refuses or
/// lands elsewhere where the compile retried.
///
/// **Holding** (`docs/fundamentals.md` §10.2.1, user-ruled 2026-11-23). A
/// progression-flagged figure that leaves no whole couple at either end has
/// nobody to step out yet: a Becket dance progressing on a diagonal `chain` or
/// a `pass_through` along the set is the type case in Becket; in Duple Improper
/// it is a circle or swing that leaves partners split across rows. Its change-over is held
/// ([OperationInvocation.applyHolding]) and runs after the first later figure
/// that brings a whole couple to an end. The progression still counts at the
/// flagged figure, so the distance sets measure from it.
///
/// While a progression is held in a Becket set, a couple that has gone round
/// an end in the lines without standing across it takes its new line's
/// number ([becketCouplesRoundTheEnds], `docs/fundamentals.md` §10.2.5).
/// Only the number is written: the hold stands, and finishes or is reported
/// as before. *(Hudson, 2026-12-22, chose to fix each route by which a 1/2
/// number goes wrong where it happens. Reading it off the hands fours, only
/// while a progression is held, and leaving the hold alone are the agent's
/// calls.)* Under [withEndNumbersAsDanced] the couple keeps its number.
///
/// Holding applies in **every formation** *(user-ruled 2026-11-23)*: the test
/// is only whether a whole couple stands at an end, which does not depend on
/// the formation. The cost is that a flag placed early, sometimes several
/// figures early, can be carried to a later figure that finishes it rather than
/// failing (`docs/fundamentals.md` §10.2.1 has the measurement).
///
/// **A chain or hey after an N2 figure** (`docs/fundamentals.md` §10.3.0):
/// an unflagged `across` chain or hey straight after a figure reaching an odd
/// distance is danced in the phase that figure reached, and the set is handed
/// back after it.
///
/// **A circle ½ with couples sent out** (`docs/fundamentals.md` §10.7.1):
/// when a circle takes everyone in the set across, the couples waiting out at
/// the ends trade sides, if a figure other than a progression or a swap sent
/// every one of them out.
class FigureFold {
  FigureFold();

  /// Whether a ring figure has been danced faced out (§10.11) in this fold,
  /// which only happens under [withFacedOutRings] and never in a Becket set.
  bool _ringFacedOut = false;

  /// Whether the figure just run holds a shift ([Shift], alone or as a part
  /// of one), which is what sends a couple out at a next-role allemande's
  /// change-over (§10.14).
  bool _lastShifted = false;

  /// Couples that stood alone at an end when a change-over sent nobody out
  /// (§10.14), with the number each takes there by the end of the dance.
  final Map<int, CoupleNumber> _turnedAround = {};

  /// [state] at the end of the dance: each couple in [_turnedAround] takes
  /// its end's number, having turned around at that end without waiting out
  /// (§10.14). Otherwise [state] itself.
  Formation finished(Formation state) => _turnedAround.isEmpty
      ? state
      : state.withUpdates({
          for (final entry in state.dancers.entries)
            if (_turnedAround[entry.key.coupleIndex] case final number?)
              entry.key: entry.value.copyWith(number: number),
        });

  static bool _hasShift(Operation op) => switch (op) {
    Shift() => true,
    FiguresInOrder(:final figures) ||
    Meanwhile(:final figures) => figures.any(_hasShift),
    _ => false,
  };

  /// Whether [figure]'s change-over sends nobody out: a flagged allemande of
  /// one role with the next (or previous) neighbours' danced one grouping
  /// over ([Allemande.dancesOver]), on its own while the other role stays put,
  /// with no shift in the figure before it either (§10.14). One danced
  /// beside a shift is a [Meanwhile], not an [Allemande], and changes over
  /// as usual. *(User-ruled 2026-12-06 for
  /// Half Nelson: "they stay put - that's the key indicator that a couple
  /// isn't shifting out of the set"; reading the figure before as well,
  /// where Mary Cay's shift is danced beside the allemande, is the agent's
  /// call.)*
  bool _staysIn(OperationInvocation figure, Formation state) {
    final op = figure.operation;
    return figure.progression &&
        op is Allemande &&
        _dancedOver(op, state) &&
        op.endsInWave &&
        !_lastShifted;
  }

  /// Whether [operation], handed [state], is danced one grouping over: an
  /// allemande naming the next or previous neighbours' of a role, alone or
  /// in a [Meanwhile], when [Allemande.dancesOver] says it is, any other
  /// figure when its reach
  /// ([Operation.reachAfter]) is odd. *(Reading the allemande off the set,
  /// not its arithmetic, is the agent's call from review, 2026-12-08.)*
  bool _dancedOver(Operation operation, Formation state) =>
      switch (_namingAllemande(operation)) {
        final allemande? => allemande.dancesOver(state, progressions),
        null => operation.reachAfter(progressions).isOdd,
      };

  /// The allemande naming the next or previous neighbours' of a role that
  /// [operation] dances from the set it is handed: the figure itself, or a
  /// part of a [Meanwhile] ("N2 allemande || men shift left"), whose parts
  /// all start from that set. Null for any other figure, which reads its
  /// reach by arithmetic.
  static Allemande? _namingAllemande(Operation operation) =>
      switch (operation) {
        final Allemande a when a.amongNeighbours != null => a,
        Meanwhile(:final figures) =>
          figures.map(_namingAllemande).whereType<Allemande>().firstOrNull,
        _ => null,
      };

  /// An independent copy of this fold's bookkeeping, so a retry can resume
  /// from the same point without disturbing the original.
  FigureFold copy() => FigureFold()
    .._progressions = _progressions
    .._followReach = _followReach
    .._reachHandedShifted = _reachHandedShifted
    .._ringFacedOut = _ringFacedOut
    .._lastShifted = _lastShifted
    .._turnedAround.addAll(_turnedAround)
    .._sentOut.addAll(_sentOut)
    .._reBandedOut.addAll(_reBandedOut)
    .._held.addAll(_held)
    .._abandoned.addAll(_abandoned);

  /// Progressions performed so far, counted at the figures that were flagged
  /// (a flagged diagonal slice or diagonal right_left_through counts two; see
  /// [OperationInvocation.progressionCount]).
  int get progressions => _progressions;
  int _progressions = 0;

  /// Whether the figure just run was danced one grouping over, by reaching
  /// or by following a reach, so a chain across or a hey after it is danced
  /// there too.
  bool _followReach = false;

  /// Whether the set was in its shifted phase when the figure just run was
  /// handed it, which is the phase a following figure must find it in again.
  bool _reachHandedShifted = false;

  /// The dancers waiting out because a figure other than a progression sent
  /// them out, such as a pass through along the set under the Ring of Power
  /// (§10.9), rather than a change-over. Only these mirror a circle
  /// (`mirrorWaitingOut`, §10.7.1).
  final Set<DancerId> _sentOut = {};

  /// The dancers in [_sentOut] that a figure re-banding the set sent out:
  /// they have not served a round when the next change-over comes
  /// (`docs/fundamentals.md` §10.3.2).
  final Set<DancerId> _reBandedOut = {};

  /// The figure indexes of progressions still held, oldest first.
  final List<int> _held = [];

  /// Held progressions given up because a later flagged figure ran its own
  /// change-over first.
  final List<int> _abandoned = [];

  /// The figure index of every held progression whose change-over has not run
  /// and now never will by this fold's rules, oldest first: those a later
  /// flagged figure overtook, then those still waiting. Non-empty at the end of
  /// a dance is a [WarningKind.heldProgressionUnfinished].
  List<int> get unfinished => List.unmodifiable([..._abandoned, ..._held]);

  /// The set as [figure] will be danced from it when handed [state]: [state]
  /// itself, or one band phase over when [figure] follows a reach (see
  /// [step]). A lint about the figure's own input reads this.
  Formation dancedFrom(OperationInvocation figure, Formation state) =>
      _follows(figure, state) || _ringFacesOut(figure, state)
      ? toggleBandPhase(state)
      : _neighboursHome(figure, state)
      ? _homeInput(figure, state)
      : state;

  /// Whether [figure], handed [state], follows the reach just danced.
  ///
  /// A hey follows only when its first pass names a role set or partners,
  /// and its second pass one of those or a distance set lying an odd
  /// distance away: partners are the same two dancers in either grouping,
  /// and such a distance set names the grouping the hey is danced in, where
  /// it is matched as plain neighbours. `neighbors`, or a distance set lying
  /// an even distance away, would accept the N2 couple in place of the
  /// couple it names, and a first pass naming a distance set or `shadows`
  /// picks its own phase. *(Agent's call.)* A chain names a role set, as it must to
  /// be danced at all.
  ///
  /// Under the Ring of Power (`docs/fundamentals.md` §10.9) nothing follows:
  /// the set already stands in the ring the reach was danced in, or has
  /// walked on from it by a pass through, so moving one phase over would take
  /// the figure out of it *(agent's call, 2026-12-02)*.
  bool _follows(OperationInvocation figure, Formation state) {
    final operation = figure.operation;
    // A Celtic knot line is read in the band phase it stands in (§8.5.18).
    return _followReach &&
        !standsInCelticKnot(state) &&
        !ringOfPowerActive &&
        !_dancedOver(operation, state) &&
        !figure.progression &&
        ((operation is Chain && operation.dir == ChainDirection.across) ||
            (operation is HeyForFour &&
                operation.dir == Direction.across &&
                _followsIn(operation.pass1) &&
                (operation.pass2 == null ||
                    _followsIn(operation.pass2!) ||
                    _namesReachedGrouping(operation.pass2!)))) &&
        // A held progression that finished on the reaching figure moved the
        // set to the other phase; one phase over from there is not where the
        // reach was danced, so the figure stays put. *(Agent's call.)*
        isShiftedBandPhase(state) == _reachHandedShifted;
  }

  /// Whether [figure], handed [state], is danced back in the grouping the
  /// dance started in, under [withNeighboursHome] (`docs/fundamentals.md`
  /// §10.12): it names plain `neighbors`, no progression has happened yet,
  /// and the set stands one grouping over, its end rows waiting out, as a
  /// shift leaves it. *(From Hudson's positions for Song in the Night,
  /// 2026-12-05, whose "N1 neighbor swing" after a shift and a star "[with
  /// N2]" is with the original neighbours; the import reads N1 as plain
  /// `neighbors`. The limits are the agent's calls.)* Never a flagged
  /// figure, nor under the Ring of Power (§10.9).
  bool _neighboursHome(OperationInvocation figure, Formation state) {
    if (!neighboursHomeActive) return false;
    if (ringOfPowerActive || figure.progression || _progressions != 0) {
      return false;
    }
    // A container's children choose their own grouping. *(Agent's call.)*
    if (figure.operation is FiguresInOrder || figure.operation is Meanwhile) {
      return false;
    }
    // Coming home re-groups the set, which a gate's two-faced line cannot
    // stand (§8.5.12). *(Agent's call.)*
    if (standsInTwoFacedLine(state)) return false;
    // So does a Celtic knot line, read in its own phase (§8.5.18).
    if (standsInCelticKnot(state)) return false;
    final sets = figure.operation.dancerSets;
    if (!sets.contains(WhoSet.neighbors)) return false;
    // Plain neighbours only: a figure that also names a distance set reaches,
    // and picks its grouping by the distance (§10.3.0). *(Agent's call.)*
    if (sets.any((set) => set?.distance != null)) return false;
    return isShiftedBandPhase(state);
  }

  /// The set [figure] is danced from when it comes back home (§10.12): [state]
  /// with every couple back in. When the figure refuses there, a couple that
  /// was waiting out at an end, partners side by side, trades places first,
  /// as a couple out at an end crosses over to come back in: the top couple,
  /// the bottom one, then both, the first the figure accepts. The set with
  /// every couple back in when none is accepted, so the figure refuses as it
  /// would there. Both [step] and [dancedFrom] read this, so a lint, a
  /// reading after the figure and the next figure's end trades all see the
  /// set the figure was danced from.
  Formation _homeInput(OperationInvocation figure, Formation state) {
    final home = clearWaitingOut(state);
    bool accepts(Formation input) =>
        figure.applyHolding(
              input,
              progressions: progressions,
              notServed: _notServed,
            )
            is Ok;
    if (accepts(home)) return home;
    final waiting = waitingOutRows(state).toSet();
    final pairs = <(DancerId, DancerId)>[
      for (final row in {0, state.lastRow})
        if (waiting.contains(row))
          if (state.dancersInRow(row).toList() case [
            final a,
            final b,
          ] when a.coupleIndex == b.coupleIndex)
            (a, b),
    ];
    // Each end on its own, then both. *(Agent's call.)*
    final choices = [
      for (final pair in pairs) [pair],
      if (pairs.length == 2) pairs,
    ];
    for (final choice in choices) {
      var crossed = home;
      for (final pair in choice) {
        crossed = tradeInPlace(crossed, pair);
      }
      if (accepts(crossed)) return crossed;
    }
    return home;
  }

  Set<int> get _notServed => {for (final id in _reBandedOut) id.coupleIndex};

  static bool _isRingFigure(Operation operation) =>
      operation is Circle || operation is BalanceTheRing || operation is Star;

  /// Whether [figure] is a ring figure danced, under [withFacedOutRings],
  /// where every dancer in each hands four faces out of it, as a California
  /// twirl leaves them: it is then danced with the couple each faces, one
  /// grouping over (`docs/fundamentals.md` §10.11). *(From Hudson's positions
  /// for Sure Shot, 2026-12-05; reading it from the facing is the agent's
  /// call.)* Every hands four one grouping over must face in, end couples
  /// coming back in included. Not in a Becket set, where a twirl leaves
  /// partners facing across, not along the set.
  bool _ringFacesOut(OperationInvocation figure, Formation state) {
    if (!facedOutRingsActive) return false;
    if (ringOfPowerActive || figure.progression) return false;
    if (!_isRingFigure(figure.operation)) return false;
    if (state.type.couplesShareColumn) return false;
    if (standsInCelticKnot(state)) return false;
    return _bandsFace(state, inward: false) &&
        _bandsFace(toggleBandPhase(state), inward: true);
  }

  /// Whether [state] has hands fours, and in each its top row faces down and
  /// its bottom row up ([inward]), or the reverse.
  static bool _bandsFace(Formation state, {required bool inward}) {
    final bands = handsFourBands(state);
    if (bands.isEmpty) return false;
    for (final band in bands) {
      for (final (row, facing) in [
        (band.topRow, inward ? Facing.down : Facing.up),
        (band.bottomRow, inward ? Facing.up : Facing.down),
      ]) {
        final ids = state.dancersInRow(row);
        if (ids.isEmpty) return false;
        for (final id in ids) {
          if (state.stateOf(id).facing != facing) return false;
        }
      }
    }
    return true;
  }

  /// Whether [set] is a distance set that, after the progressions so far,
  /// lies an odd distance away, and so names the grouping one phase over.
  bool _namesReachedGrouping(WhoSet set) {
    final distance = set.distance;
    return distance != null && (distance - progressions).abs().isOdd;
  }

  /// Whether a hey pass naming [set] reads the same dancers one grouping
  /// over: role sets and partners do.
  static bool _followsIn(WhoSet set) =>
      set == WhoSet.role1s || set == WhoSet.role2s || set == WhoSet.partners;

  /// Runs [figure] (figure number [index]) on [state].
  Result<Formation, OpError> step(
    OperationInvocation figure,
    Formation state, {
    required int index,
  }) {
    // A chain across or a hey straight after a figure danced one grouping
    // over is danced in that grouping too, and the set is handed back after
    // it, as reaching always does. So is every such figure straight after
    // that one. *(User-ruled 2026-11-24 for the chain, note on Heather's Hop
    // Redux: after an N2 allemande left, "R1-A and R2-D should be the ones who
    // swap in the chain". The hey is the agent's call, from Hudson's notes on
    // Haven't We Met Before? and Hey-ja Vu, whose half hey after an N0 or N2
    // swing is with that couple. The other limits are the agent's calls too:
    // only unflagged, and only straight after; see `docs/fundamentals.md`
    // §10.3.0.)*
    final steppedOut = _dancedOver(figure.operation, state);
    final facesOut = _ringFacesOut(figure, state);
    if (facesOut) _ringFacedOut = true;
    final follows = _follows(figure, state) || facesOut;
    if (follows && standsInTwoFacedLine(state)) {
      return Err(
        twoFacedLineRegrouped(
          figure.operation.name,
          'it is danced one grouping over',
        ),
      );
    }
    if (steppedOut) _reachHandedShifted = isShiftedBandPhase(state);
    // A faced-out ring figure is danced one grouping over but carries nothing
    // after it there, as a reach would (§10.11, agent's call).
    _followReach = steppedOut || (follows && !facesOut);
    final notServed = _notServed;
    // A figure danced back home carries nothing after it (§10.12): it names
    // no distance set, so it never sets [_followReach].
    final home = !follows && _neighboursHome(figure, state);
    final staysIn = _staysIn(figure, state);
    final named = _namingAllemande(figure.operation);
    final reached = named == null ? null : steppedOut && named.endsInWave;
    _lastShifted = _hasShift(figure.operation);
    final outcome = home
        ? figure.applyHolding(
            _homeInput(figure, state),
            progressions: progressions,
            notServed: notServed,
            staysIn: staysIn,
            reached: reached,
          )
        : follows
        ? figure
              .applyHolding(
                toggleBandPhase(state),
                progressions: progressions,
                notServed: notServed,
                staysIn: staysIn,
                reached: reached,
              )
              .map(
                (value) => (
                  formation: toggleBandPhase(value.formation),
                  held: value.held,
                ),
              )
        : figure.applyHolding(
            state,
            progressions: progressions,
            notServed: notServed,
            staysIn: staysIn,
            reached: reached,
          );
    // Whether this step ran a progression's change-over: the flagged figure
    // itself unless it was held, or a held one finishing here.
    var changedOver = false;
    // Whether that change-over re-marked the couples in [notServed].
    var reMarked = false;
    final danced = outcome.map((value) {
      var next = value.formation;
      // Once a ring figure has been danced faced out (§10.11), an end couple
      // still facing out of the set when an unflagged pass through is
      // danced has nobody to pass: it crosses over and faces back in, ready
      // to come back into the set *(from Hudson's positions for Pass the
      // Pie, filled 2026-12-05; reading it this way is the agent's call)*.
      // One the ones or the twos dance alone passes nobody else.
      if (figure.operation case final PassThrough pass
          when _ringFacedOut && !figure.progression && !pass.byOneCouple) {
        next = _endsCrossOver(state, next);
      }
      changedOver = figure.progression && !value.held;
      reMarked =
          changedOver &&
          figure.reMarksNotServed(progressions, reached: reached);
      // The couple alone at each end turns around there without waiting
      // out, taking that end's number by the end of the dance (§10.14).
      if (staysIn && changedOver) {
        for (final MapEntry(:key, :value) in endCouplesAlone(next).entries) {
          _turnedAround.putIfAbsent(key, () => value);
        }
      }
      // A couple sent out mid-dance trades sides when a circle takes every
      // dancer in the set across it (§10.7.1). *(User-ruled 2026-12-02 for
      // Elevenses; limiting it to circles and to couples a figure other than
      // a progression sent out is the agent's call: a couple out after a
      // change-over comes back in on the side §10.3.2 gives it, and any
      // figure crossing everyone cost dances.)*
      // A petronella is a circle of its places here too (agent's call).
      if (!figure.progression &&
          (figure.operation is Circle || figure.operation is Petronella)) {
        next = mirrorWaitingOut(state, next, sentOut: _sentOut) ?? next;
      }
      if (value.held) {
        _held.add(index);
      } else if (figure.progression) {
        // A flagged figure that ran its own change-over while a progression
        // was still held overtakes it. Finishing the held one afterwards would
        // retire the couples this figure has just sent out, so it is given up
        // and reported instead. *(Agent's call, 2026-11-23: two flags inside
        // one hold is hand-authored, and no import produces it.)*
        _abandoned.addAll(_held);
        _held.clear();
      } else if (_held.isNotEmpty &&
          !standsInTwoFacedLine(next) &&
          !standsInWaveLine(next) &&
          !standsInCelticKnot(next)) {
        // A held progression finishes on the first later unflagged figure
        // that leaves a whole couple at an end, but not while a two-faced
        // line, the long wave down the centre or a Celtic knot line stands,
        // which the change-over cannot re-group (§8.5.12, §8.5.17, §8.5.18,
        // agent's calls).
        final finished = finishHeldProgression(
          next,
          servedRound: waitingCouples(state).difference(notServed),
        );
        if (finished != null) {
          changedOver = true;
          reMarked = true;
          next = finished;
          _held.removeAt(0);
        }
      }
      // While a Becket progression is still held, this figure's own
      // included, a couple that has gone round an end in the lines without
      // ever standing across it takes the number of the line it has joined
      // (§10.2.5). Only its number is written: the hold stands, and is
      // finished as before, by a whole couple at an end *(agent's call)*.
      if (_held.isNotEmpty && endNumbersFollowTheLines) {
        final turned = becketCouplesRoundTheEnds(next);
        if (turned != null) {
          noteRoundTheEnd();
          next = turned;
        }
      }
      _progressions += figure.progressionCount;
      _sentOut.removeWhere((id) => !next.stateOf(id).waitingOut);
      _reBandedOut.removeWhere((id) => !next.stateOf(id).waitingOut);
      if (reMarked) {
        // The change-over re-marked them where they stand (§10.3.2), so they
        // now wait out as couples it sent out.
        _sentOut.removeAll(_reBandedOut);
        _reBandedOut.clear();
      } else if (changedOver) {
        // A change-over that kept them exempt (one that reached along the
        // set, or danced in several steps) leaves them as they were before
        // this rule: still counted as sent out where they still wait out.
        _reBandedOut.clear();
      }
      if (!figure.progression && !changedOver) {
        final sent = next.dancers.keys.where(
          (id) =>
              next.stateOf(id).waitingOut &&
              !state.stateOf(id).waitingOut &&
              // A swap (end crossing's swing with the couples a distance
              // on) changes the couple over, as a progression does.
              next.stateOf(id).number == state.stateOf(id).number,
        );
        _sentOut.addAll(sent);
        // A figure that re-bands the set (a slide, a slice, a single-file
        // promenade along it, a Becket weave read as sending its ends out,
        // §8.5.14) sends couples out partway through a round (§10.3.2). A
        // container is left out, even one holding such a figure: another
        // child of it may be the one that sent them (agent's call).
        final operation = figure.operation;
        if ((operation.isItsOwnProgression ||
                (operation is ZigZag && weavesSendOutActive)) &&
            operation is! FiguresInOrder &&
            operation is! Meanwhile) {
          _reBandedOut.addAll(sent);
        }
      }
      return next;
    });
    if (!ringOfPowerActive || !changedOver) return danced;
    return danced.flatMap((next) {
      final number = sameNumberHandsFour(next);
      return number == null
          ? Ok<Formation, OpError>(next)
          : Err<Formation, OpError>(
              OpError(
                ErrorKind.unresolvableDancerSet,
                '${figure.name} leaves the ${number.label}s of two hands fours '
                'in one under the Ring of Power',
              ),
            );
    });
  }
}

/// The couple number both couples of one of [formation]'s hands fours share,
/// or `null` when every hands four holds one couple of each.
///
/// Under the Ring of Power (`docs/fundamentals.md` §10.9) a progression
/// danced while the set stands in the other ring can leave the set marked in
/// the wrong one, so its hands fours pair two 1s couples and two 2s couples,
/// and a later figure is danced with the wrong dancers or skips them. A fold
/// under the ring refuses there *(agent's call, 2026-12-02: without it Paper
/// Lantern and three other dances compiled with two 1s couples dancing
/// together)*. It is asked only straight after a progression's change-over:
/// mid-dance, a run of reaches can pile couples of one number up at an end,
/// which a plain compile accepts (Sleepless at Pinewoods).
CoupleNumber? sameNumberHandsFour(Formation formation) {
  for (final band in handsFourBands(formation)) {
    final numbers = {
      for (final row in [band.topRow, band.bottomRow])
        for (final id in formation.dancersInRow(row))
          formation.stateOf(id).number,
    };
    final count =
        formation.dancersInRow(band.topRow).length +
        formation.dancersInRow(band.bottomRow).length;
    if (count == 4 && numbers.length == 1) return numbers.single;
  }
  return null;
}

/// [state] with each end couple that faced out of the set ([before]: the
/// top row's couple facing up, the bottom row's down) and still stands there
/// so, untouched by the figure, crossed over: the two trade places and face
/// back in. See [FigureFold.step], §10.11.
Formation _endsCrossOver(Formation before, Formation state) {
  final changes = <DancerId, DancerState>{};
  for (final (row, out) in [(0, Facing.up), (state.lastRow, Facing.down)]) {
    final ids = state.dancersInRow(row);
    if (ids.length != 2) continue;
    final a = state.stateOf(ids[0]);
    final b = state.stateOf(ids[1]);
    if (a.facing != out || b.facing != out) continue;
    // The figure left them where they stood: nobody passed into the end.
    if (before.stateOf(ids[0]) != a || before.stateOf(ids[1]) != b) continue;
    changes[ids[0]] = a.copyWith(position: b.position, facing: out.reversed);
    changes[ids[1]] = b.copyWith(position: a.position, facing: out.reversed);
  }
  return state.withUpdates(changes);
}
