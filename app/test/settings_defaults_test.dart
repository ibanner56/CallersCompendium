import 'support/dropdown.dart';
import 'support/finders.dart';
import 'support/announcements.dart';

import 'dart:async';
import 'dart:convert';

import 'package:compendium_app/src/widgets/app_snack_bar_action.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/aggressive_beats_update_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/collection_facets_scope.dart';
import 'package:compendium_app/src/data/confirm_before_delete_scope.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/default_program_caller_scope.dart';
import 'package:compendium_app/src/data/dance_share_fields_scope.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/program_templates.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/shorthand_mappings_controller.dart';
import 'package:compendium_app/src/data/shorthand_mappings_scope.dart';
import 'package:compendium_app/src/data/walkthrough_snippet_library_controller.dart';
import 'package:compendium_app/src/data/walkthrough_snippet_library_scope.dart';
import 'package:compendium_app/src/screens/settings_screen.dart';
import 'package:compendium_app/src/search/program_sort.dart';

import 'support/test_repositories.dart';
import 'support/fail_once_interceptor.dart';
import 'support/l10n_harness.dart';
import 'support/screen_size.dart';
import 'support/text_scale.dart';

final _now = DateTime.utc(2026, 1, 1);

Dance _dance({required String id, required String title}) => Dance(
  id: id,
  title: title,
  authorIds: const [],
  tagIds: const [],
  form: DanceForm.contra,
  formation: const Formation(FormationShape.dupleImproper),
  status: DanceStatus.active,
  figures: const [],
  customFields: const [],
  hook: '',
  createdAt: _now,
  updatedAt: _now,
);

AppLocalizations _l10n(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(Scaffold).first));

/// Counts the transactions the database opens. `DifficultyLevelRepository.delete`
/// runs inside one, so a count of zero means `delete` was never reached.
class _TransactionCounter extends drift.QueryInterceptor {
  int begun = 0;

  @override
  drift.TransactionExecutor beginTransaction(drift.QueryExecutor parent) {
    begun++;
    return parent.beginTransaction();
  }
}

/// Holds the first write to the difficulty-level table open until released, so
/// a test can tap again while a reorder is still being written.
class _GateLevelWrites extends drift.QueryInterceptor {
  Completer<void>? gate;

  @override
  Future<int> runUpdate(
    drift.QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final held = gate;
    if (held != null && statement.contains('difficulty_level')) {
      gate = null;
      await held.future;
    }
    return super.runUpdate(executor, statement, args);
  }
}

/// A [SettingsRepository] whose reads can be held open per key. The value is
/// captured *before* the gate, so a released read resolves with what storage
/// held when the read began — exactly the late read a user edit must beat.
class _GatedSettings extends SettingsRepository {
  _GatedSettings(super.db);

  final Map<String, Completer<void>> _gates = {};

  Completer<void> hold(String key) => _gates[key] = Completer<void>();

  @override
  Future<Object?> get(String key) async {
    final value = await super.get(key);
    final gate = _gates[key];
    if (gate != null) await gate.future;
    return value;
  }
}

class _ThrowingReadSettings extends SettingsRepository {
  _ThrowingReadSettings(super.db, {required this.throwFor});

  final Set<String> throwFor;

  @override
  Future<Object?> get(String key) {
    if (throwFor.contains(key)) {
      return Future<Object?>.error(StateError('read failed: $key'));
    }
    return super.get(key);
  }
}

Future<void> _openDifficultySection(WidgetTester tester) async {
  await _scrollTo(tester, const ValueKey('defaults-difficulty-levels-section'));
  await tester.tap(
    find.byKey(const ValueKey('defaults-difficulty-levels-section')),
  );
  await tester.pumpAndSettle();
}

/// Pumps the settings screen on a wide surface backed by [repos] and opens the
/// Defaults section.
Future<void> _pumpDefaults(
  WidgetTester tester,
  CompendiumRepositories repos, {
  bool expandGroups = true,
  // Tall enough for the whole expanded pane to build; the two sort-direction
  // rows (issue #1841) pushed the move-defaults editor past the old 4500.
  Size surface = const Size(1200, 6400),
  double textScale = 1,
  bool confirmBeforeDelete = false,
}) async {
  await _pumpSettings(
    tester,
    repos,
    navKey: 'settings-nav-defaults',
    surface: surface,
    textScale: textScale,
    confirmBeforeDelete: confirmBeforeDelete,
  );
  if (expandGroups) {
    await tester.tap(find.byKey(const ValueKey('defaults-program-group')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -700));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('defaults-authoring-group')),
    );
    await tester.tap(find.byKey(const ValueKey('defaults-authoring-group')));
    await tester.pumpAndSettle();
  }
}

/// Pumps the settings screen backed by [repos] and opens the Collection
/// section, which holds the card fields, shared dance fields and filters since
/// they moved there from Defaults. The surface is tall enough for the whole
/// pane to build, so a missing row is absent, not merely off screen.
Future<void> _pumpCollection(
  WidgetTester tester,
  CompendiumRepositories repos, {
  ValueNotifier<Set<String>>? hiddenFacets,
  ValueNotifier<Set<DanceShareField>>? shareFields,
  Size surface = const Size(1200, 6400),
}) => _pumpSettings(
  tester,
  repos,
  navKey: 'settings-nav-collection',
  hiddenFacets: hiddenFacets,
  surface: surface,
  shareFields: shareFields,
);

