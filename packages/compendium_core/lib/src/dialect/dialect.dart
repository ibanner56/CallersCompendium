import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import '../taxonomy/taxonomy.dart';
import '../util/text_sanitizer.dart';
import '../validation/validation.dart';

/// Maximum UTF-16 code units retained for one user-authored move wording.
const int kMaxMoveWordingLength = 512;

/// Maximum number of move wording entries retained in one dialect.
const int kMaxMoveWordingEntries = 256;

/// What a [Dialect.moveWordings] key starts with when its entry is a move's
/// gerundive wording (#2996): how the move reads as a modifier's child ("ones
/// lead up, neighbor spinning"). It sits beside the plain wording, not in a
/// field of its own, because a v1.0.0 build keeps an entry it does not know but
/// drops a field it does not know when it next saves the dialect.
const String gerundWordingPrefix = 'gerund:';

/// The [Dialect.moveWordings] key of [id]'s gerundive wording: a move ID, or
/// `userFigure:<id>` for a figure of the user's own.
String gerundWordingKey(String id) => '$gerundWordingPrefix$id';

/// The move, or figure of the user's own, whose gerundive wording [key] holds,
/// or null when [key] is not such a key.
String? gerundWordingTarget(String key) => key.startsWith(gerundWordingPrefix)
    ? key.substring(gerundWordingPrefix.length)
    : null;

/// Fixed branch keys supported by parameter-dependent display wordings.
const Map<String, Set<String>> kMoveWordingBranchKeys = {
  'form_a_long_wave': {'inOnly', 'outOnly', 'inAndOut', 'neither'},
  'promenade': {'ordinary', 'singleFile'},
};

/// A role display term: singular plus plural (plural derived with a basic
/// consonant+y→ies / +s rule unless given explicitly — "Lady" → "Ladies",
/// but "Boy" → "Boys" since the `y` follows a vowel).
@immutable
class RoleTerm {
  // ignore: prefer_initializing_formals
  const RoleTerm(this.singular, {String? plural}) : _plural = plural;

  static const _vowels = {'a', 'e', 'i', 'o', 'u'};

  final String singular;
  final String? _plural;
  String get plural {
    if (_plural != null) return _plural;
    if (singular.length > 1 &&
        singular.endsWith('y') &&
        !_vowels.contains(singular[singular.length - 2].toLowerCase())) {
      return '${singular.substring(0, singular.length - 1)}ies';
    }
    return '${singular}s';
  }

  /// JSON form: always writes the resolved [plural] so the exact display
  /// pluralization round-trips (independent of the derivation rule).
  Map<String, Object?> toJson() => {'singular': singular, 'plural': plural};

  /// Parses a [RoleTerm] from [toJson] output, tolerating malformed persisted
  /// data. Returns `null` when the entry is unusable (missing/blank/non-string
  /// `singular`). A missing/blank/non-string `plural` falls back to the derived
  /// plural.
  static RoleTerm? fromJson(Map<String, Object?> json) {
    final rawSingular = json['singular'];
    if (rawSingular is! String || rawSingular.isEmpty) return null;
    final rawPlural = json['plural'];
    final plural = (rawPlural is String && rawPlural.isNotEmpty)
        ? rawPlural
        : null;
    return RoleTerm(rawSingular, plural: plural);
  }

  @override
  bool operator ==(Object other) =>
      other is RoleTerm && other.singular == singular && other.plural == plural;

  @override
  int get hashCode => Object.hash(singular, plural);
}

const MapEquality<Object?, Object?> _mapEq = MapEquality<Object?, Object?>();
const ListEquality<Object?> _listEq = ListEquality<Object?>();
const DeepCollectionEquality _deepEq = DeepCollectionEquality();
const int _kDialectSchemaVersion = 2;

String _migrateDialectMoveId(String moveId) =>
    Taxonomy.normalizeV35MoveId(moveId);

List<String> _dialectMoveMigrationOrder(Iterable<String> moveIds) {
  final ordered = moveIds.toList()
    ..sort((a, b) {
      final aCanonical = _migrateDialectMoveId(a) == a;
      final bCanonical = _migrateDialectMoveId(b) == b;
      if (aCanonical != bCanonical) return aCanonical ? -1 : 1;
      return a.compareTo(b);
    });
  return ordered;
}

