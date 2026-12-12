import 'package:meta/meta.dart';

import '../model/enums.dart';
import '../model/figure.dart';
import '../validation/validation.dart';
import 'move_def.dart';
import 'param_types.dart';
import 'user_figure_use.dart';

/// A versioned, per-form move taxonomy.
///
/// Taxonomy is data shipped with the app; adding moves/params is additive,
/// renames are migrations. Stored figures carry their own `schemaVersion`,
/// so old data always parses (validation may flag it, never reject it).
@immutable
class Taxonomy {
  Taxonomy({
    required this.version,
    required this.form,
    required List<MoveDef> moves,
    List<MoveAlias> aliases = const [],
    String? label,
  }) : label = label ?? '${form.name} taxonomy',
       moves = Map.unmodifiable({for (final m in moves) m.id: m}),
       aliases = Map.unmodifiable({for (final a in aliases) a.id: a}) {
    for (final alias in aliases) {
      final target = this.moves[alias.targetMove];
      if (target == null) {
        throw ArgumentError(
          'alias "${alias.id}" targets unknown move "${alias.targetMove}"',
        );
      }
      for (final key in alias.pinnedParams.keys) {
        if (!target.params.containsKey(key)) {
          throw ArgumentError(
            'alias "${alias.id}" pins unknown param "$key" of '
            '"${alias.targetMove}"',
          );
        }
      }
      for (final MapEntry(:key, :value) in alias.defaultParams.entries) {
        final spec = target.params[key];
        if (spec == null || !spec.validate(value)) {
          throw ArgumentError(
            'alias "${alias.id}" defaults "$key" of "${alias.targetMove}" '
            'to "$value", which that move does not accept',
          );
        }
      }
    }
    // Build the inverse-pair lookup table from aliases that declare one.
    // Each alias with an inversePairId pins exactly ONE param; the lookup maps
    // (moveId, paramKey, pinnedValue) → counterpartId in BOTH directions. The
    // axis may have more than two values (`long_lines` ⇄ `forward_and_back`
    // on `formation`): the alias side routes away on any value but its pin,
    // and the target side routes to the alias on the pin alone.
    final pairs = <String, _InversePairEntry>{};
    for (final alias in aliases) {
      final inversePairId = alias.inversePairId;
      if (inversePairId == null) continue;
      // Validate that the inversePairId resolves to a known move or alias —
      // a typo here would let resolvedMoveId rewrite persisted figures to a
      // non-existent id during the one-time migration, silently corrupting
      // user data with the done marker preventing a retry.
      if (!this.moves.containsKey(inversePairId) &&
          !this.aliases.containsKey(inversePairId)) {
        throw ArgumentError(
          'alias "${alias.id}" declares inversePairId "$inversePairId" '
          'which is neither a known move nor a known alias',
        );
      }
      if (alias.pinnedParams.length != 1) {
        throw ArgumentError(
          'alias "${alias.id}" declares an inversePairId but pins '
          '${alias.pinnedParams.length} params (expected exactly 1)',
        );
      }
      final paramKey = alias.pinnedParams.keys.single;
      final pinnedValue = alias.pinnedParams[paramKey];
      // Alias side: when the pinned param takes the OPPOSITE value, re-route
      // to the inverse pair id.
      pairs[alias.id] = _InversePairEntry(
        paramKey: paramKey,
        pinnedValue: pinnedValue,
        inversePairId: inversePairId,
      );
      // Target side: when the target move takes the ALIAS's pinned value,
      // re-route to the alias. A duplicate target would half-register the
      // second pair and silently break the "both directions" guarantee.
      if (pairs.containsKey(alias.targetMove)) {
        throw ArgumentError(
          'alias "${alias.id}" declares inversePairId targeting '
          '"${alias.targetMove}", but that target already has an '
          'inverse-pair entry from another alias',
        );
      }
      pairs[alias.targetMove] = _InversePairEntry(
        paramKey: paramKey,
        pinnedValue: pinnedValue,
        inversePairId: alias.id,
      );
    }
    _inversePairs = Map.unmodifiable(pairs);
  }

  final int version;
  final DanceForm form;

  /// What this taxonomy is called in a validation message: `contra taxonomy`
  /// by default, or a registry's name for a taxonomy that lays several forms'
  /// moves together (`TaxonomyRegistry`).
  final String label;
  final Map<String, MoveDef> moves;
  final Map<String, MoveAlias> aliases;

