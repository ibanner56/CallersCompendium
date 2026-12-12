import 'dart:convert';

import '../model/figure.dart';
import '../taxonomy/param_types.dart' show ParamVocab;

/// JSON (de)serialization for [Figure] lists — the `figures_json` format.
///
/// Persisted shape (one object per figure):
/// ```json
/// {"schemaVersion": 1, "move": "swing",
///  "params": {"who": "partners", "beats": 16},
///  "note": "scoop", "progression": true}
/// ```
/// `note` and `progression` are omitted when absent/false; `params` is
/// omitted when empty. `customOrigin` is written only when it is not the
/// default `userEntered` (i.e. `"importGap"` for parser-gap customs), and
/// `assumedSubject` is written only when `true` (a parser-defaulted subject),
/// so existing data and ordinary figures stay byte-for-byte compatible.
/// `walkthroughOverride` (#411) is written only when present/non-blank and is
/// soft-clamped on decode. `wordingOverride` is handled the same way. A
/// Structural container figures (`meanwhile`, `modifier` and `sequence`) carry
/// their children in `params['figures']`; those children are (de)serialized
/// recursively through this same codec and the shared beat count lives in
/// `params['beats']`. A container's optional title is `params['title']`
/// ([containerTitleKey]), written only when present. This is all additive — there is **no**
/// `figureSchemaVersion` bump. Decoding is tolerant: unknown keys are ignored (so files written by newer
/// app versions still load), a missing `schemaVersion` is treated as version 1,
/// a missing/unknown `customOrigin` decodes as `userEntered`, and a
/// missing/non-bool `assumedSubject` decodes as `false`.

/// Every key [figureToJson] can write. Decoding keeps only these and drops the
/// rest, which is what lets an older build read a newer one's file — and why
/// Device Sync must not accept a peer's figures carrying anything else
/// ([unsupportedFigurePath]): the dropped key would be gone from the record
/// this device then shares back. `figure_codec_test.dart` ties this set to
/// [figureToJson]'s output.
const Set<String> figureJsonKeys = {
  'schemaVersion',
  'move',
  'params',
  'note',
  'progression',
  'customOrigin',
  'assumedSubject',
  'walkthroughOverride',
  'wordingOverride',
};

/// The first path inside a raw `figures` array that decoding would lose, or
/// null when this build can read all of it: a key outside [figureJsonKeys], a
/// `customOrigin` it does not know, or a `schemaVersion` newer than
/// [figureSchemaVersion]. Paths are dotted from `figures`, through a
/// structural container's `params.figures`, e.g. `figures.params.figures.key`.
///
/// Anything structurally wrong (a non-list, a non-object entry, a non-string
/// `move`) is left to decoding to reject as malformed; this only answers "is
/// this from a newer version of the app".
String? unsupportedFigurePath(Object? raw, [String path = 'figures']) {
  if (raw is! List) return null;
  for (final entry in raw) {
    if (entry is! Map) continue;
    for (final key in entry.keys) {
      if (!figureJsonKeys.contains(key)) return '$path.$key';
    }
    final origin = entry['customOrigin'];
    if (origin != null && !CustomOrigin.values.any((o) => o.name == origin)) {
      return '$path.customOrigin';
    }
    final version = entry['schemaVersion'];
    if (version is int && version > figureSchemaVersion) {
      return '$path.schemaVersion';
    }
    final move = entry['move'];
    final params = entry['params'];
    if (isContainerMove(move) && params is Map) {
      final nested = unsupportedFigurePath(
        params['figures'],
        '$path.params.figures',
      );
      if (nested != null) return nested;
    }
  }
  return null;
}

Map<String, Object?> figureToJson(Figure figure) {
  final params = _paramsToJson(figure);
  return {
    'schemaVersion': figure.schemaVersion,
    'move': figure.move,
    if (params.isNotEmpty) 'params': params,
    if (figure.note != null) 'note': figure.note,
    if (figure.progression) 'progression': true,
    if (figure.customOrigin != CustomOrigin.userEntered)
      'customOrigin': figure.customOrigin.name,
    if (figure.assumedSubject) 'assumedSubject': true,
    if (figure.walkthroughOverride != null &&
        figure.walkthroughOverride!.trim().isNotEmpty)
      'walkthroughOverride': figure.walkthroughOverride,
    if (figure.wordingOverride != null &&
        figure.wordingOverride!.trim().isNotEmpty)
      'wordingOverride': figure.wordingOverride,
  };
}

/// Serializes a structural container's `params` to JSON. `params['figures']`
/// holds in-memory [Figure] children which are each re-encoded via
/// [figureToJson], so nested sub-figures use the exact same codec.
Map<String, Object?> _paramsToJson(Figure figure) {
  final params = _rollAwayWhereAsStored(figure.move, figure.params);
  if (!figure.isContainer || params['figures'] is! List) return params;
  return {
    for (final entry in params.entries)
      entry.key: entry.key == 'figures'
          ? [
              for (final side in entry.value as List)
                if (side is Figure) figureToJson(side),
            ]
          : entry.value,
  };
}

