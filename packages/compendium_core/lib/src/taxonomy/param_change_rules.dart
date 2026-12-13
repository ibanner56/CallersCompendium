import '../model/figure.dart';
import 'mirror_figures.dart';
import 'param_types.dart';
import 'taxonomy.dart';

/// Seeds `chain`'s implicit hand from its role (`who`), mirroring ContraDB's
/// own `chainChange` (`figure.js:256-263`), so a chain created or edited in the
/// editor stores the same explicit hand as one parsed from import text
/// (v28, #976). A no-op for any other move or an unrecognized `who`.
void seedChainHand(String moveId, Map<String, Object?> params) {
  if (moveId != 'chain') return;
  final who = params['who'];
  if (who is! String) return;
  final hand = chainHandForWho(who);
  if (hand != null) params['hand'] = hand;
}

/// Applies a change of the non-`beats` param [key] to [value] on a figure of
/// [move] whose params are [params], with every rule that change carries, and
/// returns the move the figure ends up as.
///
/// [params] is changed in place. The returned move differs from [move] only
/// when the change reroutes an inverse pair (`see_saw` ⇄ `do_si_do` on
/// `shoulder`, `swat_the_flea` ⇄ `box_the_gnat` on `hand`).
///
/// One function for the dance editor and for a user compound's expansion
/// (#709), so a parameter a compound fills in gets exactly the follow-on
/// changes the editor would have made. The rules, in order:
///
/// - **hey `length`** (#576): a full or half length drops a stale
///   `meetTarget`, which only applies to the partial lengths.
/// - **promenade `where`** (v30, #989): `in`, `out`, `up` or `down` leave no
///   rotation, so `direction` is reset to the `unspecified` sentinel. It is
///   written rather than removed, because the spec default is concrete.
/// - **a fraction and its `amount`** (v39, #2120), on a move that has both:
///   picking `other` seeds the amount at [kFractionOtherSeedAmount] unless
///   one is already stated, so `other` is never stored without one; picking a
///   named fraction drops the amount, which only `other` reads; and an amount
///   a named fraction states is stored as that fraction
///   ([fractionParamsForAmount]).
/// - **a figure 8's `double`** (v39) is stored only while true: turning it off
///   removes the key, so a figure 8 that is not double carries none
///   ([figure8DoubleParam]).
/// - **an ECD Mad Robin's `double`** (ECD v2, #2862) is stored only while
///   true, the same way ([ecdMadRobinDoubleParam]).
/// - **a Rory O'More's `twoPlaces`** (v40) is stored only while it names
///   dancers: clearing it removes the key ([roryTwoPlacesParam]).
/// - **a forward and back's `formationText`** (v41) is stored only while a
///   `custom` formation states words: blanking it, or changing the formation
///   to a named one, removes the key ([forwardAndBackFormationTextParam]).
///   A balance's custom shape (#2809) uses the same keys and the same rule.
/// - **a hall walk's `faceWhom`** (v41, #2911) is stored only while it names
///   dancers and the `ender` is `face`: clearing it removes the key, setting
///   it beside another ender stores nothing, and changing the ender to
///   anything but `face` removes it ([hallFaceWhomParam]).
/// - **a mirror figure's `center`** (v41, #2829) is stored only while it
///   names a pair and the figure is mirrored: clearing it removes the key,
///   setting it on a figure that is not mirrored stores nothing, and
///   changing the side param ([mirrorSideParams]) to anything but
///   [mirrorSide] removes it.
/// - **an ECD figure eight's `crosses` and `casts`** (ECD v2, #2863) are
///   stored only while they name dancers: clearing one removes the key, and
///   turning `double` off sets both back to unspecified, which removes them
///   ([ecdFigureEightStartParams]).
/// - **an ECD destination** (v2, #2860): leaving `custom` drops
///   `destinationText`, and leaving `placeOf` drops `destinationOf`, which
///   only those values read; a `placeOf` whose selector already has a value
///   of its own ([ecdPlaceOfShorthand]) is stored as that value; and an
///   emptied `destinationOf` or `destinationText` is removed, not stored.
/// - **an ECD end facing** (v2, #2861): leaving `facingDancer` drops
///   `endFacingWhom`, leaving `custom` drops `endFacingText`, an emptied
///   one is removed, not stored, and so is `endFacing` set back to not
///   stated on a movement that took it only in v2
///   ([applyEcdEndFacingChange], [Taxonomy.neverStoresParamValue]).
/// - **a balance's shape** (contra v41, ECD v2; #2809): a contra balance
///   shows `formation` only while `who` is `everyone`, and `hand` otherwise
///   or in a star ([hidesBalanceField]), so the change that hides one clears
///   it. `who` leaving `everyone` resets `formation` to the sentinel, and `who`
///   becoming `everyone` drops `hand` unless the formation is a star; a
///   formation other than a star, while `who` is `everyone`, drops `hand`
///   too. In both forms a formation other than `custom` drops its text.
/// - **a contra corners' `fraction`** (v41) is stored only while half:
///   setting it back to full removes the key ([contraCornersFractionParam]).
///   Unlike those above it carries beats (half 8, full 16), so the beats
///   rule below still runs. A petronella's `twoPerson`, `who`, `places` and
///   `direction` (v41) are removed the same way when set back to a plain
///   petronella's value ([Taxonomy.neverStoresParamValue]).
/// - **a `balance` flag** shifts `beats` by +4 (on) or -4 (off) from the
///   current count, clamped to 0..64, including a manual override, and returns
///   before the rules below.
/// - **chain `who`** (#976) rewrites the role-implied `hand`.
/// - **inverse pairs** are rerouted by their pinned value.
/// - **beats** are reconciled with the move's canonical default (#262): a
///   change that shifts the default snaps `beats` to it, and one that leaves
///   it put never disturbs an existing count. A missing or non-int `beats` is
///   always seeded. A manual override ([beatsTouched]) is kept, unless
///   [aggressiveBeats] (#689) is on and the default actually moved.
String applyParamChange(
  Taxonomy taxonomy, {
  required String move,
  required Map<String, Object?> params,
  required String key,
  required Object? value,
  required bool beatsTouched,
  required bool aggressiveBeats,
  bool seedFractionAmount = true,
}) {
  if (move == 'hey' && key == 'length') {
    final partial = value == 'lessThanHalf' || value == 'betweenHalfAndFull';
    if (!partial) params.remove('meetTarget');
  }
  if (move == 'promenade' && key == 'where') {
    const rotationless = {'in', 'out', 'up', 'down'};
    if (rotationless.contains(value)) {
      params['direction'] = ParamVocab.unspecified;
    }
  }
  final balanceKind = _balanceKind(taxonomy, move);
  clearHiddenBalanceFields(
    taxonomy,
    move: move,
    params: params,
    key: key,
    value: value,
  );
  final oldDefault = canonicalBeatsFor(taxonomy, move, params);
  if (move == 'figure_8' && key == figure8DoubleParam && value != true) {
    // Stored only while true (see [figure8DoubleParam]); it has no beats rule.
    params.remove(key);
    return move;
  }
  if (move == 'ecd_mad_robin' &&
      key == ecdMadRobinDoubleParam &&
      value != true) {
    // Stored only while true (see [ecdMadRobinDoubleParam]); no beats rule.
    params.remove(key);
    return move;
  }
  if (move == 'rory_o_more' &&
      key == roryTwoPlacesParam &&
      (value == null || value == ParamVocab.unspecified)) {
    // Stored only while stated (see [roryTwoPlacesParam]); no beats rule.
    params.remove(key);
    return move;
  }
  if (move == 'star_promenade' &&
      starPromenadeCenterParams.contains(key) &&
      (value == null || value == ParamVocab.unspecified)) {
    // Stored only while stated (see [starPromenadeCenterParams]).
    params.remove(key);
    return move;
  }
  // Stored only while a `custom` formation states words; no beats rule.
  if (applyFormationTextChange(params: params, key: key, value: value)) {
    return move;
  }
  if (applyFigureEightStartChange(
    move: move,
    params: params,
    key: key,
    value: value,
  )) {
    return move;
  }
  if (applyEcdDestinationChange(
    taxonomy,
    move: move,
    params: params,
    key: key,
    value: value,
  )) {
    return move;
  }
  if (applyEcdEndFacingChange(
    taxonomy,
    move: move,
    params: params,
    key: key,
    value: value,
  )) {
    return move;
  }
  final mirrorMove = taxonomy.resolve(move)?.id;
  if (mirrorSideParams.containsKey(mirrorMove)) {
    if (key == mirrorCenterParam &&
        (value == null ||
            value == ParamVocab.unspecified ||
            !isMirrored(mirrorMove!, params))) {
      // Stored only while it names a pair and the figure is mirrored (see
      // [mirrorCenterParam]): a figure that is not mirrored has no pair
      // splitting the other, and a taxonomy v40 device rejects the key.
      params.remove(key);
      return move;
    }
    // A figure that stops being mirrored has no pair splitting the other.
    if (key == mirrorSideParams[mirrorMove] && value != mirrorSide) {
      params.remove(mirrorCenterParam);
    }
  }
  if (hallMoveIds.contains(mirrorMove ?? move)) {
    if (key == hallFaceWhomParam &&
        (value == null ||
            value == ParamVocab.unspecified ||
            params['ender'] != hallEnderFace)) {
      // Stored only while it names dancers and the ender is `face` (see
      // [hallFaceWhomParam]); no beats rule.
      params.remove(key);
      return move;
    }
    // A hall walk that stops ending with a facing faces no one.
    if (key == 'ender' && value != hallEnderFace) {
      params.remove(hallFaceWhomParam);
    }
  }
  final setByFractionRule = applyFractionAmountChange(
    taxonomy,
    move: move,
    params: params,
    key: key,
    value: value,
    seed: seedFractionAmount,
  );
  if (!setByFractionRule &&
      key == 'balance' &&
      value is bool &&
      _isBalanceFlag(taxonomy, move)) {
    final wasOn = _effectiveBalance(taxonomy, move, params);
    params[key] = value;
    if (wasOn != value) {
      final current = params['beats'];
      final base = current is int ? current : oldDefault;
      if (base != null) {
        params['beats'] = (base + (value ? 4 : -4)).clamp(0, 64);
      }
    }
    return move;
  }
  if (!setByFractionRule) params[key] = value;
  if ((move == 'contra_corners' || move == 'petronella') &&
      taxonomy.neverStoresParamValue(move, key, value)) {
    // A contra corners' fraction is stored only while half (see
    // [contraCornersFractionParam]); the beats reconcile below from the
    // default it falls back to. A petronella's new params (v41) only while
    // they are not a plain petronella's ([petronellaTwoPersonParam]).
    params.remove(key);
  }
  if (move == 'chain' && key == 'who') seedChainHand('chain', params);
  final resolved = taxonomy.resolvedMoveId(Figure(move: move, params: params));
  if (resolved != move) keepOmittedMeaning(taxonomy, move, resolved, params);
  // A formation written as the sentinel only to leave an alias's pin
  // (`balance_the_ring` → `balance`) is not stored (see
  // [Taxonomy.dropUnstatedParams]).
  if (balanceKind != null) taxonomy.dropUnstatedParams(resolved, params);
  final newDefault = canonicalBeatsFor(taxonomy, resolved, params);
  if (newDefault == null) return resolved;
  if (beatsTouched) {
    if (aggressiveBeats && newDefault != oldDefault) {
      params['beats'] = newDefault;
    }
    return resolved;
  }
  final currentBeats = params['beats'];
  if (currentBeats is! int || newDefault != oldDefault) {
    params['beats'] = newDefault;
  }
  return resolved;
}

