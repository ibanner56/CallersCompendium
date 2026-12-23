import '../dialect/dialect.dart';
import '../dialect/renderer.dart';
import '../model/figure.dart';
import '../taxonomy/ecd_taxonomy.dart';
import '../taxonomy/mirror_figures.dart';
import '../taxonomy/param_types.dart';
import '../taxonomy/taxonomy.dart';
import '../taxonomy/taxonomy_registry.dart' show danceFormMovePrefixes;

/// Version of the [figureSnippetSignature] normalization scheme (#411).
///
/// The signature is a stable key under which a user's global walkthrough-snippet
/// library stores per-figure step descriptions. Any change to how signatures are
/// derived changes those keys, so it is an explicit, versioned migration — bump
/// this and migrate stored keys, never change the rules silently.
const int kFigureSnippetSignatureVersion = 2;

/// Migrates a v1 signature without needing to reconstruct a [Figure].
///
/// A key of another dance form's move (an `ecd_` ID, ADR-006) was born at
/// version 2 and is returned unchanged.
String migrateFigureSnippetSignature(String signature) {
  if (danceFormMovePrefixes.values.any(signature.startsWith)) {
    return signature;
  }
  final open = signature.indexOf('(');
  final move = open < 0 ? signature : signature.substring(0, open);
  final legacyMove = move;
  final migratedMove = switch (move) {
    'pull_by_dancers' || 'pull_by_direction' => 'pull_by',
    _ => move,
  };
  final renames = <String, String>{
    'turn': switch (migratedMove) {
      'circle' ||
      'facing_star' ||
      'promenade' ||
      'orbit' ||
      'poussette' => 'direction',
      'zig_zag' => 'slide',
      _ => 'travel',
    },
    'dir': 'where',
    'half': 'fraction',
    // Only orbit ever had a legacy `amount` (`Taxonomy._v35ParamRenames`).
    // Since taxonomy v39 a figure 8 or poussette has an `amount` of its own
    // (#2120), and conflict keys pass through here on every load whatever
    // their version, so the rename must not reach those moves.
    if (migratedMove == 'orbit') 'amount': 'travel',
    'face': 'endFacing',
    'hand': migratedMove == 'form_long_waves' ? 'whomHand' : 'hand',
  };
  if (open < 0) return migratedMove;

  final close = signature.lastIndexOf(')');
  if (close < open) return migratedMove;
  final body = signature.substring(open + 1, close);
  final params = <String, String>{};
  if (body.isNotEmpty) {
    for (final part in body.split(',')) {
      final separator = part.indexOf('=');
      if (separator <= 0) continue;
      final key = part.substring(0, separator).trim();
      final value = part.substring(separator + 1).trim();
      if (key.isEmpty) continue;
      params[renames[key] ?? key] = value;
    }
  }
  final missing = switch (legacyMove) {
    'pull_by_dancers' => 'where=unspecified',
    'pull_by_direction' => 'who=unspecified',
    _ => null,
  };
  if (missing != null) {
    final separator = missing.indexOf('=');
    params.putIfAbsent(
      missing.substring(0, separator),
      () => missing.substring(separator + 1),
    );
  }
  final migratedBody = params.entries.toList()
    ..sort((a, b) => a.key.compareTo(b.key));
  return '$migratedMove(${migratedBody.map((e) => '${e.key}=${e.value}').join(',')})';
}