  /// Lookup table for inverse-pair re-routing, built from aliases with
  /// [MoveAlias.inversePairId]. Key: move id (alias OR target). Value: the
  /// param key, the alias's pinned value, and the counterpart id.
  late final Map<String, _InversePairEntry> _inversePairs;

  /// Neutral `beats` fallback surfaced by [effectiveParams] for an unknown
  /// move that carries no explicit count. Mirrors the custom/free-text move's
  /// default (a typical contra figure length): it keeps duration/phrase math
  /// sane without inventing a per-move value we can't know (issue #358).
  static const int _unknownMoveBeatsFallback = 8;

  /// Looks up a move id, resolving aliases to their canonical move.
  MoveDef? resolve(String moveId) {
    final direct = moves[moveId];
    if (direct != null) return direct;
    final alias = aliases[moveId];
    return alias == null ? null : moves[alias.targetMove];
  }

  /// Effective parameter values for [figure]: alias pins, then figure
  /// params, then spec defaults for anything still missing.
  ///
  /// For moves with a [MoveDef.paramBeats] table, `beats` is derived from the
  /// effective value of the driver parameter — unless the figure (or its
  /// alias) pins `beats` explicitly, in which case that pinned value wins. A
  /// driver value absent from the table leaves the flat spec default in place.
  ///
  /// For an **unknown move** (one not in this taxonomy, e.g. a figure authored
  /// in a newer app version or a since-removed move) this returns the figure's
  /// own params as-is instead of throwing — a best-effort result that lets the
  /// renderer, editor, and analysis paths degrade gracefully rather than crash.
  /// The move id and its params are never coerced or discarded here, so the
  /// figure round-trips losslessly and renders/edits normally again once the
  /// move is known (issue #358). Use [validateFigure] to detect the
  /// `unknown_move` condition; this method deliberately never fails.
  Map<String, Object?> effectiveParams(Figure figure) {
    // Keep reads tolerant of v34 figures that have not crossed a persistence
    // boundary yet.  The normalizer is lossless and gives every consumer the
    // v35 vocabulary without requiring each renderer/editor to duplicate the
    // compatibility table.
    final normalized = normalizeFigureV35(figure);
    final def = resolve(normalized.move);
    if (def == null) {
      // Unknown move: return a best-effort copy of the figure's own params
      // (never mutate [figure.params]). Preserve an authored `beats`; only
      // when it is absent fall back to a neutral default so downstream
      // duration/phrase math doesn't read 0 beats for a move we can't
      // recognize. We can't know the real per-move count, so a generic
      // default is the correct non-destructive choice.
      final effective = Map<String, Object?>.of(normalized.params);
      effective.putIfAbsent('beats', () => _unknownMoveBeatsFallback);
      return effective;
    }

    final alias = aliases[normalized.move];
    final effective = {
      for (final entry in def.params.entries)
        entry.key: normalized.params.containsKey(entry.key)
            ? normalized.params[entry.key]
            : (alias?.pinnedParams.containsKey(entry.key) ?? false)
            ? alias!.pinnedParams[entry.key]
            : (alias?.defaultParams.containsKey(entry.key) ?? false)
            ? alias!.defaultParams[entry.key]
            : entry.value.defaultValue,
    };
    final paramBeats = def.paramBeats;
    if (paramBeats != null &&
        !normalized.params.containsKey('beats') &&
        !(alias?.pinnedParams.containsKey('beats') ?? false)) {
      final derived = paramBeats.derive(effective);
      if (derived != null) effective['beats'] = derived;
    }
    return effective;
  }

  /// What a figure of [moveId] means by leaving [param] out, as
  /// [effectiveParams] reads it: the alias's pin, else its
  /// [MoveAlias.defaultParams] entry, else the resolved move's
  /// [ParamSpec.defaultValue]. Null for an unknown move or param.
  ///
  /// Use this, not `resolve(moveId).params[param].defaultValue`, wherever the
  /// figure's own id is at hand: a `pass_by` leaves `who` as `neighbors`,
  /// where its target, `pass_through`, leaves it unstated.
  Object? defaultParamValue(String moveId, String param) {
    final alias = aliases[moveId];
    if (alias != null && alias.pinnedParams.containsKey(param)) {
      return alias.pinnedParams[param];
    }
    if (alias != null && alias.defaultParams.containsKey(param)) {
      return alias.defaultParams[param];
    }
    return resolve(moveId)?.params[param]?.defaultValue;
  }