/// Applies the rule of an ECD figure eight's `crosses` and `casts` (ECD v2,
/// #2863) for a change of [key] to [value] on a figure of [move], and returns
/// whether it stored the change itself (so the caller does not set [key]
/// again). Part of [applyParamChange]; public for an editor that does not
/// reconcile beats (a meanwhile side or modifier child).
///
/// Who crosses and who casts to start is said only of a double figure eight:
/// turning `double` off sets both back to unspecified, which is stored as no
/// key, and returns false, so the caller stores `double`. Clearing either to
/// unspecified removes its key ([ecdFigureEightStartParams]). Any other
/// change returns false and touches nothing.
bool applyFigureEightStartChange({
  required String move,
  required Map<String, Object?> params,
  required String key,
  required Object? value,
}) {
  if (move != ecdFigureEightMoveId) return false;
  if (key == 'double' && value != true) {
    params.removeWhere((k, _) => ecdFigureEightStartParams.contains(k));
    return false;
  }
  if (ecdFigureEightStartParams.contains(key) &&
      (value == null || value == ParamVocab.unspecified)) {
    params.remove(key);
    return true;
  }
  return false;
}

/// Writes into [params] each param it leaves out whose omitted meaning
/// differs between [from] and [to], at what it meant under [from]: a figure
/// re-routed between an alias and its target keeps its values, although the
/// two read an omitted param differently ([MoveAlias.defaultParams]). A pass
/// by that left `who` out (neighbors), turned into a pass through (whose
/// omitted `who` is unstated), states `who: neighbors`.
void keepOmittedMeaning(
  Taxonomy taxonomy,
  String from,
  String to,
  Map<String, Object?> params,
) {
  final def = taxonomy.resolve(from);
  if (def == null) return;
  for (final key in def.params.keys) {
    if (params.containsKey(key)) continue;
    final before = taxonomy.defaultParamValue(from, key);
    if (before != taxonomy.defaultParamValue(to, key)) params[key] = before;
  }
}