Figure figureFromJson(Map<String, Object?> json) {
  return _figureFromJson(json, 0);
}

Figure _figureFromJson(Map<String, Object?> json, int depth) {
  final move = json['move'];
  if (move is! String) {
    throw FormatException('figure is missing a string "move": $json');
  }
  final params = json['params'] ?? const <String, Object?>{};
  if (params is! Map) {
    throw FormatException('figure "params" must be an object: $json');
  }
  final schemaVersion = json['schemaVersion'] ?? 1;
  if (schemaVersion is! int) {
    throw FormatException('figure "schemaVersion" must be an int: $json');
  }
  final note = json['note'];
  if (note != null && note is! String) {
    throw FormatException('figure "note" must be a string: $json');
  }
  final progression = json['progression'] ?? false;
  if (progression is! bool) {
    throw FormatException('figure "progression" must be a bool: $json');
  }
  // Decoding is tolerant: a missing key (existing stored data) and any
  // unrecognized value both fall back to userEntered, so no real user custom
  // is ever mislabeled as an import-gap custom.
  final originName = json['customOrigin'];
  final customOrigin = CustomOrigin.values.firstWhere(
    (o) => o.name == originName,
    orElse: () => CustomOrigin.userEntered,
  );
  // Tolerant: a missing key (existing stored data) or any non-bool value
  // decodes as false, so a subject is never spuriously flagged as assumed.
  final assumedSubject = json['assumedSubject'] == true;
  // Per-dance walkthrough snippet override (#411). Untrusted free text: a
  // non-string decodes as null (no override); a string is soft-clamped so an
  // oversized value can never fail an otherwise-valid decode. Trimmed-empty is
  // treated as "no override" so it never resurfaces as a blank snippet line.
  final rawOverride = json['walkthroughOverride'];
  final String? walkthroughOverride;
  if (rawOverride is String && rawOverride.trim().isNotEmpty) {
    walkthroughOverride = rawOverride.length > kMaxWalkthroughSnippetLength
        ? rawOverride.substring(0, kMaxWalkthroughSnippetLength)
        : rawOverride;
  } else {
    walkthroughOverride = null;
  }
  final wordingOverride = _optionalOverride(json['wordingOverride']);
  final decodedParams = params.map((k, v) => MapEntry(k.toString(), v));
  return Figure(
    schemaVersion: schemaVersion,
    move: move,
    params: isContainerMove(move)
        ? _decodeContainerParams(
            move,
            params.map((k, v) => MapEntry(k.toString(), v)),
            depth,
          )
        : _withoutPreV41HalfSashay(move, decodedParams),
    note: note as String?,
    progression: progression,
    customOrigin: customOrigin,
    assumedSubject: assumedSubject,
    walkthroughOverride: walkthroughOverride,
    wordingOverride: wordingOverride,
  );
}

/// The roll away param whose presence marks a v41 writer (#2736).
const String rollAwayWhereParam = 'where';

/// [params] of a figure of [move] with a roll away's `where` as it is
/// stored (taxonomy v41, #2736).
///
/// A roll away without a half sashay is written with its `where`, which no
/// build before v41 writes, so that decoding can tell it from the `false`
/// those builds stored as the plain default ([_withoutPreV41HalfSashay]).
/// Every other roll away leaves an unspecified `where` out: a build before
/// v41 knows no `where` and its `validateFigure` rejects the key (dropping,
/// among others, a synced shorthand that holds the figure), so it meets one
/// only on a figure that states one or stays put.
Map<String, Object?> _rollAwayWhereAsStored(
  String move,
  Map<String, Object?> params,
) {
  if (move != 'roll_away') return params;
  if (_isRollAwayWithoutWhere(move, params)) {
    return {...params, rollAwayWhereParam: ParamVocab.unspecified};
  }
  if (params['halfSashay'] != false &&
      params[rollAwayWhereParam] == ParamVocab.unspecified) {
    return {...params}..remove(rollAwayWhereParam);
  }
  return params;
}

bool _isRollAwayWithoutWhere(String move, Map<String, Object?> params) =>
    move == 'roll_away' &&
    params['halfSashay'] == false &&
    !params.containsKey(rollAwayWhereParam);

/// [params] of a figure of [move], without a roll away's `halfSashay: false`
/// when it has no `where` beside it (taxonomy v41, #2736, the maintainer's
/// decision to read every roll away stored before v41 as a half sashay).
///
/// Before v41 `false` was the flag's default and meant an ordinary roll away:
/// the figure editor stored it on every roll away it created, and the
/// ContraDB importer on every one it read. Since v41 it means the guiding
/// dancer stays put, and a v41 build always writes `where` with it
/// ([_paramsToJson]). A `false` without `where` was therefore written before
/// v41, by this device or by an older one over Device Sync, a backup, an
/// archive or a dance link, and decodes as the default, a half sashay.
/// `DanceRepository`'s one-time sweep rewrites the dances stored here so.
Map<String, Object?> _withoutPreV41HalfSashay(
  String move,
  Map<String, Object?> params,
) {
  if (!_isRollAwayWithoutWhere(move, params)) return params;
  return {...params}..remove('halfSashay');
}