/// Derives the **normalized figure signature** used as the global
/// walkthrough-snippet library key for [figure] (#411, owner-locked design).
///
/// Rule (deterministic, stable across dances):
/// `signature = moveId '(' sorted "name=value" of DISPLAY-SALIENT params ')'`.
///
/// - **Display-salient params** = the params referenced by the move's
///   [MoveDef.renderTemplate] placeholders (e.g. `{who} {move} {hand} {travel}`),
///   MINUS the implicit `{move}` name and MINUS `beats` (duration, not reading),
///   with exceptions, each commented in the body, for params added to a
///   template later: such a param stays out of the key, or joins it only while
///   it states something (some also join from outside the template, such as a
///   stated `other` fraction's amount), so a key stored before that param was
///   added still holds. Not every added param has an exception:
///   others, such as a chain's `hand`, a gate's `pair` and a mad robin's
///   `direction` and `whom`, join as `unspecified` when unstated, so a snippet
///   stored before the param was added no longer matches. A balance's
///   `formation` (contra and ECD) and a roll away's `where` are like that too,
///   and for those the maintainer ruled it not a defect (#3161).
///   This set is read from the taxonomy, so it is deterministic and versionable.
/// - **Values** come from [Taxonomy.effectiveParams] (taxonomy defaults folded
///   in), so an explicit `hand: right` and a defaulted `hand` collapse to the
///   same signature — the snippet reuses across dances regardless of whether the
///   param was stated. Values are normalized to canonical lowercase tokens with
///   a fixed numeric/bool form; keys are sorted; `null` values are omitted.
/// - So "allemande left ½" and "allemande right 1½" get DISTINCT signatures,
///   and `who` is part of the signature (a `{who}` placeholder), so
///   "swing your partner" and "swing your neighbor" are distinct — intended.
///
/// Returns `null` for a **custom / parse-gap** figure ([Figure.isCustom]) or an
/// **unknown move** (not in the taxonomy): those have no stable canonical
/// identity, so they never participate in the shared library (they may still
/// carry a per-dance [Figure.walkthroughOverride]).
String? figureSnippetSignature(Figure figure, Taxonomy taxonomy) {
  if (figure.isCustom) return null;
  final def = taxonomy.resolve(figure.move);
  if (def == null) return null;
  // An alias listed as a move (`long_lines`, a move until taxonomy v39) keeps
  // the signature it had as one: its own id, without the params it pins. So
  // every long lines keeps the key `long_lines` (no signature version bump),
  // and a forward and back in long lines, which is stored as long lines,
  // shares it.
  final alias = taxonomy.aliases[taxonomy.resolvedMoveId(figure)];
  final listed = alias != null && alias.listedAsMove ? alias : null;
  final keyId = listed?.id ?? def.id;
  final pinned = listed?.pinnedParams ?? const <String, Object?>{};

  final salient =
      _salientParamNames(def.renderTemplate)
          .where(
            (name) =>
                name != 'beats' &&
                def.params.containsKey(name) &&
                !pinned.containsKey(name),
          )
          .toList()
        ..sort();
  if (salient.isEmpty) return keyId;

  final effective = Map<String, Object?>.of(taxonomy.effectiveParams(figure));
  // An `other` fraction's amount (#2120) is not in the template, but it is
  // what the line shows in place of the fraction: a 1½ and a 2 figure 8 are
  // different figures. Only a STATED amount joins, so the key of every figure
  // that could be stored before taxonomy v39 is unchanged and no signature
  // version bump (with its migration of every stored key) is owed.
  if (def.params.containsKey(fractionAmountParam) &&
      statedFractionAmount(effective) != null) {
    salient
      ..add(fractionAmountParam)
      ..sort();
  }
  // Half a place (`zig_zag.places`, #2919) is a veer, which the line shows
  // as "veer left" in place of "zig left zag right": a different figure. It
  // joins only when it is the half, so every key stored before is unchanged.
  // A zig zag of 2 to 5 places still shares the one-place key, as it has
  // since taxonomy v41 (#2705).
  final placesSpec = def.params['places'];
  if (placesSpec != null &&
      placesSpec.halfPlace &&
      effective['places'] == halfPlaceValue &&
      !salient.contains('places')) {
    salient
      ..add('places')
      ..sort();
  }
  // A `custom` formation's words (#2808) are likewise what the line shows in
  // place of the formation: lines of eight and a ring of six are different
  // figures; so are a balance's custom shapes (#2809), under the same key.
  // Only stated words join, so they change no key stored before taxonomy
  // v41 (a balance's key did change then, for `formation` itself; see above).
  // The words go in with their whitespace collapsed and the signature's own
  // delimiters (`(`, `)`, `,`, `=`) read as spaces, so the key still parses.
  final words = def.params.containsKey(forwardAndBackFormationTextParam)
      ? statedFormationText(effective)
      : null;
  if (words != null) {
    effective[forwardAndBackFormationTextParam] = words
        .replaceAll(RegExp(r'[(),=\s]+'), ' ')
        .trim();
    salient
      ..add(forwardAndBackFormationTextParam)
      ..sort();
  }
  // Likewise an ECD `placeOf` or `custom` destination's own words (ECD v2,
  // #2860): the line shows them in place of the bare value, so "to first
  // corners' place" and "to second corners' place" are different figures.
  // Only words a v2 value states join, so no stored key changes.
  if (salient.contains('destination')) {
    if (keepsEcdDestinationOf(effective)) salient.add(ecdDestinationOfParam);
    if (keepsEcdDestinationText(effective)) {
      salient.add(ecdDestinationTextParam);
      // Words that differ only in their spacing are one place, as they
      // display alike.
      effective[ecdDestinationTextParam] =
          (effective[ecdDestinationTextParam]! as String).trim().replaceAll(
            RegExp(r'\s+'),
            ' ',
          );
    }
    salient.sort();
  }
  // Likewise an ECD end facing's dancer or words (ECD v2, #2861): "and face
  // first corners" and "and face partners" are different figures.
  if (salient.contains('endFacing')) {
    if (keepsEcdEndFacingWhom(effective)) salient.add(ecdEndFacingWhomParam);
    if (keepsEcdEndFacingText(effective)) {
      salient.add(ecdEndFacingTextParam);
      effective[ecdEndFacingTextParam] =
          (effective[ecdEndFacingTextParam]! as String).trim().replaceAll(
            RegExp(r'\s+'),
            ' ',
          );
    }
    salient.sort();
  }
  // A mirror figure (taxonomy v41, #2829) is a different figure from a plain
  // one, and "ones split twos" from "twos split ones": its side param and a
  // stated center join the key even where the template omits them. Only a
  // mirrored figure gains them, so every key that could be stored before v41
  // is unchanged and no signature version bump is owed.
  if (isMirrored(def.id, effective)) {
    final mirrorParams = [
      mirrorSideParams[def.id]!,
      if (effective[mirrorCenterParam] case final String center
          when center != ParamVocab.unspecified)
        mirrorCenterParam,
    ];
    for (final name in mirrorParams) {
      if (!salient.contains(name)) salient.add(name);
    }
    salient.sort();
  }
  final parts = <String>[];
  for (final name in salient) {
    final value = effective[name];
    if (value == null) continue;
    // An ECD figure eight's `crosses` and `casts` (ECD v2, #2863) join the
    // key only when stated on a double figure eight, the only line that
    // shows them, as an `amount` joins only when stated. So the key of
    // every figure eight stored before v2 is unchanged and no signature
    // version bump is owed.
    if (def.id == ecdFigureEightMoveId &&
        ecdFigureEightStartParams.contains(name) &&
        (value == ParamVocab.unspecified || effective['double'] != true)) {
      continue;
    }
    // An ECD set's `bothSides` (ECD v2, #2850) joins the key only when the
    // set goes to one side, so every set stored before v2, which goes to
    // both, keeps its key and no signature version bump is owed.
    if (def.id == 'ecd_set' && name == ecdSetBothSidesParam && value != false) {
      continue;
    }
    // Taxonomy v40 merged pass by and pass through: each gained the other's
    // `who` or `where` in its template (the param whose omission means
    // unstated on that id). It stays out of the key whatever its value, so
    // every pass keeps the key it had before (`pass_through(where=along)`,
    // `pass_by(who=neighbors)`), no signature version bump is owed, and a
    // snippet written for one before v40 still applies to a pass entered
    // since, which must state both.
    // ECD v2 (#2861) put `{endFacing}` in the template of every movement
    // that takes a destination. An unstated one, every such figure stored
    // before v2, stays out of the key, so it keeps the key it had and no
    // signature version bump is owed. The movements that held an end facing
    // in v1 ([ecdEndFacingV1Moves]) keep theirs, unstated included.
    if (name == 'endFacing' &&
        value == ParamVocab.unspecified &&
        def.params.containsKey(ecdEndFacingWhomParam) &&
        !ecdEndFacingV1Moves.contains(def.id)) {
      continue;
    }
    if ((def.params[name]?.requiredOnEntry ?? false) &&
        taxonomy.defaultParamValue(keyId, name) == ParamVocab.unspecified) {
      continue;
    }
    // Taxonomy v41 (#2847) put `{fraction}` in contra corners' template. A
    // full one, every contra corners stored before v41, stores none, and its
    // default stays out of the key, so it keeps `contra_corners(who=…)`, no
    // signature version bump is owed, and a snippet written for one still
    // applies. Only a half one joins, under a key of its own.
    if (def.id == 'contra_corners' &&
        name == contraCornersFractionParam &&
        value != 'half') {
      continue;
    }
    // An ECD Mad Robin's `double` (ECD taxonomy v2, #2862) joins only while
    // set, as an `other` fraction's amount does above: every Mad Robin that
    // could be stored before it keeps its key, and no signature version bump
    // is owed.
    if (keyId == 'ecd_mad_robin' &&
        name == ecdMadRobinDoubleParam &&
        value != true) {
      continue;
    }
    parts.add('$name=${_normalizeValue(value)}');
  }
  return parts.isEmpty ? keyId : '$keyId(${parts.join(',')})';
}