// Canonical IDs win collisions; when only legacy aliases are present, their
// lexical order makes the selected value stable across map insertion orders.
Map<String, String> _migrateDialectMoveMap(Map<String, String> source) {
  final result = <String, String>{};
  for (final moveId in _dialectMoveMigrationOrder(source.keys)) {
    result.putIfAbsent(_migrateDialectMoveId(moveId), () => source[moveId]!);
  }
  return result;
}

Map<String, Map<String, String>> _migrateDialectBranchMap(
  Map<String, Map<String, String>> source,
) {
  final result = <String, Map<String, String>>{};
  for (final moveId in _dialectMoveMigrationOrder(source.keys)) {
    final target = result.putIfAbsent(
      _migrateDialectMoveId(moveId),
      () => <String, String>{},
    );
    for (final entry in source[moveId]!.entries) {
      target.putIfAbsent(entry.key, () => entry.value);
    }
  }
  return result;
}

// These placeholders belong to legacy display-renderer contracts rather than
// taxonomy params. Their names remain stable because the specialized renderer
// still computes their display-specific values (for example, poussette's
// derived "back then left/right" turn).
const Map<String, Set<String>> _v34SpecializedDisplaySlots = {
  'circle': {'turn'},
  'figure_8': {'half'},
  'facing_star': {'turn'},
  'gate': {'turn'},
  'poussette': {'half', 'turn'},
  'zig_zag': {'turn'},
};

String _migrateV34WordingTemplate(String moveId, String template) {
  final canonicalMoveId = _migrateDialectMoveId(moveId);
  return template.replaceAllMapped(RegExp(r'\{([a-zA-Z_][a-zA-Z0-9_]*)\}'), (
    match,
  ) {
    final key = match.group(1)!;
    final migratedKey =
        _v34SpecializedDisplaySlots[canonicalMoveId]?.contains(key) == true
        ? key
        : canonicalMoveId == 'promenade' && key == 'direction'
        ? 'where'
        : Taxonomy.normalizeV35ParamKey(canonicalMoveId, key);
    return '{$migratedKey}';
  });
}

/// A user-level presentation mapping applied at render time. Storage is
/// always canonical; dialects are named, switchable, and purely local.
@immutable
class Dialect {
  Dialect({
    required this.name,
    Map<String, RoleTerm> roles = const {},
    Map<String, String> moves = const {},
    Map<String, String> dancers = const {},
    Map<String, String> moveWordings = const {},
    Map<String, Map<String, String>> moveWordingBranches = const {},
    List<String> discouragedTerms = const [],
  }) : roles = Map.unmodifiable(roles),
       moves = Map.unmodifiable(moves),
       dancers = Map.unmodifiable(dancers),
       moveWordings = Map.unmodifiable(moveWordings),
       moveWordingBranches = Map<String, Map<String, String>>.unmodifiable(
         moveWordingBranches.map(
           (key, value) =>
               MapEntry(key, Map<String, String>.unmodifiable(value)),
         ),
       ),
       discouragedTerms = List.unmodifiable(
         discouragedTerms.map((t) => t.toLowerCase()),
       );

  final String name;

  /// Canonical role id (`role1`/`role2`) → display term.
  final Map<String, RoleTerm> roles;

  /// Canonical move id → display substitution. `%S` injects the figure's
  /// shoulder/hand side ("%S shoulder round" → "right shoulder round"), or
  /// nothing when the side is unstated; the default line then omits its own
  /// slot for that side (`FigureRenderer`), so the side is said once.
  final Map<String, String> moves;

  /// Canonical positional/relational dancer token (e.g. `neighbors`,
  /// `nextNeighbors`) → display substitution. Parallel to [moves]; the
  /// role-driven tokens `role1s`/`role2s` are intentionally excluded (they flow
  /// through role-term substitution instead).
  final Map<String, String> dancers;

  /// Canonical move id → display-only wording template. Template placeholders
  /// are resolved by [FigureRenderer]; canonical rendering never reads this map.
  ///
  /// An entry under [gerundWordingKey] is instead that move's wording as a
  /// modifier's child (#2996), one for the move whatever its branches.
  final Map<String, String> moveWordings;

