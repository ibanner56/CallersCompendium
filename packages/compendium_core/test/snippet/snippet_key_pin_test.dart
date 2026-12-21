import 'dart:convert';
import 'dart:io';

import 'package:collection/collection.dart' show DeepCollectionEquality;
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../test_package_root.dart';

/// Pins the walkthrough-snippet key ([figureSnippetSignature]) of every
/// shipped figure template in every dance form, together with
/// [kFigureSnippetSignatureVersion] (#3161).
///
/// A user's snippet library stores step descriptions under these keys, and
/// `WalkthroughSnippetLibrary.fromJson` migrates stored keys
/// ([migrateFigureSnippetSignature]) only when the stored version differs from
/// the current one. A key that changes without a version bump therefore
/// silently orphans every snippet saved under it: #2881 (a roll away gained
/// `where`) and #2886 (a balance gained `formation`) did exactly that in
/// v1.0.0-beta.
///
/// **What is pinned.** Every move and every alias of each form's own taxonomy
/// (`shippedTaxonomies.ownTaxonomy`), read from the shipped registry rather
/// than a hand list, keyed under the taxonomy the dance editor keys a figure
/// of that form with (`shippedCounterparts.figureTaxonomy`). Each gets these
/// representative figures:
///
/// - `bare`: the move with no params stated. This is what a figure stored
///   before a param joined the template reads as, so it is the figure a
///   template change orphans unless the change adds a skip rule.
/// - `entry`: the params the figure editor seeds when the move is picked
///   (`Taxonomy.entryParams`), i.e. what a newly entered figure stores.
/// - `stated:<param>=<value>`: the entry figure with that one param stated at
///   another value from its kind's vocabulary (every other hand, shoulder,
///   spin or fraction; the first [_choiceCap] other values of a direction or
///   move-specific choice; one other dancer set; two dancers for a list; up
///   to two other turns or places, fractional first; a flipped flag; words
///   for text), when the taxonomy accepts it. These pin how values are
///   written and the "joins only while stated" rules a single stated param
///   reaches: a half place, a mirror's side, contra corners' half, an ECD
///   Mad Robin's `double`, an ECD set to one side, an ECD end facing left
///   unstated.
///
/// All are built from the taxonomy alone, in a fixed order, so they are
/// deterministic. They state one param at a time, so the rules that need a
/// second param stated are **not** pinned: an `other` fraction's amount, a
/// `custom` formation's words, an ECD destination's place or words, an ECD
/// end facing's dancer or words, a mirror's stated center, and an ECD double
/// figure eight's crosses and casts. A key change there goes unseen here.
///
/// A `stated:` probe that stops being built (its value left the vocabulary,
/// or the taxonomy now rejects it) is not a key change, and regenerating
/// drops it; the keys of `bare` and `entry`, and of every probe still built,
/// are what is pinned.
///
/// **Regenerating the baseline** ([_baselinePath]) is a deliberate step:
///
/// ```sh
/// (cd packages/compendium_core && \
///   UPDATE_SNIPPET_KEYS=1 fvm dart test test/snippet/snippet_key_pin_test.dart)
/// ```
///
/// It is allowed only (a) together with a bump of
/// [kFigureSnippetSignatureVersion] and a key migration in
/// [migrateFigureSnippetSignature], or (b) to add a template that is new and
/// so has no stored snippets. While the version is unchanged the regenerate
/// run refuses to change or drop an existing key and writes only additions;
/// after a bump it refuses unless [migrateFigureSnippetSignature] maps each
/// changed key to its new one.
const _baselinePath = 'test/snippet/fixtures/snippet_keys.json';

/// The switch that re-records [_baselinePath]. Its own name, not the
/// `UPDATE_GOLDEN` other goldens read, so re-recording those never touches
/// this one.
const _updateVariable = 'UPDATE_SNIPPET_KEYS';