/// Applies the fraction/amount rule (#2120) for a change of [key] to [value],
/// when [move] has a `fraction` with an `amount` and [key] is one of them, and
/// returns whether it handled the change (so the caller does not set [key]
/// again). Part of [applyParamChange]; public for an editor that does not
/// reconcile beats (a meanwhile side or modifier child, whose container's
/// beats count) but must still never store `other` without an amount.
///
/// [seed] false leaves an `other` with no amount as it is: compound expansion
/// passes an argument chosen before taxonomy v39, which states none, and must
/// not have one invented for it. A non-numeric amount is refused (the params
/// are left as they were): `other` always states one.
bool applyFractionAmountChange(
  Taxonomy taxonomy, {
  required String move,
  required Map<String, Object?> params,
  required String key,
  required Object? value,
  bool seed = true,
}) {
  final def = taxonomy.resolve(move);
  if (def == null || !def.params.containsKey(fractionAmountParam)) {
    return false;
  }
  if (key == 'fraction') {
    params['fraction'] = value;
    if (value == 'other') {
      if (seed && statedFractionAmount(params) == null) {
        params[fractionAmountParam] = kFractionOtherSeedAmount;
      }
    } else {
      params.remove(fractionAmountParam);
    }
    return true;
  }
  if (key == fractionAmountParam) {
    final normalized = value is num ? fractionParamsForAmount(value) : null;
    // Refused: not an amount (`unspecified` included) or out of domain.
    if (normalized == null) return true;
    params.remove(fractionAmountParam);
    params.addAll(normalized);
    return true;
  }
  return false;
}