  /// Canonical move ID → fixed parameter branch ID → display-only wording
  /// template. Branches are resolved by [FigureRenderer] from effective params.
  final Map<String, Map<String, String>> moveWordingBranches;

  /// Terms the entry editor flags (struck through, never blocked).
  /// User-editable data with shipped defaults — not hardcoded policy.
  final List<String> discouragedTerms;

  /// The canonical dialect: renders canonical vocabulary and flags the same
  /// discouraged terms as the shipped display presets.
  static final Dialect canonical = Dialect(
    name: 'Canonical',
    discouragedTerms: defaultDiscouragedTerms,
  );

  /// Default preset (community-current positional terms) and the app's
  /// out-of-box active dialect.
  static final Dialect larksRobins = Dialect(
    name: 'Larks/Robins',
    roles: const {'role1': RoleTerm('lark'), 'role2': RoleTerm('robin')},
    discouragedTerms: defaultDiscouragedTerms,
  );

  static final Dialect leadsFollows = Dialect(
    name: 'Leads/Follows',
    roles: const {'role1': RoleTerm('lead'), 'role2': RoleTerm('follow')},
    discouragedTerms: defaultDiscouragedTerms,
  );

  /// The name used for a user-customized dialect (any dialect not identical to
  /// a shipped preset).
  static const String customName = 'Custom';

  /// All shipped dialect presets, in display order. Every dance form offers
  /// the same presets (ADR-006 §9.1, point 1).
  ///
  /// `canonical` is first (the identity/no-op dialect); `larksRobins` is the
  /// modern gender-free default and the app's out-of-box active dialect. Only
  /// role-neutral presets are shipped (ADR-006 §9.1, point 7); a caller's own
  /// dialect may use any words.
  ///
  /// The list is unmodifiable — callers must not mutate it.
  static final List<Dialect> presets = List.unmodifiable([
    canonical,
    larksRobins,
    leadsFollows,
  ]);

  /// Returns the preset whose [Dialect.name] exactly matches [presetName],
  /// or `null` if no preset with that name exists.
  static Dialect? forName(String presetName) {
    for (final d in presets) {
      if (d.name == presetName) return d;
    }
    return null;
  }

  /// Resolves [name] to a [Dialect], searching user-defined [candidates] first
  /// (so a custom dialect wins over a shipped preset with the same name), then
  /// the shipped [presets] via [forName]. Returns `null` when [name] is `null`
  /// or matches nothing — callers fall back to a default.
  ///
  /// Supersedes [forName] for callers that also have a library of custom,
  /// user-created dialects to search.
  static Dialect? resolveByName(
    String? name, {
    Iterable<Dialect> candidates = const [],
  }) {
    if (name == null) return null;
    for (final d in candidates) {
      if (d.name == name) return d;
    }
    return forName(name);
  }

  /// Shipped default for the discouraged-terms list (editable by users).
  static const List<String> defaultDiscouragedTerms = [
    'gypsy',
    'gyre',
    'gents',
    'gent',
    'ladies',
    'lady',
    'men',
    'women',
    'ravens',
  ];

  Dialect copyWith({
    String? name,
    Map<String, RoleTerm>? roles,
    Map<String, String>? moves,
    Map<String, String>? dancers,
    Map<String, String>? moveWordings,
    Map<String, Map<String, String>>? moveWordingBranches,
    List<String>? discouragedTerms,
  }) => Dialect(
    name: name ?? this.name,
    roles: roles ?? this.roles,
    moves: moves ?? this.moves,
    dancers: dancers ?? this.dancers,
    moveWordings: moveWordings ?? this.moveWordings,
    moveWordingBranches: moveWordingBranches ?? this.moveWordingBranches,
    discouragedTerms: discouragedTerms ?? this.discouragedTerms,
  );

  /// Serializes the whole dialect (name + role terms + move substitutions +
  /// dancer substitutions + move wording templates + discouraged terms) so a
  /// fully-custom dialect can be persisted, not just a preset name.
  Map<String, Object?> toJson() => {
    'v': _kDialectSchemaVersion,
    'name': name,
    'roles': {for (final e in roles.entries) e.key: e.value.toJson()},
    'moves': Map<String, String>.from(moves),
    'dancers': Map<String, String>.from(dancers),
    'moveWordings': Map<String, String>.from(moveWordings),
    'moveWordingBranches': {
      for (final entry in moveWordingBranches.entries)
        entry.key: Map<String, String>.from(entry.value),
    },
    'discouragedTerms': List<String>.from(discouragedTerms),
  };