const _howToChange =
    'A walkthrough-snippet key must not change without a snippet-key version '
    'bump: stored snippets are looked up by exact key and migrated only when '
    'their stored version differs. Either keep the key (add a skip rule in '
    'figureSnippetSignature, as its other "joins only while stated" rules do), '
    'or bump kFigureSnippetSignatureVersion, add the key migration to '
    'migrateFigureSnippetSignature (applied by WalkthroughSnippetLibrary.fromJson), and '
    'then regenerate $_baselinePath with '
    '`$_updateVariable=1 dart test test/snippet/snippet_key_pin_test.dart`. '
    'Regenerating without a version bump is allowed only to add a template '
    'that is new and has no stored snippets.';

/// The values of [candidates] that [spec] accepts, that differ from
/// [current] and that are not [ParamVocab.unspecified], in order: values a
/// user could state in place of the seeded one. At most [limit] of them.
List<Object?> _others(
  ParamSpec spec,
  Object? current,
  Iterable<Object?> candidates, {
  int? limit,
}) {
  final others = <Object?>[];
  for (final value in candidates) {
    if (limit != null && others.length >= limit) break;
    if (value == ParamVocab.unspecified) continue;
    if (const DeepCollectionEquality().equals(value, current)) continue;
    if (spec.validate(value)) others.add(value);
  }
  return others;
}

/// How many values of a move-specific vocabulary ([ParamKind.choice], and
/// [ParamKind.direction]) are stated: an ECD destination has dozens, and
/// stating each would make the baseline too large to review.
const _choiceCap = 6;

/// The values to state for [spec], from its kind's own vocabulary in a fixed
/// order: every other value of a small closed vocabulary (so a value with a
/// rule of its own, such as a mirror's `hand: mirror`, is reached), the first
/// [_choiceCap] of a move-specific one, and one or two of an open or large
/// one. Empty for `beats`.
List<Object?> _statedValues(ParamSpec spec, Object? current) {
  final choices = spec.choices;
  final dancers = choices ?? ParamVocab.dancerSets;
  return switch (spec.kind) {
    ParamKind.beats => const [],
    ParamKind.flag => [if (current is bool) !current],
    ParamKind.text => const ['stated words'],
    // One other dancer set: the vocabulary is large, and no key rule reads
    // which dancers a set names.
    ParamKind.dancerSet ||
    ParamKind.dancerPair => _others(spec, current, dancers, limit: 1),
    // Two dancers, so the key's list form (`a+b`) is pinned too.
    ParamKind.dancerList => _others(spec, current, [
      for (final (i, a) in dancers.indexed)
        for (final b in dancers.skip(i + 1)) [a, b],
    ], limit: 1),
    // A fractional value first, so the key's number form is pinned too.
    ParamKind.rotation => _others(spec, current, const [0.75, 1, 2], limit: 2),
    ParamKind.places || ParamKind.number => _others(spec, current, const [
      halfPlaceValue,
      0,
      2,
      1,
    ], limit: 2),
    ParamKind.handedness ||
    ParamKind.shoulder => _others(spec, current, choices ?? ParamVocab.sides),
    ParamKind.spinDirection => _others(
      spec,
      current,
      choices ?? ParamVocab.spins,
    ),
    ParamKind.fraction => _others(
      spec,
      current,
      choices ?? ParamVocab.fractions,
    ),
    ParamKind.direction => _others(
      spec,
      current,
      choices ?? ParamVocab.directions,
      limit: _choiceCap,
    ),
    ParamKind.choice => _others(
      spec,
      current,
      choices ?? const [],
      limit: _choiceCap,
    ),
  };
}