final RegExp _placeholder = RegExp(r'\{\??(\w+)\}');

/// Extracts `{name}` placeholder names, and an ECD template's `{?flag}`
/// (ADR-006 §6.3), from a render template, excluding the
/// implicit `{move}` (the display name, not a stored param), each once: the
/// ECD figure eight reads `{?double}` in two groups (#2863), and its key
/// names `double` once. No template before ECD v2 named a param twice, so no
/// key changes. Order-independent; callers sort.
Iterable<String> _salientParamNames(String renderTemplate) => _placeholder
    .allMatches(renderTemplate)
    .map((m) => m.group(1)!)
    .where((name) => name != 'move')
    .toSet();

/// Canonicalizes a param value to a stable string token for the signature:
/// integral numbers render without a trailing `.0`, other numbers trim trailing
/// zeros, bools render `true`/`false`, and strings (already canonical taxonomy
/// tokens) are lowercased. A list of dancers (an ECD `who`) is its tokens,
/// sorted and joined by `+`, so the key's `,` still parts its values.
String _normalizeValue(Object value) {
  if (value is List) {
    return (value.map((t) => '$t'.toLowerCase()).toList()..sort()).join('+');
  }
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is num) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    var s = value.toString();
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    return s;
  }
  return value.toString().toLowerCase();
}

