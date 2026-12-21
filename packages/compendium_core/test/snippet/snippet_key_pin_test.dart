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
/// `WalkthroughSnippetLibrary.fromJson` migrates stored snippet keys
/// ([migrateFigureSnippetSignature]) only when the stored version differs from
/// the current one (it migrates conflict keys on every load, which is why a
/// current key must migrate to itself). A key that changes without a version bump therefore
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
/// **Pinned by figure, not by recipe.** The baseline records each move's
/// entry params once, and each representative's label says what it states
/// on top of them, so every pinned representative is a fixed figure. The
/// test rebuilds that figure from the baseline and checks its key, whatever
/// the taxonomy now seeds. A change to what the editor seeds (an
/// `entryDefault`) changes no stored figure, so it changes no pinned key:
/// the new seeded figures are reported as not pinned, and regenerating
/// re-bases the move on them (dropping the figures seeded before, which
/// narrows what is pinned for that move). A change to the `defaultValue` of a
/// param that joins the key at its new value changes what an unstated param
/// means, so it changes the key of `bare` (and of any pinned figure that
/// leaves the param out) and fails.
///
/// The figures are built from the taxonomy alone, in a fixed order, so they
/// are deterministic. They state one param at a time, so the rules that need a
/// second param stated are **not** pinned: an `other` fraction's amount, a
/// `custom` formation's words, an ECD destination's place or words, an ECD
/// end facing's dancer or words, a mirror's stated center, and an ECD double
/// figure eight's crosses and casts. A key change there goes unseen here.
///
/// A pinned figure is checked even when the taxonomy no longer builds or
/// accepts it (its value left the vocabulary, or the move no longer seeds
/// it): a figure stored before still has that key. Regenerating, which
/// first checks every pinned figure, then records what the taxonomy builds
/// now, so it drops such a figure.
///
/// **Regenerating the baseline** ([_baselinePath]) is a deliberate step:
///
/// ```sh
/// (cd packages/compendium_core && \
///   UPDATE_SNIPPET_KEYS=1 fvm dart test test/snippet/snippet_key_pin_test.dart)
/// ```
///
/// It refuses when the baseline is missing or unreadable (restore it from
/// git; `UPDATE_SNIPPET_KEYS=new` starts one from nothing, checking nothing).
///
/// It is allowed only (a) together with a bump of
/// [kFigureSnippetSignatureVersion] and a key migration in
/// [migrateFigureSnippetSignature], or (b) to add a template that is new and
/// so has no stored snippets, or to re-base a move whose seeded params
/// changed. While the version is unchanged the regenerate run refuses if any
/// pinned figure's key changed; after a bump it refuses unless
/// [migrateFigureSnippetSignature] maps every pinned figure's key to its new
/// one, and refuses a split (one old key whose figures now need several),
/// which no migration can carry and which needs a skip rule or the
/// maintainer.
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
    'that is new and has no stored snippets, or to re-base a move whose '
    'seeded (entry) params changed; it refuses while any pinned key differs. A split (one stored key whose figures now need several keys) cannot be migrated: keep the old key or ask the maintainer.';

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

/// One move's pin: the params the editor seeded for it when it was
/// recorded, and each representative's key by label.
typedef _Pin = ({Map<String, Object?> entryParams, Map<String, String?> keys});

/// Form name → move or alias ID → pin.
typedef _Pins = Map<String, Map<String, _Pin>>;

/// The taxonomy the dance editor keys a figure of [formName] with.
Taxonomy _taxonomyOf(String formName) =>
    shippedCounterparts.figureTaxonomy(DanceForm.values.byName(formName));

/// A JSON value as a figure stores it: a list of dancers as `List<String>`.
Object? _fromJson(Object? value) =>
    value is List ? [for (final token in value) token! as String] : value;