  /// Whether a figure's id already says [param] on [moveId], so a picker of
  /// values for it (Advanced search, Settings' per-move defaults) does not
  /// offer it: the param an alias listed as a move pins (`long_lines`'
  /// formation, `pass_by`'s pass type), or, on that alias's target, the same
  /// param when the target's own default is not the pin. A pass through's
  /// `passType` is `through` by its id and `by` only as a pass by, and
  /// neither is stored (taxonomy v40). A forward and back's `formation` is
  /// offered: its default is the pin, and its other values are stored.
  bool isParamNamedById(String moveId, String param) {
    final alias = aliases[moveId];
    if (alias != null) {
      return alias.listedAsMove && alias.pinnedParams.containsKey(param);
    }
    final own = moves[moveId]?.params[param]?.defaultValue;
    return aliases.values.any(
      (listed) =>
          listed.listedAsMove &&
          listed.targetMove == moveId &&
          listed.inversePairId == moveId &&
          listed.pinnedParams.length == 1 &&
          listed.pinnedParams.containsKey(param) &&
          own != listed.pinnedParams[param],
    );
  }

  /// The params the figure editor seeds when [moveId] is first picked: the
  /// move's [effectiveParams], with each spec's [ParamSpec.entryDefault]
  /// laid over its [ParamSpec.defaultValue]. Everything that reads a stored
  /// figure keeps using [effectiveParams]; only entry differs.
  Map<String, Object?> entryParams(String moveId) {
    final params = effectiveParams(Figure(move: moveId));
    final def = resolve(moveId);
    if (def == null) return params;
    for (final entry in def.params.entries) {
      final seeded = entry.value.requiredOnEntry
          ? ParamVocab.unspecified
          : entry.value.entryDefault;
      if (seeded != null) params[entry.key] = seeded;
    }
    dropUnstatedParams(moveId, params);
    return params;
  }

  /// The [ParamSpec.requiredOnEntry] params [figure] leaves unstated, in the
  /// move's param order: those its effective value holds as
  /// [ParamVocab.unspecified]. Empty for an unknown move.
  List<String> unstatedRequiredParams(Figure figure) {
    final def = resolve(figure.move);
    if (def == null) return const [];
    final effective = effectiveParams(figure);
    return [
      for (final MapEntry(:key, :value) in def.params.entries)
        if (value.requiredOnEntry && effective[key] == ParamVocab.unspecified)
          key,
    ];
  }

  /// Removes the params a figure keeps only while they are stated, from
  /// [params] in place: a fraction's `amount` (#2120) unless an `other`
  /// fraction states it, a figure 8's `double` unless it is true, a Rory
  /// O'More's `twoPlaces` (v40) unless it names dancers, a roll away's
  /// `where` (v41) unless it is stated (the figure codec writes it back on a
  /// roll away whose guiding dancer stays put, #2736), an ECD figure
  /// eight's `crosses` and `casts` (ECD v2) unless they name dancers on a
  /// double figure eight, an ECD destination's `destinationOf` or
  /// `destinationText` (ECD v2, #2860) unless its `placeOf` or `custom`
  /// destination states it, and a contra corners' `fraction` (v41) unless
  /// it is half. None is an entry
  /// default, so a figure that states none stores no such key, and a peer on
  /// an older taxonomy (whose `validateFigure` rejects a param it does not
  /// know) only ever meets one on a figure that states it. Every path that fills a figure's params from
  /// [effectiveParams] (picking the move, and the free-text entry's draft)
  /// passes through here.
  void dropUnstatedParams(String moveId, Map<String, Object?> params) {
    if (statedFractionAmount(params) == null) {
      params.remove(fractionAmountParam);
    }
    params.removeWhere(
      (key, value) => neverStoresParamValue(moveId, key, value),
    );
    if (moveId == ecdFigureEightMoveId) {
      // Only a double figure eight says who crosses and who casts.
      final isDouble = params['double'] == true;
      params.removeWhere(
        (key, value) =>
            ecdFigureEightStartParams.contains(key) &&
            (value == ParamVocab.unspecified || !isDouble),
      );
    }
    if (!keepsEcdDestinationOf(params)) params.remove(ecdDestinationOfParam);
    if (!keepsEcdDestinationText(params)) {
      params.remove(ecdDestinationTextParam);
    }
  }