final RegExp _signaturePattern = RegExp(r'^([a-z0-9_]+)(?:\((.*)\))?$');

/// Produces a human-readable label for a snippet [signature] (#411) by
/// reconstructing a representative [Figure] and rendering it via [renderer]
/// under [dialect]. Used by the Settings snippet-library editor to show
/// "neighbors allemande left 1½" instead of the raw `allemande(hand=left,...)`.
///
/// Best-effort and never throws: an unparseable signature, an unknown move, or
/// an out-of-domain value falls back to returning the raw [signature] string, so
/// a library entry is always displayable even if the taxonomy has since changed.
String describeFigureSignature(
  String signature,
  Taxonomy taxonomy,
  FigureRenderer renderer,
  Dialect dialect,
) {
  final match = _signaturePattern.firstMatch(signature);
  if (match == null) return signature;
  final moveId = match.group(1)!;
  final def = taxonomy.resolve(moveId);
  if (def == null) return signature;

  final params = <String, Object?>{};
  final body = match.group(2);
  if (body != null && body.isNotEmpty) {
    for (final part in body.split(',')) {
      final eq = part.indexOf('=');
      if (eq <= 0) return signature;
      final key = part.substring(0, eq);
      final rawValue = part.substring(eq + 1);
      final spec = def.params[key];
      if (spec == null) return signature;
      final coerced = _coerceSignatureValue(spec, rawValue);
      if (coerced == null) return signature;
      params[key] = coerced;
    }
  }
  try {
    return renderer.render(Figure(move: moveId, params: params), dialect);
  } catch (_) {
    return signature;
  }
}

/// Coerces a signature's string token back to a typed param value using the
/// [spec]'s [ParamKind]. Returns `null` when the token can't be represented for
/// that kind (so the caller falls back to the raw signature).
Object? _coerceSignatureValue(ParamSpec spec, String token) {
  // A numeric kind that admits "not stated" (a circle's or star's places,
  // `gate.travel`) signs it as the sentinel's own token.
  if (token == ParamVocab.unspecified && spec.validate(token)) return token;
  switch (spec.kind) {
    case ParamKind.rotation:
      return num.tryParse(token);
    case ParamKind.places:
      // Half a place (`zig_zag.places`, #2919) signs as itself, never as one
      // place or as the raw token.
      if (spec.halfPlace && num.tryParse(token) == halfPlaceValue) {
        return halfPlaceValue;
      }
      return int.tryParse(token);
    case ParamKind.number:
    case ParamKind.beats:
      return int.tryParse(token);
    case ParamKind.flag:
      if (token == 'true') return true;
      if (token == 'false') return false;
      return null;
    case ParamKind.dancerList:
      // The key lowercases each token; read it back in its own spelling.
      final choices = spec.choices ?? ParamVocab.dancerSets;
      final list = [
        for (final t in token.split('+'))
          choices.firstWhere((c) => c.toLowerCase() == t, orElse: () => t),
      ];
      return spec.validate(list) ? list : null;
    default:
      return token;
  }
}