/// The params of the representative [label] of a move whose seeded params
/// are [entry]: none for `bare`, [entry] for `entry`, and [entry] with one
/// param stated for `stated:<param>=<json value>`.
Map<String, Object?> _paramsOf(String label, Map<String, Object?> entry) {
  if (label == 'bare') return const {};
  if (label == 'entry') return entry;
  final body = label.substring('stated:'.length);
  final separator = body.indexOf('=');
  return {
    ...entry,
    body.substring(0, separator): _fromJson(
      jsonDecode(body.substring(separator + 1)),
    ),
  };
}

/// The key of [moveId] with [params] under [taxonomy], whether or not the
/// taxonomy still accepts the figure: one stored before has that key all
/// the same.
String? _keyOf(Taxonomy taxonomy, String moveId, Map<String, Object?> params) =>
    figureSnippetSignature(
      invalidTestFigure(
        move: moveId,
        params: params,
        reason: 'a pinned figure, keyed even if the taxonomy now rejects it',
      ),
      taxonomy,
    );

/// The labels of the representatives the taxonomy builds for [moveId] now,
/// in a fixed order: `bare`, `entry`, then `stated:<param>=<value>` for each
/// param in name order and each of its stated values that keeps the figure
/// valid.
List<String> _labelsOf(Taxonomy taxonomy, String moveId) {
  final entry = taxonomy.entryParams(moveId);
  final effective = taxonomy.effectiveParams(
    invalidTestFigure(
      move: moveId,
      params: entry,
      reason: 'the seeded figure, pinned even if the taxonomy rejects it',
    ),
  );
  final def = taxonomy.resolve(moveId)!;
  final labels = ['bare', 'entry'];
  for (final name in def.params.keys.toList()..sort()) {
    for (final value in _statedValues(def.params[name]!, effective[name])) {
      // A probe the taxonomy rejects (a value the move's other params rule
      // out) is not a figure anyone can store, so it is not pinned.
      try {
        testFigure(move: moveId, params: {...entry, name: value});
      } on StateError {
        continue;
      }
      labels.add('stated:$name=${jsonEncode(value)}');
    }
  }
  return labels;
}

/// What the taxonomy builds now for every shipped template, with its keys.
_Pins _currentPins() {
  final result = <String, Map<String, _Pin>>{};
  for (final form in DanceForm.values) {
    final own = shippedTaxonomies.ownTaxonomy(form);
    if (own == null) continue;
    final taxonomy = _taxonomyOf(form.name);
    final ids = [...own.moves.keys, ...own.aliases.keys]..sort();
    result[form.name] = {
      for (final id in ids)
        id: () {
          final entry = taxonomy.entryParams(id);
          return (
            entryParams: entry,
            keys: {
              for (final label in _labelsOf(taxonomy, id))
                label: _keyOf(taxonomy, id, _paramsOf(label, entry)),
            },
          );
        }(),
    };
  }
  return result;
}

_Pins _decodePins(Object? json) => {
  for (final MapEntry(key: form, value: moves)
      in (json! as Map<String, Object?>).entries)
    form: {
      for (final MapEntry(key: id, value: pin)
          in (moves! as Map<String, Object?>).entries)
        id: (
          entryParams: {
            for (final MapEntry(:key, :value)
                in ((pin! as Map<String, Object?>)['entryParams']!
                        as Map<String, Object?>)
                    .entries)
              key: _fromJson(value),
          },
          keys: ((pin as Map<String, Object?>)['keys']! as Map<String, Object?>)
              .cast<String, String?>(),
        ),
    },
};

/// Every pinned figure, rebuilt from [pinned], with its recorded key and the
/// key it has now (null for a form or move no longer shipped).
Iterable<({String where, String? old, String? now})> _rebuilt(
  _Pins pinned,
) sync* {
  for (final MapEntry(key: form, value: moves) in pinned.entries) {
    final shipped = DanceForm.values.any((f) => f.name == form);
    final taxonomy = shipped ? _taxonomyOf(form) : null;
    for (final MapEntry(key: id, value: pin) in moves.entries) {
      for (final MapEntry(key: label, value: old) in pin.keys.entries) {
        yield (
          where: '$form/$id/$label',
          old: old,
          now: taxonomy == null
              ? null
              : _keyOf(taxonomy, id, _paramsOf(label, pin.entryParams)),
        );
      }
    }
  }
}

