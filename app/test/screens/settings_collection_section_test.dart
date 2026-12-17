// Settings ▸ Collection ▸ Saved searches (#2325): every saved search, those
// this version cannot read last under Needs attention, each renamed or
// deleted with Undo, against a real in-memory database.
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/collection_facets_scope.dart';
import 'package:compendium_app/src/data/collection_tile_fields_scope.dart';
import 'package:compendium_app/src/data/dance_share_fields_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/diagnostics/crash_reporter.dart';
import 'package:compendium_app/src/diagnostics/error_log.dart';
import 'package:compendium_app/src/screens/settings/collection_section.dart';

import '../support/fail_once_interceptor.dart';
import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

final _day = DateTime.utc(2026, 11, 23);

Future<SavedSearch> _seed(
  CompendiumRepositories repos,
  String name,
  String text,
) => repos.savedSearches.create(
  name: name,
  spec: SavedSearchSpec.fromPanelState(
    CollectionPanelState(text: text),
    today: _day,
  ).value!,
);

Future<void> _pump(
  WidgetTester tester,
  CompendiumRepositories repos, {
  ValueNotifier<bool>? isActive,
}) async {
  // Tall enough for the whole pane to build: the list builds its rows lazily.
  await tester.binding.setSurfaceSize(const Size(800, 6400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  // The app root provides these three scopes; the card fields, shared dance
  // fields and filters sit in this pane and read them.
  final tileFields = ValueNotifier<Set<CollectionTileField>>(
    CollectionTileField.all,
  );
  final shareFields = ValueNotifier<Set<DanceShareField>>(
    DanceShareField.allExceptTunes,
  );
  final hiddenFacets = ValueNotifier<Set<String>>(const {});
  addTearDown(tileFields.dispose);
  addTearDown(shareFields.dispose);
  addTearDown(hiddenFacets.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: CollectionTileFieldsScope(
          notifier: tileFields,
          child: DanceShareFieldsScope(
            notifier: shareFields,
            child: CollectionFacetsScope(notifier: hiddenFacets, child: child!),
          ),
        ),
      ),
      // [isActive] is the real signal: the app shell tells SettingsScreen
      // whether Settings is the destination showing, and it passes it on.
      home: ValueListenableBuilder<bool>(
        valueListenable: isActive ?? ValueNotifier(true),
        builder: (context, active, _) =>
            Scaffold(body: CollectionSection(isActive: active)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

/// Records the source of each caught error the pane logs.
class _RecordingSink implements CrashLogSink {
  final sources = <String>[];

  @override
  void record(Object error, StackTrace? stack, {required String source}) {
    sources.add(source);
  }
}

void main() {
  testWidgets('Dances comes first, then every saved search by name, and one '
      'that cannot be read last, under Needs attention', (tester) async {
    final repos = openTestRepositories();
    final b = await _seed(repos, 'Becket', 'becket');
    final a = await _seed(repos, 'Alpha', 'alpha');
    await repos.settings.set('${savedSearchKeyPrefix}future', const {
      'v': 99,
      'name': 'Newer',
    });
    await _pump(tester, repos);

    double top(Finder f) => tester.getTopLeft(f).dy;
    final dances = find.text('Dances');
    final rowA = find.byKey(ValueKey('settings-saved-search-${a.id}'));
    final rowB = find.byKey(ValueKey('settings-saved-search-${b.id}'));
    final attention = find.text('Needs attention');
    final future = find.byKey(
      const ValueKey('settings-saved-search-unreadable-future'),
    );
    expect(
      find.byKey(const ValueKey('collection-sort-ignore-articles')),
      findsOne,
    );
    expect(top(dances), lessThan(top(find.text('Saved searches'))));
    expect(top(rowA), lessThan(top(rowB)));
    expect(top(rowB), lessThan(top(attention)));
    expect(top(attention), lessThan(top(future)));
    expect(find.text('Newer'), findsNothing);
  });

  testWidgets('the card fields, shared dance fields and filters come after '
      'the saved searches, Needs attention included', (tester) async {
    final repos = openTestRepositories();
    await _seed(repos, 'Alpha', 'alpha');
    await repos.settings.set('${savedSearchKeyPrefix}future', const {
      'v': 99,
      'name': 'Newer',
    });
    await _pump(tester, repos);

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    final attention = top('Needs attention');
    expect(attention, lessThan(top('Collection card fields')));
    expect(top('Collection card fields'), lessThan(top('Shared dance fields')));
    expect(top('Shared dance fields'), lessThan(top('Collection filters')));
    expect(top('Saved searches'), lessThan(top('Collection card fields')));
  });

  testWidgets('a custom field added while Settings is away is offered when '
      'it is shown again', (tester) async {
    final repos = openTestRepositories();
    final isActive = ValueNotifier(true);
    addTearDown(isActive.dispose);
    await _pump(tester, repos, isActive: isActive);
    const key = ValueKey('collection-facet-cf-late');
    expect(find.byKey(key), findsNothing);

    isActive.value = false;
    await tester.pumpAndSettle();
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'late',
        key: 'late_field',
        label: 'Late field',
        type: CustomFieldType.text,
        searchable: true,
      ),
    );
    isActive.value = true;
    await tester.pumpAndSettle();

    expect(find.byKey(key), findsOneWidget);
  });

  testWidgets('a custom field list that fails to read again is logged, and '
      'the fields already offered stay', (tester) async {
    final sink = _RecordingSink();
    installCaughtErrorLog(sink);
    addTearDown(resetCaughtErrorLogForTesting);
    final failing = FailOnceInterceptor('custom_field_defs');
    final db = openWidgetTestDatabase(
      executor: NativeDatabase.memory().interceptWith(failing),
      closeOnTearDown: false,
    );
    addTearDown(db.close);
    final repos = CompendiumRepositories(db, contraTaxonomy);
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'kept',
        key: 'kept_field',
        label: 'Kept field',
        type: CustomFieldType.text,
        searchable: true,
      ),
    );
    final isActive = ValueNotifier(true);
    addTearDown(isActive.dispose);
    await _pump(tester, repos, isActive: isActive);
    const key = ValueKey('collection-facet-cf-kept');
    expect(find.byKey(key), findsOneWidget);

    // Armed only now, so the first read succeeds and the re-read is the one
    // that fails.
    failing.arm();
    isActive.value = false;
    await tester.pumpAndSettle();
    isActive.value = true;
    await tester.pumpAndSettle();

    expect(failing.fired, isTrue);
    expect(sink.sources, ['collection_section._readFilterFields']);
    expect(
      find.byKey(key),
      findsOneWidget,
      reason: 'a failed read keeps the list it had',
    );
  });

  testWidgets('says so when there are none', (tester) async {
    await _pump(tester, openTestRepositories());

    expect(
      find.byKey(const ValueKey('settings-saved-searches-none')),
      findsOneWidget,
    );
  });

  testWidgets('a list that could not be read says so, with Try again, and '
      'never that there are none', (tester) async {
    final failing = FailOnceInterceptor('settings');
    final db = openWidgetTestDatabase(
      executor: NativeDatabase.memory().interceptWith(failing),
      closeOnTearDown: false,
    );
    addTearDown(db.close);
    final repos = CompendiumRepositories(db, contraTaxonomy);
    final saved = await _seed(repos, 'Alpha', 'alpha');
    failing.arm();

    await _pump(tester, repos);

    expect(failing.fired, isTrue);
    expect(
      find.byKey(const ValueKey('settings-saved-searches-none')),
      findsNothing,
      reason: 'there is one; reading the list is what failed',
    );
    expect(
      find.byKey(const ValueKey('settings-saved-searches-error')),
      findsOneWidget,
    );
    await _tap(tester, 'load-error-retry');
    expect(
      find.byKey(const ValueKey('settings-saved-searches-error')),
      findsNothing,
    );
    expect(
      find.byKey(ValueKey('settings-saved-search-${saved.id}')),
      findsOneWidget,
    );
  });

  testWidgets('Rename changes the name and keeps what is saved', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final pet = await _seed(repos, 'Pet', 'petronella');
    await _pump(tester, repos);

    await _tap(tester, 'settings-saved-search-rename-${pet.id}');
    await tester.enterText(
      find.byKey(const ValueKey('saved-search-name-field')),
      'Petronella only',
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'saved-search-name-save');

    final stored = await repos.savedSearches.get(pet.id);
    expect(stored!.name, 'Petronella only');
    expect(stored.spec.toJson(), pet.spec.toJson());
    expect(find.text('Petronella only'), findsOneWidget);
  });

  testWidgets('Delete removes it, and Undo brings back the same bytes', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final pet = await _seed(repos, 'Pet', 'petronella');
    final before = await repos.settings.get(pet.settingsKey);
    await _pump(tester, repos);

    await _tap(tester, 'settings-saved-search-delete-${pet.id}');

    expect(await repos.settings.get(pet.settingsKey), isNull);
    expect(
      find.byKey(ValueKey('settings-saved-search-${pet.id}')),
      findsNothing,
    );
    await _tap(tester, 'saved-search-undo');
    expect(await repos.settings.get(pet.settingsKey), before);
    expect(
      find.byKey(ValueKey('settings-saved-search-${pet.id}')),
      findsOneWidget,
    );
  });

  testWidgets('a saved search something uses is not deleted, and the '
      'message names each use', (tester) async {
    final repos = openTestRepositories();
    repos.savedSearches.usage.register(
      'test',
      (id) async => const [
        SavedSearchUse(kind: 'slotRule', label: 'Contra night, slot 3'),
      ],
    );
    final pet = await _seed(repos, 'Pet', 'petronella');
    await _pump(tester, repos);

    await _tap(tester, 'settings-saved-search-delete-${pet.id}');

    expect(find.byKey(const ValueKey('saved-search-in-use')), findsOneWidget);
    expect(find.text('Contra night, slot 3'), findsOneWidget);
    expect(await repos.savedSearches.get(pet.id), isNotNull);
  });

  testWidgets('one that cannot be read is explained, can be deleted, and '
      'Undo brings back its exact value', (tester) async {
    final repos = openTestRepositories();
    const key = '${savedSearchKeyPrefix}future';
    const value = {'v': 99, 'name': 'Newer', 'text': 'Petronella'};
    await repos.settings.set(key, value);
    await _pump(tester, repos);

    await _tap(tester, 'settings-saved-search-unreadable-future');
    expect(find.byKey(const ValueKey('saved-search-unreadable')), findsOne);
    await _tap(tester, 'saved-search-unreadable-delete');

    expect(await repos.settings.get(key), isNull);
    expect(
      find.byKey(const ValueKey('settings-saved-search-unreadable-future')),
      findsNothing,
    );
    await _tap(tester, 'saved-search-undo');
    expect(await repos.settings.get(key), value);
    expect(
      find.byKey(const ValueKey('settings-saved-search-unreadable-future')),
      findsOneWidget,
    );
  });

  testWidgets('shown again, it lists what was saved, renamed or deleted '
      'elsewhere meanwhile', (tester) async {
    final repos = openTestRepositories();
    final pet = await _seed(repos, 'Pet', 'petronella');
    final isActive = ValueNotifier(true);
    addTearDown(isActive.dispose);
    await _pump(tester, repos, isActive: isActive);

    isActive.value = false;
    await tester.pumpAndSettle();
    final becket = await _seed(repos, 'Becket', 'becket');
    await repos.savedSearches.save(
      SavedSearch(id: pet.id, name: 'Petronella only', spec: pet.spec),
    );
    isActive.value = true;
    await tester.pumpAndSettle();

    expect(find.text('Becket'), findsOneWidget);
    expect(find.text('Petronella only'), findsOneWidget);

    isActive.value = false;
    await tester.pumpAndSettle();
    await repos.savedSearches.delete(becket.id);
    isActive.value = true;
    await tester.pumpAndSettle();
    expect(find.text('Becket'), findsNothing);
  });

  testWidgets('Rename keeps what is stored now, not what was listed', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final pet = await _seed(repos, 'Pet', 'petronella');
    await _pump(tester, repos);
    // Updated by sync from another device after the list was read.
    final newer = SavedSearchSpec.fromPanelState(
      CollectionPanelState(text: 'chorus'),
      today: _day,
    ).value!;
    await repos.savedSearches.save(
      SavedSearch(id: pet.id, name: 'Pet', spec: newer),
    );

    await _tap(tester, 'settings-saved-search-rename-${pet.id}');
    await tester.enterText(
      find.byKey(const ValueKey('saved-search-name-field')),
      'Chorus',
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'saved-search-name-save');

    final stored = await repos.savedSearches.get(pet.id);
    expect(stored!.name, 'Chorus');
    expect(stored.spec.toJson(), newer.toJson());
  });

  testWidgets('Rename of one deleted elsewhere is refused and not brought '
      'back', (tester) async {
    final repos = openTestRepositories();
    final pet = await _seed(repos, 'Pet', 'petronella');
    await _pump(tester, repos);
    await repos.savedSearches.delete(pet.id);

    await _tap(tester, 'settings-saved-search-rename-${pet.id}');

    expect(find.byKey(const ValueKey('saved-search-name-field')), findsNothing);
    expect(await repos.settings.get(pet.settingsKey), isNull);
    expect(
      find.byKey(ValueKey('settings-saved-search-${pet.id}')),
      findsNothing,
    );
  });
}