  /// Whether a figure of [moveId] never stores [param] as [value], whatever
  /// else it states: the rules of [dropUnstatedParams] that read only the
  /// param's own value. A figure 8's `double` is stored only while true, a
  /// Rory O'More's `twoPlaces` and a roll away's `where` only while stated,
  /// and a contra corners' `fraction` (v41) only while half. Search judges a
  /// value by this (the Advanced panel offers none it is true of, and the
  /// saved-search resolver reports one), because a leaf for such a value
  /// could match no stored figure.
  ///
  /// The rules that read a sibling are left out on purpose: an amount kept
  /// only beside an `other` fraction, an ECD destination's `destinationOf` or
  /// `destinationText` kept only beside a `placeOf` or `custom` destination,
  /// and an ECD figure eight's `crosses` and `casts` kept only on a double
  /// one. A value of one of those is stored on a figure that states its
  /// sibling, so judging it alone would hide a filter that matches.
  bool neverStoresParamValue(String moveId, String param, Object? value) =>
      switch ((moveId, param)) {
        ('figure_8', figure8DoubleParam) => value != true,
        ('rory_o_more', roryTwoPlacesParam) ||
        ('roll_away', 'where') => value == ParamVocab.unspecified,
        ('contra_corners', contraCornersFractionParam) => value != 'half',
        _ => false,
      };

  /// [params] as a figure of [move] stores them: without a value an alias
  /// listed as a move ([MoveAlias.listedAsMove]) pins, which the alias
  /// supplies itself. So a `long_lines` never stores `formation: longLines`:
  /// a build before taxonomy v39 knows no `formation`, and its
  /// [validateFigure] rejects the key, which drops, among others, a synced
  /// shorthand holding the figure. Every other alias keeps what it stores.
  ///
  /// Two more drops keep a `pass_through` or `pass_by` (one figure since
  /// taxonomy v40) free of keys a v39 build rejects: the target of a listed
  /// alias's inverse pair does not store that pair's param at its own default
  /// (a pass through's `passType: through`; its id says it), and a
  /// [ParamSpec.requiredOnEntry] param is not stored as
  /// [ParamVocab.unspecified] where leaving it out already means that (a pass
  /// through's `who`, a pass by's `where`).
  /// Returns [params] itself when nothing is dropped.
  Map<String, Object?> withoutListedAliasPins(
    String move,
    Map<String, Object?> params,
  ) {
    final alias = aliases[move];
    final def = resolve(move);
    final pair = _inversePairs[move];
    final pairAlias = alias == null && pair != null
        ? aliases[pair.inversePairId]
        : null;
    bool dropped(String key, Object? value) {
      if (alias != null &&
          alias.listedAsMove &&
          alias.pinnedParams.containsKey(key) &&
          alias.pinnedParams[key] == value) {
        return true;
      }
      if (pairAlias != null &&
          pairAlias.listedAsMove &&
          key == pair!.paramKey &&
          // Never the alias's own pin: a `forward_and_back` left in long
          // lines (its default) is a `long_lines` that has not been routed.
          value != pair.pinnedValue &&
          value == def?.params[key]?.defaultValue) {
        return true;
      }
      return value == ParamVocab.unspecified &&
          (def?.params[key]?.requiredOnEntry ?? false) &&
          defaultParamValue(move, key) == ParamVocab.unspecified;
    }

    if (!params.entries.any((e) => dropped(e.key, e.value))) return params;
    return {
      for (final e in params.entries)
        if (!dropped(e.key, e.value)) e.key: e.value,
    };
  }

  /// Converts v34 move ids and parameter keys to the v35 representation.
  ///
  /// This is intentionally recursive: structural containers store child
  /// figures in `params['figures']`, and imports/restores use the same write
  /// path as ordinary edits.
  Figure normalizeFigureV35(Figure figure) {
    List<Figure>? children;
    if (figure.isContainer) {
      final originalChildren = figure.subFigures;
      for (var i = 0; i < originalChildren.length; i++) {
        final child = originalChildren[i];
        final normalizedChild = normalizeFigureV35(child);
        if (!identical(normalizedChild, child) && children == null) {
          children = originalChildren.sublist(0, i);
        }
        children?.add(normalizedChild);
      }
    }
    final legacyMove = figure.move;
    final move = normalizeV35MoveId(legacyMove);
    final params = normalizeV35Params(legacyMove, figure.params);
    if (children != null) {
      params['figures'] = List<Figure>.unmodifiable(children);
    }
    if (move == figure.move && _sameParams(params, figure.params)) {
      return figure;
    }
    return figure.copyWith(move: move, params: params);
  }