  /// Reconstructs a [Dialect] from [toJson] output. Missing sections default to
  /// empty; malformed entries are skipped rather than throwing.
  ///
  /// A caller's words are read as they were written, gendered role words
  /// included: the app does not overwrite a user's dialect (the maintainer's
  /// ruling of 2026-11-27, ADR-006 §9.1, point 7).
  static Dialect fromJson(Map<String, Object?> json) {
    final schemaVersion = json['v'];
    final migrateLegacyTemplates =
        schemaVersion is! int || schemaVersion < _kDialectSchemaVersion;
    final roles = <String, RoleTerm>{};
    final rolesJson = json['roles'];
    if (rolesJson is Map) {
      for (final entry in rolesJson.entries) {
        final value = entry.value;
        if (value is Map) {
          final term = RoleTerm.fromJson(value.cast<String, Object?>());
          if (term == null) continue;
          roles[entry.key.toString()] = term;
        }
      }
    }
    final moves = <String, String>{};
    final movesJson = json['moves'];
    if (movesJson is Map) {
      for (final entry in movesJson.entries) {
        final value = entry.value;
        if (value is String) moves[entry.key.toString()] = value;
      }
    }
    final dancers = <String, String>{};
    final dancersJson = json['dancers'];
    if (dancersJson is Map) {
      for (final entry in dancersJson.entries) {
        final value = entry.value;
        if (value is String) dancers[entry.key.toString()] = value;
      }
    }
    final moveWordings = <String, String>{};
    final moveWordingBranches = <String, Map<String, String>>{};
    var wordingCount = 0;
    final moveWordingsJson = json['moveWordings'];
    if (moveWordingsJson is Map) {
      for (final entry in moveWordingsJson.entries) {
        if (wordingCount >= kMaxMoveWordingEntries) break;
        final value = entry.value;
        if (value is! String) continue;
        final sanitized = sanitizeImportedText(value, allowLineBreaks: false);
        if (sanitized.trim().isEmpty) continue;
        final moveId = entry.key.toString();
        final migrated = migrateLegacyTemplates
            ? _migrateV34WordingTemplate(moveId, sanitized)
            : sanitized;
        moveWordings[moveId] = migrated.length <= kMaxMoveWordingLength
            ? migrated
            : migrated.substring(0, kMaxMoveWordingLength);
        wordingCount++;
      }
    }
    final branchesJson = json['moveWordingBranches'];
    if (branchesJson is Map) {
      final legacyCircle = branchesJson['circle'];
      if (legacyCircle is Map && legacyCircle['ordinary'] is String) {
        final sanitized = sanitizeImportedText(
          legacyCircle['ordinary'] as String,
          allowLineBreaks: false,
        );
        final hadCircleWording = moveWordings.containsKey('circle');
        if (sanitized.trim().isNotEmpty &&
            (hadCircleWording || wordingCount < kMaxMoveWordingEntries)) {
          final migrated = migrateLegacyTemplates
              ? _migrateV34WordingTemplate('circle', sanitized)
              : sanitized;
          moveWordings['circle'] = migrated.length <= kMaxMoveWordingLength
              ? migrated
              : migrated.substring(0, kMaxMoveWordingLength);
          if (!hadCircleWording) wordingCount++;
        }
      }
      for (final moveEntry in branchesJson.entries) {
        if (wordingCount >= kMaxMoveWordingEntries) break;
        final moveId = moveEntry.key.toString();
        final allowedBranches = kMoveWordingBranchKeys[moveId];
        if (allowedBranches == null || moveEntry.value is! Map) continue;
        final branches = <String, String>{};
        for (final branchEntry in (moveEntry.value as Map).entries) {
          if (wordingCount >= kMaxMoveWordingEntries) break;
          final branchId = branchEntry.key.toString();
          if (!allowedBranches.contains(branchId) ||
              branchEntry.value is! String) {
            continue;
          }
          final sanitized = sanitizeImportedText(
            branchEntry.value as String,
            allowLineBreaks: false,
          );
          if (sanitized.trim().isEmpty) continue;
          final migrated = migrateLegacyTemplates
              ? _migrateV34WordingTemplate(moveId, sanitized)
              : sanitized;
          branches[branchId] = migrated.length <= kMaxMoveWordingLength
              ? migrated
              : migrated.substring(0, kMaxMoveWordingLength);
          wordingCount++;
        }
        if (branches.isNotEmpty) moveWordingBranches[moveId] = branches;
      }
    }
    final discouraged = <String>[];
    final discouragedJson = json['discouragedTerms'];
    if (discouragedJson is List) {
      for (final t in discouragedJson) {
        if (t is String) discouraged.add(t);
      }
    }
    final rawName = json['name'];
    final migratedMoves = migrateLegacyTemplates
        ? _migrateDialectMoveMap(moves)
        : moves;
    final migratedWordings = migrateLegacyTemplates
        ? _migrateDialectMoveMap(moveWordings)
        : moveWordings;
    final migratedBranches = migrateLegacyTemplates
        ? _migrateDialectBranchMap(moveWordingBranches)
        : moveWordingBranches;
    return Dialect(
      name: rawName is String ? rawName : customName,
      roles: roles,
      moves: migratedMoves,
      dancers: dancers,
      moveWordings: migratedWordings,
      moveWordingBranches: migratedBranches,
      discouragedTerms: discouraged,
    );
  }