/// The representative figures of [moveId] and the key each produces under
/// [taxonomy], in a fixed order: `bare`, `entry`, then `stated:<param>=<value>`
/// for each param in name order and each of its stated values that keeps the
/// figure valid.
Map<String, String?> _keysOf(Taxonomy taxonomy, String moveId) {
  final entry = taxonomy.entryParams(moveId);
  final keys = <String, String?>{
    'bare': figureSnippetSignature(testFigure(move: moveId), taxonomy),
    'entry': figureSnippetSignature(
      testFigure(move: moveId, params: entry),
      taxonomy,
    ),
  };
  final def = taxonomy.resolve(moveId)!;
  final effective = taxonomy.effectiveParams(
    testFigure(move: moveId, params: entry),
  );
  for (final name in def.params.keys.toList()..sort()) {
    for (final value in _statedValues(def.params[name]!, effective[name])) {
      // A probe the taxonomy rejects (a value the move's other params rule
      // out) is not a figure anyone can store, so it pins nothing.
      final Figure probe;
      try {
        probe = testFigure(move: moveId, params: {...entry, name: value});
      } on StateError {
        continue;
      }
      keys['stated:$name=${jsonEncode(value)}'] = figureSnippetSignature(
        probe,
        taxonomy,
      );
    }
  }
  return keys;
}

/// Today's keys for every shipped template: form name → move or alias ID →
/// representative → key (null for a figure with no shared-library key).
Map<String, Map<String, Map<String, String?>>> _currentKeys() {
  final result = <String, Map<String, Map<String, String?>>>{};
  for (final form in DanceForm.values) {
    final own = shippedTaxonomies.ownTaxonomy(form);
    if (own == null) continue;
    final taxonomy = shippedCounterparts.figureTaxonomy(form);
    final ids = [...own.moves.keys, ...own.aliases.keys]..sort();
    result[form.name] = {for (final id in ids) id: _keysOf(taxonomy, id)};
  }
  return result;
}

Map<String, Map<String, Map<String, String?>>> _decodeKeys(Object? json) => {
  for (final MapEntry(key: form, value: moves)
      in (json! as Map<String, Object?>).entries)
    form: {
      for (final MapEntry(key: id, value: keys)
          in (moves! as Map<String, Object?>).entries)
        id: (keys! as Map<String, Object?>).cast<String, String?>(),
    },
};

/// Each pinned key [current] no longer produces, as `form/id/kind: old → new`
/// (or `→ <not shipped>` when the template or representative is gone).
List<String> _changedKeys(
  Map<String, Map<String, Map<String, String?>>> pinned,
  Map<String, Map<String, Map<String, String?>>> current,
) {
  final changed = <String>[];
  for (final MapEntry(key: form, value: moves) in pinned.entries) {
    for (final MapEntry(key: id, value: keys) in moves.entries) {
      for (final MapEntry(key: kind, value: old) in keys.entries) {
        final now = current[form]?[id];
        if (now == null) {
          changed.add('$form/$id/$kind: $old → <template not shipped>');
        } else if (!now.containsKey(kind)) {
          // A `stated:` probe that is no longer built (its value left the
          // vocabulary or moved past the cap, or the taxonomy now rejects
          // it) is not a key change: the probe is gone, not its key.
          if (!kind.startsWith('stated:')) {
            changed.add('$form/$id/$kind: $old → <not produced>');
          }
        } else if (now[kind] != old) {
          changed.add('$form/$id/$kind: $old → ${now[kind]}');
        }
      }
    }
  }
  return changed;
}

/// Each pinned key that [migrateFigureSnippetSignature] does not carry to
/// its key in [current], as `form/id/kind: old → migrated (want new)`. Every
/// key, not only a changed one: a stored library is migrated whole once its
/// version differs, so a key that should stay must migrate to itself.
List<String> _unmigratedKeys(
  Map<String, Map<String, Map<String, String?>>> pinned,
  Map<String, Map<String, Map<String, String?>>> current,
) {
  final unmigrated = <String>[];
  for (final MapEntry(key: form, value: moves) in pinned.entries) {
    for (final MapEntry(key: id, value: keys) in moves.entries) {
      for (final MapEntry(key: kind, value: old) in keys.entries) {
        final now = current[form]?[id]?[kind];
        if (old == null || now == null) continue;
        final migrated = migrateFigureSnippetSignature(old);
        if (migrated != now) {
          unmigrated.add('$form/$id/$kind: $old → $migrated (want $now)');
        }
      }
    }
  }
  return unmigrated;
}