/// Whether [raw], a decoded `figures_json` array, holds a roll away whose
/// `halfSashay: false` was written before taxonomy v41 (#2736): one that
/// decoding reads as a half sashay. Recurses into structural containers.
bool hasPreV41RollAwayHalfSashay(Object? raw) {
  if (raw is! List) return false;
  for (final entry in raw) {
    if (entry is! Map) continue;
    final move = entry['move'];
    final params = entry['params'];
    if (move is! String || params is! Map) continue;
    if (_isRollAwayWithoutWhere(move, params.cast<String, Object?>())) {
      return true;
    }
    if (isContainerMove(move) &&
        hasPreV41RollAwayHalfSashay(params['figures'])) {
      return true;
    }
  }
  return false;
}

String? _optionalOverride(Object? raw) {
  if (raw is! String || raw.trim().isEmpty) return null;
  return raw.length > kMaxWalkthroughSnippetLength
      ? raw.substring(0, kMaxWalkthroughSnippetLength)
      : raw;
}

/// Replaces a structural container's raw `params['figures']` (a JSON array)
/// with decoded in-memory [Figure] children. Tolerant / parse-never-fails and
/// defensive against untrusted input:
///
/// * non-object / junk entries are ignored;
/// * only a container of another kind may nest, and only one level deep;
/// * the child count is clamped to the kind's [maxContainerChildren];
/// * deeper or same-kind containers are dropped rather than flattened;
/// * the optional title ([containerTitleKey]) is kept only in its normalized
///   form ([normalizeContainerTitle]): a non-string or blank one is dropped,
///   and a multi-line or oversized one is collapsed and clamped, never
///   rejected.
Map<String, Object?> _decodeContainerParams(
  String move,
  Map<String, Object?> params,
  int depth,
) {
  final title = normalizeContainerTitle(params[containerTitleKey]);
  return {
    for (final entry in params.entries)
      if (entry.key != containerTitleKey) entry.key: entry.value,
    'figures': List<Figure>.unmodifiable(
      _decodeContainerChildren(params['figures'], move, depth),
    ),
    containerTitleKey: ?title,
  };
}

List<Figure> _decodeContainerChildren(
  Object? raw,
  String parentMove,
  int depth,
) {
  final children = <Figure>[];
  if (raw is! List || depth >= kMaxContainerDepth) return children;
  final cap = maxContainerChildren(parentMove);
  for (final entry in raw) {
    if (children.length >= cap) break;
    if (entry is! Map) continue; // ignore junk; never fabricate
    final map = entry.cast<String, Object?>();
    try {
      final childMove = map['move'];
      if (childMove is String && isContainerMove(childMove)) {
        if (childMove == parentMove) continue;
        final child = _figureFromJson(map, depth + 1);
        if (child.isContainer && child.subFigures.isNotEmpty) {
          children.add(child);
        }
        continue;
      }
      children.add(_figureFromJson(map, depth + 1));
    } on FormatException {
      // A malformed child must not discard its valid siblings or the containing
      // figure. This codec is tolerant at structural boundaries.
    } on ArgumentError {
      // Figure validation reports malformed child values as ArgumentError.
    }
  }
  return children;
}

/// Encodes an ordered figure list to a compact JSON array string.
String encodeFigures(List<Figure> figures) =>
    jsonEncode([for (final f in figures) figureToJson(f)]);

/// Decodes a `figures_json` string.
///
/// Throws [FormatException] on malformed input (invalid JSON, non-array root,
/// malformed figure objects) **and [ArgumentError] when a syntactically valid
/// figure object violates a [Figure] invariant** — an empty `move`, or a
/// parameter the constructor rejects. `[{"move":""}]` and
/// `[{"move":"swing","params":{"beats":1e999}}]` both take the second path:
/// `1e999` is legal JSON that parses to an infinity, which is not a
/// non-negative integer.
///
/// Callers that must not raise have to catch both. This doc previously named
/// only [FormatException], and a caller that believed it would still have
/// crashed on the two examples above (#1347).
List<Figure> decodeFigures(String json) {
  final Object? decoded;
  try {
    decoded = jsonDecode(json);
  } on FormatException {
    rethrow;
  }
  if (decoded is! List) {
    throw FormatException('figures_json root must be an array', json);
  }
  return [
    for (final entry in decoded)
      if (entry is Map<String, Object?>)
        figureFromJson(entry)
      else
        throw FormatException('figure entries must be objects: $entry'),
  ];
}