/// Each pinned figure whose key changed, as `form/id/label: old → new`.
List<String> _changedKeys(_Pins pinned) => [
  for (final r in _rebuilt(pinned))
    if (r.now != r.old) '${r.where}: ${r.old} → ${r.now ?? '<no key>'}',
];

/// Each pinned figure whose key [migrateFigureSnippetSignature] does not
/// carry to its key now, as `form/id/label: old → migrated (want new)`.
/// Every key, not only a changed one: a stored library is migrated whole once
/// its version differs, so a key that should stay must migrate to itself.
List<String> _unmigratedKeys(_Pins pinned) => [
  for (final r in _rebuilt(pinned))
    if (r.old case final old?)
      if (r.now case final now?)
        if (migrateFigureSnippetSignature(old) != now)
          '${r.where}: $old → ${migrateFigureSnippetSignature(old)} '
              '(want $now)',
];

/// Each old key whose pinned figures now need different keys, as
/// `old → new1 | new2 (form/id/label, …)`: a split that no one-to-one
/// [migrateFigureSnippetSignature] can carry.
List<String> _splitKeys(_Pins pinned) {
  final news = <String, Map<String, List<String>>>{};
  for (final r in _rebuilt(pinned)) {
    if (r.old case final old?) {
      if (r.now case final now?) {
        ((news[old] ??= {})[now] ??= []).add(r.where);
      }
    }
  }
  return [
    for (final MapEntry(key: old, value: byNew) in news.entries)
      if (byNew.length > 1)
        '$old → ${byNew.entries.map((e) => '${e.key} (${e.value.join(', ')})').join(' | ')}',
  ];
}

/// Each representative the taxonomy builds now that [pinned] does not hold,
/// as `form/id/label`, marked `(re-based)` where the move is pinned but its
/// seeded params changed.
List<String> _unpinned(_Pins pinned, _Pins current) {
  final unpinned = <String>[];
  for (final MapEntry(key: form, value: moves) in current.entries) {
    for (final MapEntry(key: id, value: pin) in moves.entries) {
      final old = pinned[form]?[id];
      final sameEntry =
          old != null &&
          const DeepCollectionEquality().equals(
            old.entryParams,
            pin.entryParams,
          );
      for (final label in pin.keys.keys) {
        final held =
            old != null &&
            old.keys.containsKey(label) &&
            (label == 'bare' || sameEntry);
        if (!held) {
          unpinned.add(
            '$form/$id/$label${old != null && !sameEntry && label != 'bare' ? ' (re-based)' : ''}',
          );
        }
      }
    }
  }
  return unpinned;
}

String _encode(int version, _Pins pins) =>
    '${const JsonEncoder.withIndent('  ').convert({
      'version': version,
      'keys': {
        for (final MapEntry(key: form, value: moves) in pins.entries) form: {
            for (final MapEntry(key: id, value: pin) in moves.entries) id: {'entryParams': pin.entryParams, 'keys': pin.keys},
          },
      },
    })}\n';

/// [file] decoded, or a failure that says the baseline is unreadable.
Map<String, Object?> _readBaseline(File file) {
  try {
    final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    _decodePins(json['keys']);
    return json;
  } on Object catch (error) {
    fail(
      '$_baselinePath is not a readable snippet-key baseline ($error). '
      'Restore it from git rather than deleting it: regenerating checks the '
      'new keys against it.',
    );
  }
}