/// Applies a change of [key] to [value] in [params] under the rule for a
/// forward and back's words (#2808, taxonomy v41): its
/// [forwardAndBackFormationTextParam] is stored only while the formation is
/// `custom` and the words are not blank, so blanking them removes the key, and
/// a change of formation to a named one removes it too. The rule reads only
/// the keys, so it holds for a balance's custom shape (#2809) as well.
///
/// Returns true when [key] is the words, which this has set or removed; false
/// for any other key, which the caller still sets (a change of `formation`
/// included: this only removes the words it leaves behind). Shared by
/// [applyParamChange] and the meanwhile side editor, which sets a side's
/// params without it.
bool applyFormationTextChange({
  required Map<String, Object?> params,
  required String key,
  required Object? value,
}) {
  if (key == forwardAndBackFormationTextParam) {
    if (value is String &&
        value.trim().isNotEmpty &&
        params['formation'] == forwardAndBackCustomFormation) {
      params[key] = value;
    } else {
      params.remove(key);
    }
    return true;
  }
  if (key == 'formation' && value != forwardAndBackCustomFormation) {
    params.remove(forwardAndBackFormationTextParam);
  }
  return false;
}

/// The canonical `beats` default of [move] for [params], ignoring any explicit
/// `beats` so the taxonomy re-derives it from the driver params. Null when
/// the move is unknown, has no `beats` param, or resolves to a non-int.
int? canonicalBeatsFor(
  Taxonomy taxonomy,
  String move,
  Map<String, Object?> params,
) {
  final def = taxonomy.resolve(move);
  if (def == null || !def.params.containsKey('beats')) return null;
  final probeParams = Map<String, Object?>.of(params)..remove('beats');
  final beats = taxonomy.effectiveParams(
    Figure(move: move, params: probeParams),
  )['beats'];
  return beats is int ? beats : null;
}

