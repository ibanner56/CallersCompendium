import '../model/figure.dart';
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
/// - **a Rory O'More's `twoPlaces`** (v40) is stored only while it names
///   dancers: clearing it removes the key ([roryTwoPlacesParam]).
/// - **a forward and back's `formationText`** (v41) is stored only while a
///   `custom` formation states words: blanking it, or changing the formation
///   to a named one, removes the key ([forwardAndBackFormationTextParam]).
/// - **an ECD figure eight's `crosses` and `casts`** (ECD v2, #2863) are
///   stored only while they name dancers: clearing one removes the key, and
///   turning `double` off sets both back to unspecified, which removes them
///   ([ecdFigureEightStartParams]).
/// - **an ECD destination** (v2, #2860): leaving `custom` drops
///   `destinationText`, and leaving `placeOf` drops `destinationOf`, which
///   only those values read; a `placeOf` whose selector already has a value
///   of its own ([ecdPlaceOfShorthand]) is stored as that value; and an
///   emptied `destinationOf` or `destinationText` is removed, not stored.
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
  final oldDefault = canonicalBeatsFor(taxonomy, move, params);
  if (move == 'figure_8' && key == figure8DoubleParam && value != true) {
    // Stored only while true (see [figure8DoubleParam]); it has no beats rule.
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
  if (move == 'chain' && key == 'who') seedChainHand('chain', params);
  final resolved = taxonomy.resolvedMoveId(Figure(move: move, params: params));
  if (resolved != move) keepOmittedMeaning(taxonomy, move, resolved, params);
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
/// a change of formation to a named one removes it too.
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