  /// Returns the v35 move ID for a persisted v34 move ID.
  static String normalizeV35MoveId(String move) => switch (move) {
    'pull_by_dancers' || 'pull_by_direction' => 'pull_by',
    _ => move,
  };

  /// Returns v35 parameter data for [move], including the values pinned by
  /// legacy pull-by aliases. Canonical keys win collisions regardless of the
  /// persisted map insertion order so every decoder reaches the same result.
  static Map<String, Object?> normalizeV35Params(
    String move,
    Map<String, Object?> params,
  ) {
    final normalizedMove = normalizeV35MoveId(move);
    final normalized = _normalizeV35ParamKeys(normalizedMove, params);
    if (move == 'pull_by_dancers') {
      normalized.putIfAbsent('who', () => 'neighbors');
    } else if (move == 'pull_by_direction') {
      normalized.putIfAbsent('where', () => 'along');
    }
    return normalized;
  }

  /// Returns v35 parameter keys for matcher constraints from [move].
  ///
  /// Unlike [normalizeV35Params], this does not synthesize defaults for legacy
  /// pull-by aliases. Empty matcher maps must remain wildcards during migration.
  static Map<String, Object?> normalizeV35ConstraintParams(
    String move,
    Map<String, Object?> params,
  ) => _normalizeV35ParamKeys(normalizeV35MoveId(move), params);

  static Map<String, Object?> _normalizeV35ParamKeys(
    String normalizedMove,
    Map<String, Object?> params,
  ) {
    final entries = params.entries.toList()
      ..sort((a, b) {
        final aKey = normalizeV35ParamKey(normalizedMove, a.key);
        final bKey = normalizeV35ParamKey(normalizedMove, b.key);
        final aCanonical = a.key == aKey;
        final bCanonical = b.key == bKey;
        if (aCanonical != bCanonical) return aCanonical ? -1 : 1;
        return a.key.compareTo(b.key);
      });
    final normalized = <String, Object?>{};
    for (final entry in entries) {
      final key = normalizeV35ParamKey(normalizedMove, entry.key);
      normalized.putIfAbsent(key, () => entry.value);
    }
    return normalized;
  }

  /// Returns the v35 parameter key for a persisted v34 key on [move].
  static String normalizeV35ParamKey(String move, String key) =>
      _v35ParamRenames[normalizeV35MoveId(move)]?[key] ?? key;

  static const _v35ParamRenames = <String, Map<String, String>>{
    'circle': {'turn': 'direction'},
    'allemande': {'turn': 'travel'},
    'two_hand_turn': {'turn': 'travel'},
    'do_si_do': {'turn': 'travel'},
    'gypsy': {'turn': 'travel'},
    'shoulder_round': {'turn': 'travel'},
    'see_saw': {'turn': 'travel'},
    'pass_through': {'dir': 'where'},
    'pass_the_ocean': {'dir': 'where'},
    'right_left_through': {'dir': 'where'},
    'chain': {'dir': 'where'},
    'pull_by': {'dir': 'where'},
    'promenade': {'dir': 'where', 'turn': 'direction'},
    'poussette': {'turn': 'direction', 'half': 'fraction'},
    'orbit': {'turn': 'direction', 'amount': 'travel'},
    'mad_robin': {'turn': 'travel'},
    'star_promenade': {'turn': 'travel'},
    'gate': {'turn': 'travel', 'face': 'endFacing'},
    'form_short_waves': {'dir': 'axis'},
    'figure_8': {'half': 'fraction', 'dir': 'where'},
    'cross_trails': {'dir': 'where'},
    'facing_star': {'turn': 'direction'},
    'hey': {'dir': 'where'},
    'form_long_waves': {'hand': 'whomHand'},
    'zig_zag': {'turn': 'slide'},
  };