/// Whether [move] declares `balance` as a boolean flag, as opposed to swing's
/// `prefix` choice, which has its own 8→16 timing.
bool _isBalanceFlag(Taxonomy taxonomy, String move) =>
    taxonomy.resolve(move)?.params['balance']?.kind == ParamKind.flag;

/// The effective `balance` flag for [params], falling back to the spec
/// default.
bool _effectiveBalance(
  Taxonomy taxonomy,
  String move,
  Map<String, Object?> params,
) =>
    taxonomy.effectiveParams(
      Figure(move: move, params: Map<String, Object?>.of(params)),
    )['balance'] ==
    true;

/// Which balance [move] is, by the move it resolves to: `contra` for
/// `balance` (and its `balance_the_ring` alias), `ecd` for `ecd_balance` (and
/// `ecd_balance_ring`), null for any other move.
String? _balanceKind(Taxonomy taxonomy, String move) =>
    switch (taxonomy.resolve(move)?.id) {
      'balance' => 'contra',
      'ecd_balance' => 'ecd',
      _ => null,
    };

/// Whether an editor leaves the param [key] out for a balance of [move] with
/// [params] (contra taxonomy v41, ECD v2; #2809), false for any other move:
///
/// - the formation's own words ([balanceFormationTextParam]) unless the
///   formation is [balanceFormationCustom];
/// - on a contra balance, `formation` unless `who` is `everyone` (a source
///   that names a shape names the whole set), and `hand` while `who` is
///   `everyone`, unless the formation is a star, where a balance always
///   states its hand (the maintainer's ruling, 2026-12-09).
///
/// [applyParamChange] clears a field the moment a change hides it, so a
/// hidden value cannot go stale. A field that holds a stated value is never
/// hidden, whatever the others say: one an import, a per-move default or a
/// build before v41 stored (`everyone balance right hand`) is shown, so it
/// can be seen and cleared.
bool hidesBalanceField(
  Taxonomy taxonomy,
  String move,
  String key,
  Map<String, Object?> params,
) {
  final kind = _balanceKind(taxonomy, move);
  if (kind == null) return false;
  final stated = params[key];
  if (stated != null && stated != ParamVocab.unspecified && stated != '') {
    return false;
  }
  final effective = taxonomy.effectiveParams(
    Figure(move: move, params: params),
  );
  final formation = effective[balanceFormationParam];
  if (key == balanceFormationTextParam) {
    return formation != balanceFormationCustom;
  }
  if (kind != 'contra') return false;
  final everyone = effective['who'] == 'everyone';
  if (key == balanceFormationParam) return !everyone;
  if (key == 'hand') return everyone && formation != 'star';
  return false;
}

