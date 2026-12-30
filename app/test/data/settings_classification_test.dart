import 'dart:io';

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Coverage ratchet for settings-key classification.
///
/// The database half of the catalogue is enforced by reflecting over the drift
/// schema (`packages/compendium_core/test/privacy/`). Settings keys have no
/// schema to reflect over — they are string constants declared across
/// `app/lib` and `packages/*/lib` — so this walks the source for their
/// declarations instead, in the manner of
/// `test/l10n/no_hardcoded_ui_strings_test.dart`.
///
/// Two declaration shapes are matched, because both exist in this codebase and
/// each escapes the *other*'s regex (issue #923):
/// - `const String somethingKey = '...';` — an exact settings key, resolved
///   against [settingsClassifications].
/// - `const String somethingKeyPrefix = '...';` — a settings-key *prefix*,
///   for keys built at runtime per-entity (`editor_draft:<id>`), resolved
///   against [settingsPrefixClassifications].
///
/// Each shape is matched in all the ways Dart lets it be written with a
/// string-literal value (PRIV-06): top-level or a class member (`static`),
/// `const` or `final`, with or without the `String` type. Before that, an
/// untyped `const syncExcludeImportsKey = '...'` (core's `sync_storage.dart`)
/// was invisible here and classified only because the app declares a typed
/// twin.
///
/// The identifier before `Key` is unconstrained: the app's `k…Key` constants
/// and core's un-prefixed `…DoneKey` migration markers are both settings keys.
///
/// A key declared in a shape neither pattern sees (a name not ending in
/// `Key`, a getter, a function) is caught where it is passed to a
/// `settings` / `_settings` receiver's `get`, `set`, `remove`, `contains`, …,
/// or as the key of `persistSetting(...)`: that argument must be a
/// declaration these patterns found, a prefix-built literal, or a computed key
/// named in [computedKeyArguments]. Every `SettingsRepository` variable
/// must be named `settings` or `_settings`, so those calls are seen. These two
/// call checks read every `.dart` file under `app/lib` and `packages/*/lib`,
/// at any depth, including `app/lib/main.dart`, which the declaration scans'
/// `lib/src` roots leave out.
///
/// Not followed: a key that reaches one of those calls through another
/// helper's parameter (`_loadSetting(key: ...)` in the defaults section,
/// `_write(key, ...)` in the calendar tiles, `_defaultText(repos, key)` in
/// calendar import). Today each of their callers passes a declared `k…Key`;
/// a key with another name passed through them is not seen here.
///
/// Adding either without classifying it fails here.
void main() {
  /// Matches `const String somethingKey = 'some_key';` — deliberately
  /// anchored to the whole declaration rather than grepping for bare string
  /// literals, so an unrelated constant that happens to look like a key is
  /// not swept in.
  ///
  /// The name is any identifier ending in `Key`, **not** only the app's
  /// `k…Key` convention. `packages/compendium_core/lib/src/storage/database.dart`
  /// declares its one-time migration markers as `const String fooDoneKey =
  /// '__foo_done__';` with no `k` prefix, and an earlier `k`-anchored version
  /// of this pattern let nine of them ship unclassified while this ratchet
  /// stayed green. A non-settings constant the wider shape sweeps in is
  /// excluded **by name** in [notSettingsKeys], never by narrowing the pattern
  /// again.
  ///
  /// Does not match `…KeyPrefix` declarations: `Key` must be immediately
  /// followed by `=`, and in a `KeyPrefix` name it is followed by `Prefix`
  /// instead. [prefixDeclaration] matches that shape; the two patterns never
  /// match the same declaration.
  ///
  /// Accepts every way of writing that declaration with a literal value: at
  /// top level or indented (a class member, or a local), optionally `static`,
  /// `const` or `final`, typed `String` or untyped. A value containing `$`
  /// is an interpolation, computed at runtime, and is not a declaration.
  final declaration = RegExp(
    r"""^[ \t]*(?:static\s+)?(?:const|final)\s+(?:String\s+)?(\w*Key)\s*=\s*(['"])([^'"$]+)\2\s*;""",
    multiLine: true,
  );

  /// Matches `const String somethingKeyPrefix = 'some_prefix:';` — the
  /// runtime-built-key declaration shape this issue is about. Same
  /// unconstrained identifier and the same accepted declaration forms as
  /// [declaration], and see there for why the two patterns don't overlap.
  final prefixDeclaration = RegExp(
    r"""^[ \t]*(?:static\s+)?(?:const|final)\s+(?:String\s+)?(\w*KeyPrefix)\s*=\s*(['"])([^'"$]+)\2\s*;""",
    multiLine: true,
  );

  /// Constants whose names end in `Key` but which are not settings keys.
  ///
  /// Kept as an explicit, named exclusion rather than narrowing the regex, so
  /// that a newly added non-settings `…Key` constant fails this test and has to
  /// be justified here — the alternative, a cleverer pattern, would drop it
  /// silently. Mirrors the allowlist precedent in
  /// `test/l10n/no_hardcoded_ui_strings_test.dart`.
  const notSettingsKeys = <String>{
    // (The Ed25519 trust anchors are not listed: the update manifest's keys
    // became `const List<String> kUpdateManifestPublicKeys` in security-2 and
    // the published-collection catalog's became
    // `kPublishedCollectionPublicKeys` in #2161, a shape [declaration] does
    // not match.)
    // The keys inside a custom figure's params that refer to a figure of your
    // own (#1023): parts of a dance's stored figures, classified with
    // `dances.figures_json`, not settings.
    'userFigureRefKey',
    'userFigureArgsKey',
    'userFigureCheckKey',
    // The key of a group's optional title inside a container figure's
    // params: part of a dance's stored figures, classified with
    // `dances.figures_json`, not settings.
    'containerTitleKey',
    // The payload key of a term's source citation (#1023): part of a
    // glossary entry, classified with `user_glossary_entries.payload_json`.
    'glossaryTermSourceKey',
    // The payload key of a custom figure's wording for saying how another
    // figure is danced (#2996): classified with the same payload.
    '_gerundTemplateKey',
    // A built-in filter section's id (`CollectionFacetIds.musicalKey`): a
    // value stored *inside* the hidden-facets setting, not a settings key.
    'musicalKey',
    // Validation error codes (`CompoundIssueCodes`/`UserFigureIssueCodes`
    // `.badParamKey`): reported to the editor, never persisted as a key.
    'badParamKey',
    // A local sentinel map key in the Caller's Companion program importer.
    'setCallerKey',
    // The key of the custom field a Dance Organiser import keeps levels in
    // (#2806): a `custom_field_defs.key` value, classified with custom field
    // definitions, not a settings key.
    'kDanceOrganiserLevelFieldKey',
  };

  /// Non-constant expressions passed as the key to a settings call, each with
  /// the declared key or prefix it is built from. This test does not follow
  /// the expression to its source; the list exists so that a *new* computed
  /// key argument fails until someone has traced it to a classified
  /// declaration and named it here.
  ///
  /// `key` is the generic local or parameter name and cannot be traced
  /// textually. It is listed rather than skipped so the gap is visible: a
  /// settings call that passes a local named `key` is not checked here.
  const computedKeyArguments = <String, String>{
    'key': 'a local or parameter (generic name; not traced)',
    'draftKey': 'danceEditorDraftKey: kDanceEditorDraftKeyPrefix + id',
    '_draftKey': 'programEditorDraftKey: kProgramEditorDraftKeyPrefix + id',
    '_customKey': 'customDialectsKeyFor(form) (DialectLibraryController)',
    '_activeKey': 'activeDialectRefKeyFor(form) (DialectLibraryController)',
    'figureCountKey':
        'figureCountFormatKey(form): kFigureCountFormat{Contra,Square,Ecd}Key '
        '(CollectionSection)',
    'frameKey': 'kWindowFrameKey, injectable for tests (WindowService)',
    'search.settingsKey': 'savedSearchKeyPrefix + id (SavedSearch)',
    'stored.settingsKey': 'wordingLessonKeyPrefix + id (TaughtLesson)',
    'programTemplateKey': 'kProgramTemplateKeyPrefix + id',
    'syncCapabilityRecordKey': 'syncCapabilityKeyPrefix + deviceId',
  };

  /// Replaces comment bodies with blanks so a commented-out declaration is not
  /// counted. Mirrors the comment-stripping in the i18n ratchet.
  String blankComments(String source) {
    source = source.replaceAllMapped(
      RegExp(r'/\*.*?\*/', dotAll: true),
      (m) => m[0]!.replaceAll(RegExp(r'[^\n]'), ' '),
    );
    return source.replaceAllMapped(
      RegExp(r'//[^\n]*'),
      (m) => ' ' * m[0]!.length,
    );
  }

  /// Source roots to walk: `app/lib/src`, plus every `packages/*/lib/src`.
  ///
  /// The declaration-shape gap (`k…KeyPrefix`) is issue #923's headline defect;
  /// this location widening closes a second blind spot in the same ratchet:
  /// before this change it only scanned `app/lib/src`, so a settings key
  /// declared in a `packages/*` library — for example, a shared class used by
  /// a second client — would never be checked at all. `compendium_core`'s
  /// `storage/database.dart` declares settings keys (the one-time migration
  /// markers), so the `packages/*` walk is live coverage, not a precaution.
  List<Directory> sourceRoots() {
    final appLibSrc = Directory('lib/src');
    expect(
      appLibSrc.existsSync(),
      isTrue,
      reason: 'Run this from the app/ directory (flutter test).',
    );

    final roots = [appLibSrc];
    final packagesDir = Directory('../packages');
    if (packagesDir.existsSync()) {
      for (final entity in packagesDir.listSync()) {
        if (entity is! Directory) continue;
        final libSrc = Directory('${entity.path}/lib/src');
        if (libSrc.existsSync()) roots.add(libSrc);
      }
    }
    return roots;
  }

  /// The files the call and receiver checks read: every `.dart` file under
  /// `app/lib` and each `packages/*/lib`, at any depth. That is wider than
  /// [sourceRoots] (the `lib/src` roots the declaration scans read): it takes
  /// in `app/lib/main.dart`, which makes settings calls of its own, core's
  /// library entry points, and `app/lib/l10n`.
  List<File> callScanFiles() {
    final libs = [Directory('lib')];
    final packagesDir = Directory('../packages');
    if (packagesDir.existsSync()) {
      for (final entity in packagesDir.listSync()) {
        if (entity is Directory) libs.add(Directory('${entity.path}/lib'));
      }
    }
    final files = <File>[
      for (final lib in libs)
        if (lib.existsSync())
          for (final entity in lib.listSync(recursive: true))
            if (entity is File && entity.path.endsWith('.dart')) entity,
    ];
    expect(
      files.map((f) => f.path.replaceAll(r'\', '/')),
      contains('lib/main.dart'),
      reason: 'the call checks must read app/lib/main.dart',
    );
    return files;
  }

  /// Every declared exact settings key, mapped to the file it was found in.
  Map<String, String> declaredKeys() {
    final found = <String, String>{};
    for (final root in sourceRoots()) {
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final source = blankComments(entity.readAsStringSync());
        for (final match in declaration.allMatches(source)) {
          if (notSettingsKeys.contains(match.group(1))) continue;
          found[match.group(3)!] = entity.path;
        }
      }
    }
    return found;
  }

  /// Every declared settings-key *prefix*, mapped to the file it was found in.
  Map<String, String> declaredPrefixes() {
    final found = <String, String>{};
    for (final root in sourceRoots()) {
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final source = blankComments(entity.readAsStringSync());
        for (final match in prefixDeclaration.allMatches(source)) {
          found[match.group(3)!] = entity.path;
        }
      }
    }
    return found;
  }

  /// Matches a `…Key` / `…KeyPrefix` declared as another constant's name
  /// rather than a literal: `const String kCompoundShorthandsKey =
  /// compoundShorthandsSettingKey;`. Its value is whatever the target holds,
  /// so it counts as declared only when the target is (see [declaredNames]).
  final aliasDeclaration = RegExp(
    r"""^[ \t]*(?:static\s+)?(?:const|final)\s+(?:String\s+)?(\w*Key(?:Prefix)?)\s*=\s*([A-Za-z_]\w*)\s*;""",
    multiLine: true,
  );

  /// The names of every declaration [declaration] or [prefixDeclaration]
  /// accepted (exclusions removed), plus each [aliasDeclaration] whose target
  /// is one of them: the identifiers a settings call may pass.
  Set<String> declaredNames() {
    final names = <String>{};
    final aliases = <String, String>{};
    for (final root in sourceRoots()) {
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final source = blankComments(entity.readAsStringSync());
        for (final match in declaration.allMatches(source)) {
          if (notSettingsKeys.contains(match.group(1))) continue;
          names.add(match.group(1)!);
        }
        for (final match in prefixDeclaration.allMatches(source)) {
          names.add(match.group(1)!);
        }
        for (final match in aliasDeclaration.allMatches(source)) {
          aliases[match.group(1)!] = match.group(2)!;
        }
      }
    }
    // Resolve alias chains to a fixed point. An alias of a constant neither
    // pattern saw stays unresolved, and a settings call passing it fails.
    var grew = true;
    while (grew) {
      grew = false;
      for (final entry in aliases.entries) {
        if (!names.contains(entry.key) && names.contains(entry.value)) {
          names.add(entry.key);
          grew = true;
        }
      }
    }
    return names;
  }

  /// A call on a receiver named `settings` or `_settings` (the names every
  /// `SettingsRepository` field, local and getter in `lib/` uses, including
  /// `repos.settings`) that takes a key or prefix as its first argument.
  /// Captures that argument's leading token: a string literal, or an
  /// identifier chain (`kFooKey`, `search.settingsKey`, `programTemplateKey`
  /// of `programTemplateKey(id)`).
  final settingsCall = RegExp(
    r"""\b_?settings\s*[?!]?\s*\.\s*"""
    r"""(?:get|set|remove|contains|setFromRestore|removeFromRestore|updatedAtOf|keysWithPrefix|keysWithPrefixNewestFirst)"""
    r"""\s*\(\s*('(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*"|[A-Za-z_$][\w$]*(?:\.[A-Za-z_$][\w$]*)*)""",
  );

  test('every declared settings key is classified', () {
    final declared = declaredKeys();

    expect(
      declared,
      isNotEmpty,
      reason:
          'Found no settings-key declarations at all — the detection regex has '
          'probably drifted from the declaration style, which would make this '
          'ratchet silently vacuous.',
    );

    final missing = declared.keys.toSet()
      ..removeAll(settingsClassifications.keys);

    expect(
      missing.toList()..sort(),
      isEmpty,
      reason:
          'These settings keys have no classification. Add them to\n'
          'packages/compendium_core/lib/src/privacy/settings_registry.dart;\n'
          'see docs/dev/data-classification.md for how to choose:\n\n'
          '${(missing.toList()..sort()).map((k) => "  '$k': ,  // ${declared[k]}").join('\n')}\n',
    );
  });

  test('no classification refers to a settings key that is not declared', () {
    final stale = settingsClassifications.keys.toSet()
      ..removeAll(declaredKeys().keys);

    expect(
      stale.toList()..sort(),
      isEmpty,
      reason:
          'These entries in settingsClassifications name keys no longer '
          'declared in app/lib. Remove them, or the catalogue documents '
          'settings that do not exist.',
    );
  });

  test('every declared settings-key prefix is classified', () {
    final declared = declaredPrefixes();

    expect(
      declared,
      isNotEmpty,
      reason:
          'Found no k…KeyPrefix declarations at all. If the last one was just '
          'removed, also delete its entry from settingsPrefixClassifications; '
          'if this is unexpected, the detection regex has probably drifted, '
          'which would make this ratchet arm silently vacuous.',
    );

    final missing = declared.keys.toSet()
      ..removeAll(settingsPrefixClassifications.keys);

    expect(
      missing.toList()..sort(),
      isEmpty,
      reason:
          'These settings-key prefixes have no classification. Add them to\n'
          'packages/compendium_core/lib/src/privacy/settings_registry.dart\n'
          '(settingsPrefixClassifications); see docs/dev/data-classification.md\n'
          'for how to choose:\n\n'
          '${(missing.toList()..sort()).map((k) => "  '$k': ,  // ${declared[k]}").join('\n')}\n',
    );
  });

  test('no prefix classification refers to a prefix that is not declared', () {
    final stale = settingsPrefixClassifications.keys.toSet()
      ..removeAll(declaredPrefixes().keys);

    expect(
      stale.toList()..sort(),
      isEmpty,
      reason:
          'These entries in settingsPrefixClassifications name prefixes no '
          'longer declared as a k…KeyPrefix constant. Remove them, or the '
          'catalogue documents settings that do not exist.',
    );
  });

  /// `persistSetting(repos.settings, kFooKey, value)`: the shared write
  /// helper. Captures the key argument (the second) as [settingsCall] does.
  final persistSettingCall = RegExp(
    r"""\bpersistSetting\s*\(\s*[^,()]+(?:\([^()]*\))?[^,()]*,\s*"""
    r"""('(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*"|[A-Za-z_$][\w$]*(?:\.[A-Za-z_$][\w$]*)*)""",
  );

  test('every SettingsRepository variable is named settings or _settings', () {
    // The call check below sees calls on those two names only.
    final declaration = RegExp(
      r'\bSettingsRepository\??\s+(?!get\b)([A-Za-z_]\w*)\s*[;,)=]',
    );
    final offenders = <String>[];
    var seen = 0;
    for (final entity in callScanFiles()) {
      final source = blankComments(entity.readAsStringSync());
      for (final m in declaration.allMatches(source)) {
        seen++;
        final name = m.group(1)!;
        if (name != 'settings' && name != '_settings') {
          final line = '\n'.allMatches(source.substring(0, m.start)).length + 1;
          offenders.add('$name  // ${entity.path}:$line');
        }
      }
    }
    expect(seen, greaterThan(5), reason: 'the declaration scan found none');
    expect(
      offenders,
      isEmpty,
      reason:
          'Name these settings or _settings, or teach the call check below '
          'the new name: its calls are otherwise invisible to it.',
    );
  });

  test('every key passed to a settings call is a declaration this test sees', () {
    final names = declaredNames();
    final prefixNames = <String>{
      for (final root in sourceRoots())
        for (final entity in root.listSync(recursive: true))
          if (entity is File && entity.path.endsWith('.dart'))
            for (final match in prefixDeclaration.allMatches(
              blankComments(entity.readAsStringSync()),
            ))
              match.group(1)!,
    };
    final interpolationHead = RegExp(r'^\$\{?([A-Za-z_]\w*)');

    final unresolved = <String>[];
    final usedComputed = <String>{};
    var calls = 0;
    for (final entity in callScanFiles()) {
      final source = blankComments(entity.readAsStringSync());
      for (final match in [
        ...settingsCall.allMatches(source),
        // Not persistSetting's own declaration (`String key` names a
        // parameter, it does not pass one).
        for (final m in persistSettingCall.allMatches(source))
          if (!RegExp(r'^\s+[A-Za-z_]').hasMatch(source.substring(m.end))) m,
      ]) {
        calls++;
        final argument = match.group(1)!;
        final line =
            '\n'.allMatches(source.substring(0, match.start)).length + 1;
        final where = '${entity.path}:$line';
        if (argument.startsWith("'") || argument.startsWith('"')) {
          // A literal key bypasses every declaration. One built from a
          // declared prefix (`'$savedSearchKeyPrefix$id'`) is fine: the
          // prefix is classified.
          final body = argument.substring(1, argument.length - 1);
          final head = interpolationHead.firstMatch(body)?.group(1);
          if (head == null || !prefixNames.contains(head)) {
            unresolved.add('$argument  // $where (literal key)');
          }
        } else if (names.contains(argument)) {
          continue;
        } else if (computedKeyArguments.containsKey(argument)) {
          usedComputed.add(argument);
        } else {
          unresolved.add('$argument  // $where');
        }
      }
    }

    expect(
      calls,
      greaterThan(50),
      reason:
          'Found almost no settings calls: the call pattern has probably '
          'drifted from how SettingsRepository is used, which would make this '
          'check silently vacuous.',
    );
    expect(
      unresolved,
      isEmpty,
      reason:
          'These settings calls pass a key this ratchet cannot resolve to a '
          'classified declaration. Declare the key as a `…Key` / `…KeyPrefix` '
          'constant (and classify it in settings_registry.dart), or, for a '
          'key computed from one, name the expression in '
          'computedKeyArguments with the declaration it is built from:\n\n'
          '${unresolved.join('\n')}\n',
    );
    expect(
      computedKeyArguments.keys.toSet().difference(usedComputed).toList()
        ..sort(),
      isEmpty,
      reason:
          'These computedKeyArguments entries no longer appear in any '
          'settings call. Remove them so the list stays an honest record.',
    );
  });
}