  static bool _sameParams(
    Map<String, Object?> left,
    Map<String, Object?> right,
  ) {
    if (left.length != right.length) return false;
    for (final entry in left.entries) {
      if (!right.containsKey(entry.key) || right[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  /// Returns the move id [figure] should carry given its effective params.
  ///
  /// For inverse-pair aliases (`box_the_gnat` ⇄ `swat_the_flea` on `hand`,
  /// `do_si_do` ⇄ `see_saw` on `shoulder`, `forward_and_back` ⇄ `long_lines`
  /// on `formation`), the move id routes to the half whose pin matches the
  /// effective param value. Returns [figure.move]
  /// unchanged when no re-routing applies.
  ///
  /// Call when an authoring surface needs the effective move (the editor may
  /// route live; persistence also re-checks at write time) rather than on every
  /// read — `effectiveParams` is on the hot path and is deliberately untouched.
  /// Canonical keys are unaffected because both halves of a pair resolve to
  /// the same [MoveDef] id.
  String resolvedMoveId(Figure figure) {
    final pair = _inversePairs[figure.move];
    if (pair == null) return figure.move;
    final effective = effectiveParams(figure);
    final value = effective[pair.paramKey];
    // For the ALIAS side (e.g. swat_the_flea pins hand=left):
    //   If the effective value differs from the pin → re-route to inversePairId.
    // For the TARGET side (e.g. box_the_gnat, no pin):
    //   If the effective value EQUALS the alias's pin → re-route to the alias.
    final alias = aliases[figure.move];
    if (alias != null) {
      // Figure is on the alias side: re-route if the effective value differs
      // from the pinned value.
      return value != pair.pinnedValue ? pair.inversePairId : figure.move;
    }
    // Figure is on the target (MoveDef) side: re-route if the effective value
    // equals the alias's pinned value.
    return value == pair.pinnedValue ? pair.inversePairId : figure.move;
  }

  /// Validates the supplied figure as-is against this taxonomy.
  ///
  /// Errors: unknown move, unknown param name, out-of-domain param value.
  /// Warnings: atypical beat count (per the move's `goodBeats`).
  ///
  /// Compatibility normalization belongs at an explicit persisted-data or
  /// read-boundary consumer, not here: callers validating fixtures or newly
  /// decoded input must be able to detect obsolete v34 vocabulary.
  List<ValidationIssue> validateFigure(Figure figure) {
    final issues = <ValidationIssue>[];
    final def = resolve(figure.move);
    if (def == null) {
      return [
        ValidationIssue(
          severity: ValidationSeverity.error,
          code: 'unknown_move',
          message:
              'move "${figure.move}" is not in the '
              '$label (v$version)',
        ),
      ];
    }
    // A use of a figure of your own (#1023) is a custom figure with exactly
    // three more keys; they are checked as a whole, by shape.
    if (def.id == customMove && hasUserFigureReferenceKeys(figure)) {
      if (userFigureUseOf(figure) == null) {
        issues.add(
          const ValidationIssue(
            severity: ValidationSeverity.error,
            code: 'invalid_param_value',
            message: 'a use of a figure of your own is malformed',
          ),
        );
      }
    }
    for (final entry in figure.params.entries) {
      if (def.id == customMove && userFigureReferenceKeys.contains(entry.key)) {
        continue;
      }
      final spec = def.params[entry.key];
      if (spec == null) {
        issues.add(
          ValidationIssue(
            severity: ValidationSeverity.error,
            code: 'unknown_param',
            message: '"${def.id}" has no parameter "${entry.key}"',
          ),
        );
      } else if (!spec.validate(entry.value)) {
        issues.add(
          ValidationIssue(
            severity: ValidationSeverity.error,
            code: 'invalid_param_value',
            message:
                '"${entry.value}" is not a valid value for '
                '"${def.id}.${entry.key}"',
          ),
        );
      }
    }
    final goodBeats = def.goodBeats;
    final beats = figure.params['beats'];
    if (goodBeats != null &&
        goodBeats.isNotEmpty &&
        beats is int &&
        !goodBeats.contains(beats) &&
        // A count the move's own value-driven rule derives is typical for the
        // value stated (a 1½ figure 8 is 24 beats, #2120).
        def.paramBeats?.derive(figure.params) != beats) {
      issues.add(
        ValidationIssue(
          severity: ValidationSeverity.warning,
          code: 'atypical_beats',
          message:
              '"${def.id}" is typically ${goodBeats.join('/')} beats, '
              'not $beats',
        ),
      );
    }
    return issues;
  }
}

/// Internal descriptor for one half of an inverse-pair alias relationship.
@immutable
class _InversePairEntry {
  const _InversePairEntry({
    required this.paramKey,
    required this.pinnedValue,
    required this.inversePairId,
  });

  /// The param axis the pair pivots on (e.g. `'hand'`, `'shoulder'`).
  final String paramKey;

  /// The value the alias pins (e.g. `'left'`). For the target (MoveDef) side
  /// this is the value that triggers re-routing TO the alias; for the alias
  /// side this is the value that keeps the alias and a departure triggers
  /// re-routing to [inversePairId].
  final Object? pinnedValue;

  /// The counterpart id to re-route to when the effective param disagrees.
  final String inversePairId;
}
