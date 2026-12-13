/// Mirror figures (taxonomy v41, issue #2829): two pairs doing the same move
/// by opposite hands or shoulders, as The Caller's Box writes
/// `Neighbor mirror allemande 1 & 1/2 (ones split twos)`.
///
/// The maintainer ruled (2026-12-12, on the issue) that the mirror is a
/// `mirror` value of the param that already holds the side, as `gate.direction`
/// has one, rather than a separate flag; and that the pair being split is not
/// stored but derived from [mirrorCenterParam] by [invertPairDancerSet].
library;

import 'param_types.dart';

/// The value a mirror figure's side param holds in place of a hand, shoulder
/// or rotation: the two pairs turn opposite ways. The same token as
/// `gate.direction`'s mirror (`gateDirections`).
const String mirrorSide = 'mirror';

/// The param naming the pair that goes through the middle, splitting the
/// other (`ones` in "ones split twos"). Its choices are the pairs
/// [invertPairDancerSet] inverts, so the split pair is always nameable; a
/// line whose center has no inverse (`ones split threes`) is not read as a
/// mirror figure. Stored only while it names a pair and the figure is
/// mirrored: [Taxonomy.entryParams] seeds none, and `applyParamChange` (and
/// [dropStrayMirrorCenter], for an editor that sets params itself) stores
/// none on a figure that is not mirrored and removes it when it is cleared
/// or the figure stops being mirrored. So a figure that is not a split
/// mirror carries no key a peer on taxonomy v40 (whose `validateFigure`
/// rejects a param it does not know) would refuse.
const String mirrorCenterParam = 'center';

/// The moves that take a mirror (the maintainer's list, 2026-12-09), each
/// with the param whose value may be [mirrorSide]. Every one of them also
/// has [mirrorCenterParam].
const Map<String, String> mirrorSideParams = {
  'allemande': 'hand',
  'do_si_do': 'shoulder',
  'pass_through': 'shoulder',
  'shoulder_round': 'shoulder',
  'mad_robin': 'direction',
  'pull_by': 'hand',
};

/// A turn single's side relative to the partner (ECD taxonomy v2, #2829):
/// each dancer turns toward their partner, or away from them, so partners
/// turn opposite ways. A mirror turn, which names neither side. The
/// maintainer's ruling of 12 December 2026 made these two values of the
/// ECD turn single's `shoulder`, beside `cloverleaf`, rather than a mirror
/// flag with a stored side, since "away from partner" names no side.
const String ecdTowardPartner = 'towardPartner';

/// See [ecdTowardPartner].
const String ecdAwayFromPartner = 'awayFromPartner';

/// The ECD moves that take a mirror (ECD taxonomy v2, #2829), each with the
/// param whose value may be [mirrorSide]. The maintainer ruled shoulder
/// round's shape on 12 December 2026, and on 13 December that siding, back
/// to back, hand turns and arm turns carry one too (a set does not).
/// Kept apart from [mirrorSideParams] because none has a
/// [mirrorCenterParam]: English mirror figures rarely have one pair
/// splitting the other, so every center rule ([isMirrored],
/// [hidesMirrorCenter], [dropStrayMirrorCenter], the split words) leaves
/// them alone.
const Map<String, String> ecdMirrorSideParams = {
  'ecd_shoulder_round': 'shoulder',
  'ecd_siding': 'shoulder',
  'ecd_back_to_back': 'shoulder',
  'ecd_hand_turn': 'hand',
  'ecd_arm_turn': 'hand',
};

/// The param of [moveId] (resolved) whose value may be [mirrorSide], in
/// either dance form, or null for a move that takes no mirror.
String? mirrorSideParamOf(String moveId) =>
    mirrorSideParams[moveId] ?? ecdMirrorSideParams[moveId];

/// Whether a figure of [moveId] (resolved) with [params] reads as a mirror:
/// "mirror" before its name, its side slot empty. Contra's mirror moves
/// ([isMirrored]) and ECD's ([ecdMirrorSideParams]) alike.
bool readsAsMirror(String moveId, Map<String, Object?> params) {
  final side = mirrorSideParamOf(moveId);
  return side != null && params[side] == mirrorSide;
}

/// Whether a figure of the move [moveId] (a move id, after alias
/// resolution) with [params] is a contra mirror figure, the kind that may
/// name a [mirrorCenterParam].
bool isMirrored(String moveId, Map<String, Object?> params) {
  final side = mirrorSideParams[moveId];
  return side != null && params[side] == mirrorSide;
}

/// The pair a mirrored figure's center splits, and the center itself, or null
/// when [params] name no center with an inverse. Only meaningful while the
/// figure [isMirrored].
({String center, String split})? mirrorSplit(Map<String, Object?> params) {
  final center = params[mirrorCenterParam];
  if (center is! String) return null;
  final split = invertPairDancerSet(center);
  return split == null ? null : (center: center, split: split);
}

/// Whether an editor leaves the param [key] out for a figure of the move
/// [moveId] (resolved) with [params]: [mirrorCenterParam] while the figure is
/// not mirrored, the only state that reads it (v41, #2829). A per-move
/// default in Settings never offers it: a new figure stores no center
/// ([Taxonomy.dropUnstatedParams]).
bool hidesMirrorCenter(
  String moveId,
  String key,
  Map<String, Object?> params,
) =>
    key == mirrorCenterParam &&
    mirrorSideParams.containsKey(moveId) &&
    !isMirrored(moveId, params);

/// Removes [mirrorCenterParam] from [params] unless [moveId] (a resolved id)
/// is mirrored and the center names a pair: the rule `applyParamChange`
/// applies, for an editor that writes params directly (a meanwhile side or
/// modifier child). Leaves every other move's own `center` alone.
void dropStrayMirrorCenter(String moveId, Map<String, Object?> params) {
  if (!mirrorSideParams.containsKey(moveId)) return;
  final center = params[mirrorCenterParam];
  if (center == null ||
      center == ParamVocab.unspecified ||
      !isMirrored(moveId, params)) {
    params.remove(mirrorCenterParam);
  }
}
