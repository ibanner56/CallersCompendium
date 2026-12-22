import '../domain/dancer.dart';
import '../domain/facing.dart';
import '../domain/formation.dart';
import '../domain/position.dart';
import '../domain/role.dart';
import '../geometry/geometry.dart';

/// Applies the progression **end-normalization** of `docs/fundamentals.md`
/// §10.2 to [formation].
///
/// This runs *after* a progression-flagged operation's own transform
/// (`docs/architecture.md` §3.2). Progression is only ever triggered by that
/// explicit flag — never inferred from the matrix (§10.1) — so this function
/// deliberately performs no "does this look progressed?" test.
///
/// Each end is evaluated independently; one end may normalize while the other
/// is skipped.
///
/// **Waiting-out lifecycle (§10.3).** A progression is also the moment the
/// standing-out couples change over, and the two halves happen in order:
///
/// 1. **Clear** — every dancer currently marked as waiting out has now served
///    their round (§10.6: *"wait-out = one round"*) and re-enters the set.
/// 2. **Mark** — the sole whole couple at each end (§10.2.1) is normalized and
///    marked as waiting out, *unless* it is one of the couples just cleared.
///
/// A flagged Becket `petronella` adds a step between the two and widens the
/// second: see **Becket end pairs** below.
///
/// The exemption in step 2 is what makes the change-over actually happen. A
/// couple standing out is outside every active hands four, so no figure's
/// transform takes it out of its end row (a swing naming a distance set turns it in place,
/// `docs/taxonomy.md` `swing`, and a couple sent out mid-dance trades sides in a
/// circle ½, `docs/fundamentals.md` §10.7.1) and it is still sitting there when the next
/// progression fires; without the exemption it would simply be re-marked and
/// wait out forever. Worked through on a four-row Duple Improper set:
///
/// | | Marked before | After the figure's transform | Result |
/// |---|---|---|---|
/// | Progression 1 | nobody | B / A / D / C | mark B and C; active band `(1,2)` |
/// | Progression 2 | B, C | B / D / A / C | clear both, both exempt; bands `(0,1)` = B,D and `(2,3)` = A,C |
///
/// **Idempotent in the matrix, deliberately not in waiting-out state.** Because
/// the end number is assigned from the end reached rather than flipped
/// (`FormationType.topEndNumber`), re-applying this leaves every position,
/// number and facing exactly as it found them — the movement in a progression
/// comes from the figure's own transform, not from this step. The change-over
/// in step 1 above *is* stateful, and must be: it is what counts the round.
///
/// **[servedRound] is read from the state the figure *started* in.** For every
/// figure but the slide, who is standing out before and after the transform is
/// the same set, so this is invisible. `slide_along_set` (and `slice`, which
/// dances one or two slides, and a single-file `promenade` along the set,
/// which dances one) is the exception: it
/// re-bands the set and so decides its own waiting-out state, and taking the
/// served list from the state it produced would immediately retire the couples
/// it had just sent out — clearing them and then exempting them from being
/// re-marked, so the pair collected at each end would never take their end
/// number. Reading it from before the figure ran retires only couples that had
/// genuinely already served a round.
///
/// A couple an unflagged slide, slice or single-file promenade along the set
/// sent out since the last change-over has not served a round either, so
/// `FigureFold` leaves it out of [servedRound], unless the flagged figure
/// itself reached along the set or is danced in several progression steps
/// (`OperationInvocation.reMarksNotServed`, `docs/fundamentals.md` §10.3.2).
///
/// Omitted, it is derived from [formation] itself. That is correct for any
/// caller whose transform left waiting-out state alone, which is every figure
/// but the slide, `slice` and the single-file promenade along the set;
/// [OperationInvocation.apply] passes it explicitly because it
/// is the one path that must be right for all of them.
///
/// **Becket end pairs** (`docs/fundamentals.md` §10.2.3). In a Becket
/// formation the two dancers at an end row are seldom partners. When
/// [endPairs] is set, as it is for a flagged `petronella` (Hudson's
/// positioning-sheet answer on Pigtown Petronella, Caller's Box #10654,
/// 2026-12-03: "Dancers turn away from the first ring and face the next"),
/// an end row holding a lark and a robin of two different couples, and no
/// whole couple, is marked waiting out where it stands, numbers unchanged.
/// The next such change-over, when it clears a pair that served its round
/// (both couples in [servedRound]), trades its two dancers across the set, so
/// each stands beside their partner at the end ("on the ends R1C/L2A trade
/// and R2F/L1H trade, so that they are next to their partner"), and each of
/// the two couples takes the number of the dancer two rows further along its
/// new column, that line's number (agent's call). The trade is made only
/// when it does leave each dancer directly beside their partner and both
/// numbers can be read; otherwise the pair is cleared where it stands. Pairs
/// stranded at an end by a slide, a slice or a band toggle
/// ([markWaitingOut]) are never traded, since no change-over without
/// [endPairs] trades anyone.
///
/// With [endPairs] the lifecycle above is then: clear, trade such pairs, mark
/// (whole couples, then end pairs).
Formation applyEndNormalization(
  Formation formation, {
  Set<int>? servedRound,
  bool endPairs = false,
}) {
  final served = servedRound ?? waitingCouples(formation);

  var result = formation.withUpdates({
    for (final entry in formation.dancers.entries)
      if (entry.value.waitingOut)
        entry.key: entry.value.copyWith(waitingOut: false),
  });

  // A set-of-rows, so a degenerate single-row matrix is not processed twice.
  final endRows = <int>{0, result.lastRow};
  for (final row in endRows) {
    final pair = becketEndPair(formation, row);
    if (endPairs &&
        pair != null &&
        pair.every(
          (id) =>
              formation.stateOf(id).waitingOut &&
              served.contains(id.coupleIndex),
        )) {
      result = _returnEndPair(result, row, pair) ?? result;
    }
  }
  for (final row in endRows) {
    result = _normalizeEndRow(result, row, exempt: served, endPairs: endPairs);
  }
  return result;
}