/// Pumps the settings screen on [surface] backed by [repos], then taps the
/// sidebar entry [navKey].
Future<void> _pumpSettings(
  WidgetTester tester,
  CompendiumRepositories repos, {
  required String navKey,
  ValueNotifier<Set<String>>? hiddenFacets,
  required Size surface,
  double textScale = 1,
  ValueNotifier<Set<DanceShareField>>? shareFields,
  bool confirmBeforeDelete = false,
}) async {
  await setScreenSize(tester, surface);

  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  final theme = ValueNotifier<AppThemeSelection>(AppThemeSelection.system);
  final customThemes = CustomThemesController(repos.settings);
  await customThemes.load();
  final aggressiveBeatsUpdate = ValueNotifier<bool>(
    await repos.settings.get(kAggressiveBeatsUpdateKey) == true,
  );
  final shorthandMappings = ShorthandMappingsController(repos.settings);
  await shorthandMappings.load();
  final walkthroughSnippets = WalkthroughSnippetLibraryController(
    repos.settings,
  );
  await walkthroughSnippets.load();
  final facetsNotifier = hiddenFacets ?? ValueNotifier<Set<String>>(const {});
  if (hiddenFacets == null) addTearDown(facetsNotifier.dispose);
  final defaultCaller = ValueNotifier<String>('');
  final confirm = ValueNotifier<bool>(confirmBeforeDelete);
  addTearDown(confirm.dispose);
  addTearDown(defaultCaller.dispose);
  addTearDown(dialect.dispose);
  addTearDown(theme.dispose);
  addTearDown(customThemes.dispose);
  addTearDown(aggressiveBeatsUpdate.dispose);
  addTearDown(shorthandMappings.dispose);
  addTearDown(walkthroughSnippets.dispose);

  // The scopes sit above the Navigator (as in the real app) so a narrow
  // surface, where a section opens as a pushed route, still reaches them.
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) {
        final scaled = textScaleBuilder(textScale)?.call(context, child);
        return RepositoriesScope(
          repositories: repos,
          child: ConfirmBeforeDeleteScope(
            notifier: confirm,
            child: AppThemeScope(
              notifier: theme,
              child: CustomThemesScope(
                controller: customThemes,
                child: ActiveDialectScope(
                  notifier: dialect,
                  child: AggressiveBeatsUpdateScope(
                    notifier: aggressiveBeatsUpdate,
                    child: ShorthandMappingsScope(
                      controller: shorthandMappings,
                      child: WalkthroughSnippetLibraryScope(
                        controller: walkthroughSnippets,
                        child: CollectionFacetsScope(
                          notifier: facetsNotifier,
                          child: DefaultProgramCallerScope(
                            notifier: defaultCaller,
                            child: shareFields == null
                                ? scaled ?? child!
                                : DanceShareFieldsScope(
                                    notifier: shareFields,
                                    child: scaled ?? child!,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      home: const SettingsScreen(),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(ValueKey(navKey)));
  await tester.pumpAndSettle();
}

/// Scrolls the settings content list until [key] is visible. The
/// Dance-authoring subsection sits below the fold on the test surface; the
/// tester selects the relevant ancestor scrollable for the target.
Future<void> _scrollTo(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('starting program templates round-trip semantic entries', () {
    final encoded = encodeStartingProgramTemplate([
      const ProgramTemplateEntry(danceId: 'dance-1'),
      const ProgramTemplateEntry(danceId: 'dance-2', text: 'Guest caller'),
      const ProgramTemplateEntry(text: Program.breakSlotText),
    ]);

    final decoded = tryDecodeStartingProgramTemplate(encoded);
    expect(decoded, isNotNull);
    expect(decoded!.map((entry) => entry.danceId), [
      'dance-1',
      'dance-2',
      null,
    ]);
    expect(decoded.map((entry) => entry.text), [
      null,
      'Guest caller',
      Program.breakSlotText,
    ]);
  });

  test('starting program encoder emits only decoder-accepted entries', () {
    final encoded = encodeStartingProgramTemplate([
      for (var i = 0; i < 101; i++)
        ProgramTemplateEntry(
          danceId: 'dance-$i',
          text: i == 0 ? 'x' * 501 : null,
        ),
    ]);

    final decoded = tryDecodeStartingProgramTemplate(encoded);
    expect(decoded, hasLength(100));
    expect(decoded!.first.text, hasLength(500));
  });

  test(
    'starting program templates reject malformed or unsupported entries',
    () {
      expect(
        tryDecodeStartingProgramTemplate(
          jsonEncode({
            'version': 1,
            'slots': <Map<String, Object?>>[{}],
          }),
        ),
        isNull,
      );
      expect(
        tryDecodeStartingProgramTemplate(
          jsonEncode({
            'version': 1,
            'slots': [
              {'danceId': 'dance-1', 'id': 'persisted-id'},
            ],
          }),
        ),
        isNull,
      );
      expect(startingProgramTemplateFromStored('not-json'), isEmpty);
    },
  );

  testWidgets('Defaults dropdown rows survive 360 dp wide at 2x text', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpDefaults(
      tester,
      repos,
      // Tall enough that the group headers below the sort rows (now two rows
      // taller with the direction toggles, issue #1841) stay on the surface.
      surface: const Size(360, 5200),
      textScale: 2,
      expandGroups: false,
    );
    expect(tester.takeException(), isNull);

    Future<void> expectOnScreen(String key) async {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey(key)),
        200,
        scrollable: verticalScrollable(),
      );
      await tester.pumpAndSettle();
      // A dropdown inside a ListTile's trailing slot cannot wrap.
      expect(
        find.descendant(
          of: find.byType(ListTile),
          matching: find.byKey(ValueKey(key)),
        ),
        findsNothing,
        reason: key,
      );
      final box = tester.getRect(find.byKey(ValueKey(key)));
      expect(box.left, greaterThanOrEqualTo(0), reason: key);
      expect(box.right, lessThanOrEqualTo(360), reason: key);
    }

    // The direction toggles sit under their dropdown, so each is checked
    // before scrolling past it. They are not dropdowns, so only the bounds
    // of the row and its two labels apply.
    Future<void> expectDirectionOnScreen(String key) async {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey(key)),
        200,
        scrollable: verticalScrollable(),
      );
      await tester.pumpAndSettle();
      for (final text in ['Ascending', 'Descending']) {
        final box = tester.getRect(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.text(text),
          ),
        );
        expect(box.left, greaterThanOrEqualTo(0), reason: '$key $text');
        expect(box.right, lessThanOrEqualTo(360), reason: '$key $text');
      }
    }

    await expectOnScreen('defaults-collection-sort');
    await expectDirectionOnScreen('defaults-collection-sort-direction');
    await expectOnScreen('defaults-program-sort');
    await expectDirectionOnScreen('defaults-program-sort-direction');
    // The dance-form rows live in the authoring group, collapsed by default.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('defaults-authoring-group')),
      200,
      scrollable: verticalScrollable(),
    );
    await tester.tap(find.byKey(const ValueKey('defaults-authoring-group')));
    await tester.pumpAndSettle();
    await expectOnScreen('defaults-dance-form');
    await expectOnScreen('defaults-dance-formation');
    await expectOnScreen('defaults-dance-progression');
    expect(tester.takeException(), isNull);
  });

  testWidgets('program and authoring groups start collapsed', (tester) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos, expandGroups: false);

    expect(find.byKey(const ValueKey('defaults-program-caller')), findsNothing);
    expect(find.byKey(const ValueKey('defaults-dance-form')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('defaults-program-group')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('defaults-program-caller')),
      findsOneWidget,
    );
  });

  testWidgets('Program defaults lists the templates and sets the Default '
      'template, which can be Blank program (#2337)', (tester) async {
    final repos = openTestRepositories();
    await saveProgramTemplate(
      repos.settings,
      const ProgramTemplate(id: 'family', name: 'Family dance'),
    );
    await saveProgramTemplate(
      repos.settings,
      const ProgramTemplate(id: 'saturday', name: 'Saturday contra'),
    );
    await saveProgramTemplateOrder(repos.settings, ['family', 'saturday']);
    await saveProgramTemplateDefault(repos.settings, 'family');

    await _pumpDefaults(tester, repos);
    // The Starting program editor is gone; its row is now the manager link.
    expect(
      find.byKey(const ValueKey('starting-program-add-dance')),
      findsNothing,
    );
    final row = find.byKey(const ValueKey('defaults-program-templates'));
    expect(
      find.descendant(of: row, matching: find.text('2 templates')),
      findsOneWidget,
    );
    final field = find.byKey(
      const ValueKey('defaults-program-template-default'),
    );
    expect(dropdownShown(tester, field), 'Family dance');

    await pickDropdownEntry(tester, field, 'Saturday contra');
    expect(await repos.settings.get(kProgramTemplateDefaultKey), 'saturday');
    await pickDropdownEntry(tester, field, 'Blank program');
    expect(
      await repos.settings.get(kProgramTemplateDefaultKey),
      kProgramTemplateBlankDefault,
    );
  });

  testWidgets('the dance-card picker offers Hook and Sources, off by default, '
      'and persists them under the existing key (OUT-6)', (tester) async {
    final repos = openTestRepositories();
    final fields = ValueNotifier<Set<DanceShareField>>(
      DanceShareField.allExceptTunes,
    );
    addTearDown(fields.dispose);
    await _pumpCollection(tester, repos, shareFields: fields);

    for (final name in ['hook', 'sources']) {
      final key = ValueKey('collection-share-field-$name');
      await _scrollTo(tester, key);
      expect(tester.widget<CheckboxListTile>(find.byKey(key)).value, isFalse);
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
    }

    expect(
      fields.value,
      containsAll([DanceShareField.hook, DanceShareField.sources]),
    );
    expect(
      (await repos.settings.get(kProgramDanceShareFieldsKey) as List),
      containsAll(['hook', 'sources']),
    );
  });

  testWidgets(
    'the dance-card picker offers Meter, key, tempo and Barnes, on by '
    'default, and persists turning it off',
    (tester) async {
      final repos = openTestRepositories();
      final fields = ValueNotifier<Set<DanceShareField>>(
        DanceShareField.allExceptTunes,
      );
      addTearDown(fields.dispose);
      await _pumpCollection(tester, repos, shareFields: fields);

      const key = ValueKey('collection-share-field-music');
      await _scrollTo(tester, key);
      expect(find.text('Meter, key, tempo and Barnes'), findsOneWidget);
      expect(tester.widget<CheckboxListTile>(find.byKey(key)).value, isTrue);
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();

      expect(fields.value, isNot(contains(DanceShareField.music)));
      final stored =
          await repos.settings.get(kProgramDanceShareFieldsKey) as List;
      expect(stored, isNot(contains('music')));
      expect(stored, contains('authors'));
    },
  );

  test('a saved field choice from before Meter, key and Barnes leaves it '
      'off; an untouched one has it on', () {
    expect(DanceShareFieldsScope.decodeStored(['authors', 'formation']), {
      DanceShareField.authors,
      DanceShareField.formation,
    });
    expect(
      DanceShareFieldsScope.decodeStored(null),
      contains(DanceShareField.music),
    );
  });

  group('default import tags (#1476)', () {
    Future<void> openImportGroup(WidgetTester tester) async {
      await tester.ensureVisible(
        find.byKey(const ValueKey('defaults-import-group')),
      );
      await tester.tap(find.byKey(const ValueKey('defaults-import-group')));
      await tester.pumpAndSettle();
    }

    testWidgets('choosing and clearing a tag persists the selection', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final _ = await repos.tags.upsert(Tag(id: 't1', name: 'No card'));
      final _ = await repos.tags.upsert(Tag(id: 't2', name: 'Smooth'));
      await _pumpDefaults(tester, repos);
      await openImportGroup(tester);

      await tester.tap(find.byKey(const ValueKey('defaults-import-tag-t1')));
      await tester.pumpAndSettle();
      expect(
        tryDecodeDefaultImportTagNames(
          await repos.settings.get(kDefaultImportTagNamesKey),
        ),
        ['No card'],
      );

      await tester.tap(find.byKey(const ValueKey('defaults-import-tag-t2')));
      await tester.tap(find.byKey(const ValueKey('defaults-import-tag-t1')));
      await tester.pumpAndSettle();
      expect(
        tryDecodeDefaultImportTagNames(
          await repos.settings.get(kDefaultImportTagNamesKey),
        ),
        ['Smooth'],
      );
    });

    testWidgets('at the cap the unchosen tags are disabled, so no visible '
        'selection is left unsaved', (tester) async {
      final repos = openTestRepositories();
      for (var i = 0; i <= kMaxDefaultImportTags; i++) {
        final _ = await repos.tags.upsert(
          Tag(id: 't$i', name: 'Tag ${i.toString().padLeft(2, '0')}'),
        );
      }
      await repos.settings.set(
        kDefaultImportTagNamesKey,
        encodeDefaultImportTagNames([
          for (var i = 0; i < kMaxDefaultImportTags; i++)
            'Tag ${i.toString().padLeft(2, '0')}',
        ]),
      );
      await _pumpDefaults(tester, repos);
      await openImportGroup(tester);

      final extra = find.byKey(
        ValueKey('defaults-import-tag-t$kMaxDefaultImportTags'),
      );
      await tester.ensureVisible(extra);
      expect(tester.widget<FilterChip>(extra).onSelected, isNull);
      final chosen = find.byKey(const ValueKey('defaults-import-tag-t0'));
      await tester.ensureVisible(chosen);
      expect(tester.widget<FilterChip>(chosen).onSelected, isNotNull);
    });

    testWidgets('a saved selection shows as chosen, and a deleted tag is '
        'dropped on the next save', (tester) async {
      final repos = openTestRepositories();
      final _ = await repos.tags.upsert(Tag(id: 't1', name: 'No card'));
      final _ = await repos.tags.upsert(Tag(id: 't2', name: 'Smooth'));
      await repos.settings.set(
        kDefaultImportTagNamesKey,
        encodeDefaultImportTagNames(['No card', 'Gone']),
      );
      await _pumpDefaults(tester, repos);
      await openImportGroup(tester);

      final chip = tester.widget<FilterChip>(
        find.byKey(const ValueKey('defaults-import-tag-t1')),
      );
      expect(chip.selected, isTrue);

      await tester.tap(find.byKey(const ValueKey('defaults-import-tag-t2')));
      await tester.pumpAndSettle();
      expect(
        tryDecodeDefaultImportTagNames(
          await repos.settings.get(kDefaultImportTagNamesKey),
        ),
        ['No card', 'Smooth'],
      );
    });
  });

  testWidgets('Defaults appears as a settings section', (tester) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);

    // Display defaults retains collection sorting; dance-detail rendering
    // belongs to Dialect's dance-details subsection.
    expect(
      find.byKey(const ValueKey('defaults-collection-sort')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('defaults-dance-detail-canonical')),
      findsNothing,
    );
  });

  testWidgets('difficulty vocabulary setting starts collapsed', (tester) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);
    await _scrollTo(
      tester,
      const ValueKey('defaults-difficulty-levels-section'),
    );

    final tile = tester.widget<ExpansionTile>(
      find.byKey(const ValueKey('defaults-difficulty-levels-section')),
    );
    expect(tile.initiallyExpanded, isFalse);
  });

  testWidgets('difficulty vocabulary rename persists when focus is lost', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);
    await _scrollTo(
      tester,
      const ValueKey('defaults-difficulty-levels-section'),
    );
    await tester.tap(
      find.byKey(const ValueKey('defaults-difficulty-levels-section')),
    );
    await tester.pumpAndSettle();

    final labelKey = const ValueKey(
      'difficulty-level-label-${DifficultyLevel.beginnerId}',
    );
    await tester.enterText(find.byKey(labelKey), 'Novice');
    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    final renamed = await repos.difficultyLevels.getById(
      DifficultyLevel.beginnerId,
    );
    expect(renamed?.label, 'Novice');
  });

  testWidgets('blank difficulty rename resets the field', (tester) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);
    await _scrollTo(
      tester,
      const ValueKey('defaults-difficulty-levels-section'),
    );
    await tester.tap(
      find.byKey(const ValueKey('defaults-difficulty-levels-section')),
    );
    await tester.pumpAndSettle();

    final labelKey = const ValueKey(
      'difficulty-level-label-${DifficultyLevel.beginnerId}',
    );
    await tester.enterText(find.byKey(labelKey), '');
    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextFormField>(find.byKey(labelKey)).controller?.text,
      'Beginner',
    );
    expect(
      await repos.difficultyLevels.getById(DifficultyLevel.beginnerId),
      DifficultyLevel.beginner,
    );
    final l10n = _l10n(tester);
    expect(
      find.text(l10n.settingsDefaultsDifficultyLevelEmpty),
      findsOneWidget,
    );
    expect(find.textContaining('Invalid argument'), findsNothing);
  });

  testWidgets('deleting an in-use difficulty level shows a localised message', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Uses it',
      ).copyWith(difficultyLevelId: DifficultyLevel.beginnerId),
    );
    await _pumpDefaults(tester, repos);
    await _openDifficultySection(tester);

    await tester.tap(
      find.byKey(
        const ValueKey('difficulty-level-delete-${DifficultyLevel.beginnerId}'),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = _l10n(tester);
    expect(
      find.text(l10n.settingsDefaultsDifficultyLevelInUse('Beginner', 1)),
      findsOneWidget,
    );
    expect(find.textContaining('Bad state'), findsNothing);
    expect(find.textContaining('difficulty-beginner'), findsNothing);
    expect(
      await repos.difficultyLevels.getById(DifficultyLevel.beginnerId),
      DifficultyLevel.beginner,
    );
  });

  testWidgets('deleting an in-use difficulty level never reaches the '
      'repository delete (the pre-check refuses it)', (tester) async {
    // The repository's own guard throws a DifficultyLevelInUse that renders the
    // same text, so the message cannot tell the pre-check from the fallback.
    // `delete` is the only thing here that opens a transaction.
    final counter = _TransactionCounter();
    final repos = CompendiumRepositories(
      openWidgetTestDatabase(
        executor: NativeDatabase.memory().interceptWith(counter),
      ),
      contraTaxonomy,
    );
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Uses it',
      ).copyWith(difficultyLevelId: DifficultyLevel.beginnerId),
    );
    await _pumpDefaults(tester, repos);
    await _openDifficultySection(tester);

    final before = counter.begun;
    await tester.tap(
      find.byKey(
        const ValueKey('difficulty-level-delete-${DifficultyLevel.beginnerId}'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        _l10n(tester).settingsDefaultsDifficultyLevelInUse('Beginner', 1),
      ),
      findsOneWidget,
    );
    expect(counter.begun, before, reason: 'delete opened a transaction');
  });

  testWidgets('deleting an unused difficulty level does reach the repository '
      'delete', (tester) async {
    // Control for the test above: the same counter does see `delete`.
    final counter = _TransactionCounter();
    final repos = CompendiumRepositories(
      openWidgetTestDatabase(
        executor: NativeDatabase.memory().interceptWith(counter),
      ),
      contraTaxonomy,
    );
    await _pumpDefaults(tester, repos);
    await _openDifficultySection(tester);

    final before = counter.begun;
    await tester.tap(
      find.byKey(
        const ValueKey('difficulty-level-delete-${DifficultyLevel.beginnerId}'),
      ),
    );
    await tester.pumpAndSettle();

    expect(counter.begun, greaterThan(before));
    expect(
      (await repos.difficultyLevels.listAll()).map((l) => l.id),
      isNot(contains(DifficultyLevel.beginnerId)),
    );
  });

  testWidgets('difficulty levels can be reordered with move buttons, not only '
      'by dragging', (tester) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);
    await _openDifficultySection(tester);
    final before = (await repos.difficultyLevels.listAll())
        .map((l) => l.id)
        .toList();
    expect(before.length, greaterThan(2));

    // The first level cannot move up; the last cannot move down.
    IconButton button(String id, String dir) => tester.widget<IconButton>(
      find.byKey(ValueKey('difficulty-level-$id-move-$dir')),
    );
    expect(button(before.first, 'up').onPressed, isNull);
    expect(button(before.last, 'down').onPressed, isNull);

    final announced = recordAnnouncements();
    final firstLabel = (await repos.difficultyLevels.listAll()).first.label;
    await tester.tap(
      find.byKey(ValueKey('difficulty-level-${before.first}-move-down')),
    );
    await tester.pumpAndSettle();

    final after = (await repos.difficultyLevels.listAll())
        .map((l) => l.id)
        .toList();
    expect(after, [before[1], before[0], ...before.skip(2)]);
    expect(announced, ['$firstLabel moved to position 2 of ${before.length}']);

    await tester.tap(
      find.byKey(ValueKey('difficulty-level-${before.first}-move-up')),
    );
    await tester.pumpAndSettle();
    expect(
      (await repos.difficultyLevels.listAll()).map((l) => l.id).toList(),
      before,
    );
  });

  testWidgets('a second move while a reorder is being written is ignored', (
    tester,
  ) async {
    final gated = _GateLevelWrites();
    final repos = CompendiumRepositories(
      openWidgetTestDatabase(
        executor: NativeDatabase.memory().interceptWith(gated),
      ),
      contraTaxonomy,
    );
    await _pumpDefaults(tester, repos);
    await _openDifficultySection(tester);
    final before = (await repos.difficultyLevels.listAll())
        .map((l) => l.id)
        .toList();

    final release = Completer<void>();
    gated.gate = release;
    await tester.tap(
      find.byKey(ValueKey('difficulty-level-${before[0]}-move-down')),
    );
    await tester.pump();
    // The first write is still held open; the list already shows the move, so
    // the former second level is now first. Moving it down would undo the
    // first move if it were accepted.
    await tester.tap(
      find.byKey(ValueKey('difficulty-level-${before[1]}-move-down')),
    );
    await tester.pump();

    release.complete();
    await tester.pumpAndSettle();

    expect((await repos.difficultyLevels.listAll()).map((l) => l.id).toList(), [
      before[1],
      before[0],
      ...before.skip(2),
    ]);
  });

  for (final confirm in [false, true]) {
    testWidgets('unused difficulty level deletes immediately and Undo restores '
        'identity, label and order (confirm $confirm)', (tester) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos, confirmBeforeDelete: confirm);
      await _openDifficultySection(tester);
      final before = await repos.difficultyLevels.listAll();
      final level = before.firstWhere(
        (l) => l.id == DifficultyLevel.beginnerId,
      );

      await tester.tap(
        find.byKey(
          const ValueKey(
            'difficulty-level-delete-${DifficultyLevel.beginnerId}',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      final l10n = _l10n(tester);
      expect(
        find.text(l10n.settingsDefaultsDifficultyLevelDeleted('Beginner')),
        findsOneWidget,
      );
      expect(
        (await repos.difficultyLevels.listAll()).map((l) => l.id),
        isNot(contains(DifficultyLevel.beginnerId)),
      );

      await tester.tap(find.widgetWithText(AppSnackBarAction, l10n.commonUndo));
      await tester.pumpAndSettle();

      expect(await repos.difficultyLevels.listAll(), before);
      expect(await repos.difficultyLevels.getById(level.id), level);
      expect(
        find.byKey(
          const ValueKey(
            'difficulty-level-delete-${DifficultyLevel.beginnerId}',
          ),
        ),
        findsOneWidget,
      );
    });

    for (final deletedDance in [false, true]) {
      testWidgets('difficulty-level reference from a '
          '${deletedDance ? 'recently deleted' : 'live'} dance '
          'keeps its existing protection (confirm $confirm)', (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(
          _dance(
            id: 'level-reference',
            title: 'Synthetic reference',
          ).copyWith(difficultyLevelId: DifficultyLevel.beginnerId),
        );
        if (deletedDance) {
          await repos.dances.softDelete('level-reference', at: _now);
        }
        await _pumpDefaults(tester, repos, confirmBeforeDelete: confirm);
        await _openDifficultySection(tester);
        final before = await repos.difficultyLevels.listAll();
        await tester.tap(
          find.byKey(
            const ValueKey(
              'difficulty-level-delete-${DifficultyLevel.beginnerId}',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        final l10n = _l10n(tester);
        if (deletedDance) {
          expect(
            await repos.difficultyLevels.getById(DifficultyLevel.beginnerId),
            isNull,
          );
          final retained = await repos.difficultyLevels.listAllWithDeleted();
          expect(
            retained
                .where((row) => row.level.id == DifficultyLevel.beginnerId)
                .single
                .deleted,
            isTrue,
          );
          expect(
            (await repos.dances.getById(
              'level-reference',
              includeDeleted: true,
            ))!.difficultyLevelId,
            DifficultyLevel.beginnerId,
          );
          await tester.tap(
            find.widgetWithText(AppSnackBarAction, l10n.commonUndo),
          );
          await tester.pumpAndSettle();
        } else {
          expect(
            find.text(l10n.settingsDefaultsDifficultyLevelInUse('Beginner', 1)),
            findsOneWidget,
          );
          expect(
            find.widgetWithText(AppSnackBarAction, l10n.commonUndo),
            findsNothing,
          );
        }
        expect(await repos.difficultyLevels.listAll(), before);
      });
    }
  }

  testWidgets('failed difficulty-level delete reports failure without Undo', (
    tester,
  ) async {
    final failure = FailOnceInterceptor('difficulty_levels', failUpdates: true);
    final repos = CompendiumRepositories(
      openWidgetTestDatabase(
        executor: NativeDatabase.memory().interceptWith(failure),
      ),
      contraTaxonomy,
    );
    await _pumpDefaults(tester, repos, confirmBeforeDelete: true);
    await _openDifficultySection(tester);
    final before = await repos.difficultyLevels.listAll();
    failure.arm();
    await tester.tap(
      find.byKey(
        const ValueKey('difficulty-level-delete-${DifficultyLevel.beginnerId}'),
      ),
    );
    await tester.pumpAndSettle();
    expect(failure.fired, isTrue);
    expect(await repos.difficultyLevels.listAll(), before);
    final l10n = _l10n(tester);
    expect(
      find.text(l10n.settingsDefaultsDifficultyLevelActionFailed),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(AppSnackBarAction, l10n.commonUndo),
      findsNothing,
    );
    expect(find.byType(AlertDialog), findsNothing);
  });

  group('adding a difficulty level', () {
    final dialogField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );

    Future<void> openAddDialog(WidgetTester tester) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);
      await _openDifficultySection(tester);
      await tester.tap(find.byKey(const ValueKey('difficulty-level-add')));
      await tester.pumpAndSettle();
    }

    testWidgets('a tap outside keeps the dialog once text is typed', (
      tester,
    ) async {
      await openAddDialog(tester);
      await tester.enterText(dialogField, 'Wizard');
      await tester.pump();

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Wizard'), findsOneWidget);
    });

    testWidgets('a tap outside still closes an untouched dialog', (
      tester,
    ) async {
      await openAddDialog(tester);

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('Cancel still closes it with text typed', (tester) async {
      await openAddDialog(tester);
      await tester.enterText(dialogField, 'Wizard');

      await tester.tap(find.text(_l10n(tester).commonCancel));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  testWidgets(
    'renaming a difficulty level to an existing label shows a localised message',
    (tester) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);
      await _openDifficultySection(tester);

      await tester.enterText(
        find.byKey(
          const ValueKey(
            'difficulty-level-label-${DifficultyLevel.intermediateId}',
          ),
        ),
        'Beginner',
      );
      tester.binding.focusManager.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final l10n = _l10n(tester);
      expect(
        find.text(l10n.settingsDefaultsDifficultyLevelDuplicate('Beginner')),
        findsOneWidget,
      );
      expect(find.textContaining('Bad state'), findsNothing);
    },
  );

  testWidgets('failed difficulty rename resets the field', (tester) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);
    await _scrollTo(
      tester,
      const ValueKey('defaults-difficulty-levels-section'),
    );
    await tester.tap(
      find.byKey(const ValueKey('defaults-difficulty-levels-section')),
    );
    await tester.pumpAndSettle();

    final labelKey = const ValueKey(
      'difficulty-level-label-${DifficultyLevel.beginnerId}',
    );
    await tester.enterText(find.byKey(labelKey), 'Intermediate');
    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextFormField>(find.byKey(labelKey)).controller?.text,
      'Beginner',
    );
    expect(
      (await repos.difficultyLevels.getById(DifficultyLevel.beginnerId))?.label,
      'Beginner',
    );
  });

  testWidgets(
    'difficulty vocabulary reorder uses the displayed destination index',
    (tester) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);
      await _scrollTo(
        tester,
        const ValueKey('defaults-difficulty-levels-section'),
      );
      await tester.tap(
        find.byKey(const ValueKey('defaults-difficulty-levels-section')),
      );
      await tester.pumpAndSettle();

      final list = tester.widget<ReorderableListView>(
        find.byType(ReorderableListView).first,
      );
      expect(list.buildDefaultDragHandles, isFalse);
      expect(
        find.descendant(
          of: find.byType(ReorderableListView).first,
          matching: find.byType(ReorderableDragStartListener),
        ),
        findsNWidgets(3),
      );
      list.onReorderItem!(0, 2);
      await tester.pumpAndSettle();

      final levels = await repos.difficultyLevels.listAll();
      expect(levels.map((level) => level.id), [
        DifficultyLevel.intermediateId,
        DifficultyLevel.advancedId,
        DifficultyLevel.beginnerId,
      ]);
    },
  );

  testWidgets('Display defaults show the historical defaults when unset', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);

    expect(
      tester
          .widget<AppDropdownField<SortDefaultSetting<CollectionSort>>>(
            find.byKey(const ValueKey('defaults-collection-sort')),
          )
          .initialValue,
      const SortDefaultSetting.concrete(CollectionSort.title),
    );
    expect(
      find.byKey(const ValueKey('defaults-dance-detail-canonical')),
      findsNothing,
    );
  });

  testWidgets('changing the default sort persists it', (tester) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);

    await tester.tap(find.byKey(const ValueKey('defaults-collection-sort')));
    await tester.pumpAndSettle();
    // Pick "Author" from the opened dropdown menu.
    await tester.tap(dropdownEntry('Author'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<AppDropdownField<SortDefaultSetting<CollectionSort>>>(
            find.byKey(const ValueKey('defaults-collection-sort')),
          )
          .initialValue,
      const SortDefaultSetting.concrete(CollectionSort.author),
    );
    expect(
      await repos.settings.get(kDefaultCollectionSortKey),
      CollectionSort.author.name,
    );
  });

  testWidgets('a saved default sort is reflected on reload', (tester) async {
    final repos = openTestRepositories();
    await repos.settings.set(
      kDefaultCollectionSortKey,
      CollectionSort.lastCalled.name,
    );

    await _pumpDefaults(tester, repos);

    expect(
      tester
          .widget<AppDropdownField<SortDefaultSetting<CollectionSort>>>(
            find.byKey(const ValueKey('defaults-collection-sort')),
          )
          .initialValue,
      const SortDefaultSetting.concrete(CollectionSort.lastCalled),
    );
  });

  testWidgets('both saved Display defaults reflect independently on reload', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(
      kDefaultCollectionSortKey,
      CollectionSort.author.name,
    );
    await _pumpDefaults(tester, repos);

    expect(
      tester
          .widget<AppDropdownField<SortDefaultSetting<CollectionSort>>>(
            find.byKey(const ValueKey('defaults-collection-sort')),
          )
          .initialValue,
      const SortDefaultSetting.concrete(CollectionSort.author),
    );
    expect(
      find.byKey(const ValueKey('defaults-dance-detail-canonical')),
      findsNothing,
    );
  });

  group('Programs default sort (issue #895)', () {
    testWidgets('shows Title (the historical default) when unset', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);

      expect(
        tester
            .widget<AppDropdownField<SortDefaultSetting<ProgramSort>>>(
              find.byKey(const ValueKey('defaults-program-sort')),
            )
            .initialValue,
        const SortDefaultSetting.concrete(ProgramSort.title),
      );
    });

    testWidgets('changing it persists the concrete sort', (tester) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);

      await tester.tap(find.byKey(const ValueKey('defaults-program-sort')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Event date').last);
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<AppDropdownField<SortDefaultSetting<ProgramSort>>>(
              find.byKey(const ValueKey('defaults-program-sort')),
            )
            .initialValue,
        const SortDefaultSetting.concrete(ProgramSort.eventDate),
      );
      expect(
        await repos.settings.get(kDefaultProgramSortKey),
        ProgramSort.eventDate.name,
      );
    });

    testWidgets('a saved default sort is reflected on reload', (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultProgramSortKey,
        ProgramSort.recentlyUpdated.name,
      );

      await _pumpDefaults(tester, repos);

      expect(
        tester
            .widget<AppDropdownField<SortDefaultSetting<ProgramSort>>>(
              find.byKey(const ValueKey('defaults-program-sort')),
            )
            .initialValue,
        const SortDefaultSetting.concrete(ProgramSort.recentlyUpdated),
      );
    });
  });

  group('default sort direction (issue #1841)', () {
    // Both lists share the control, so one table drives both. `other` is a
    // second fixed sort whose natural direction differs from `sort`'s where
    // possible, to prove the reset follows the new key.
    final lists = [
      (
        name: 'Collection',
        sortKey: 'defaults-collection-sort',
        directionKey: 'defaults-collection-sort-direction',
        settingsKey: kDefaultCollectionSortKey,
        directionSettingsKey: kDefaultCollectionSortDirectionKey,
        fixedSort: CollectionSort.title.name,
        fixedNatural: SortDirection.ascending,
        otherLabel: 'Recently added',
        otherSort: CollectionSort.recentlyAdded.name,
        otherNatural: CollectionSort.recentlyAdded.searchSort.defaultDirection,
      ),
      (
        name: 'Programs',
        sortKey: 'defaults-program-sort',
        directionKey: 'defaults-program-sort-direction',
        settingsKey: kDefaultProgramSortKey,
        directionSettingsKey: kDefaultProgramSortDirectionKey,
        fixedSort: ProgramSort.title.name,
        fixedNatural: SortDirection.ascending,
        otherLabel: 'Recently updated',
        otherSort: ProgramSort.recentlyUpdated.name,
        otherNatural: ProgramSort.recentlyUpdated.defaultDirection,
      ),
    ];

    SortDirection selected(WidgetTester tester, String key) => tester
        .widget<SegmentedButton<SortDirection>>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(SegmentedButton<SortDirection>),
          ),
        )
        .selected
        .single;

    for (final list in lists) {
      group(list.name, () {
        testWidgets('shows the natural direction, and writes nothing, when '
            'untouched', (tester) async {
          final repos = openTestRepositories();
          await _pumpDefaults(tester, repos);

          expect(find.byKey(ValueKey(list.directionKey)), findsOneWidget);
          expect(selected(tester, list.directionKey), list.fixedNatural);
          expect(await repos.settings.get(list.directionSettingsKey), isNull);
        });

        testWidgets('choosing Descending persists the direction name', (
          tester,
        ) async {
          final repos = openTestRepositories();
          await _pumpDefaults(tester, repos);

          await tester.tap(
            find.descendant(
              of: find.byKey(ValueKey(list.directionKey)),
              matching: find.text('Descending'),
            ),
          );
          await tester.pumpAndSettle();

          expect(selected(tester, list.directionKey), SortDirection.descending);
          expect(
            await repos.settings.get(list.directionSettingsKey),
            SortDirection.descending.name,
          );
        });

        testWidgets('a saved direction is reflected on reload', (tester) async {
          final repos = openTestRepositories();
          await repos.settings.set(
            list.directionSettingsKey,
            SortDirection.descending.name,
          );

          await _pumpDefaults(tester, repos);

          expect(selected(tester, list.directionKey), SortDirection.descending);
        });

        testWidgets('an unrecognised saved direction shows the natural one', (
          tester,
        ) async {
          final repos = openTestRepositories();
          await repos.settings.set(list.directionSettingsKey, 'sideways');

          await _pumpDefaults(tester, repos);

          expect(tester.takeException(), isNull);
          expect(selected(tester, list.directionKey), list.fixedNatural);
        });

        testWidgets('is hidden under Last used, whose subtitle says it '
            'remembers the direction', (tester) async {
          final repos = openTestRepositories();
          await _pumpDefaults(tester, repos);

          await tester.tap(find.byKey(ValueKey(list.sortKey)));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Last used').last);
          await tester.pumpAndSettle();

          expect(find.byKey(ValueKey(list.directionKey)), findsNothing);
          expect(
            find.text('Opens with the sort and direction you last used.'),
            findsOneWidget,
          );
          expect(
            await repos.settings.get(list.settingsKey),
            kLastUsedSortSentinel,
          );
        });

        testWidgets('picking a fixed sort after Last used resets to its '
            'natural direction, even with a stale one left stored', (
          tester,
        ) async {
          final repos = openTestRepositories();
          await repos.settings.set(list.settingsKey, kLastUsedSortSentinel);
          await repos.settings.set(
            list.directionSettingsKey,
            SortDirection.descending.name,
          );
          await _pumpDefaults(tester, repos);
          expect(find.byKey(ValueKey(list.directionKey)), findsNothing);

          await tester.tap(find.byKey(ValueKey(list.sortKey)));
          await tester.pumpAndSettle();
          await tester.tap(find.text(list.otherLabel).last);
          await tester.pumpAndSettle();

          // Picking a fixed sort resets to that sort's natural direction, even
          // though a descending value was left behind under Last used.
          expect(selected(tester, list.directionKey), list.otherNatural);
          expect(
            await repos.settings.get(list.directionSettingsKey),
            list.otherNatural.name,
          );
        });

        testWidgets('changing the sort key resets the direction to the new '
            "key's natural direction", (tester) async {
          final repos = openTestRepositories();
          await repos.settings.set(list.settingsKey, list.fixedSort);
          // The opposite of the new sort's natural direction, so a carry-over
          // would be visible.
          final opposite = list.otherNatural == SortDirection.ascending
              ? SortDirection.descending
              : SortDirection.ascending;
          await repos.settings.set(list.directionSettingsKey, opposite.name);
          await _pumpDefaults(tester, repos);
          expect(selected(tester, list.directionKey), opposite);

          await tester.tap(find.byKey(ValueKey(list.sortKey)));
          await tester.pumpAndSettle();
          await tester.tap(find.text(list.otherLabel).last);
          await tester.pumpAndSettle();

          expect(selected(tester, list.directionKey), list.otherNatural);
          expect(await repos.settings.get(list.settingsKey), list.otherSort);
          expect(
            await repos.settings.get(list.directionSettingsKey),
            list.otherNatural.name,
          );
        });

        testWidgets('re-selecting the current sort keeps a chosen direction', (
          tester,
        ) async {
          final repos = openTestRepositories();
          await _pumpDefaults(tester, repos);
          await tester.tap(
            find.descendant(
              of: find.byKey(ValueKey(list.directionKey)),
              matching: find.text('Descending'),
            ),
          );
          await tester.pumpAndSettle();

          // Re-picking the selected item keeps the direction (the dropdown
          // does not report it, and the handler would ignore it if it did).
          await tester.tap(find.byKey(ValueKey(list.sortKey)));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Title').last);
          await tester.pumpAndSettle();

          expect(selected(tester, list.directionKey), SortDirection.descending);
          expect(
            await repos.settings.get(list.directionSettingsKey),
            SortDirection.descending.name,
          );
        });

        testWidgets('a late direction read does not clobber a direction '
            'chosen in-session', (tester) async {
          final opened = openTestRepositoriesWithDelayedSettingsRead();
          final repos = opened.repos;
          final settings = opened.settings;
          // The stale value equals the natural one the control starts on, so
          // a late application is visible as a revert of the user's choice.
          await repos.settings.set(
            list.directionSettingsKey,
            list.fixedNatural.name,
          );

          settings.holdNextRead(list.directionSettingsKey);
          await _pumpDefaults(tester, repos);
          await settings.readStarted;

          await tester.tap(
            find.descendant(
              of: find.byKey(ValueKey(list.directionKey)),
              matching: find.text('Descending'),
            ),
          );
          await tester.pumpAndSettle();
          expect(selected(tester, list.directionKey), SortDirection.descending);

          settings.releaseRead();
          await tester.pumpAndSettle();

          expect(selected(tester, list.directionKey), SortDirection.descending);
        });

        testWidgets('a late direction read does not undo the reset caused by '
            'changing the sort in-session', (tester) async {
          final opened = openTestRepositoriesWithDelayedSettingsRead();
          final repos = opened.repos;
          final settings = opened.settings;
          final opposite = list.otherNatural == SortDirection.ascending
              ? SortDirection.descending
              : SortDirection.ascending;
          await repos.settings.set(list.directionSettingsKey, opposite.name);

          settings.holdNextRead(list.directionSettingsKey);
          await _pumpDefaults(tester, repos);
          await settings.readStarted;

          await tester.tap(find.byKey(ValueKey(list.sortKey)));
          await tester.pumpAndSettle();
          await tester.tap(find.text(list.otherLabel).last);
          await tester.pumpAndSettle();
          expect(selected(tester, list.directionKey), list.otherNatural);

          settings.releaseRead();
          await tester.pumpAndSettle();

          expect(selected(tester, list.directionKey), list.otherNatural);
        });
      });
    }
  });

  group('"Last used" default-sort option (issue #895)', () {
    testWidgets(
      'selecting Last used for Collection persists the sentinel, not an '
      'enum name',
      (tester) async {
        final repos = openTestRepositories();
        await _pumpDefaults(tester, repos);

        await tester.tap(
          find.byKey(const ValueKey('defaults-collection-sort')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Last used').last);
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<AppDropdownField<SortDefaultSetting<CollectionSort>>>(
                find.byKey(const ValueKey('defaults-collection-sort')),
              )
              .initialValue,
          const SortDefaultSetting.lastUsed(CollectionSort.title),
        );
        expect(
          await repos.settings.get(kDefaultCollectionSortKey),
          kLastUsedSortSentinel,
        );
      },
    );

    testWidgets(
      'selecting Last used for Programs persists the sentinel, not an enum '
      'name',
      (tester) async {
        final repos = openTestRepositories();
        await _pumpDefaults(tester, repos);

        await tester.tap(find.byKey(const ValueKey('defaults-program-sort')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Last used').last);
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<AppDropdownField<SortDefaultSetting<ProgramSort>>>(
                find.byKey(const ValueKey('defaults-program-sort')),
              )
              .initialValue,
          const SortDefaultSetting.lastUsed(ProgramSort.title),
        );
        expect(
          await repos.settings.get(kDefaultProgramSortKey),
          kLastUsedSortSentinel,
        );
      },
    );

    testWidgets(
      'a saved "last_used" sentinel reflects as Last used on reload for '
      'both lists',
      (tester) async {
        final repos = openTestRepositories();
        await repos.settings.set(
          kDefaultCollectionSortKey,
          kLastUsedSortSentinel,
        );
        await repos.settings.set(kDefaultProgramSortKey, kLastUsedSortSentinel);

        await _pumpDefaults(tester, repos);

        expect(
          tester
              .widget<AppDropdownField<SortDefaultSetting<CollectionSort>>>(
                find.byKey(const ValueKey('defaults-collection-sort')),
              )
              .initialValue,
          const SortDefaultSetting.lastUsed(CollectionSort.title),
        );
        expect(
          tester
              .widget<AppDropdownField<SortDefaultSetting<ProgramSort>>>(
                find.byKey(const ValueKey('defaults-program-sort')),
              )
              .initialValue,
          const SortDefaultSetting.lastUsed(ProgramSort.title),
        );
      },
    );
  });

  testWidgets('Program-defaults subsection renders both fields', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);

    expect(find.text('Program defaults'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('defaults-program-caller')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('defaults-program-band')), findsOneWidget);
  });

  testWidgets('default group headings use the shared section heading style', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos, expandGroups: false);

    final theme = Theme.of(
      tester.element(find.byKey(const ValueKey('defaults-program-group'))),
    );
    final expectedStyle = theme.textTheme.labelLarge?.copyWith(
      color: theme.colorScheme.primary,
    );

    for (final key in [
      const ValueKey('defaults-program-group'),
      const ValueKey('defaults-authoring-group'),
    ]) {
      final tile = tester.widget<ExpansionTile>(find.byKey(key));
      final title = tile.title as Text;
      expect(title.style, expectedStyle);
    }
  });

  testWidgets('editing the default caller and band persists them', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);

    await tester.enterText(
      find.byKey(const ValueKey('defaults-program-caller')),
      'Folk Process',
    );
    await tester.enterText(
      find.byKey(const ValueKey('defaults-program-band')),
      'The Syncopators',
    );
    await tester.pumpAndSettle();

    expect(await repos.settings.get(kDefaultProgramCallerKey), 'Folk Process');
    expect(await repos.settings.get(kDefaultProgramBandKey), 'The Syncopators');
  });

  testWidgets('saved caller and band defaults reflect on reload', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(kDefaultProgramCallerKey, 'Grace Hopper');
    await repos.settings.set(kDefaultProgramBandKey, 'The Debuggers');

    await _pumpDefaults(tester, repos);

    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('defaults-program-caller')),
          )
          .controller
          ?.text,
      'Grace Hopper',
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('defaults-program-band')),
          )
          .controller
          ?.text,
      'The Debuggers',
    );
  });

  testWidgets('Dance-authoring subsection renders all four controls', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);
    await tester.binding.setSurfaceSize(const Size(1200, 6400));
    await tester.pumpAndSettle();

    await _scrollTo(tester, const ValueKey('defaults-dance-phrase'));

    expect(find.text('Dance-authoring defaults'), findsOneWidget);
    expect(find.byKey(const ValueKey('defaults-dance-form')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('defaults-dance-formation')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('defaults-dance-progression')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('defaults-dance-phrase')), findsOneWidget);
  });

  group('default phrase structure rows (#2304)', () {
    String? rowText(WidgetTester tester, int row, String name) => tester
        .widget<TextField>(find.byKey(ValueKey('phrase-row-$row-$name')))
        .controller
        ?.text;

    Future<CompendiumRepositories> pumpWith(
      WidgetTester tester, {
      String? stored,
    }) async {
      final repos = openTestRepositories();
      if (stored != null) {
        await repos.settings.set(kDefaultDancePhraseStructureKey, stored);
      }
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();
      await _scrollTo(tester, const ValueKey('defaults-dance-phrase'));
      return repos;
    }

    testWidgets('a stored default shows as rows once it is read', (
      tester,
    ) async {
      await pumpWith(tester, stored: '3*8*2 + 1*4*2');
      expect(rowText(tester, 0, 'phrases'), '3');
      expect(rowText(tester, 1, 'bars'), '4');
    });

    testWidgets('a blank default is the standard structure, one row', (
      tester,
    ) async {
      await pumpWith(tester);
      expect(rowText(tester, 0, 'phrases'), '4');
      expect(rowText(tester, 0, 'bars'), '8');
      expect(rowText(tester, 0, 'beats'), '2');
    });

    testWidgets('a row edit saves the default and shows in the field', (
      tester,
    ) async {
      final repos = await pumpWith(tester, stored: '3*8*2 + 1*4*2');
      await tester.enterText(
        find.byKey(const ValueKey('phrase-row-1-bars')),
        '6',
      );
      await tester.pumpAndSettle();
      expect(
        await repos.settings.get(kDefaultDancePhraseStructureKey),
        '3*8*2 + 1*6*2',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('defaults-dance-phrase')),
            )
            .controller
            ?.text,
        '3*8*2 + 1*6*2',
      );
    });

    testWidgets('an empty number says so without mentioning a dance or Save, '
        'which Settings has neither of', (tester) async {
      final repos = await pumpWith(tester, stored: '2*8*2');
      await tester.enterText(
        find.byKey(const ValueKey('phrase-row-0-bars')),
        '',
      );
      await tester.pumpAndSettle();
      final message = tester
          .widget<Text>(find.byKey(const ValueKey('phrase-rows-invalid')))
          .data!;
      expect(message, isNot(contains('Save')));
      expect(message, isNot(contains('dance')));
      expect(
        await repos.settings.get(kDefaultDancePhraseStructureKey),
        '2*8*2',
      );
    });

    testWidgets('a default with phrase names is left to the field', (
      tester,
    ) async {
      final repos = await pumpWith(tester, stored: 'A:2*8*2 + B:1*8*2');
      expect(find.byKey(const ValueKey('phrase-rows')), findsNothing);
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('defaults-dance-phrase')),
            )
            .controller
            ?.text,
        'A:2*8*2 + B:1*8*2',
      );
      expect(
        await repos.settings.get(kDefaultDancePhraseStructureKey),
        'A:2*8*2 + B:1*8*2',
      );
    });
  });

  testWidgets('Dance-authoring controls show historical defaults when unset', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);
    await tester.binding.setSurfaceSize(const Size(1200, 6400));
    await tester.pumpAndSettle();

    await _scrollTo(tester, const ValueKey('defaults-dance-phrase'));

    expect(
      tester
          .widget<AppDropdownField<String>>(
            find.byKey(const ValueKey('defaults-dance-form')),
          )
          .initialValue,
      DanceForm.contra.name,
    );
    expect(
      tester
          .widget<AppDropdownField<FormationShape>>(
            find.byKey(const ValueKey('defaults-dance-formation')),
          )
          .initialValue,
      FormationShape.dupleImproper,
    );
    expect(
      tester
          .widget<AppDropdownField<Progression>>(
            find.byKey(const ValueKey('defaults-dance-progression')),
          )
          .initialValue,
      Progression.single,
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('defaults-dance-phrase')),
          )
          .controller
          ?.text,
      '',
    );
  });

  testWidgets('changing each Dance-authoring control persists it', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);

    await _scrollTo(tester, const ValueKey('defaults-dance-form'));
    await tester.tap(find.byKey(const ValueKey('defaults-dance-form')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Square').last);
    await tester.pumpAndSettle();

    await _scrollTo(tester, const ValueKey('defaults-dance-formation'));
    await tester.tap(find.byKey(const ValueKey('defaults-dance-formation')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Becket (CW)').last);
    await tester.pumpAndSettle();

    await _scrollTo(tester, const ValueKey('defaults-dance-progression'));
    await tester.tap(find.byKey(const ValueKey('defaults-dance-progression')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Double').last);
    await tester.pumpAndSettle();

    await _scrollTo(tester, const ValueKey('defaults-dance-phrase'));
    await tester.enterText(
      find.byKey(const ValueKey('defaults-dance-phrase')),
      '6*8*2',
    );
    await tester.pumpAndSettle();

    expect(
      await repos.settings.get(kDefaultDanceFormKey),
      DanceForm.square.name,
    );
    expect(
      await repos.settings.get(kDefaultDanceFormationShapeKey),
      FormationShape.becketCw.name,
    );
    expect(
      await repos.settings.get(kDefaultDanceProgressionKey),
      Progression.double.name,
    );
    expect(await repos.settings.get(kDefaultDancePhraseStructureKey), '6*8*2');
  });

  testWidgets('saved Dance-authoring defaults reflect on reload', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(kDefaultDanceFormKey, DanceForm.ecd.name);
    await repos.settings.set(
      kDefaultDanceFormationShapeKey,
      FormationShape.longways.name,
    );
    await repos.settings.set(
      kDefaultDanceProgressionKey,
      Progression.none.name,
    );
    await repos.settings.set(kDefaultDancePhraseStructureKey, '8*8*1');

    await _pumpDefaults(tester, repos);
    await tester.binding.setSurfaceSize(const Size(1200, 6400));
    await tester.pumpAndSettle();
    await _scrollTo(tester, const ValueKey('defaults-dance-phrase'));

    expect(
      tester
          .widget<AppDropdownField<String>>(
            find.byKey(const ValueKey('defaults-dance-form')),
          )
          .initialValue,
      DanceForm.ecd.name,
    );
    expect(
      tester
          .widget<AppDropdownField<FormationShape>>(
            find.byKey(const ValueKey('defaults-dance-formation')),
          )
          .initialValue,
      FormationShape.longways,
    );
    expect(
      tester
          .widget<AppDropdownField<Progression>>(
            find.byKey(const ValueKey('defaults-dance-progression')),
          )
          .initialValue,
      Progression.none,
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('defaults-dance-phrase')),
          )
          .controller
          ?.text,
      '8*8*1',
    );
  });

  testWidgets('Starting-figures editor renders with the default template', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);
    await tester.binding.setSurfaceSize(const Size(1200, 6400));
    await tester.pumpAndSettle();

    expect(find.text('Starting figures'), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-add')), findsOneWidget);
    // The pre-seeded default is eight stand_still figures.
    for (var i = 0; i < 8; i++) {
      expect(find.byKey(ValueKey('figure-$i-summary')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('figure-8-summary')), findsNothing);
  });

  testWidgets(
    'Meanwhile defaults are ordinary side figures and persist blank',
    (tester) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      expect(find.text('Meanwhile defaults'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('meanwhile-side-0-summary')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('meanwhile-side-1-summary')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('meanwhile-side-beats-total')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('meanwhile-side-add')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('meanwhile-side-0-menu')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('meanwhile-side-0-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('meanwhile-side-0-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('meanwhile-side-0-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('meanwhile-side-0-delete')));
      await tester.pumpAndSettle();

      expect(await repos.settings.get(kDefaultMeanwhileSideFiguresKey), '[]');
      expect(find.byKey(const ValueKey('meanwhile-side-add')), findsOneWidget);
    },
  );

  testWidgets('Meanwhile defaults hide insertion controls at six sides', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);
    await tester.binding.setSurfaceSize(const Size(1200, 6400));
    await tester.pumpAndSettle();

    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('meanwhile-side-add')));
      await tester.pumpAndSettle();
    }

    expect(
      find.byKey(const ValueKey('meanwhile-side-5-summary')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('meanwhile-side-add')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('meanwhile-side-0-menu')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('meanwhile-side-0-duplicate')),
      findsNothing,
    );
  });

  testWidgets('Meanwhile free-text composer closes when reaching six sides', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(kFreeTextEntryKey, true);
    await _pumpDefaults(tester, repos);
    await tester.binding.setSurfaceSize(const Size(1200, 6400));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('meanwhile-side-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('meanwhile-side-free-text-field')),
      'circle left 3/4; turn alone; circle left 3/4; turn alone',
    );
    await tester.tap(
      find.byKey(const ValueKey('meanwhile-side-free-text-submit')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('meanwhile-side-5-summary')),
      findsOneWidget,
    );
    expect(
      tester.binding.focusManager.primaryFocus?.debugLabel,
      startsWith('figure-row-'),
    );
    expect(tester.binding.focusManager.primaryFocus?.context, isNotNull);
    expect(
      find.byKey(const ValueKey('meanwhile-side-free-text-field')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('meanwhile-side-add')), findsNothing);
  });

  testWidgets('Starting figures can add a meanwhile template', (tester) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);
    await tester.binding.setSurfaceSize(const Size(1200, 6400));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-add-meanwhile')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('figure-8-add-side')), findsOneWidget);
    expect(
      danceFiguresTemplateFromStored(
        await repos.settings.get(kDefaultDanceFiguresTemplateKey),
      ),
      hasLength(8),
    );
  });

  testWidgets('editing the template figure persists it', (tester) async {
    final repos = openTestRepositories();
    await _pumpDefaults(tester, repos);
    await tester.binding.setSurfaceSize(const Size(1200, 6400));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('figure-0-beats')), '16');
    await tester.pumpAndSettle();

    final stored = danceFiguresTemplateFromStored(
      await repos.settings.get(kDefaultDanceFiguresTemplateKey),
    );
    // The editor persists the full edited list: eight figures, the first with
    // the edited beats (16) and the remaining seven at the default (8).
    expect(stored, hasLength(8));
    expect(stored.first.move, 'stand_still');
    expect(stored.first.params['beats'], 16);
    for (final figure in stored.skip(1)) {
      expect(figure.move, 'stand_still');
      expect(figure.params['beats'], 8);
    }
  });

  testWidgets(
    'deleting template figures persists the shortened/empty template',
    (tester) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      // Delete one of the eight seeded figures: the shortened list persists.
      await tester.tap(find.byKey(const ValueKey('figure-0-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('figure-0-delete')));
      await tester.pumpAndSettle();

      final afterOne = danceFiguresTemplateFromStored(
        await repos.settings.get(kDefaultDanceFiguresTemplateKey),
      );
      expect(afterOne, hasLength(7));

      // Delete the remaining seven (indices shift down, so always target 0).
      for (var i = 0; i < 7; i++) {
        await tester.tap(find.byKey(const ValueKey('figure-0-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('figure-0-delete')));
        await tester.pumpAndSettle();
      }

      // An emptied template persists as an intentional '[]', not the default.
      expect(await repos.settings.get(kDefaultDanceFiguresTemplateKey), '[]');
      expect(find.byKey(const ValueKey('figure-0-summary')), findsNothing);
    },
  );

  testWidgets('a saved multi-figure template reflects on reload', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(
      kDefaultDanceFiguresTemplateKey,
      encodeFigures([
        Figure(move: 'balance', params: const {'who': 'neighbors', 'beats': 4}),
        Figure(move: 'swing', params: const {'who': 'neighbors', 'beats': 12}),
      ]),
    );
    await _pumpDefaults(tester, repos);
    await tester.binding.setSurfaceSize(const Size(1200, 6400));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('figure-0-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-1-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-2-summary')), findsNothing);
  });

  testWidgets(
    'duplicating a template figure preserves the assumed-subject marker (#460)',
    (tester) async {
      final repos = openTestRepositories();
      // Seed a template whose single figure carries the non-authoritative
      // assumed-subject marker (as an import would produce).
      await repos.settings.set(
        kDefaultDanceFiguresTemplateKey,
        encodeFigures([
          Figure(
            move: 'allemande',
            params: const {'who': 'neighbors', 'hand': 'left', 'beats': 8},
            assumedSubject: true,
          ),
        ]),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('figure-0-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('figure-0-duplicate')));
      await tester.pumpAndSettle();

      final stored = danceFiguresTemplateFromStored(
        await repos.settings.get(kDefaultDanceFiguresTemplateKey),
      );
      // The clone is inserted after the source and the persisted template keeps
      // the marker on BOTH figures (the #460 regression dropped it on the copy).
      expect(stored, hasLength(2));
      expect(stored.every((f) => f.move == 'allemande'), isTrue);
      expect(stored.every((f) => f.assumedSubject), isTrue);
    },
  );

  group('Move defaults (DD.3)', () {
    testWidgets('editor renders with an add affordance', (tester) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      expect(find.text('Move defaults'), findsOneWidget);
      expect(find.byKey(const ValueKey('move-defaults-add')), findsOneWidget);
    });

    testWidgets('a hey\'s ricochet switches name the dancers of its default '
        'passes (#3199)', (tester) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('move-defaults-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('move-defaults-add-picker-input')),
        'hey',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('move-defaults-add-picker-option-hey')),
      );
      await tester.pumpAndSettle();
      expect(find.text('robins ricochet, 1st time'), findsOneWidget);
      expect(find.text('larks ricochet, 1st time'), findsOneWidget);

      // A saved default for the first pass moves them.
      // The editor and its dropdown share the key: the inner one is last.
      await tester.tap(
        find.byKey(const ValueKey('move-default-hey-pass1')).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('ones').last);
      await tester.pumpAndSettle();
      expect(find.text('ones ricochet, 1st time'), findsOneWidget);
      expect(find.text('twos ricochet, 1st time'), findsOneWidget);
    });

    testWidgets('adding a move and setting a param persists an override', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('move-defaults-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('move-defaults-add-picker-input')),
        'circle',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('move-defaults-add-picker-option-circle')),
      );
      await tester.pumpAndSettle();

      // The move card renders; change its beats away from the default (8).
      expect(
        find.byKey(const ValueKey('move-default-card-circle')),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('move-default-circle-beats')),
        '12',
      );
      await tester.pumpAndSettle();

      final stored = moveParamOverridesFromStored(
        await repos.settings.get(kDefaultMoveParamOverridesKey),
      );
      expect(stored, {
        'circle': {'beats': 12},
      });
    });

    testWidgets('long lines is offered as a move, without its formation', (
      tester,
    ) async {
      // An alias of forward and back since taxonomy v39, listed as a move: its
      // default may not set the formation it pins.
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('move-defaults-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('move-defaults-add-picker-input')),
        'long lines',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          const ValueKey('move-defaults-add-picker-option-long_lines'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('move-default-card-long_lines')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('move-default-long_lines-goBack')),
        findsWidgets,
      );
      expect(
        find.byKey(const ValueKey('move-default-long_lines-formation')),
        findsNothing,
      );
    });

    // Mutation caught: hiding only an alias's own pin, which offers pass
    // through a pass type default, and `by` would turn every pass through
    // picked into a pass by.
    testWidgets('pass through and pass by offer no pass type (taxonomy v40)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      for (final (typed, id) in [
        ('pass through', 'pass_through'),
        ('pass by', 'pass_by'),
        ('forward and back', 'forward_and_back'),
      ]) {
        await tester.tap(find.byKey(const ValueKey('move-defaults-add')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('move-defaults-add-picker-input')),
          typed,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ValueKey('move-defaults-add-picker-option-$id')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('move-default-card-$id')),
          findsOneWidget,
          reason: id,
        );
      }
      for (final id in ['pass_through', 'pass_by']) {
        expect(
          find.byKey(ValueKey('move-default-$id-passType')),
          findsNothing,
          reason: id,
        );
        expect(
          find.byKey(ValueKey('move-default-$id-shoulder')),
          findsWidgets,
          reason: '$id still offers its other params',
        );
      }
      // Positive control: a pair param that is stored is still offered.
      expect(
        find.byKey(const ValueKey('move-default-forward_and_back-formation')),
        findsWidgets,
      );
    });

    testWidgets('a mirror move offers no center default (#2829)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'allemande': {'hand': 'left'},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('move-default-allemande-hand')),
        findsWidgets,
      );
      expect(
        find.byKey(const ValueKey('move-default-allemande-center')),
        findsNothing,
      );
    });

    testWidgets('a hall walk offers no default for whom it faces (#2911)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'up_the_hall': {'ender': 'face'},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('move-default-up_the_hall-ender')),
        findsWidgets,
      );
      expect(
        find.byKey(const ValueKey('move-default-up_the_hall-faceWhom')),
        findsNothing,
      );
    });

    testWidgets('a figure 8 default offers no amount and no other (#2120)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'figure_8': {'fraction': 'full'},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('move-default-figure_8-fraction')),
        findsWidgets,
      );
      expect(
        find.byKey(const ValueKey('move-default-figure_8-amount-value')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey('move-default-figure_8-fraction')).last,
      );
      await tester.pumpAndSettle();
      expect(find.text('three quarter'), findsWidgets);
      expect(find.textContaining('other amount'), findsNothing);
    });

    testWidgets('a contra corners offers no fraction default (v41)', (
      tester,
    ) async {
      // A full contra corners stores no `fraction` (#2847), so a default of
      // half would turn every contra corners typed as full into a half one.
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'contra_corners': {'who': 'twos'},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('move-default-contra_corners-fraction')),
        findsNothing,
      );
      // Positive control: its other params are still offered.
      expect(
        find.byKey(const ValueKey('move-default-contra_corners-who')),
        findsWidgets,
      );
    });

    testWidgets(
      "a figure 8 offers no double default, nor a Rory O'More two places "
      '(#2894)',
      (tester) async {
        // A plain line states each by leaving it out, so a default would be
        // laid over every plain figure 8 or Rory O'More typed.
        final repos = openTestRepositories();
        await repos.settings.set(
          kDefaultMoveParamOverridesKey,
          encodeMoveParamOverrides({
            'figure_8': {'where': 'below'},
            'rory_o_more': {'slide': 'left'},
          }),
        );
        await _pumpDefaults(tester, repos);
        await tester.binding.setSurfaceSize(const Size(1200, 6400));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('move-default-figure_8-double')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('move-default-rory_o_more-twoPlaces')),
          findsNothing,
        );
        // Positive control: their other params are still offered.
        expect(
          find.byKey(const ValueKey('move-default-figure_8-where')),
          findsWidgets,
        );
        expect(
          find.byKey(const ValueKey('move-default-rory_o_more-slide')),
          findsWidgets,
        );
      },
    );

    testWidgets('facing star labels its who override backing up', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'facing_star': {'who': 'partners'},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      expect(find.text('backing up'), findsOneWidget);
    });

    testWidgets('resetting a param to its default drops it from storage', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'circle': {'beats': 12},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      // The saved override renders its card on reload; reset beats to 8.
      expect(
        find.byKey(const ValueKey('move-default-card-circle')),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('move-default-circle-beats')),
        '8',
      );
      await tester.pumpAndSettle();

      expect(
        moveParamOverridesFromStored(
          await repos.settings.get(kDefaultMoveParamOverridesKey),
        ),
        isEmpty,
      );
    });

    testWidgets(
      'a move override is a diff from what the editor offers on entry',
      (tester) async {
        final repos = openTestRepositories();
        await repos.settings.set(
          kDefaultMoveParamOverridesKey,
          encodeMoveParamOverrides({
            'box_the_gnat': {'beats': 12},
          }),
        );
        await _pumpDefaults(tester, repos);
        await tester.binding.setSurfaceSize(const Size(1200, 6400));
        await tester.pumpAndSettle();

        // box_the_gnat's entry beats are 8 (balanced), not its plain default of
        // 4, so setting beats back to 8 is "no override".
        await tester.enterText(
          find.byKey(const ValueKey('move-default-box_the_gnat-beats')),
          '8',
        );
        await tester.pumpAndSettle();

        expect(
          moveParamOverridesFromStored(
            await repos.settings.get(kDefaultMoveParamOverridesKey),
          ),
          isEmpty,
        );
      },
    );

    testWidgets('unticking balance saves the beats that go with it', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'box_the_gnat': {'who': 'partners'},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();
      // The key sits on the editor wrapper and on the switch inside it.
      final balanceSwitch = find.byWidgetPredicate(
        (w) =>
            w is Switch &&
            w.key == const ValueKey('move-default-box_the_gnat-balance'),
      );

      // The card starts at the entry state: balanced, 8 beats.
      await tester.tap(balanceSwitch);
      await tester.pumpAndSettle();

      final saved = moveParamOverridesFromStored(
        await repos.settings.get(kDefaultMoveParamOverridesKey),
      );
      // Saving `balance: false` alone would seed an unbalanced figure that
      // still carries the balanced 8 beats.
      expect(saved, {
        'box_the_gnat': {'who': 'partners', 'balance': false, 'beats': 4},
      });

      // Ticking it again returns to the entry state, so only `who` is left.
      await tester.tap(balanceSwitch);
      await tester.pumpAndSettle();
      expect(
        moveParamOverridesFromStored(
          await repos.settings.get(kDefaultMoveParamOverridesKey),
        ),
        {
          'box_the_gnat': {'who': 'partners'},
        },
      );
    });

    // Mutation caught: offering every balance param, which saves a shape
    // default for a balance of neighbours, seeded where the editor hides it
    // (taxonomy v41, #2809).
    testWidgets('a balance default offers its shape only for everyone', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'balance': {'beats': 8},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('move-default-balance-formation')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('move-default-balance-hand')),
        findsWidgets,
      );
    });

    testWidgets('a balance default for everyone offers its shape, no hand', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'balance': {'who': 'everyone'},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('move-default-balance-formation')),
        findsWidgets,
      );
      expect(
        find.byKey(const ValueKey('move-default-balance-hand')),
        findsNothing,
      );
    });

    // Mutation caught: recording the changed param alone, which keeps a
    // shape default once its balance is no longer everyone's.
    testWidgets('a balance default leaving everyone drops its shape', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'balance': {'who': 'everyone', 'formation': 'diamond'},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('move-default-balance-who')).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('partners').last);
      await tester.pumpAndSettle();
      expect(
        moveParamOverridesFromStored(
          await repos.settings.get(kDefaultMoveParamOverridesKey),
        ),
        {
          'balance': {'who': 'partners'},
        },
      );
    });

    testWidgets('ticking balance on form short waves saves its 4 beats', (
      tester,
    ) async {
      // Its beats follow its balance (#1975) though it seeds none: saving
      // `balance: true` alone would seed a balanced figure with 0 beats.
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'form_short_waves': {'axis': 'rightDiagonal'},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();
      final balanceSwitch = find.byWidgetPredicate(
        (w) =>
            w is Switch &&
            w.key == const ValueKey('move-default-form_short_waves-balance'),
      );

      await tester.tap(balanceSwitch);
      await tester.pumpAndSettle();
      expect(
        moveParamOverridesFromStored(
          await repos.settings.get(kDefaultMoveParamOverridesKey),
        ),
        {
          'form_short_waves': {
            'axis': 'rightDiagonal',
            'balance': true,
            'beats': 4,
          },
        },
      );
    });

    testWidgets('unticking balance on a Rory O\'More saves its 4 beats', (
      tester,
    ) async {
      // Its beats follow its balance (8 with, 4 without) though it seeds none.
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'rory_o_more': {'slide': 'left'},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (w) =>
              w is Switch &&
              w.key == const ValueKey('move-default-rory_o_more-balance'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        moveParamOverridesFromStored(
          await repos.settings.get(kDefaultMoveParamOverridesKey),
        ),
        {
          'rory_o_more': {'slide': 'left', 'balance': false, 'beats': 4},
        },
      );
    });

    testWidgets(
      'a double or two places saved before #2894 is shown nowhere and '
      'left as stored',
      (tester) async {
        // Settings no longer offers either (#2894): a value saved before is
        // ignored when a figure is typed or picked (figure_draft_test,
        // figure_list_editor_test), not migrated, so opening Settings
        // neither shows it nor rewrites it.
        final repos = openTestRepositories();
        final saved = encodeMoveParamOverrides({
          'figure_8': {'where': 'below', figure8DoubleParam: true},
          'rory_o_more': {'slide': 'left', roryTwoPlacesParam: 'role2s'},
        });
        await repos.settings.set(kDefaultMoveParamOverridesKey, saved);
        await _pumpDefaults(tester, repos);
        await tester.binding.setSurfaceSize(const Size(1200, 6400));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('move-default-figure_8-double')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('move-default-rory_o_more-twoPlaces')),
          findsNothing,
        );
        expect(
          find.byKey(
            const ValueKey('move-default-rory_o_more-twoPlaces-clear'),
          ),
          findsNothing,
        );
        // Positive control: both moves' cards are shown, with their other
        // saved default.
        expect(
          find.byKey(const ValueKey('move-default-figure_8-where')),
          findsWidgets,
        );
        expect(
          find.byKey(const ValueKey('move-default-rory_o_more-slide')),
          findsWidgets,
        );
        expect(await repos.settings.get(kDefaultMoveParamOverridesKey), saved);
      },
    );

    testWidgets("clearing a roll away's where saves no key", (tester) async {
      // `where` (taxonomy v41, #2736) is kept only while stated and not seeded
      // on entry: a saved `unspecified` would be written into every new roll
      // away, where an older peer rejects the key. Since #2894 this is the
      // only clearable field the unstated-value guard serves.
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'roll_away': {'halfSashay': false, 'where': 'across'},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();
      final clear = find.byKey(
        const ValueKey('move-default-roll_away-where-clear'),
      );
      await tester.ensureVisible(clear);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(
        moveParamOverridesFromStored(
          await repos.settings.get(kDefaultMoveParamOverridesKey),
        ),
        {
          'roll_away': {'halfSashay': false},
        },
      );
    });

    testWidgets('removing a move override persists and hides its card', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'circle': {'beats': 12},
        }),
      );
      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('move-default-remove-circle')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('move-default-card-circle')),
        findsNothing,
      );
      expect(
        moveParamOverridesFromStored(
          await repos.settings.get(kDefaultMoveParamOverridesKey),
        ),
        isEmpty,
      );
    });
  });

  group('Starting figures free-text entry (#419)', () {
    testWidgets('when on, the template editor Add opens a free-text field', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(kFreeTextEntryKey, true);
      // Start from an empty template so the Add button is unambiguous.
      await repos.settings.set(kDefaultDanceFiguresTemplateKey, '[]');

      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('figure-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('figure-add-figure')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('figure-free-text-field')),
        findsOneWidget,
      );

      // Typing a recognised line inserts a structured figure into the template.
      await tester.enterText(
        find.byKey(const ValueKey('figure-free-text-field')),
        'Neighbor swing',
      );
      await tester.tap(find.byKey(const ValueKey('figure-free-text-submit')));
      await tester.pumpAndSettle();

      final stored = danceFiguresTemplateFromStored(
        await repos.settings.get(kDefaultDanceFiguresTemplateKey),
      );
      expect(stored, hasLength(1));
      expect(stored.single.move, 'swing');
    });

    testWidgets('with no template saved, the editor shows the empty start a '
        'new dance gets (#1177)', (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(kFreeTextEntryKey, true);

      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('figure-0-summary')), findsNothing);
      // Showing the default is not choosing it: nothing is persisted.
      expect(
        await repos.settings.contains(kDefaultDanceFiguresTemplateKey),
        isFalse,
      );
    });

    testWidgets('Enter on a line in a template row replaces the row with the '
        'parsed figures (#1177)', (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(kFreeTextEntryKey, true);
      await repos.settings.set(
        kDefaultDanceFiguresTemplateKey,
        encodeFigures([
          Figure(move: 'stand_still', params: const {'beats': 8}),
        ]),
      );

      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('figure-0-move-input')),
        'circle left 3/4; turn alone',
      );
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      final stored = danceFiguresTemplateFromStored(
        await repos.settings.get(kDefaultDanceFiguresTemplateKey),
      );
      expect(stored.map((f) => f.move), ['circle', 'turn_alone']);
    });

    // October behaviour audit, AUTH-9: as in the dance editor, a retyped row
    // keeps what it had beside its move.
    testWidgets('a retyped template row keeps its note and progression mark', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(kFreeTextEntryKey, true);
      await repos.settings.set(
        kDefaultDanceFiguresTemplateKey,
        encodeFigures([
          Figure(
            move: 'stand_still',
            params: const {'beats': 8},
            note: 'to new neighbors',
            progression: true,
          ),
        ]),
      );

      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('figure-0-move-input')),
        'neighbors swing',
      );
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      final stored = danceFiguresTemplateFromStored(
        await repos.settings.get(kDefaultDanceFiguresTemplateKey),
      ).single;
      expect(stored.move, 'swing');
      expect(stored.note, 'to new neighbors');
      expect(stored.progression, isTrue);
    });

    testWidgets('a modifier-defaults row replaced at the cap keeps only the '
        'figures that fit (#1177)', (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(kFreeTextEntryKey, true);
      await repos.settings.set(
        kDefaultModifierFiguresKey,
        encodeModifierFigures([
          for (var i = 0; i < kMaxModifierFigures; i++)
            Figure(move: 'stand_still', params: const {'beats': 8}),
        ]),
      );

      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('modifier-default-0-summary')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('figure-0-move-input')),
        'circle left 3/4; turn alone',
      );
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      final stored = modifierFiguresFromStored(
        await repos.settings.get(kDefaultModifierFiguresKey),
      );
      expect(stored, hasLength(kMaxModifierFigures));
      expect(stored.first.move, 'circle');
      expect(stored.skip(1).every((f) => f.move == 'stand_still'), isTrue);
    });

    testWidgets('a line with no stated count persists its derived beats in the '
        'template (#1820)', (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(kFreeTextEntryKey, true);
      await repos.settings.set(kDefaultDanceFiguresTemplateKey, '[]');

      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('figure-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('figure-add-figure')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('figure-free-text-field')),
        'neighbor balance & swing',
      );
      await tester.tap(find.byKey(const ValueKey('figure-free-text-submit')));
      await tester.pumpAndSettle();

      final stored = danceFiguresTemplateFromStored(
        await repos.settings.get(kDefaultDanceFiguresTemplateKey),
      );
      expect(stored.single.beats, 16);
    });

    testWidgets('Meanwhile side defaults persist the derived beats of a line '
        'with no stated count (#1820)', (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(kFreeTextEntryKey, true);
      await repos.settings.set(kDefaultMeanwhileSideFiguresKey, '[]');

      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('meanwhile-side-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('meanwhile-side-free-text-field')),
        'neighbor balance & swing',
      );
      await tester.tap(
        find.byKey(const ValueKey('meanwhile-side-free-text-submit')),
      );
      await tester.pumpAndSettle();

      expect(
        meanwhileSideFiguresFromStored(
          await repos.settings.get(kDefaultMeanwhileSideFiguresKey),
        ).single.beats,
        16,
      );
    });

    testWidgets('Modifier defaults persist the derived beats of a line with no '
        'stated count (#1820)', (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(kFreeTextEntryKey, true);
      await repos.settings.set(kDefaultModifierFiguresKey, '[]');

      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('modifier-default-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('modifier-default-free-text-field')),
        'neighbor balance & swing',
      );
      await tester.tap(
        find.byKey(const ValueKey('modifier-default-free-text-submit')),
      );
      await tester.pumpAndSettle();

      expect(
        modifierFiguresFromStored(
          await repos.settings.get(kDefaultModifierFiguresKey),
        ).single.beats,
        16,
      );
    });

    testWidgets('Modifier defaults honor free-text entry and persist figures', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(kFreeTextEntryKey, true);
      await repos.settings.set(kDefaultModifierFiguresKey, '[]');

      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('modifier-default-add')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('modifier-default-free-text-field')),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('modifier-default-free-text-field')),
        'Neighbor swing',
      );
      await tester.tap(
        find.byKey(const ValueKey('modifier-default-free-text-submit')),
      );
      await tester.pumpAndSettle();

      expect(
        modifierFiguresFromStored(
          await repos.settings.get(kDefaultModifierFiguresKey),
        ),
        hasLength(1),
      );
    });

    testWidgets(
      'Modifier defaults preserve an empty template when its core is blank',
      (tester) async {
        final repos = openTestRepositories();
        await repos.settings.set(kDefaultModifierFiguresKey, '[]');

        await _pumpDefaults(tester, repos);
        await tester.binding.setSurfaceSize(const Size(1200, 6400));
        await tester.pumpAndSettle();
        await _scrollTo(tester, const ValueKey('modifier-default-add'));

        await tester.tap(find.byKey(const ValueKey('modifier-default-add')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('modifier-default-add')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('figure-1-move-input')),
          'roll away',
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        expect(await repos.settings.get(kDefaultModifierFiguresKey), '[]');
      },
    );
  });

  testWidgets(
    'Dance-authoring defaults render in the documented order (#942)',
    (tester) async {
      // Regression guard for #942: two feature PRs (#705, #567) each inserted
      // a new tile near the top of this subsection instead of at its
      // documented position. This asserts the rendered vertical order of the
      // Dance-authoring defaults tiles, the order docs/user/settings.md
      // ("Dance-authoring defaults") documents, not just one adjacency.
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);
      // Tall enough for every tile plus the two embedded editors to lay out
      // without needing mid-test scrolling (precedent: the Move-defaults
      // group already uses 1200x4500 at line 747).
      await tester.binding.setSurfaceSize(const Size(1200, 5000));
      await tester.pumpAndSettle();

      const orderedKeys = [
        ValueKey('defaults-dance-form'),
        ValueKey('defaults-dance-formation'),
        ValueKey('defaults-dance-progression'),
        ValueKey('defaults-dance-phrase'),
        ValueKey('figure-add'), // Starting figures editor
        ValueKey('move-defaults-add'), // Move defaults editor
        ValueKey('defaults-aggressive-beats-update'),
      ];

      final tops = [
        for (final key in orderedKeys) tester.getTopLeft(find.byKey(key)).dy,
      ];
      for (var i = 1; i < tops.length; i++) {
        expect(
          tops[i],
          greaterThan(tops[i - 1]),
          reason:
              '${orderedKeys[i].value} should render below '
              '${orderedKeys[i - 1].value}',
        );
      }
    },
  );

  group('Aggressive beats update toggle (#689)', () {
    const toggleKey = ValueKey('defaults-aggressive-beats-update');

    testWidgets('renders in the Dance-authoring section, off by default', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);
      await _scrollTo(tester, toggleKey);

      expect(
        tester.widget<SwitchListTile>(find.byKey(toggleKey)).value,
        isFalse,
      );
    });

    testWidgets('toggling it on persists the preference', (tester) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos);
      await _scrollTo(tester, toggleKey);

      await tester.tap(find.byKey(toggleKey));
      await tester.pumpAndSettle();

      expect(
        tester.widget<SwitchListTile>(find.byKey(toggleKey)).value,
        isTrue,
      );
      expect(await repos.settings.get(kAggressiveBeatsUpdateKey), isTrue);
    });

    testWidgets('a saved preference reflects on reload', (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(kAggressiveBeatsUpdateKey, true);

      await _pumpDefaults(tester, repos);
      await _scrollTo(tester, toggleKey);

      expect(
        tester.widget<SwitchListTile>(find.byKey(toggleKey)).value,
        isTrue,
      );
    });

    testWidgets(
      'a corrupt (non-bool) stored value falls back to off, never crashes',
      (tester) async {
        final repos = openTestRepositories();
        // Simulate a corrupted/foreign-typed stored value (OWASP: never trust
        // stored input without validation).
        await repos.settings.set(kAggressiveBeatsUpdateKey, 'not-a-bool');

        await _pumpDefaults(tester, repos);
        await _scrollTo(tester, toggleKey);

        expect(
          tester.widget<SwitchListTile>(find.byKey(toggleKey)).value,
          isFalse,
        );
      },
    );
  });

  group('Collection card fields, shared dance fields and filters live in '
      'Collection, after Saved searches', () {
    testWidgets('in that order, below the saved searches', (tester) async {
      final repos = openTestRepositories();
      await _pumpCollection(tester, repos);

      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Saved searches'), lessThan(top('Collection card fields')));
      expect(
        top('Collection card fields'),
        lessThan(top('Shared dance fields')),
      );
      expect(top('Shared dance fields'), lessThan(top('Collection filters')));
    });

    testWidgets('Defaults no longer offers any of them', (tester) async {
      final repos = openTestRepositories();
      await _pumpDefaults(tester, repos, expandGroups: false);

      for (final text in [
        'Collection card fields',
        'Shared dance fields',
        'Collection filters',
      ]) {
        expect(find.text(text), findsNothing, reason: text);
      }
      expect(
        find.byKey(const ValueKey('collection-tile-field-authors')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('collection-share-field-hook')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('collection-facet-status')),
        findsNothing,
      );
      // The Defaults pane itself is still there.
      expect(find.text('Program defaults'), findsOneWidget);
    });
  });

  group('Collection filters visibility (#1419)', () {
    Key box(String id) => ValueKey('collection-facet-$id');
    bool ticked(WidgetTester tester, Key key) =>
        tester.widget<CheckboxListTile>(find.byKey(key)).value ?? false;

    testWidgets('offers one checkbox per built-in filter, all ticked', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpCollection(tester, repos);

      for (final id in CollectionFacetIds.builtIns) {
        await _scrollTo(tester, box(id));
        expect(ticked(tester, box(id)), isTrue, reason: id);
      }
    });

    testWidgets('unticking hides the filter live and persists the hidden id', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final hidden = ValueNotifier<Set<String>>(const {});
      addTearDown(hidden.dispose);
      await _pumpCollection(tester, repos, hiddenFacets: hidden);

      await _scrollTo(tester, box(CollectionFacetIds.status));
      await tester.tap(find.byKey(box(CollectionFacetIds.status)));
      await tester.pumpAndSettle();

      expect(hidden.value, {CollectionFacetIds.status});
      expect(ticked(tester, box(CollectionFacetIds.status)), isFalse);
      expect(await repos.settings.get(kCollectionHiddenFacetsKey), [
        CollectionFacetIds.status,
      ]);

      // Ticking it again shows it and stores an empty list, not a stale id.
      await tester.tap(find.byKey(box(CollectionFacetIds.status)));
      await tester.pumpAndSettle();
      expect(hidden.value, isEmpty);
      expect(await repos.settings.get(kCollectionHiddenFacetsKey), isEmpty);
    });

    testWidgets('two taps before a rebuild both take effect', (tester) async {
      final repos = openTestRepositories();
      final hidden = ValueNotifier<Set<String>>(const {});
      addTearDown(hidden.dispose);
      await _pumpCollection(tester, repos, hiddenFacets: hidden);
      await _scrollTo(tester, box(CollectionFacetIds.tags));
      await _scrollTo(tester, box(CollectionFacetIds.status));

      // No pump between the taps: the second must build on the notifier's
      // current value, not on the build-time snapshot the first also saw.
      await tester.tap(find.byKey(box(CollectionFacetIds.status)));
      await tester.tap(find.byKey(box(CollectionFacetIds.tags)));
      await tester.pumpAndSettle();

      expect(hidden.value, {
        CollectionFacetIds.status,
        CollectionFacetIds.tags,
      });
      expect(await repos.settings.get(kCollectionHiddenFacetsKey), [
        CollectionFacetIds.status,
        CollectionFacetIds.tags,
      ]);
    });

    testWidgets('a filter hidden before the screen opens shows unticked', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final hidden = ValueNotifier<Set<String>>({CollectionFacetIds.author});
      addTearDown(hidden.dispose);
      await _pumpCollection(tester, repos, hiddenFacets: hidden);

      await _scrollTo(tester, box(CollectionFacetIds.author));
      expect(ticked(tester, box(CollectionFacetIds.author)), isFalse);
      await _scrollTo(tester, box(CollectionFacetIds.tags));
      expect(ticked(tester, box(CollectionFacetIds.tags)), isTrue);
    });

    testWidgets('each searchable custom field gets its own checkbox, by id', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f1',
          key: 'region_a',
          label: 'Region',
          type: CustomFieldType.choice,
          choices: const ['north'],
        ),
      );
      // Same label: the checkboxes must still be told apart by id.
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f2',
          key: 'region_b',
          label: 'Region',
          type: CustomFieldType.text,
        ),
      );
      // Not searchable, so the Filters panel has no section for it either.
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f3',
          key: 'private_note',
          label: 'Private note',
          type: CustomFieldType.text,
          searchable: false,
        ),
      );
      final hidden = ValueNotifier<Set<String>>(const {});
      addTearDown(hidden.dispose);
      await _pumpCollection(tester, repos, hiddenFacets: hidden);

      await _scrollTo(tester, box('cf-f1'));
      expect(find.byKey(box('cf-f2')), findsOneWidget);
      expect(find.byKey(box('cf-f3')), findsNothing);

      await tester.tap(find.byKey(box('cf-f2')));
      await tester.pumpAndSettle();

      // Only the second "Region" is hidden, under its type-agnostic id.
      expect(hidden.value, {customFieldFacetId('f2')});
      expect(ticked(tester, box('cf-f1')), isTrue);
      expect(ticked(tester, box('cf-f2')), isFalse);
      expect(await repos.settings.get(kCollectionHiddenFacetsKey), ['cf:f2']);
    });
  });

  group('late settings reads never clobber a user edit', () {
    // Each case: the key whose read is held open, the stored value it will
    // eventually resolve with, the user's edit made while it is held, and the
    // expectation that the edit survived the late read.
    final cases =
        <
          ({
            String name,
            String key,
            Object stored,
            Future<void> Function(WidgetTester) edit,
            void Function(WidgetTester) expectEdited,
          })
        >[
          (
            name: 'default collection sort',
            key: kDefaultCollectionSortKey,
            stored: CollectionSort.lastCalled.name,
            edit: (tester) async {
              await tester.tap(
                find.byKey(const ValueKey('defaults-collection-sort')),
              );
              await tester.pumpAndSettle();
              await tester.tap(dropdownEntry('Author'));
              await tester.pumpAndSettle();
            },
            expectEdited: (tester) => expect(
              tester
                  .widget<AppDropdownField<SortDefaultSetting<CollectionSort>>>(
                    find.byKey(const ValueKey('defaults-collection-sort')),
                  )
                  .initialValue,
              const SortDefaultSetting.concrete(CollectionSort.author),
            ),
          ),
          (
            name: 'default program sort',
            key: kDefaultProgramSortKey,
            stored: ProgramSort.recentlyUpdated.name,
            edit: (tester) async {
              await tester.tap(
                find.byKey(const ValueKey('defaults-program-sort')),
              );
              await tester.pumpAndSettle();
              await tester.tap(find.text('Event date').last);
              await tester.pumpAndSettle();
            },
            expectEdited: (tester) => expect(
              tester
                  .widget<AppDropdownField<SortDefaultSetting<ProgramSort>>>(
                    find.byKey(const ValueKey('defaults-program-sort')),
                  )
                  .initialValue,
              const SortDefaultSetting.concrete(ProgramSort.eventDate),
            ),
          ),
          (
            name: 'default caller',
            key: kDefaultProgramCallerKey,
            stored: 'Stored caller',
            edit: (tester) async {
              await tester.enterText(
                find.byKey(const ValueKey('defaults-program-caller')),
                'Typed caller',
              );
              await tester.pumpAndSettle();
            },
            expectEdited: (tester) => expect(
              tester
                  .widget<TextField>(
                    find.byKey(const ValueKey('defaults-program-caller')),
                  )
                  .controller
                  ?.text,
              'Typed caller',
            ),
          ),
          (
            name: 'default band',
            key: kDefaultProgramBandKey,
            stored: 'Stored band',
            edit: (tester) async {
              await tester.enterText(
                find.byKey(const ValueKey('defaults-program-band')),
                'Typed band',
              );
              await tester.pumpAndSettle();
            },
            expectEdited: (tester) => expect(
              tester
                  .widget<TextField>(
                    find.byKey(const ValueKey('defaults-program-band')),
                  )
                  .controller
                  ?.text,
              'Typed band',
            ),
          ),
          (
            name: 'default dance form',
            key: kDefaultDanceFormKey,
            stored: DanceForm.ecd.name,
            edit: (tester) async {
              await _scrollTo(tester, const ValueKey('defaults-dance-form'));
              await tester.tap(
                find.byKey(const ValueKey('defaults-dance-form')),
              );
              await tester.pumpAndSettle();
              await tester.tap(find.text('Square').last);
              await tester.pumpAndSettle();
            },
            expectEdited: (tester) => expect(
              tester
                  .widget<AppDropdownField<String>>(
                    find.byKey(const ValueKey('defaults-dance-form')),
                  )
                  .initialValue,
              DanceForm.square.name,
            ),
          ),
          (
            name: 'default formation shape',
            key: kDefaultDanceFormationShapeKey,
            stored: FormationShape.longways.name,
            edit: (tester) async {
              await _scrollTo(
                tester,
                const ValueKey('defaults-dance-formation'),
              );
              await tester.tap(
                find.byKey(const ValueKey('defaults-dance-formation')),
              );
              await tester.pumpAndSettle();
              await tester.tap(find.text('Becket (CW)').last);
              await tester.pumpAndSettle();
            },
            expectEdited: (tester) => expect(
              tester
                  .widget<AppDropdownField<FormationShape>>(
                    find.byKey(const ValueKey('defaults-dance-formation')),
                  )
                  .initialValue,
              FormationShape.becketCw,
            ),
          ),
          (
            name: 'default progression',
            key: kDefaultDanceProgressionKey,
            stored: Progression.none.name,
            edit: (tester) async {
              await _scrollTo(
                tester,
                const ValueKey('defaults-dance-progression'),
              );
              await tester.tap(
                find.byKey(const ValueKey('defaults-dance-progression')),
              );
              await tester.pumpAndSettle();
              await tester.tap(find.text('Double').last);
              await tester.pumpAndSettle();
            },
            expectEdited: (tester) => expect(
              tester
                  .widget<AppDropdownField<Progression>>(
                    find.byKey(const ValueKey('defaults-dance-progression')),
                  )
                  .initialValue,
              Progression.double,
            ),
          ),
          (
            name: 'default phrase structure',
            key: kDefaultDancePhraseStructureKey,
            stored: '8*8*1',
            edit: (tester) async {
              await _scrollTo(tester, const ValueKey('defaults-dance-phrase'));
              await tester.enterText(
                find.byKey(const ValueKey('defaults-dance-phrase')),
                '6*8*2',
              );
              await tester.pumpAndSettle();
            },
            expectEdited: (tester) => expect(
              tester
                  .widget<TextField>(
                    find.byKey(const ValueKey('defaults-dance-phrase')),
                  )
                  .controller
                  ?.text,
              '6*8*2',
            ),
          ),
          (
            name: 'starting-figures template',
            key: kDefaultDanceFiguresTemplateKey,
            stored: encodeFigures([
              Figure(move: 'stand_still', params: const {'beats': 16}),
            ]),
            edit: (tester) async {
              await tester.tap(find.byKey(const ValueKey('figure-0-menu')));
              await tester.pumpAndSettle();
              await tester.tap(find.byKey(const ValueKey('figure-0-delete')));
              await tester.pumpAndSettle();
            },
            // Eight seeded figures minus the deleted one; the late read would
            // have replaced them with the single stored figure.
            expectEdited: (tester) {
              expect(
                find.byKey(const ValueKey('figure-6-summary')),
                findsOneWidget,
              );
              expect(
                find.byKey(const ValueKey('figure-7-summary')),
                findsNothing,
              );
            },
          ),
          (
            name: 'meanwhile side figures',
            key: kDefaultMeanwhileSideFiguresKey,
            stored: '[]',
            edit: (tester) async {
              await tester.tap(
                find.byKey(const ValueKey('meanwhile-side-add')),
              );
              await tester.pumpAndSettle();
            },
            // Two seeded sides plus the added one; the late read would have
            // replaced them with the stored empty list.
            expectEdited: (tester) => expect(
              find.byKey(const ValueKey('meanwhile-side-2-summary')),
              findsOneWidget,
            ),
          ),
          (
            name: 'modifier figures',
            key: kDefaultModifierFiguresKey,
            stored: '[]',
            edit: (tester) async {
              await _scrollTo(tester, const ValueKey('modifier-default-add'));
              await tester.tap(
                find.byKey(const ValueKey('modifier-default-add')),
              );
              await tester.pumpAndSettle();
            },
            expectEdited: (tester) => expect(
              find.byKey(const ValueKey('modifier-default-2-summary')),
              findsOneWidget,
            ),
          ),
          (
            name: 'move param overrides',
            key: kDefaultMoveParamOverridesKey,
            stored: encodeMoveParamOverrides({
              'swing': {'beats': 4},
            }),
            edit: (tester) async {
              await tester.tap(find.byKey(const ValueKey('move-defaults-add')));
              await tester.pumpAndSettle();
              await tester.enterText(
                find.byKey(const ValueKey('move-defaults-add-picker-input')),
                'circle',
              );
              await tester.pumpAndSettle();
              await tester.tap(
                find.byKey(
                  const ValueKey('move-defaults-add-picker-option-circle'),
                ),
              );
              await tester.pumpAndSettle();
              await tester.enterText(
                find.byKey(const ValueKey('move-default-circle-beats')),
                '12',
              );
              await tester.pumpAndSettle();
            },
            // The stored override map names `swing`; the late read must not
            // surface it over the user's own `circle` edit.
            expectEdited: (tester) {
              expect(
                find.byKey(const ValueKey('move-default-card-circle')),
                findsOneWidget,
              );
              expect(
                find.byKey(const ValueKey('move-default-card-swing')),
                findsNothing,
              );
            },
          ),
        ];

    for (final c in cases) {
      testWidgets('${c.name}: an edit made before the read resolves wins', (
        tester,
      ) async {
        final db = openWidgetTestDatabase();
        final settings = _GatedSettings(db);
        final repos = CompendiumRepositories(
          db,
          contraTaxonomy,
          settings: settings,
        );
        await settings.set(c.key, c.stored);
        final gate = settings.hold(c.key);
        // A resolved gate must never leave the read hanging past the test.
        addTearDown(() {
          if (!gate.isCompleted) gate.complete();
        });

        await _pumpDefaults(tester, repos);
        await tester.binding.setSurfaceSize(const Size(1200, 6400));
        await tester.pumpAndSettle();

        await c.edit(tester);
        gate.complete();
        await tester.pumpAndSettle();

        c.expectEdited(tester);
      });
    }
  });

  testWidgets(
    'every failed settings read falls back to the historical default',
    (tester) async {
      final db = openWidgetTestDatabase();
      final repos = CompendiumRepositories(
        db,
        contraTaxonomy,
        settings: _ThrowingReadSettings(
          db,
          throwFor: {
            kDefaultCollectionSortKey,
            kDefaultProgramSortKey,
            kDefaultProgramCallerKey,
            kDefaultProgramBandKey,
            kDefaultDanceFormKey,
            kDefaultDanceFormationShapeKey,
            kDefaultDanceProgressionKey,
            kDefaultDancePhraseStructureKey,
            kDefaultDanceFiguresTemplateKey,
            kDefaultMeanwhileSideFiguresKey,
            kDefaultModifierFiguresKey,
            kDefaultMoveParamOverridesKey,
            kFreeTextEntryKey,
            kDefaultStartingProgramKey,
          },
        ),
      );

      await _pumpDefaults(tester, repos);
      await tester.binding.setSurfaceSize(const Size(1200, 6400));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<AppDropdownField<SortDefaultSetting<CollectionSort>>>(
              find.byKey(const ValueKey('defaults-collection-sort')),
            )
            .initialValue,
        const SortDefaultSetting.concrete(CollectionSort.title),
      );
      expect(
        tester
            .widget<AppDropdownField<SortDefaultSetting<ProgramSort>>>(
              find.byKey(const ValueKey('defaults-program-sort')),
            )
            .initialValue,
        const SortDefaultSetting.concrete(ProgramSort.title),
      );
      await _scrollTo(tester, const ValueKey('defaults-dance-form'));
      expect(
        tester
            .widget<AppDropdownField<String>>(
              find.byKey(const ValueKey('defaults-dance-form')),
            )
            .initialValue,
        DanceForm.contra.name,
      );
      expect(
        tester
            .widget<AppDropdownField<FormationShape>>(
              find.byKey(const ValueKey('defaults-dance-formation')),
            )
            .initialValue,
        FormationShape.dupleImproper,
      );
      expect(
        tester
            .widget<AppDropdownField<Progression>>(
              find.byKey(const ValueKey('defaults-dance-progression')),
            )
            .initialValue,
        Progression.single,
      );
      // The pre-seeded templates survive a failed read.
      expect(find.byKey(const ValueKey('figure-7-summary')), findsOneWidget);
      expect(find.byKey(const ValueKey('figure-8-summary')), findsNothing);
      expect(
        find.byKey(const ValueKey('meanwhile-side-1-summary')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('meanwhile-side-2-summary')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('modifier-default-1-summary')),
        findsOneWidget,
      );
    },
  );
}