void main() {
  test('every shipped template keeps its pinned walkthrough-snippet key', () async {
    final file = File(p.join(await packageRootPath(), _baselinePath));
    final current = _currentPins();

    final update = Platform.environment[_updateVariable];
    if (update == '1' || update == 'new') {
      final old = file.existsSync() ? _readBaseline(file) : null;
      if (old == null && Platform.environment[_updateVariable] != 'new') {
        fail(
          '$_baselinePath is missing. Restore it from git: regenerating '
          'checks the new keys against it, and without it nothing is '
          'checked. To start a baseline from nothing, which no stored key '
          'can be checked against, set $_updateVariable=new.',
        );
      }
      if (old != null && old['version'] != kFigureSnippetSignatureVersion) {
        final splits = _splitKeys(_decodePins(old['keys']));
        expect(
          splits,
          isEmpty,
          reason:
              'Refusing to regenerate $_baselinePath: these stored keys '
              'now split into several, and a migration maps one key to one '
              'key, so it cannot carry every figure stored under them. Keep '
              'the old key (a "joins only while stated" skip rule in '
              'figureSnippetSignature) or take the split to the maintainer: '
              'snippets stored under the old key would apply to only one of '
              'the new ones.',
        );
        final unmigrated = _unmigratedKeys(_decodePins(old['keys']));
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
        final changed = _changedKeys(_decodePins(old['keys']));
        expect(
          changed,
          isEmpty,
          reason:
              'Refusing to regenerate $_baselinePath: these keys changed '
              'while kFigureSnippetSignatureVersion is still '
              '$kFigureSnippetSignatureVersion.\n$_howToChange',
        );
      }
      file.writeAsStringSync(_encode(kFigureSnippetSignatureVersion, current));
    }

    final baseline = _readBaseline(file);
    final pinned = _decodePins(baseline['keys']);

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

    final changed = _changedKeys(pinned);
    expect(
      changed,
      isEmpty,
      reason:
          '${changed.length} walkthrough-snippet key(s) changed under '
          'snippet-key version $kFigureSnippetSignatureVersion:\n'
          '${changed.join('\n')}\n\n$_howToChange',
    );

    // Conflict keys are migrated on every load, whatever their version, so
    // the migration must leave every current key as it is.
    final remapped = [
      for (final moves in current.values)
        for (final pin in moves.values)
          for (final key in pin.keys.values)
            if (key != null && migrateFigureSnippetSignature(key) != key)
              '$key → ${migrateFigureSnippetSignature(key)}',
    ];
    expect(
      remapped,
      isEmpty,
      reason:
          'migrateFigureSnippetSignature changes these current keys. '
          'WalkthroughSnippetLibrary.fromJson migrates conflict keys on '
          'every load, so it would re-key conflicts stored at the current '
          'version.',
    );

    final unpinned = _unpinned(pinned, current);
    expect(
      unpinned,
      isEmpty,
      reason:
          '${unpinned.length} representative figure(s) of shipped templates '
          'have no pinned walkthrough-snippet key in $_baselinePath:\n'
          '${unpinned.join('\n')}\n\nNo pinned key changed. A template or a '
          'value that is new has no stored snippets, and a "(re-based)" figure is one '
          'the editor now seeds in place of a pinned one, which keeps its '
          'key; pin them by regenerating: `$_updateVariable=1 dart test '
          'test/snippet/snippet_key_pin_test.dart` (which refuses while any '
          'pinned key differs).',
    );
  });

  test('the pin covers every dance form that ships a taxonomy', () {
    // A guard on the enumeration itself: a form whose own taxonomy the loop
    // skipped would be pinned by nothing and fail nothing.
    final current = _currentPins();
    // Named, not derived from the loop's own condition, so a form that
    // stopped shipping its taxonomy fails here.
    expect(current.keys.toSet(), {'contra', 'ecd', 'square'});
    for (final MapEntry(key: form, value: moves) in current.entries) {
      expect(moves, isNotEmpty, reason: '$form pins no template');
    }
    expect(current['contra'], contains('balance'));
    expect(current['ecd'], contains('ecd_balance'));
    expect(current['square'], contains('sq_balance'));
  });
}
