import 'dart:async';

import '../domain/couple_number.dart';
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
/// wait out forever. (A diagonal chain changes who is in that row while it goes
/// on waiting: it trades one of the couple with a dancer from the set, and the
/// dancer who chains to the couple waits out there, `docs/taxonomy.md` `chain`.
/// The row then holds dancers of two couples; which of them a change-over
/// exempts is under [servedRound] below.) Worked through on a four-row Duple
/// Improper set:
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
/// **[servedRound] is read from the state the figure *started* in.** For most
/// figures, who is standing out before and after the transform is the same
/// set, so this is invisible. A diagonal `chain` that trades a dancer with a
/// waiting couple changes who is marked (`docs/taxonomy.md` `chain`). A
/// change-over the chain runs itself, when it is flagged and not held, reads
/// the couples waiting when it began. One that a later figure runs, or
/// finishes for a held chain, reads them as that figure found them, which is
/// as the chain left them: the couple of the dancer who chained in as well as
/// the couple of the dancer who stayed *(not ruled: it is what reading the
/// marks gives)*. `slide_along_set`
/// (and `slice`, which dances one or two slides, and a single-file `promenade`
/// along the set, which dances one) is the case the rule is for: it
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
/// but the slide, `slice`, the single-file promenade along the set and a
/// diagonal `chain` that trades a dancer with a waiting couple;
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

final Object _roundTheEndsKey = Object();

/// Runs [body] and says whether any fold in it gave a Becket couple that had
/// gone round an end in the lines its new number
/// ([becketCouplesRoundTheEnds], `docs/fundamentals.md` §10.2.5), so that
/// `compile` runs a dance that did not compile once more with those numbers
/// left as the figures leave them ([withEndNumbersAsDanced]) only when one
/// did. A watch nested in another reports to it too. The answer is read when
/// [body] returns, so [body] must do its folding before it returns: work a
/// returned future does later is not seen.
(T, bool) watchRoundTheEnds<T>(T Function() body) {
  final seen = [false];
  final result = runZoned(body, zoneValues: {_roundTheEndsKey: seen});
  if (seen.first) noteRoundTheEnd();
  return (result, seen.first);
}

/// Tells the nearest [watchRoundTheEnds] that a couple was renumbered.
void noteRoundTheEnd() {
  if (Zone.current[_roundTheEndsKey] case final List<bool> seen) {
    seen[0] = true;
  }
}

final Object _endNumbersAsDancedKey = Object();

/// Runs [body] with a Becket couple that goes round an end in the lines
/// **keeping the number it had** (`docs/fundamentals.md` §10.2.5): no fold in
/// it asks [becketCouplesRoundTheEnds]. `compile` runs a dance through this
/// once it has failed every other way with such a couple renumbered, and
/// keeps it only if the whole dance then compiles, so that the number rule
/// costs no dance that compiles without it *(agent's call, 2026-12-22)*.
T withEndNumbersAsDanced<T>(T Function() body) =>
    runZoned(body, zoneValues: {_endNumbersAsDancedKey: true});

/// Whether a fold here gives a Becket couple round an end its new number.
bool get endNumbersFollowTheLines =>
    Zone.current[_endNumbersAsDancedKey] != true;

/// [formation] with each Becket couple that has **gone round an end in the
/// lines** holding the number of the line it has joined, or `null` when no
/// couple has (`docs/fundamentals.md` §10.2.5).
///
/// A Becket dance that progresses one role at a time, on diagonal chains or
/// turns with the next neighbours' dancers, need not stand a couple across an
/// end row: the couple at the end of a line has nobody on its diagonal, stays
/// where it is while the others change lines around it, and so stands in the
/// line its number does not name. No change-over of [applyEndNormalization]
/// sees it, so it would keep the number of the line it left.
///
/// Where it stands is read off the hands fours, each as two couples standing
/// in the two lines (a hands four with a split couple, or fewer than four
/// dancers, says nothing):
///
/// - A hands four holding a 1s couple and a 2s couple says which line each
///   number stands on just now. A figure across the set swaps the two, so it
///   is read from the set and not from the formation. Every such hands four
///   must agree, and there must be one.
/// - Walking in from an end, a hands four whose two couples both hold the
///   number that runs off that end (the other number than
///   `FormationType.topEndNumber` at the top, than `bottomEndNumber` at the
///   bottom) holds one couple that has turned the corner: the one standing on
///   the other number's line. It takes that number. The walk stops at the
///   first hands four that is anything else.
///
/// Only numbers change: nobody moves, turns or is marked waiting out, and no
/// held progression is finished. `FigureFold` asks only while a progression
/// is held, and not at all under [withEndNumbersAsDanced].
Formation? becketCouplesRoundTheEnds(Formation formation) {
  if (!formation.type.couplesShareColumn) return null;
  // The whole couple standing in column [col] of the two rows, if any.
  int? coupleIn(({int topRow, int bottomRow}) band, int col) {
    final top = formation.dancerAt(Position(band.topRow, col));
    final bottom = formation.dancerAt(Position(band.bottomRow, col));
    if (top == null || bottom == null) return null;
    return top.coupleIndex == bottom.coupleIndex ? top.coupleIndex : null;
  }

  final numbers = <int, CoupleNumber>{
    for (final MapEntry(:key, :value) in formation.dancers.entries)
      key.coupleIndex: value.number,
  };
  // Each hands four as its west and east couples, or `null` when it is not
  // two whole couples in the two lines.
  final lined = [
    for (final band in handsFourBands(formation))
      if ((
            coupleIn(band, Position.westColumn),
            coupleIn(band, Position.eastColumn),
          )
          case (final west?, final east?)
          when formation.dancersInRow(band.topRow).length == 2 &&
              formation.dancersInRow(band.bottomRow).length == 2)
        (west: west, east: east)
      else
        null,
  ];
  // The number standing on the west line, from the hands fours that hold one
  // couple of each.
  CoupleNumber? westNumber;
  for (final four in lined) {
    if (four == null) continue;
    final west = numbers[four.west]!;
    if (west == numbers[four.east]) continue;
    if (westNumber != null && westNumber != west) return null;
    westNumber = west;
  }
  if (westNumber == null) return null;

  final turned = <int, CoupleNumber>{};
  void walkIn(Iterable<({int west, int east})?> inward, CoupleNumber end) {
    for (final four in inward) {
      if (four == null) return;
      final west = numbers[four.west]!;
      // Only the number that runs off this end piles up there.
      if (west != numbers[four.east] || west == end) return;
      turned[westNumber == west ? four.east : four.west] = end;
    }
  }

  walkIn(lined, formation.type.topEndNumber);
  walkIn(lined.reversed, formation.type.bottomEndNumber);
  if (turned.isEmpty) return null;
  return formation.withUpdates({
    for (final MapEntry(:key, :value) in formation.dancers.entries)
      if (turned[key.coupleIndex] case final number?)
        key: value.copyWith(number: number),
  });
}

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