/// The clearing half of [hidesBalanceField], for a change of [key] to
/// [value] on a balance of [move]: whatever the change hides is cleared
/// from [params] before it is applied (the caller then sets [key]). A no-op
/// for any other move. `formation` is reset to the sentinel rather than
/// removed, so a `balance_the_ring` leaving its pin does not read it back as
/// `ring`; `hand` and the formation's words are removed. Part of
/// [applyParamChange]; public for an editor that does not reconcile beats (a
/// meanwhile side or modifier child), as [applyFractionAmountChange] is.
void clearHiddenBalanceFields(
  Taxonomy taxonomy, {
  required String move,
  required Map<String, Object?> params,
  required String key,
  required Object? value,
}) {
  final kind = _balanceKind(taxonomy, move);
  if (kind == null) return;
  if (key == balanceFormationParam && value != balanceFormationCustom) {
    params.remove(balanceFormationTextParam);
  }
  if (kind != 'contra') return;
  final effective = taxonomy.effectiveParams(
    Figure(move: move, params: params),
  );
  if (key == 'who') {
    if (value != 'everyone') {
      params[balanceFormationParam] = ParamVocab.unspecified;
      params.remove(balanceFormationTextParam);
    } else if (effective[balanceFormationParam] != 'star') {
      params.remove('hand');
    }
  } else if (key == balanceFormationParam &&
      value != 'star' &&
      effective['who'] == 'everyone') {
    params.remove('hand');
  }
}

/// Applies the ECD destination rule (v2, #2860) for a change of [key] to
/// [value] on a figure of [move] whose params are [params], and returns
/// whether it handled the change (so the caller sets nothing more). Only a
/// change of `destination`, [ecdDestinationOfParam] or
/// [ecdDestinationTextParam] is handled, on a move that has them (an ECD
/// movement that takes a destination; contra's `destination` is left to the
/// ordinary path). None of the three moves beats.
///
/// Public for an editor that does not reconcile beats (a meanwhile side or a
/// modifier child) but must still store a destination's words only while its
/// value reads them.
bool applyEcdDestinationChange(
  Taxonomy taxonomy, {
  required String move,
  required Map<String, Object?> params,
  required String key,
  required Object? value,
}) {
  if (key != 'destination' &&
      key != ecdDestinationOfParam &&
      key != ecdDestinationTextParam) {
    return false;
  }
  final def = taxonomy.resolve(move);
  if (def == null || !def.params.containsKey(ecdDestinationOfParam)) {
    return false;
  }
  params[key] = value;
  final shorthand = ecdPlaceOfShorthand[params[ecdDestinationOfParam]];
  if (params['destination'] == 'placeOf' && shorthand != null) {
    params['destination'] = shorthand;
  }
  if (!keepsEcdDestinationOf(params)) params.remove(ecdDestinationOfParam);
  if (!keepsEcdDestinationText(params)) {
    params.remove(ecdDestinationTextParam);
  }
  return true;
}

/// Applies the ECD end-facing rule (v2, #2861) for a change of [key] to
/// [value] on a figure of [move] whose params are [params], and returns
/// whether it handled the change (so the caller sets nothing more). Only a
/// change of `endFacing`, [ecdEndFacingWhomParam] or [ecdEndFacingTextParam]
/// is handled, on a move that has them (an ECD movement; contra's
/// `endFacing` is left to the ordinary path). The dancer faced is kept only
/// while the facing is [ecdEndFacingDancer], and the words only while it is
/// `custom`. None of the three moves beats.
///
/// Public for an editor that does not reconcile beats (a meanwhile side or a
/// modifier child), as [applyEcdDestinationChange] is.
bool applyEcdEndFacingChange(
  Taxonomy taxonomy, {
  required String move,
  required Map<String, Object?> params,
  required String key,
  required Object? value,
}) {
  if (key != 'endFacing' &&
      key != ecdEndFacingWhomParam &&
      key != ecdEndFacingTextParam) {
    return false;
  }
  final def = taxonomy.resolve(move);
  if (def == null || !def.params.containsKey(ecdEndFacingWhomParam)) {
    return false;
  }
  params[key] = value;
  // A facing set back to not stated, on a movement that took `endFacing`
  // only in v2, is not stored: an ECD v1 build refuses the key.
  if (taxonomy.neverStoresParamValue(move, 'endFacing', params['endFacing'])) {
    params.remove('endFacing');
  }
  if (!keepsEcdEndFacingWhom(params)) params.remove(ecdEndFacingWhomParam);
  if (!keepsEcdEndFacingText(params)) params.remove(ecdEndFacingTextParam);
  return true;
}