/// Each shipped template [pinned] has no entry for, as `form/id`.
List<String> _unpinned(
  Map<String, Map<String, Map<String, String?>>> pinned,
  Map<String, Map<String, Map<String, String?>>> current,
) => [
  for (final MapEntry(key: form, value: moves) in current.entries)
    for (final MapEntry(key: id, value: keys) in moves.entries)
      for (final kind in keys.keys)
        if (pinned[form]?[id]?.containsKey(kind) != true) '$form/$id/$kind',
];

String _encode(int version, Map<String, Object?> keys) =>
    '${const JsonEncoder.withIndent('  ').convert({'version': version, 'keys': keys})}\n';

void main() {
  test(
    'every shipped template keeps its pinned walkthrough-snippet key',
    () async {
      final file = File(p.join(await packageRootPath(), _baselinePath));
      final current = _currentKeys();

      if (Platform.environment[_updateVariable] == '1') {
        final old = file.existsSync()
            ? jsonDecode(file.readAsStringSync()) as Map<String, Object?>
            : null;
        if (old != null && old['version'] != kFigureSnippetSignatureVersion) {
          final unmigrated = _unmigratedKeys(_decodeKeys(old['keys']), current);
          expect(
            unmigrated,
            isEmpty,
            reason:
                'Refusing to regenerate $_baselinePath: after the bump to '
                'snippet-key version $kFigureSnippetSignatureVersion, '
                'migrateFigureSnippetSignature does not map these stored keys '
                'to their new ones, so snippets saved under them would be '
                'orphaned. Add the migration first.\n$_howToChange',
          );
        } else if (old != null) {
          final changed = _changedKeys(_decodeKeys(old['keys']), current);
          expect(
            changed,
            isEmpty,
            reason:
                'Refusing to regenerate $_baselinePath: these keys changed '
                'while kFigureSnippetSignatureVersion is still '
                '$kFigureSnippetSignatureVersion.\n$_howToChange',
          );
        }
        file.writeAsStringSync(
          _encode(kFigureSnippetSignatureVersion, current),
        );
      }

      final baseline =
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      final pinned = _decodeKeys(baseline['keys']);

      expect(
        baseline['version'],
        kFigureSnippetSignatureVersion,
        reason:
            'kFigureSnippetSignatureVersion is $kFigureSnippetSignatureVersion '
            'but $_baselinePath pins version ${baseline['version']}. After a '
            'version bump, make sure migrateFigureSnippetSignature maps every '
            'old key to its new one, then regenerate the baseline with '
            '`$_updateVariable=1 dart test test/snippet/snippet_key_pin_test.dart`.',
      );

      final changed = _changedKeys(pinned, current);
      expect(
        changed,
        isEmpty,
        reason:
            '${changed.length} walkthrough-snippet key(s) changed under '
            'snippet-key version $kFigureSnippetSignatureVersion:\n'
            '${changed.join('\n')}\n\n$_howToChange',
      );

      final unpinned = _unpinned(pinned, current);
      expect(
        unpinned,
        isEmpty,
        reason:
            '${unpinned.length} shipped template(s) have no pinned '
            'walkthrough-snippet key in $_baselinePath:\n${unpinned.join('\n')}'
            '\n\nA template that is new has no stored snippets, so pin it by '
            'regenerating: `$_updateVariable=1 dart test '
            'test/snippet/snippet_key_pin_test.dart` (which refuses to change '
            'any existing key).',
      );
    },
  );

  test('the pin covers every dance form that ships a taxonomy', () {
    // A guard on the enumeration itself: a form whose own taxonomy the loop
    // skipped would be pinned by nothing and fail nothing.
    final current = _currentKeys();
    expect(current.keys.toSet(), {
      for (final form in DanceForm.values)
        if (shippedTaxonomies.ownTaxonomy(form) != null) form.name,
    });
    for (final MapEntry(key: form, value: moves) in current.entries) {
      expect(moves, isNotEmpty, reason: '$form pins no template');
    }
    expect(current['contra'], contains('balance'));
    expect(current['ecd'], contains('ecd_balance'));
  });
}