/// The lark and robin of two different couples who are the only dancers in
/// end [row] of a Becket [formation], or `null` when the row holds anything
/// else, or the formation is not Becket (`docs/fundamentals.md` §10.2.3).
List<DancerId>? becketEndPair(Formation formation, int row) {
  if (!formation.type.couplesShareColumn) return null;
  final ids = formation.dancersInRow(row).toList();
  if (ids.length != 2) return null;
  final [first, second] = ids;
  if (first.coupleIndex == second.coupleIndex) return null;
  if (first.role == second.role) return null;
  return ids;
}

/// Whether a change-over with `endPairs` has a Becket end pair in
/// [formation] to work on: an end row holding one ([becketEndPair]) that it
/// would mark, neither of its couples in [exempt], or that is waiting out and
/// would be brought back in. A pair only one of whose couples is exempt is
/// neither, as for a whole couple, so `applyHolding` holds on it.
bool changesOverBecketEndPair(
  Formation formation, {
  required Set<int> exempt,
}) => {0, formation.lastRow}.any((row) {
  final pair = becketEndPair(formation, row);
  if (pair == null) return false;
  if (pair.every((id) => formation.stateOf(id).waitingOut)) return true;
  return !pair.any((id) => exempt.contains(id.coupleIndex));
});

/// Brings a Becket end [pair] that served its round back in: the two trade
/// places across the set, and each one's couple takes the number of the
/// dancer two rows further along the column it now stands in. `null`, and no
/// trade, unless each then stands directly beside their partner in one column
/// and both of those numbers can be read.
Formation? _returnEndPair(Formation formation, int row, List<DancerId> pair) {
  final [first, second] = pair;
  final a = formation.stateOf(first);
  final b = formation.stateOf(second);
  var result = formation.withUpdates({
    first: a.copyWith(position: b.position),
    second: b.copyWith(position: a.position),
  });
  final along = row == 0 ? 2 : -2;
  final updates = <DancerId, DancerState>{};
  for (final id in pair) {
    final at = result.stateOf(id);
    final partner = result.stateOf(
      DancerId(id.coupleIndex, id.role == Role.lark ? Role.robin : Role.lark),
    );
    if (partner.col != at.col || partner.row != row + along ~/ 2) return null;
    final further = result.dancerAt(Position(row + along, at.col));
    if (further == null) return null;
    final number = result.stateOf(further).number;
    for (final member in result.dancers.keys) {
      if (member.coupleIndex == id.coupleIndex) {
        updates[member] = result.stateOf(member).copyWith(number: number);
      }
    }
  }
  return result.withUpdates(updates);
}

/// The couples with a dancer currently standing out.
///
/// The exemption list for [applyEndNormalization]: read from the state a figure
/// *started* in, so that a figure which changes waiting-out state itself does
/// not have its own work retired on the same beat.
Set<int> waitingCouples(Formation formation) => {
  for (final entry in formation.dancers.entries)
    if (entry.value.waitingOut) entry.key.coupleIndex,
};