  /// Rejects mappings that would make canonicalization ambiguous (two
  /// canonical terms substituted by the same word, or a substitution that
  /// collides with another entry's canonical term), and empty substitutions.
  ///
  /// It does not judge the caller's words: a custom dialect may use gendered
  /// role terms (the maintainer's ruling of 2026-11-27, ADR-006 §9.1,
  /// point 7). The shipped [presets] use none.
  List<ValidationIssue> validate() {
    final issues = <ValidationIssue>[];
    final seen = <String, String>{}; // lowercased substitution → source
    void check(String source, String substitution) {
      final key = substitution.toLowerCase().replaceAll('%s', '').trim();
      if (key.isEmpty) {
        issues.add(
          ValidationIssue(
            severity: ValidationSeverity.error,
            code: 'empty_substitution',
            message: 'substitution for "$source" is empty',
            data: {'source': source},
          ),
        );
        return;
      }
      final existing = seen[key];
      if (existing != null) {
        issues.add(
          ValidationIssue(
            severity: ValidationSeverity.error,
            code: 'dialect_collision',
            message:
                '"$source" and "$existing" both map to '
                '"$substitution" — reversal would be ambiguous',
            data: {
              'source': source,
              'existing': existing,
              'substitution': substitution,
            },
          ),
        );
      } else {
        seen[key] = source;
      }
    }

    for (final e in roles.entries) {
      check(e.key, e.value.singular);
      // `canonicalize` reverses the plural too (to `<role>s`), so a plural that
      // spells another entry's term is the same ambiguity. An invariant plural
      // (singular == plural, "sheep") is one term, not a self-collision.
      final term = e.value;
      if (term.plural.toLowerCase() != term.singular.toLowerCase()) {
        check('${e.key}s', term.plural);
      }
    }
    for (final e in moves.entries) {
      check(e.key, e.value);
    }
    for (final e in dancers.entries) {
      check(e.key, e.value);
    }
    return issues;
  }

  @override
  bool operator ==(Object other) =>
      other is Dialect &&
      other.name == name &&
      _mapEq.equals(other.roles, roles) &&
      _mapEq.equals(other.moves, moves) &&
      _mapEq.equals(other.dancers, dancers) &&
      _mapEq.equals(other.moveWordings, moveWordings) &&
      _deepEq.equals(other.moveWordingBranches, moveWordingBranches) &&
      _listEq.equals(other.discouragedTerms, discouragedTerms);

  @override
  int get hashCode => Object.hash(
    name,
    _mapEq.hash(roles),
    _mapEq.hash(moves),
    _mapEq.hash(dancers),
    _mapEq.hash(moveWordings),
    _deepEq.hash(moveWordingBranches),
    _listEq.hash(discouragedTerms),
  );
}
