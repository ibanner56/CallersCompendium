import 'dart:convert';
import 'dart:io';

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
/// `SnippetLibrary.fromJson` migrates stored keys
/// ([migrateFigureSnippetSignature]) only when the stored version differs from
/// the current one. A key that changes without a version bump therefore
/// silently orphans every snippet saved under it: #2881 (a roll away gained
/// `where`) and #2886 (a balance gained `formation`) did exactly that in
/// v1.0.0-beta.
///
/// **What is pinned.** Every move and every alias of each form's own taxonomy
/// (`shippedTaxonomies.ownTaxonomy`), read from the shipped registry rather
/// than a hand list, keyed under the taxonomy a dance of that form is edited
/// with (`shippedTaxonomies.forForm`). Each gets two representative figures:
///
/// - `bare`: the move with no params stated. This is what a figure stored
///   before a param joined the template reads as, so it is the figure a
///   template change orphans unless the change adds a skip rule.
/// - `entry`: the params the figure editor seeds when the move is picked
///   (`Taxonomy.entryParams`), i.e. what a newly entered figure stores.
///
/// Both are built from the taxonomy alone, so they are deterministic.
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
/// run refuses to change or drop an existing key and writes only additions.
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
    'migrateFigureSnippetSignature (applied by SnippetLibrary.fromJson), and '
    'then regenerate $_baselinePath with '
    '`$_updateVariable=1 dart test test/snippet/snippet_key_pin_test.dart`. '
    'Regenerating without a version bump is allowed only to add a template '
    'that is new and has no stored snippets.';

/// The representative figures of [moveId] and the key each produces under
/// [taxonomy], in a fixed order.
Map<String, String?> _keysOf(Taxonomy taxonomy, String moveId) => {
  'bare': figureSnippetSignature(testFigure(move: moveId), taxonomy),
  'entry': figureSnippetSignature(
    testFigure(move: moveId, params: taxonomy.entryParams(moveId)),
    taxonomy,
  ),
};

/// Today's keys for every shipped template: form name → move or alias ID →
/// representative → key (null for a figure with no shared-library key).
Map<String, Map<String, Map<String, String?>>> _currentKeys() {
  final result = <String, Map<String, Map<String, String?>>>{};
  for (final form in DanceForm.values) {
    final own = shippedTaxonomies.ownTaxonomy(form);
    if (own == null) continue;
    final taxonomy = shippedTaxonomies.forForm(form);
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
          changed.add('$form/$id/$kind: $old → <not produced>');
        } else if (now[kind] != old) {
          changed.add('$form/$id/$kind: $old → ${now[kind]}');
        }
      }
    }
  }
  return changed;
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
        if (old != null && old['version'] == kFigureSnippetSignatureVersion) {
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