/// Normalizes one end row, or returns [formation] unchanged if that row does
/// not hold exactly one whole couple (or, with [endPairs], a Becket end pair).
///
/// **Selection is by whole couple** (§10.2.1). §10.6 describes the mechanic as
/// *"a **couple** that reaches an end **collects into that end row**"*, and in
/// every one of the five documented reference states (§10.5 plus §10.6's four)
/// an end row holds both partners of one couple. Requiring both partners is
/// what makes it structurally impossible for this step to leave a couple
/// holding two different numbers — a number is a property of the couple, so it
/// is only ever written for both partners at once.
///
/// Anything else is a **silent skip**: an empty row, a lone dancer, a
/// non-partner pair, or a line of four (§8.1 — two whole couples in one row is
/// an entire hands four, not an end couple). The figure's own transform stands
/// and later figures are expected to resolve the shape. In any formation, a
/// flagged ordinary figure that leaves no whole couple at either end (couples
/// already standing out included) has its change-over held instead
/// (`OperationInvocation.applyHolding`, `docs/fundamentals.md` §10.2.1).
/// The one exception is a Becket end pair when [endPairs] is set
/// ([becketEndPair], §10.2.3): it is marked waiting out where it stands, its
/// numbers unchanged, unless either of its couples is in [exempt].
///
/// A couple whose index is in [exempt] has just finished waiting out and is
/// re-entering the set, so it is left entirely alone — position, number and
/// facing all stand.
Formation _normalizeEndRow(
  Formation formation,
  int row, {
  required Set<int> exempt,
  bool endPairs = false,
}) {
  final couple = _soleWholeCoupleIn(formation, row);
  if (couple == null) {
    final pair = endPairs ? becketEndPair(formation, row) : null;
    if (pair == null || pair.any((id) => exempt.contains(id.coupleIndex))) {
      return formation;
    }
    return formation.withUpdates({
      for (final id in pair)
        id: formation.stateOf(id).copyWith(waitingOut: true),
    });
  }
  if (exempt.contains(couple.lark.coupleIndex)) return formation;

  // They have reached an end and turn back into the set.
  final facing = row == 0 ? Facing.down : Facing.up;
  final number = row == 0
      ? formation.type.topEndNumber
      : formation.type.bottomEndNumber;
  final normal = normalizeAlongHall(row: row, facing: facing);
  // A Duple Proper couple turning down at the top stands crossed, as the 1s
  // start: nobody crosses the set at the top of a proper set. An Indecent
  // couple stands crossed at either end, as both of its starts do, and so
  // does a Reverse Progression Improper one (Hudson's note on Galena) and an
  // Indecent Becket one (agent's call).
  final crossed = row == 0
      ? formation.type.topEndCrossed
      : formation.type.bottomEndCrossed;
  final placement = crossed ? (lark: normal.robin, robin: normal.lark) : normal;

  return formation.withUpdates({
    couple.lark: formation
        .stateOf(couple.lark)
        .copyWith(
          position: placement.lark,
          number: number,
          facing: facing,
          waitingOut: true,
        ),
    couple.robin: formation
        .stateOf(couple.robin)
        .copyWith(
          position: placement.robin,
          number: number,
          facing: facing,
          waitingOut: true,
        ),
  });
}

/// Whether either end row of [formation] holds a sole whole couple: the shape
/// [applyEndNormalization] works on (`docs/fundamentals.md` §10.2.1).
///
/// A couple that has just served a round counts. A change-over that finds only
/// those still has work to do, bringing them back in, so it is not a reason to
/// wait. A `false` here means both ends would be silently skipped, which is the
/// signal `OperationInvocation.applyHolding` holds a progression on.
bool endHasWholeCouple(Formation formation) => {
  0,
  formation.lastRow,
}.any((row) => _soleWholeCoupleIn(formation, row) != null);

/// Finishes one held progression (see `OperationInvocation.applyHolding`) on
/// [formation] if a whole couple now stands at an end, or returns `null` if it
/// must keep waiting.
///
/// [servedRound] is read, as for every change-over, from the state the
/// finishing figure *started* in (see [applyEndNormalization]).
Formation? finishHeldProgression(
  Formation formation, {
  required Set<int> servedRound,
}) => endHasWholeCouple(formation)
    ? applyEndNormalization(formation, servedRound: servedRound)
    : null;

/// The one couple with **both** partners in [row], or `null` when there is no
/// such couple or more than one.
({DancerId lark, DancerId robin})? _soleWholeCoupleIn(
  Formation formation,
  int row,
) {
  final byCouple = <int, List<DancerId>>{};
  for (final id in formation.dancersInRow(row)) {
    byCouple.putIfAbsent(id.coupleIndex, () => []).add(id);
  }

  ({DancerId lark, DancerId robin})? found;
  for (final members in byCouple.values) {
    if (members.length != 2) continue;
    // A DancerId is (couple, role) and is a map key, so two entries sharing a
    // couple index necessarily differ in role — but assert it rather than
    // relying on that invariant holding forever.
    final lark = members.where((id) => id.role == Role.lark).firstOrNull;
    final robin = members.where((id) => id.role == Role.robin).firstOrNull;
    if (lark == null || robin == null) continue;
    // Two whole couples in one row is a line of four, not an end couple.
    if (found != null) return null;
    found = (lark: lark, robin: robin);
  }
  return found;
}
