import 'dart:async';
import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:compendium_app/src/data/callersbox_online.dart';
import 'package:compendium_app/src/data/contradb_online.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/online_search.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/default_program_caller_scope.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/collection_facets_scope.dart';
import 'package:compendium_app/src/data/collection_filter_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/seed_service.dart';
import 'package:compendium_app/src/data/require_event_date_for_history_scope.dart';
import 'package:compendium_app/src/data/sort_ignore_articles_scope.dart';
import 'package:compendium_app/src/data/show_custom_figures_scope.dart';
import 'package:compendium_app/src/data/show_glossary_scope.dart';
import 'package:compendium_app/src/data/user_figures_scope.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/screens/dance_list_screen.dart';
import 'package:compendium_app/src/screens/published_collection_catalog_screen.dart';
import 'package:compendium_app/src/widgets/brand_mark.dart';
import 'package:compendium_app/src/widgets/collection_search_controls.dart';
import 'package:compendium_app/src/widgets/dance_form_avatar.dart';
import 'package:compendium_app/src/widgets/dance_list_tile.dart';
import 'package:compendium_app/src/widgets/skeleton.dart';

import 'support/finders.dart';
import 'support/dropdown.dart';
import 'support/dance_detail_actions.dart';
import 'support/fab_clearance.dart';
import 'support/test_repositories.dart';
import 'support/l10n_harness.dart';
import 'support/panel_chip.dart';

Dance _dance({
  required String id,
  required String title,
  List<String> authorIds = const [],
  List<String> tagIds = const [],
  List<String> tunes = const [],
  TunesSource? tunesSource,
  DanceForm form = DanceForm.contra,
  Formation formation = const Formation(FormationShape.dupleImproper),
  DanceStatus status = DanceStatus.active,
  List<Figure> figures = const [],
  List<CustomFieldValue> customFields = const [],
  DateTime? createdAt,
  String hook = '',
  String? difficultyLevelId,
  bool mixedLevel = false,
  bool mixer = false,
  int? rating,
}) => Dance(
  id: id,
  title: title,
  authorIds: authorIds,
  tagIds: tagIds,
  tunes: tunes,
  tunesSource: tunesSource,
  form: form,
  formation: formation,
  status: status,
  figures: figures,
  customFields: customFields,
  hook: hook,
  difficultyLevelId: difficultyLevelId,
  mixedLevel: mixedLevel,
  mixer: mixer,
  rating: rating,
  createdAt: createdAt ?? DateTime.utc(2026, 1, 1),
  updatedAt: createdAt ?? DateTime.utc(2026, 1, 1),
);

Future<void> _pumpScreen(
  WidgetTester tester,
  CompendiumRepositories repos, {
  Dialect? activeDialect,
  bool sortIgnoreArticles = true,
  CallersBoxOnline? callersBoxOnline,
  ContraDbOnline? contraDbOnline,
  CollectionFilterController? filterController,
  ValueNotifier<Set<String>>? hiddenFacets,
  ValueNotifier<String>? defaultProgramCaller,
  ValueNotifier<bool>? requireEventDate,
  VoidCallback? onImport,
  ValueNotifier<DialectsByForm>? dialectsByForm,
  Widget Function(Widget child)? wrap,
}) async {
  // A tall surface so the search bar, filter/advanced panels and results are
  // all laid out without scrolling, keeping chip/control taps stable.
  await tester.binding.setSurfaceSize(const Size(1200, 3000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final notifier = ValueNotifier<Dialect>(activeDialect ?? Dialect.larksRobins);
  addTearDown(notifier.dispose);
  final themeNotifier = ValueNotifier<AppThemeSelection>(
    AppThemeSelection.system,
  );
  addTearDown(themeNotifier.dispose);
  final customThemes = CustomThemesController(repos.settings);
  await customThemes.load();
  addTearDown(customThemes.dispose);
  final sortIgnoreArticlesNotifier = ValueNotifier<bool>(sortIgnoreArticles);
  addTearDown(sortIgnoreArticlesNotifier.dispose);
  final activeFilterController =
      filterController ?? CollectionFilterController();
  if (filterController == null) {
    addTearDown(activeFilterController.dispose);
  }
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: AppThemeScope(
          notifier: themeNotifier,
          child: CustomThemesScope(
            controller: customThemes,
            child: _activeDialectScope(
              notifier,
              dialectsByForm,
              SortIgnoreArticlesScope(
                notifier: sortIgnoreArticlesNotifier,
                child: CollectionFilterScope(
                  controller: activeFilterController,
                  // The hidden-filters preference (#1419); the scope is only
                  // mounted when a test supplies a notifier, so every other
                  // test still runs without it.
                  child: _maybeWrapDefaultCaller(
                    defaultProgramCaller,
                    _maybeWrapRequireEventDate(
                      requireEventDate,
                      hiddenFacets == null
                          ? wrap?.call(child!) ?? child!
                          : CollectionFacetsScope(
                              notifier: hiddenFacets,
                              child: wrap?.call(child!) ?? child!,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      home: DanceListScreen(
        callersBoxOnline: callersBoxOnline,
        contraDbOnline: contraDbOnline,
        onImport: onImport,
      ),
    ),
  );
}

/// The active dialect: one for every form from [notifier], or, when a test
/// supplies [byForm], each form's own.
Widget _activeDialectScope(
  ValueNotifier<Dialect> notifier,
  ValueNotifier<DialectsByForm>? byForm,
  Widget child,
) => byForm == null
    ? ActiveDialectScope(notifier: notifier, child: child)
    : ActiveDialectScope.byForm(dialects: byForm, child: child);

/// Mounts [DefaultProgramCallerScope] only when a test supplies a notifier, so
/// every other test still reads the default caller from settings.
Widget _maybeWrapDefaultCaller(ValueNotifier<String>? notifier, Widget child) =>
    notifier == null
    ? child
    : DefaultProgramCallerScope(notifier: notifier, child: child);

/// Mounts [RequireEventDateForHistoryScope] only when a test supplies a
/// notifier; without it the setting reads as off.
Widget _maybeWrapRequireEventDate(
  ValueNotifier<bool>? notifier,
  Widget child,
) => notifier == null
    ? child
    : RequireEventDateForHistoryScope(notifier: notifier, child: child);

/// Enters full-text search and lets the 250 ms debounce + async query resolve.
Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).first, text);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

List<String> _titles(WidgetTester tester) => tester
    .widgetList<DanceListTile>(find.byType(DanceListTile))
    .map((t) => t.entry.title)
    .toList();

/// Types [text] into the keyed By-Phrase move input and picks the [option]
/// from the type-ahead overlay.
Future<void> _addPhraseMove(
  WidgetTester tester,
  String inputKey,
  String text,
  String option,
) async {
  final field = find.descendant(
    of: find.byKey(ValueKey(inputKey)),
    matching: find.byType(TextField),
  );
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

/// A ContraDB source whose search reports that Advanced params were left out.
class _PartlyAppliedContraDb extends ContraDbOnline {
  @override
  Future<List<OnlineSearchResultRow>> search(OnlineSearchQuery query) async => [
    const OnlineSearchResultRow(
      source: OnlineSource.contraDb,
      id: '1',
      name: 'A Dance',
      author: '',
      formation: '',
      advancedPartlyApplied: true,
    ),
  ];
}

/// A ContraDB source that reports 5 matches in all while returning one row.
class _TotalContraDb extends ContraDbOnline {
  @override
  Future<List<OnlineSearchResultRow>> search(OnlineSearchQuery query) async => [
    const OnlineSearchResultRow(
      source: OnlineSource.contraDb,
      id: '1',
      name: 'A Dance',
      author: '',
      formation: '',
      totalMatching: 5,
    ),
  ];
}

/// A ContraDB source of [total] dances that answers by offset, one page of 20
/// at a time, and counts the requests it served.
class _PagedContraDb extends ContraDbOnline {
  _PagedContraDb._(this.requests, ContraDbSearchFetcher fetcher, int total)
    : super(searchFetcher: fetcher);

  factory _PagedContraDb({
    required int total,
    bool reportTotal = true,
    bool Function(ContraDbSearchRequest request)? failWhen,
    Future<void>? Function(ContraDbSearchRequest request)? holdWhen,
  }) {
    final requests = <ContraDbSearchRequest>[];
    return _PagedContraDb._(requests, (request) async {
      requests.add(request);
      await holdWhen?.call(request);
      if (failWhen != null && failWhen(request)) throw Exception('down');
      final from = request.offset;
      final to = (from + 20) < total ? from + 20 : total;
      return jsonEncode({
        if (reportTotal) 'numberMatching': total,
        'dances': [
          for (var id = from + 1; id <= to; id++)
            {
              'id': id,
              'title': 'Dance ${id.toString().padLeft(3, '0')}',
              'choreographer_name': '',
              'formation': 'improper',
            },
        ],
      });
    }, total);
  }

  final List<ContraDbSearchRequest> requests;
}

void main() {
  ({CompendiumRepositories repos, _CountingDances dances}) countingRepos() {
    final db = openWidgetTestDatabase();
    final dances = _CountingDances(db, contraTaxonomy);
    return (
      repos: CompendiumRepositories(db, contraTaxonomy, dances: dances),
      dances: dances,
    );
  }

  testWidgets('shows a loading skeleton before data resolves', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));

    await _pumpScreen(tester, repos);
    // Content-shaped skeleton (not a bare spinner) with a "Loading…" label for
    // screen readers while the collection loads.
    expect(find.byType(SkeletonListView), findsOneWidget);
    expect(find.bySemanticsLabel('Loading\u2026'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('Chase the Squirrel'), findsOneWidget);
  });

  testWidgets('empty collection leads with the brand mark, copy and actions', (
    tester,
  ) async {
    final repos = openTestRepositories();
    var imports = 0;
    await _pumpScreen(tester, repos, onImport: () => imports++);
    await tester.pumpAndSettle();

    // The title says it once; the body must not open by repeating it.
    expect(find.textContaining('collection is empty'), findsOneWidget);
    expect(find.text('Your collection is empty'), findsOneWidget);
    expect(find.textContaining('Add or import a dance'), findsOneWidget);
    // The empty-collection state leads with the brand mark above the copy (§4.4).
    expect(find.byType(BrandMark), findsOneWidget);
    expect(find.byKey(const ValueKey('collection-import-card')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('collection-empty-import')));
    expect(imports, 1);
    expect(
      find.byKey(const ValueKey('collection-empty-new-dance')),
      findsOneWidget,
    );
  });

  testWidgets('the sample dance alone is accompanied by an import card', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: kBabyRoseSeedDanceId, title: 'The Baby Rose'),
    );
    var imports = 0;
    await _pumpScreen(tester, repos, onImport: () => imports++);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('collection-import-card')),
      findsOneWidget,
    );
    expect(find.text('Bring your dances in'), findsOneWidget);
    expect(find.text('The Baby Rose'), findsOneWidget);
    expect(find.byKey(const ValueKey('collection-empty')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('collection-empty-import')));
    expect(imports, 1);
  });

  testWidgets('the import card offers the published collections catalog', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: kBabyRoseSeedDanceId, title: 'The Baby Rose'),
    );
    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    final browse = find.byKey(const ValueKey('collection-import-card-browse'));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('collection-import-card')),
        matching: find.text('Browse published collections'),
      ),
      findsOneWidget,
    );
    await tester.tap(browse);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(PublishedCollectionCatalogScreen), findsOneWidget);

    // The real catalog service is on its own timeout while it tries the
    // network; let it lapse before the test ends.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 2));
  });

  group('the floating New dance', () {
    /// Whether any sort control is offered, on the bar or in ⋮.
    Future<bool> offersSorting(WidgetTester tester) async {
      final onBar =
          find.byType(CollectionSortMenuButton).evaluate().isNotEmpty ||
          find
              .byKey(const ValueKey('collection-sort-direction'))
              .evaluate()
              .isNotEmpty;
      await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
      await tester.pumpAndSettle();
      final inMenu =
          find.textContaining('Sort by').evaluate().isNotEmpty ||
          find.textContaining('(tap for ').evaluate().isNotEmpty;
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      return onBar || inMenu;
    }

    for (final width in [1200.0, 390.0]) {
      testWidgets('an empty Collection floats nothing and offers no sorting '
          '(${width.toInt()} wide)', (tester) async {
        final repos = openTestRepositories();
        await _pumpScreen(tester, repos);
        await tester.binding.setSurfaceSize(Size(width, 844));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('collection-empty-new-dance')),
          findsOneWidget,
        );
        expect(find.byType(FloatingActionButton), findsNothing);
        expect(await offersSorting(tester), isFalse);
      });
    }

    testWidgets('the first-run card carries New dance, so nothing floats', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: kBabyRoseSeedDanceId, title: 'The Baby Rose'),
      );
      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('collection-import-card')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('collection-empty-new-dance')),
        findsOneWidget,
      );
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    for (final width in [1200.0, 390.0]) {
      testWidgets('a dance of your own brings New and sorting '
          '(${width.toInt()} wide)', (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(
          _dance(id: 'd1', title: 'Chase the Squirrel'),
        );
        await _pumpScreen(tester, repos);
        await tester.binding.setSurfaceSize(Size(width, 844));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('new-dance')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('collection-empty-new-dance')),
          findsNothing,
        );
        expect(await offersSorting(tester), isTrue);
      });
    }

    for (final c in fabClearanceCases) {
      testWidgets('never covers the last dance (${c.name})', (tester) async {
        final repos = openTestRepositories();
        for (var i = 0; i < 30; i++) {
          final n = '$i'.padLeft(2, '0');
          await repos.dances.create(_dance(id: 'd$n', title: 'Dance $n'));
        }
        await _pumpScreen(tester, repos);
        await atPhoneSize(
          tester,
          width: c.width,
          scale: c.scale,
          keyboard: c.keyboard,
        );
        await tester.pumpAndSettle();

        await expectFabClearsLastRow(
          tester,
          list: find.byType(CustomScrollView),
          lastRow: find.widgetWithText(DanceListTile, 'Dance 29'),
        );
      });
    }
  });

  testWidgets('the import card goes once another dance is present', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: kBabyRoseSeedDanceId, title: 'The Baby Rose'),
    );
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('collection-import-card')), findsNothing);
  });

  testWidgets('a lone dance that is not the sample gets no import card', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('collection-import-card')), findsNothing);
  });

  testWidgets('renders title, authors, formation and tags, with a live count', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.choreographers.upsert(
      Choreographer(id: 'c1', name: 'Folk Process'),
    );
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'Beginner-friendly'));
    await repos.dances.create(
      _dance(
        id: 'd1',
        title: 'Chase the Squirrel',
        authorIds: const ['c1'],
        tagIds: const ['t1'],
        formation: const Formation(FormationShape.becketCw),
      ),
    );

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    expect(find.text('Chase the Squirrel'), findsOneWidget);
    // Authors and formation share the row's detail line (#3095).
    expect(
      find.descendant(
        of: find.byType(DanceListTile),
        matching: find.text('Folk Process · Becket (CW)'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(DanceListTile),
        matching: find.text('Beginner-friendly'),
      ),
      findsOneWidget,
    );
    expect(find.text('1 dance'), findsOneWidget);
  });

  testWidgets('announces plural counts in a live region', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Alpha'));
    await repos.dances.create(_dance(id: 'd2', title: 'Beta'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    expect(find.text('2 dances'), findsOneWidget);
    // The count sits in a polite live region for AT.
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && (w.properties.liveRegion ?? false),
      ),
      findsWidgets,
    );
  });

  testWidgets('sorts by title by default', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Zesty Reel'));
    await repos.dances.create(_dance(id: 'd2', title: 'Autumn Waltz'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    expect(_titles(tester), ['Autumn Waltz', 'Zesty Reel']);
  });

  testWidgets('opens in the saved default sort order (ROADMAP G.6a)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(
      kDefaultCollectionSortKey,
      CollectionSort.recentlyAdded.name,
    );
    await repos.dances.create(
      _dance(id: 'd1', title: 'Older Dance', createdAt: DateTime.utc(2025)),
    );
    await repos.dances.create(
      _dance(id: 'd2', title: 'Newer Dance', createdAt: DateTime.utc(2026)),
    );

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    // No user interaction: the list opens already sorted recently-added, not
    // the hardcoded title default.
    expect(_titles(tester), ['Newer Dance', 'Older Dance']);
  });

  testWidgets(
    'a refresh does not re-seed over an in-session user sort (ROADMAP G.6a)',
    (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultCollectionSortKey,
        CollectionSort.recentlyAdded.name,
      );
      // Titles chosen so title-sort and recency-sort produce opposite orders:
      // "Aardvark" is older (title-first), "Zephyr" is newer (recency-first).
      await repos.dances.create(
        _dance(id: 'd1', title: 'Aardvark', createdAt: DateTime.utc(2025)),
      );
      await repos.dances.create(
        _dance(id: 'd2', title: 'Zephyr', createdAt: DateTime.utc(2026)),
      );

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();

      // Opens in the seeded default (recently-added ⇒ newest first).
      expect(_titles(tester), ['Zephyr', 'Aardvark']);

      // User switches to Title in-session (⇒ alphabetical).
      await tester.tap(find.byIcon(Icons.sort));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Title').last);
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Aardvark', 'Zephyr']);

      // A refresh must not re-seed the saved default over the user's
      // in-session choice.
      //
      // The refresh is driven by a WRITE, not by a notifier. This screen no
      // longer takes a `refreshTrigger` (issue #768 moved it to
      // `CollectionData.watch`), so bumping a notifier here would reach
      // nothing and the assertion would hold for the trivial reason that
      // nothing happened — a false green, which is what this test had become.
      //
      // The write has to reach the seeding path, which is narrower than "the
      // stream emitted": `_afterFirstData` (and so `_seedDefaultSort`) runs
      // only when the incoming snapshot could change the result set or its
      // order. A first attempt at this test wrote a `tags` row — that emits,
      // but leaves `dancesById` equal, so the seeding path never ran and the
      // test was inert. The mutation run below is what exposed that.
      //
      // Editing an existing dance's non-title field does reach it, and cannot
      // reorder a title sort, so the sort's survival is the only variable.
      final edited = (await repos.dances.getById('d1'))!;
      await repos.dances.update(edited.copyWith(callingNotes: 'edited'));
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Aardvark', 'Zephyr']);
    },
  );

  group('"Last used" default sort (issue #895)', () {
    testWidgets(
      'opens in the last-used sort AND direction when the default is '
      '"Last used" — even when the stored key equals the historical default',
      (tester) async {
        final repos = openTestRepositories();
        await repos.settings.set(
          kDefaultCollectionSortKey,
          kLastUsedSortSentinel,
        );
        // The stored last-used KEY is `title` — the same as the screen's
        // initial `_sort` — so a key-only comparison (the pre-fix
        // `sort != _sort` guard) would treat this as "nothing changed" and
        // skip applying the stored DIRECTION, silently opening ascending
        // instead of the descending direction actually last used. This is
        // the half-restore trap recorded against `dance_list_screen.dart:589`.
        await repos.settings.set(
          kLastUsedCollectionSortKey,
          CollectionSort.title.name,
        );
        await repos.settings.set(
          kLastUsedCollectionSortDirectionKey,
          SortDirection.descending.name,
        );
        await repos.dances.create(_dance(id: 'd1', title: 'Aardvark'));
        await repos.dances.create(_dance(id: 'd2', title: 'Zephyr'));

        await _pumpScreen(tester, repos);
        await tester.pumpAndSettle();

        expect(_titles(tester), ['Zephyr', 'Aardvark']);
      },
    );

    testWidgets('a fixed (non-"Last used") default with no stored direction '
        'opens at its natural direction, regardless of what was last used in '
        'the list', (tester) async {
      final repos = openTestRepositories();
      // The default stays the fixed concrete sort `title`; only the
      // last-used keys (which a "Last used" default would have read) carry
      // a different direction. They must be ignored.
      await repos.settings.set(
        kDefaultCollectionSortKey,
        CollectionSort.title.name,
      );
      await repos.settings.set(
        kLastUsedCollectionSortKey,
        CollectionSort.title.name,
      );
      await repos.settings.set(
        kLastUsedCollectionSortDirectionKey,
        SortDirection.descending.name,
      );
      await repos.dances.create(_dance(id: 'd1', title: 'Aardvark'));
      await repos.dances.create(_dance(id: 'd2', title: 'Zephyr'));

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();

      expect(_titles(tester), ['Aardvark', 'Zephyr']);
    });

    group('configurable direction of a fixed default (issue #1841)', () {
      Future<void> seedTitles(CompendiumRepositories repos) async {
        await repos.dances.create(_dance(id: 'd1', title: 'Aardvark'));
        await repos.dances.create(_dance(id: 'd2', title: 'Zephyr'));
      }

      testWidgets('a fixed default opens in its stored direction', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await repos.settings.set(
          kDefaultCollectionSortKey,
          CollectionSort.title.name,
        );
        await repos.settings.set(
          kDefaultCollectionSortDirectionKey,
          SortDirection.descending.name,
        );
        await seedTitles(repos);

        await _pumpScreen(tester, repos);
        await tester.pumpAndSettle();

        expect(_titles(tester), ['Zephyr', 'Aardvark']);
      });

      for (final bad in <Object?>['sideways', '', 7, true]) {
        testWidgets('an unrecognised stored direction ($bad) falls back to '
            'the natural direction without throwing', (tester) async {
          final repos = openTestRepositories();
          await repos.settings.set(
            kDefaultCollectionSortKey,
            CollectionSort.title.name,
          );
          await repos.settings.set(kDefaultCollectionSortDirectionKey, bad);
          await seedTitles(repos);

          await _pumpScreen(tester, repos);
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(_titles(tester), ['Aardvark', 'Zephyr']);
        });
      }

      testWidgets('"Last used" ignores the stored default direction', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await repos.settings.set(
          kDefaultCollectionSortKey,
          kLastUsedSortSentinel,
        );
        await repos.settings.set(
          kDefaultCollectionSortDirectionKey,
          SortDirection.descending.name,
        );
        await repos.settings.set(
          kLastUsedCollectionSortKey,
          CollectionSort.title.name,
        );
        await repos.settings.set(
          kLastUsedCollectionSortDirectionKey,
          SortDirection.ascending.name,
        );
        await seedTitles(repos);

        await _pumpScreen(tester, repos);
        await tester.pumpAndSettle();

        expect(_titles(tester), ['Aardvark', 'Zephyr']);
      });

      testWidgets('a late direction read does not clobber a direction the '
          'user already chose in-session', (tester) async {
        final opened = openTestRepositoriesWithDelayedSettingsRead();
        final repos = opened.repos;
        final settings = opened.settings;
        await repos.settings.set(
          kDefaultCollectionSortKey,
          CollectionSort.title.name,
        );
        await repos.settings.set(
          kDefaultCollectionSortDirectionKey,
          SortDirection.descending.name,
        );
        await seedTitles(repos);

        settings.holdNextRead(kDefaultCollectionSortDirectionKey);
        await _pumpScreen(tester, repos);
        await tester.pumpAndSettle();
        await settings.readStarted;

        // Flip twice, ending on the natural (ascending) direction the stale
        // read would overwrite with its stored descending.
        await tester.tap(
          find.byKey(const ValueKey('collection-sort-direction')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('collection-sort-direction')),
        );
        await tester.pumpAndSettle();
        expect(_titles(tester), ['Aardvark', 'Zephyr']);

        settings.releaseRead();
        await tester.pumpAndSettle();

        expect(_titles(tester), ['Aardvark', 'Zephyr']);
      });
    });

    testWidgets('changing the sort in-list persists it as last-used (key and '
        'direction)', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Zesty Reel'));
      await repos.dances.create(_dance(id: 'd2', title: 'Autumn Waltz'));
      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.sort));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recently added').last);
      await tester.pumpAndSettle();

      expect(
        await repos.settings.get(kLastUsedCollectionSortKey),
        CollectionSort.recentlyAdded.name,
      );
      expect(
        await repos.settings.get(kLastUsedCollectionSortDirectionKey),
        CollectionSort.recentlyAdded.searchSort.defaultDirection.name,
      );

      // Flipping the direction toggle persists the new direction under the
      // same (unchanged) sort key.
      await tester.tap(find.byKey(const ValueKey('collection-sort-direction')));
      await tester.pumpAndSettle();

      expect(
        await repos.settings.get(kLastUsedCollectionSortKey),
        CollectionSort.recentlyAdded.name,
      );
      expect(
        await repos.settings.get(kLastUsedCollectionSortDirectionKey),
        isNot(CollectionSort.recentlyAdded.searchSort.defaultDirection.name),
      );
    });

    testWidgets(
      'selecting "Best match" (relevance) during a bare full-text search '
      'does not overwrite the stored last-used sort',
      (tester) async {
        final repos = openTestRepositories();
        // A prior last-used value exists — the durable choice this guard
        // exists to protect from an incidental, query-scoped selection.
        await repos.settings.set(
          kLastUsedCollectionSortKey,
          CollectionSort.author.name,
        );
        await repos.settings.set(
          kLastUsedCollectionSortDirectionKey,
          SortDirection.ascending.name,
        );
        await repos.dances.create(_dance(id: 'd1', title: 'Alpha Reel'));
        await repos.dances.create(_dance(id: 'd2', title: 'Beta Waltz'));
        await _pumpScreen(tester, repos);
        await tester.pumpAndSettle();

        // A bare full-text query makes "Best match" (relevance) available.
        await _search(tester, 'Al');
        await tester.tap(find.byIcon(Icons.sort));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Best match').last);
        await tester.pumpAndSettle();

        expect(
          await repos.settings.get(kLastUsedCollectionSortKey),
          CollectionSort.author.name,
          reason:
              'Relevance is only meaningful for the active bare-FTS query, '
              'never a durable last-used choice; persisting it would erase '
              'the sort the user was actually using.',
        );
        expect(
          await repos.settings.get(kLastUsedCollectionSortDirectionKey),
          SortDirection.ascending.name,
        );
      },
    );

    testWidgets(
      'a late default-sort seed read does not clobber a sort the user already '
      'chose in-session',
      (tester) async {
        final opened = openTestRepositoriesWithDelayedSettingsRead();
        final repos = opened.repos;
        final settings = opened.settings;
        // A FIXED (non-"Last used") default: only `kDefaultCollectionSortKey`
        // decides the seeded sort here, and — unlike the last-used keys —
        // nothing the user does in the list writes back to it. So a stale
        // read of it, resumed after the user has already chosen a different
        // sort, is a genuine "old value overwrites a newer choice" race, not
        // one the user's own write incidentally self-heals.
        await repos.settings.set(
          kDefaultCollectionSortKey,
          CollectionSort.recentlyAdded.name,
        );
        // Distinct `createdAt` values: with identical ones, `recentlyAdded`
        // and `title` order would coincide for this data and the test could
        // pass for the wrong reason regardless of whether the guard exists.
        await repos.dances.create(
          _dance(id: 'd1', title: 'Aardvark', createdAt: DateTime.utc(2025)),
        );
        await repos.dances.create(
          _dance(id: 'd2', title: 'Zephyr', createdAt: DateTime.utc(2026)),
        );

        // Hold the seed's mode read open so the user can act while it is
        // still in flight — the exact race `_sortUserSet` exists to guard.
        settings.holdNextRead(kDefaultCollectionSortKey);
        await _pumpScreen(tester, repos);
        await tester.pumpAndSettle();
        await settings.readStarted;

        await tester.tap(find.byIcon(Icons.sort));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Title').last);
        await tester.pumpAndSettle();
        expect(_titles(tester), ['Aardvark', 'Zephyr']);

        // Let the stale default-sort read resolve. It must not overwrite the
        // user's in-session choice of Title with the fixed `recentlyAdded`
        // default it was reading.
        settings.releaseRead();
        await tester.pumpAndSettle();

        expect(_titles(tester), ['Aardvark', 'Zephyr']);
      },
    );
  });

  testWidgets(
    'issue #340: a dance added externally with a new author appears — and the '
    'new author joins the filter — from the collection stream, without a '
    'manual reload',
    (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'c1', name: 'Folk Process'),
      );
      await repos.dances.create(
        _dance(id: 'd1', title: 'Chase the Squirrel', authorIds: const ['c1']),
      );

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();

      // Baseline: only the seeded dance and its author are present.
      expect(find.text('Chase the Squirrel'), findsOneWidget);
      expect(find.text('1 dance'), findsOneWidget);
      await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
      // #341: the author facet is now a searchable multi-select. The seeded
      // author is discoverable via the search field; the not-yet-imported
      // author is not.
      await tester.enterText(
        find.byKey(const ValueKey('author-facet-search')),
        'Grace',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('author-facet-option-c2')),
        findsNothing,
      );
      // Reset the query so it doesn't constrain the post-import search below.
      await tester.enterText(
        find.byKey(const ValueKey('author-facet-search')),
        '',
      );
      await tester.pumpAndSettle();

      // Simulate an import: a new dance by a brand-new author lands in the
      // collection out-of-band.
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'c2', name: 'Grace Hopper'),
      );
      await repos.dances.create(
        _dance(id: 'd2', title: 'Petronella', authorIds: const ['c2']),
      );
      await tester.pumpAndSettle();

      // The stream delivered the imported dance and updated the count, with no
      // navigation or manual reload.
      expect(find.text('Petronella'), findsOneWidget);
      expect(find.text('2 dances'), findsOneWidget);

      // The author facet re-derived: the new author is now searchable...
      await tester.enterText(
        find.byKey(const ValueKey('author-facet-search')),
        'Grace',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('author-facet-option-c2')),
        findsOneWidget,
      );

      // ...and genuinely filter-able: selecting it narrows the collection to
      // that author's dance (the actual #340 guarantee).
      await tester.tap(find.byKey(const ValueKey('author-facet-option-c2')));
      await tester.pumpAndSettle();
      expect(find.text('Petronella'), findsOneWidget);
      expect(find.text('Chase the Squirrel'), findsNothing);
      expect(find.text('1 dance'), findsOneWidget);
    },
  );

  testWidgets(
    'issue #768 guard: a batch rating change reloads the collection once via '
    'the stream, not a second time through a manual reload path',
    (tester) async {
      final counted = countingRepos();
      await counted.repos.dances.create(_dance(id: 'd1', title: 'Alpha'));
      await _pumpScreen(tester, counted.repos);
      await tester.pumpAndSettle();

      expect(counted.dances.loads, 1, reason: 'initial CollectionData.load');

      await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('batch-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('batch-checkbox-d1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('batch-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('batch-set-rating')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('batch-rating-option-4')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('batch-rating-confirm')));
      await tester.pumpAndSettle();

      expect((await counted.repos.dances.getById('d1'))!.rating, 4);
      expect(
        counted.dances.loads,
        2,
        reason:
            'one write must trigger one reload from CollectionData.watch, with '
            'no extra manual reload on top of the stream',
      );
    },
  );

  testWidgets('title sort ignores leading articles by default', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'The Zesty Reel'));
    await repos.dances.create(_dance(id: 'd2', title: 'A Nice Combination'));
    await repos.dances.create(_dance(id: 'd3', title: 'Midtown Swing'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    // Keys: 'midtown swing', 'nice combination', 'zesty reel'.
    expect(_titles(tester), [
      'Midtown Swing',
      'A Nice Combination',
      'The Zesty Reel',
    ]);
  });

  testWidgets('title sort respects the literal text when the setting is off', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'The Zesty Reel'));
    await repos.dances.create(_dance(id: 'd2', title: 'A Nice Combination'));
    await repos.dances.create(_dance(id: 'd3', title: 'Midtown Swing'));

    await _pumpScreen(tester, repos, sortIgnoreArticles: false);
    await tester.pumpAndSettle();

    // Literal: 'A Nice Combination' < 'Midtown Swing' < 'The Zesty Reel'.
    expect(_titles(tester), [
      'A Nice Combination',
      'Midtown Swing',
      'The Zesty Reel',
    ]);
  });

  testWidgets('sorts by recently-added when selected', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'd1', title: 'Older Dance', createdAt: DateTime.utc(2025)),
    );
    await repos.dances.create(
      _dance(id: 'd2', title: 'Newer Dance', createdAt: DateTime.utc(2026)),
    );

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.sort));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recently added').last);
    await tester.pumpAndSettle();

    expect(_titles(tester), ['Newer Dance', 'Older Dance']);
  });

  testWidgets('sorts by last-called, never-called dances last', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Never Called'));
    await repos.dances.create(_dance(id: 'd2', title: 'Called Dance'));
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'A Night Out',
        slots: [
          ProgramSlot(
            id: 's1',
            position: 0,
            danceId: 'd2',
            performedAt: DateTime.utc(2026, 5, 1),
          ),
        ],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.sort));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last called').last);
    await tester.pumpAndSettle();

    expect(_titles(tester), ['Called Dance', 'Never Called']);
  });

  group('calling history follows the default caller (F5)', () {
    // Two unmarked programs: one led by the user, one by a guest caller.
    // "Track calling history for all callers" is off (no scope = default
    // off), so the default caller scopes every count and the sort.
    Future<CompendiumRepositories> seed() async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'mine', title: 'Zed Mine'));
      await repos.dances.create(_dance(id: 'guest', title: 'Alpha Guest'));
      Program program(String id, String danceId, String caller, int month) =>
          Program(
            id: id,
            title: id,
            caller: caller,
            eventDate: DateTime.utc(2026, month),
            slots: [ProgramSlot(id: '$id-s', position: 0, danceId: danceId)],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          );
      await repos.programs.create(program('ours', 'mine', 'Me', 2));
      await repos.programs.create(program('theirs', 'guest', 'Guest', 5));
      await repos.settings.set(kDefaultProgramCallerKey, 'Me');
      return repos;
    }

    Finder badge(String title) => find.descendant(
      of: find.widgetWithText(DanceListTile, title),
      matching: find.text('×1'),
    );

    testWidgets('×N opens the explanation, not the dance; a long press on it '
        'or on the dance-form circle starts multi-select (#3101)', (
      tester,
    ) async {
      final repos = await seed();
      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();
      final chip = find.byKey(const ValueKey('called-count-mine'));
      final box = find.byKey(const ValueKey('batch-checkbox-mine'));

      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(DanceListScreen), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      for (final target in [
        chip,
        find.descendant(
          of: find.widgetWithText(DanceListTile, 'Zed Mine'),
          matching: find.byType(DanceFormAvatar),
        ),
      ]) {
        expect(box, findsNothing);
        await tester.longPress(target);
        await tester.pumpAndSettle();
        expect(tester.widget<Checkbox>(box).value, isTrue);
        await tester.tap(find.byIcon(Icons.close).first);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('Last called sorts by the caller-scoped history (FIND-2)', (
      tester,
    ) async {
      final repos = await seed();
      final caller = ValueNotifier<String>('Me');
      addTearDown(caller.dispose);
      await _pumpScreen(tester, repos, defaultProgramCaller: caller);
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.sort));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Last called').last);
      await tester.pumpAndSettle();

      // Neither slot is marked, so a performed-only sort would leave both in
      // title order; an unscoped one would put the guest's later program
      // first.
      expect(_titles(tester), ['Zed Mine', 'Alpha Guest']);
    });

    testWidgets('changing the default caller re-scopes the counts (PRES-4)', (
      tester,
    ) async {
      final repos = await seed();
      final caller = ValueNotifier<String>('Me');
      addTearDown(caller.dispose);
      await _pumpScreen(tester, repos, defaultProgramCaller: caller);
      await tester.pumpAndSettle();
      expect(badge('Zed Mine'), findsOneWidget);
      expect(badge('Alpha Guest'), findsNothing);

      // The notifier changes before the setting is written (the Settings
      // handler flips it first), so the list must follow the live value.
      caller.value = 'Guest';
      // One frame to hear the change, then past the re-boot debounce.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(badge('Zed Mine'), findsNothing);
      expect(badge('Alpha Guest'), findsOneWidget);
    });
  });

  group('Calling history scopes narrow the list (N1-H2)', () {
    // Recent at the Grange, old at the Grange, recent at the Hall, never.
    Future<CompendiumRepositories> seed() async {
      final repos = openTestRepositories();
      for (final (id, title) in [
        ('grange-new', 'Alpha'),
        ('grange-old', 'Bravo'),
        ('hall-new', 'Charlie'),
        ('never', 'Delta'),
      ]) {
        await repos.dances.create(_dance(id: id, title: title));
      }
      final now = DateTime.now();
      DateTime ago(int days) =>
          DateTime.utc(now.year, now.month, now.day - days);
      Program program(String id, String danceId, DateTime date, String venue) =>
          Program(
            id: id,
            title: id,
            eventDate: date,
            venue: venue,
            slots: [ProgramSlot(id: '$id-s', position: 0, danceId: danceId)],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          );
      await repos.programs.create(
        program('p1', 'grange-new', ago(10), 'The Grange'),
      );
      await repos.programs.create(
        program('p2', 'grange-old', ago(200), 'The Grange'),
      );
      await repos.programs.create(program('p3', 'hall-new', ago(10), 'Hall'));
      return repos;
    }

    Future<void> openCalledSection(WidgetTester tester) async {
      await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
    }

    Future<void> tapKey(WidgetTester tester, String key) =>
        _tapVisible(tester, find.byKey(ValueKey(key)));

    testWidgets('Not called with no window is exactly today\'s Not called', (
      tester,
    ) async {
      final repos = await seed();
      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();
      await openCalledSection(tester);

      await tapKey(tester, 'call-status-not-called');
      final plain = _titles(tester);
      expect(plain, ['Delta']);

      await tapKey(tester, 'facet-history-within-6');
      await tapKey(tester, 'facet-history-within-none');
      expect(_titles(tester), plain);
    });

    testWidgets('Not called within 1 month hides only the recently called', (
      tester,
    ) async {
      final repos = await seed();
      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();
      await openCalledSection(tester);

      await tapKey(tester, 'call-status-not-called');
      await tapKey(tester, 'facet-history-within-1');
      expect(_titles(tester), ['Bravo', 'Delta']);
      await tapKey(tester, 'facet-history-within-6');
      // 200 days back is outside six months too.
      expect(_titles(tester), ['Bravo', 'Delta']);
    });

    testWidgets('Called at a venue is "called there", not "called elsewhere"', (
      tester,
    ) async {
      final repos = await seed();
      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();
      await openCalledSection(tester);

      await tapKey(tester, 'call-status-called');
      await tapKey(tester, 'facet-history-venue');
      await tester.tap(
        find.byKey(const ValueKey('facet-history-venue-text:the grange')),
      );
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Alpha', 'Bravo']);

      await tapKey(tester, 'call-status-called');
      await tapKey(tester, 'call-status-not-called');
      // Not called at the Grange: everything else, including a dance called
      // at the Hall.
      expect(_titles(tester), ['Charlie', 'Delta']);
    });

    testWidgets('a venue edit re-runs a scoped search though no count moves', (
      tester,
    ) async {
      final repos = await seed();
      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();
      await openCalledSection(tester);

      await tapKey(tester, 'call-status-called');
      await tapKey(tester, 'facet-history-venue');
      await tester.tap(
        find.byKey(const ValueKey('facet-history-venue-text:the grange')),
      );
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Alpha', 'Bravo']);

      // Alpha's program moves to the Hall: its call count is still 1.
      final moved = (await repos.programs.getById('p1'))!;
      await repos.programs.update(moved.copyWith(venue: 'Hall'));
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Bravo']);
    });

    testWidgets('a scope set without a polarity changes nothing', (
      tester,
    ) async {
      final repos = await seed();
      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();
      await openCalledSection(tester);

      await tapKey(tester, 'facet-history-within-1');
      expect(_titles(tester), ['Alpha', 'Bravo', 'Charlie', 'Delta']);
    });
  });

  group('Require an event date follows live (F6)', () {
    // 'Alpha Undated' was called later, but only in an undated program (a
    // fresh duplicate or a received program); 'Zed Dated' in a dated one.
    Future<CompendiumRepositories> seed() async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'undated', title: 'Alpha Undated'));
      await repos.dances.create(_dance(id: 'dated', title: 'Zed Dated'));
      Program program(
        String id,
        String danceId,
        DateTime at, {
        bool dated = true,
      }) => Program(
        id: id,
        title: id,
        eventDate: dated ? at : null,
        slots: [
          ProgramSlot(
            id: '$id-s',
            position: 0,
            danceId: danceId,
            performedAt: at,
          ),
        ],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      await repos.programs.create(
        program('p-dated', 'dated', DateTime.utc(2026, 3, 1)),
      );
      await repos.programs.create(
        program('p-undated', 'undated', DateTime.utc(2026, 5, 1), dated: false),
      );
      return repos;
    }

    testWidgets('the Last-called sort re-runs when the setting flips', (
      tester,
    ) async {
      final repos = await seed();
      final requireEventDate = ValueNotifier<bool>(false);
      addTearDown(requireEventDate.dispose);
      await _pumpScreen(tester, repos, requireEventDate: requireEventDate);
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.sort));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Last called').last);
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Alpha Undated', 'Zed Dated']);

      requireEventDate.value = true;
      await tester.pumpAndSettle();
      // The undated call no longer counts, so that dance sorts as never called.
      expect(_titles(tester), ['Zed Dated', 'Alpha Undated']);
    });

    testWidgets('the Called filter re-runs when the setting flips', (
      tester,
    ) async {
      final repos = await seed();
      final requireEventDate = ValueNotifier<bool>(false);
      addTearDown(requireEventDate.dispose);
      await _pumpScreen(tester, repos, requireEventDate: requireEventDate);
      await tester.pumpAndSettle();

      await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('call-status-called')),
      );
      expect(_titles(tester), ['Alpha Undated', 'Zed Dated']);

      requireEventDate.value = true;
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Zed Dated']);
    });
  });

  testWidgets('full-text search narrows the list', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.dances.create(_dance(id: 'd2', title: 'Rambling Reel'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await _search(tester, 'chase');

    expect(find.text('Chase the Squirrel'), findsOneWidget);
    expect(find.text('Rambling Reel'), findsNothing);
    expect(find.text('1 dance'), findsOneWidget);
  });

  testWidgets('title scope excludes figure-only matches', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'title', title: 'Swing Title'));
    await repos.dances.create(
      _dance(
        id: 'figure',
        title: 'Plain Title',
        figures: [
          Figure(move: 'swing', params: const {'beats': 16}),
        ],
      ),
    );

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('collection-search-scope')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Title').last);
    await tester.pumpAndSettle();
    await _search(tester, 'swing');

    expect(find.text('Swing Title'), findsOneWidget);
    expect(find.text('Plain Title'), findsNothing);
  });

  testWidgets('author scope searches the local author index', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.choreographers.upsert(
      Choreographer(id: 'c1', name: 'Alice Smith'),
    );
    await repos.dances.create(
      _dance(id: 'author', title: 'Plain Title', authorIds: const ['c1']),
    );
    await repos.dances.create(_dance(id: 'other', title: 'Other Title'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('collection-search-scope')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Author').last);
    await tester.pumpAndSettle();
    await _search(tester, 'Alice');

    expect(find.text('Plain Title'), findsOneWidget);
    expect(find.text('Other Title'), findsNothing);
  });

  testWidgets('a mouse click on a desktop picks the search scope', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('collection-search-scope'));

    // A press, a frame, a release: the menu once closed on the press, so no
    // click picked anything (#2292).
    await pickDropdownEntry(tester, field, 'Author');

    expect(
      tester.state<FormFieldState<FullTextScope>>(field).value,
      FullTextScope.author,
    );
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('online mode restores the prior local scope when disabled', (
    tester,
  ) async {
    final repos = openTestRepositories();

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('collection-search-scope')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Figure').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('online-search-enable')));
    await tester.pumpAndSettle();
    expect(
      tester
          .state<FormFieldState<FullTextScope>>(
            find.byKey(const ValueKey('collection-search-scope')),
          )
          .value,
      FullTextScope.figure,
    );

    await tester.tap(find.byKey(const ValueKey('online-search-enable')));
    await tester.pumpAndSettle();
    expect(
      tester
          .state<FormFieldState<FullTextScope>>(
            find.byKey(const ValueKey('collection-search-scope')),
          )
          .value,
      FullTextScope.figure,
    );
  });

  testWidgets('external tag filtering restores the prior local scope', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final filterController = CollectionFilterController();
    addTearDown(filterController.dispose);

    await _pumpScreen(tester, repos, filterController: filterController);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('collection-search-scope')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Figure').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('online-search-enable')));
    await tester.pumpAndSettle();
    expect(
      tester
          .state<FormFieldState<FullTextScope>>(
            find.byKey(const ValueKey('collection-search-scope')),
          )
          .value,
      FullTextScope.figure,
    );

    filterController.filterByTag('tag-1');
    await tester.pumpAndSettle();
    expect(
      tester
          .state<FormFieldState<FullTextScope>>(
            find.byKey(const ValueKey('collection-search-scope')),
          )
          .value,
      FullTextScope.figure,
    );
  });

  testWidgets(
    'online mode exposes title, author, and Figure scopes and forwards author',
    (tester) async {
      final repos = openTestRepositories();
      String? callersUrl;
      ContraDbSearchRequest? contraDbRequest;
      final callers = CallersBoxOnline(
        searchFetcher: (url) async {
          callersUrl = url;
          return '<html><body></body></html>';
        },
      );
      final contraDb = ContraDbOnline(
        searchFetcher: (request) async {
          contraDbRequest = request;
          return '{"numberMatching":0,"dances":[]}';
        },
      );
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Plain',
          figures: [
            Figure(move: 'swing', params: const {'beats': 16}),
          ],
        ),
      );

      await _pumpScreen(
        tester,
        repos,
        callersBoxOnline: callers,
        contraDbOnline: contraDb,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('online-search-enable')));
      await tester.pumpAndSettle();
      expect(
        tester
            .state<FormFieldState<FullTextScope>>(
              find.byKey(const ValueKey('collection-search-scope')),
            )
            .value,
        FullTextScope.title,
      );
      await tester.tap(find.byKey(const ValueKey('online-search-enable')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('collection-search-scope')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Figure').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('online-search-enable')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('collection-search-scope')));
      await tester.pumpAndSettle();
      expect(find.text('All fields'), findsNothing);
      expect(find.text('Figure'), findsWidgets);
      expect(find.text('Title'), findsWidgets);
      expect(find.text('Author'), findsWidgets);
      await tester.tap(find.text('Author').last);
      await tester.pumpAndSettle();
      await _search(tester, ' Alice Smith ');
      expect(Uri.parse(callersUrl!).queryParameters, {'author': 'alice smith'});
      final callersUrlBeforeClear = callersUrl;
      await tester.enterText(find.byType(TextField).first, '');
      await tester.pump(const Duration(milliseconds: 700));
      expect(callersUrl, callersUrlBeforeClear);
      await tester.enterText(find.byType(TextField).first, 'Alice Smith');
      await tester.pump(const Duration(milliseconds: 700));

      await tester.tap(find.byKey(const ValueKey('online-source-selector')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ContraDB').last);
      await tester.pumpAndSettle();
      expect(contraDbRequest?.query, 'Alice Smith');
      expect(contraDbRequest?.filter, 'choreographer');
    },
  );

  testWidgets('online Figure scope forwards to both sources', (tester) async {
    final repos = openTestRepositories();
    String? callersUrl;
    ContraDbSearchRequest? contraDbRequest;
    final callers = CallersBoxOnline(
      searchFetcher: (url) async {
        callersUrl = url;
        return '<html><body></body></html>';
      },
    );
    final contraDb = ContraDbOnline(
      searchFetcher: (request) async {
        contraDbRequest = request;
        return '{"numberMatching":0,"dances":[]}';
      },
    );

    await _pumpScreen(
      tester,
      repos,
      callersBoxOnline: callers,
      contraDbOnline: contraDb,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('online-search-enable')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('collection-search-scope')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Figure').last);
    await tester.pumpAndSettle();

    expect(callersUrl, isNull);
    await _search(tester, ' box circulate ');
    final callersParams = Uri.parse(callersUrl!).queryParameters;
    expect(callersParams['pos_lines'], 'box circulate');
    expect(callersParams['pos_mode'], 'all_any');
    expect(callersParams.containsKey('title'), isFalse);
    expect(callersParams.containsKey('author'), isFalse);

    await tester.tap(find.byKey(const ValueKey('online-source-selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ContraDB').last);
    await tester.pumpAndSettle();
    expect(contraDbRequest?.query, 'box circulate');
    expect(contraDbRequest?.filter, 'figure');
  });

  testWidgets(
    "Import from a preview uses the preview's source even after the source "
    'toggle changes',
    (tester) async {
      final repos = openTestRepositories();
      final callers = CallersBoxOnline(
        searchFetcher: (_) async => '''
          <html><body>
          <p>Of 1 dances in the database, your query matches 1.</p>
          <table><tr>
            <td>&#x24bb;</td><td></td><td></td>
            <td><a href='dance.php?id=10600' target='_blank'>Money Musk</a></td>
            <td>Traditional</td><td>Triple Minor - Proper</td>
          </tr></table>
          </body></html>
        ''',
        jsonFetcher: (_) async => '''
          {
            "ID":"10600","Name":"Money Musk","Authors":["Traditional"],
            "InterpretedBy":[],"Permission":"full",
            "FormationBase":"Triple Minor - Proper","FormationDetail":"",
            "Progression":"Single","PhraseStructure":"","CallingNotes":[],
            "OtherNames":[],"Music":[],"Tunes":[],"Appearances":[],
            "phrases":[{"name":"A1","figures":["Actives balance and swing"]}]
          }
        ''',
      );
      final contraDb = _RecordingContraDbOnline();

      await _pumpScreen(
        tester,
        repos,
        callersBoxOnline: callers,
        contraDbOnline: contraDb,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('online-search-enable')));
      await tester.pumpAndSettle();
      await _search(tester, 'Money Musk');
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('online-result-10600')),
      );
      expect(find.byKey(const ValueKey('import-dance')), findsOneWidget);

      // The preview route covers the list, so flip the source selector's
      // handler directly: the retained list state is what `_importOnline` reads.
      tester
          .widget<SegmentedButton<OnlineSource>>(
            find.byKey(
              const ValueKey('online-source-selector'),
              skipOffstage: false,
            ),
          )
          .onSelectionChanged!({OnlineSource.contraDb});
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('import-dance')));
      await tester.pumpAndSettle();

      expect(contraDb.importCalls, 0);
      expect(find.byKey(const ValueKey('online-import-snackbar')), findsOne);
      expect(
        (await repos.dances.listAll()).map((d) => d.title),
        contains('Money Musk'),
      );
    },
  );

  // 2026-10 behaviour audit, INTAKE-5: the import snackbar offers Undo, and
  // Undo also leaves the page of the dance it took away.
  testWidgets('Undo on the online import snackbar removes the dance and '
      'closes its page', (tester) async {
    final repos = openTestRepositories();
    final callers = CallersBoxOnline(
      searchFetcher: (_) async => '''
        <html><body>
        <p>Of 1 dances in the database, your query matches 1.</p>
        <table><tr>
          <td>&#x24bb;</td><td></td><td></td>
          <td><a href='dance.php?id=10600' target='_blank'>Money Musk</a></td>
          <td>Traditional</td><td>Triple Minor - Proper</td>
        </tr></table>
        </body></html>
      ''',
      jsonFetcher: (_) async => '''
        {
          "ID":"10600","Name":"Money Musk","Authors":["Traditional"],
          "InterpretedBy":[],"Permission":"full",
          "FormationBase":"Triple Minor - Proper","FormationDetail":"",
          "Progression":"Single","PhraseStructure":"","CallingNotes":[],
          "OtherNames":[],"Music":[],"Tunes":[],"Appearances":[],
          "phrases":[{"name":"A1","figures":["Actives balance and swing"]}]
        }
      ''',
    );

    await _pumpScreen(tester, repos, callersBoxOnline: callers);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('advanced-panel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('online-search-enable')));
    await tester.pumpAndSettle();
    await _search(tester, 'Money Musk');
    await _tapVisible(
      tester,
      find.byKey(const ValueKey('online-result-10600')),
    );
    await tester.tap(find.byKey(const ValueKey('import-dance')));
    await tester.pumpAndSettle();

    expect(find.byType(DanceDetailScreen), findsOneWidget);
    expect(await repos.dances.listAll(), hasLength(1));

    await tester.tap(find.byKey(const ValueKey('online-import-undo')));
    await tester.pumpAndSettle();

    expect(await repos.dances.listAll(), isEmpty);
    expect(find.byType(DanceDetailScreen), findsNothing);
  });

  testWidgets('a facet chip filters the list', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'Classic'));
    await repos.dances.create(
      _dance(id: 'd1', title: 'Chase the Squirrel', tagIds: const ['t1']),
    );
    await repos.dances.create(_dance(id: 'd2', title: 'Rambling Reel'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();
    expect(find.text('2 dances'), findsOneWidget);

    await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
    await _tapVisible(tester, find.byKey(const ValueKey('tag-t1')));

    expect(find.text('Chase the Squirrel'), findsOneWidget);
    expect(find.text('Rambling Reel'), findsNothing);
  });

  // Issue #1393: the header count omitted Level, Mixed level, Mixer and
  // Minimum rating, so a collapsed panel read "Filters" while filtering.
  for (final facet in <(String, Dance Function(String), String)>[
    (
      'level',
      (id) => _dance(
        id: id,
        title: 'Leveled $id',
        difficultyLevelId: DifficultyLevel.beginnerId,
      ),
      'facet-row-level',
    ),
    (
      'mixed level',
      (id) => _dance(id: id, title: 'Mixed $id', mixedLevel: true),
      'facet-row-mixed-level',
    ),
    (
      'mixer',
      (id) => _dance(id: id, title: 'Mixer $id', mixer: true),
      'facet-row-mixer',
    ),
    (
      'minimum rating',
      (id) => _dance(id: id, title: 'Rated $id', rating: 4),
      'facet-row-min-rating',
    ),
  ]) {
    testWidgets('Filters header counts the ${facet.$1} facet (#1393)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(facet.$2('a'));
      await repos.dances.create(_dance(id: 'plain', title: 'Plain'));

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();
      expect(find.text('Filters'), findsOneWidget);

      await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
      await _tapVisible(
        tester,
        find
            .descendant(
              of: find.byKey(ValueKey(facet.$3)),
              matching: find.byType(FilterChip),
            )
            .first,
      );
      // Collapse the panel: the count must be readable from the header alone.
      await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));

      expect(find.text('Filters · 1'), findsOneWidget);
    });
  }

  testWidgets(
    'issue #1420: the Tunes facet needs every entered value, tolerates a '
    'dance whose tunes cannot be read, and clears with the other filters',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'a', title: 'Alpha', tunes: const ['Dmaj 6/8']),
      );
      await repos.dances.create(
        _dance(id: 'b', title: 'Bravo', tunes: const ['Dmaj', 'Gmaj']),
      );
      await repos.dances.create(_dance(id: 'c', title: 'Charlie'));
      // Stored text no list can represent (#1347). Searching must neither
      // include this dance nor fail for the readable ones.
      await repos.dances.create(
        _dance(
          id: 'd',
          title: 'Delta',
          tunesSource: const UnreadableTunes('[{"a":'),
        ),
      );

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Alpha', 'Bravo', 'Charlie', 'Delta']);

      await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
      final search = find.byKey(const ValueKey('tunes-facet-search'));

      // One value: any dance with a matching entry, ignoring case.
      await tester.enterText(search, 'dmaj');
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Alpha', 'Bravo']);

      // A second value narrows: AND, not OR. "6/8" is satisfied by the same
      // entry that satisfies "dmaj" in Alpha, and by nothing in Bravo.
      await tester.enterText(search, '6/8');
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Alpha']);

      // Each chip counts toward the Filters badge.
      await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
      expect(find.text('Filters · 2'), findsOneWidget);
      await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));

      await _tapVisible(tester, find.byKey(const ValueKey('clear-filters')));
      expect(_titles(tester), ['Alpha', 'Bravo', 'Charlie', 'Delta']);
    },
  );

  testWidgets('different facets AND together', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'Classic'));
    // contra + t1  → matches; square + t1 → no; contra + no tag → no.
    await repos.dances.create(
      _dance(id: 'a', title: 'Contra With Tag', tagIds: const ['t1']),
    );
    await repos.dances.create(
      _dance(
        id: 'b',
        title: 'Square With Tag',
        form: DanceForm.square,
        tagIds: const ['t1'],
      ),
    );
    await repos.dances.create(_dance(id: 'c', title: 'Contra No Tag'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
    await _tapVisible(tester, find.byKey(const ValueKey('form-contra')));
    await _tapVisible(tester, find.byKey(const ValueKey('tag-t1')));

    expect(_titles(tester), ['Contra With Tag']);
  });

  testWidgets('two tags require all by default; "Any tag" ORs them '
      '(FIND-14)', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'Alpha'));
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't2', name: 'Beta'));
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't3', name: 'Gamma'));
    await repos.dances.create(
      _dance(id: 'a', title: 'Has Alpha', tagIds: const ['t1']),
    );
    await repos.dances.create(
      _dance(id: 'b', title: 'Has Beta', tagIds: const ['t2']),
    );
    await repos.dances.create(
      _dance(id: 'c', title: 'Has Gamma', tagIds: const ['t3']),
    );

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
    await _tapVisible(tester, find.byKey(const ValueKey('tag-t1')));
    await _tapVisible(tester, find.byKey(const ValueKey('tag-t2')));
    expect(_titles(tester), isEmpty, reason: 'no dance has both');

    await _tapVisible(tester, find.text('Any tag'));
    expect(_titles(tester)..sort(), ['Has Alpha', 'Has Beta']);
    expect(find.text('Has Gamma'), findsNothing);
  });

  testWidgets('a choice custom-field facet filters the list', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'diff',
        key: 'difficulty',
        label: 'Difficulty',
        type: CustomFieldType.choice,
        choices: const ['easy', 'hard'],
      ),
    );
    await repos.dances.create(
      _dance(
        id: 'a',
        title: 'Easy One',
        customFields: [CustomFieldValue(fieldId: 'diff', value: 'easy')],
      ),
    );
    await repos.dances.create(
      _dance(
        id: 'b',
        title: 'Hard One',
        customFields: [CustomFieldValue(fieldId: 'diff', value: 'hard')],
      ),
    );

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
    await _tapVisible(tester, find.byKey(const ValueKey('cf-diff-easy')));

    expect(_titles(tester), ['Easy One']);
  });

  testWidgets('relevance sort is offered only for a bare full-text search', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Alpha Chase'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    // No query yet → no relevance option.
    await tester.tap(find.byIcon(Icons.sort));
    await tester.pumpAndSettle();
    expect(find.text('Best match'), findsNothing);
    await tester.tapAt(const Offset(10, 10)); // dismiss the menu
    await tester.pumpAndSettle();

    // A short bare full-text query uses the prefix index and keeps relevance.
    await _search(tester, 'Al');
    await tester.tap(find.byIcon(Icons.sort));
    await tester.pumpAndSettle();
    expect(find.text('Best match'), findsOneWidget);
  });

  // #2294 / #2458: the dance list hands the Advanced search each form's
  // dialect, as the program builder's picker does (collection_picker_test).
  testWidgets('advanced builder names a figure of your own in the dialect of '
      'its form, from the active dialects', (tester) async {
    final repos = openTestRepositories();
    await tester.runAsync(
      () => repos.userGlossary.upsert(
        UserGlossaryEntry(
          id: 'e',
          kindName: UserGlossaryEntryKind.customFigure.name,
          name: 'role1s swoop',
          definition: 'A figure.',
          description: 'Of your own.',
          payload: const {
            'form': 'ecd',
            'template': '{move}',
            'defaultBeats': 8,
            'params': <Object?>[],
          },
          createdAt: DateTime.utc(2026, 10, 16),
        ),
      ),
    );
    final userFigures = UserFiguresController(repos.userGlossary);
    addTearDown(userFigures.dispose);
    unawaited(userFigures.start());
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    final glossary = ValueNotifier(true);
    final custom = ValueNotifier(true);
    // Contra words the first role "larks", English leaves it as it is.
    final dialects = ValueNotifier(
      DialectsByForm({
        DanceForm.contra: Dialect.larksRobins,
        DanceForm.ecd: Dialect.canonical,
      }),
    );
    for (final n in <ChangeNotifier>[glossary, custom, dialects]) {
      addTearDown(n.dispose);
    }
    final renderer = FigureRenderer(contraTaxonomy);
    final inEnglish = renderer.renderFreeText(
      'role1s swoop',
      Dialect.canonical,
    );
    final inContra = renderer.renderFreeText(
      'role1s swoop',
      Dialect.larksRobins,
    );
    expect(inEnglish, isNot(inContra), reason: 'a control: they read apart');

    await _pumpScreen(
      tester,
      repos,
      dialectsByForm: dialects,
      wrap: (child) => ShowGlossaryScope(
        notifier: glossary,
        child: ShowCustomFiguresScope(
          notifier: custom,
          child: UserFiguresScope(controller: userFigures, child: child),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));
    await _tapVisible(tester, find.text('Add'));
    await _tapVisible(tester, find.text('Has figure'));
    final moveField = hasFigureMoveField();
    await tester.ensureVisible(moveField);
    await tester.enterText(moveField, 'swoop');
    await tester.pumpAndSettle();

    final option = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.endsWith('-option-userFigure:e'),
    );
    expect(option, findsOneWidget);
    // Named in English's dialect, though the list's own is contra's.
    expect(
      find.descendant(of: option, matching: find.text(inEnglish)),
      findsOneWidget,
    );
    expect(find.text(inContra), findsNothing);
  });

  testWidgets('advanced builder: add a figure row filters by figure', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'a',
        title: 'Has Petronella',
        figures: [
          Figure(move: 'petronella', params: const {'beats': 16}),
        ],
      ),
    );
    await repos.dances.create(
      _dance(
        id: 'b',
        title: 'Just Swing',
        figures: [
          Figure(move: 'swing', params: const {'beats': 16}),
        ],
      ),
    );

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));
    await _tapVisible(tester, find.text('Add'));
    await _tapVisible(tester, find.text('Has figure'));

    final moveField = hasFigureMoveField();
    await tester.ensureVisible(moveField);
    await tester.enterText(moveField, 'petro');
    await tester.pumpAndSettle();
    await tester.tap(find.text('petronella').last);
    await tester.pumpAndSettle();

    expect(_titles(tester), ['Has Petronella']);

    // Closing Advanced (by opening another tool) keeps the query in force,
    // and its button says so.
    expect(find.text('Advanced (on)'), findsOneWidget);
    await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
    expect(find.text('Advanced (on)'), findsOneWidget);
    expect(_titles(tester), ['Has Petronella']);

    // The Caller's Box (the default online source) has no way to carry the
    // query, so Advanced is greyed out while online, but the query is kept for
    // local search.
    await _tapVisible(
      tester,
      find.byKey(const ValueKey('online-search-enable')),
    );
    expectPanelDisabled(tester, 'advanced-panel');
    await _tapVisible(
      tester,
      find.byKey(const ValueKey('online-search-enable')),
    );
    expect(find.text('Advanced (on)'), findsOneWidget);
    expect(_titles(tester), ['Has Petronella']);
  });

  testWidgets(
    'a full ContraDB page with no total says there may be more; a short one '
    'gives the plain count',
    (tester) async {
      final repos = openTestRepositories();
      String page(int n) {
        final rows = [
          for (var i = 1; i <= n; i++)
            '{"id":$i,"title":"Dance $i","choreographer_name":"",'
                '"formation":"improper"}',
        ].join(',');
        // No `numberMatching`: without the source's total, a full page is all
        // the app knows, so it can only say there may be more.
        return '{"dances":[$rows]}';
      }

      final contraDb = ContraDbOnline(
        searchFetcher: (request) async =>
            request.query == 'full' ? page(20) : page(3),
      );
      await _pumpScreen(tester, repos, contraDbOnline: contraDb);
      await tester.pumpAndSettle();
      // A short window, so the end of the page is off screen and the next page
      // is not fetched: this test is about the count line for a full page.
      await tester.binding.setSurfaceSize(const Size(800, 600));
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('online-search-enable')),
      );
      await tester.tap(find.text('ContraDB'));
      await tester.pumpAndSettle();

      Future<void> search(String text) async {
        await tester.enterText(
          find.byKey(const ValueKey('collection-search-field')),
          text,
        );
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pumpAndSettle();
      }

      await search('full');
      expect(
        find.text(
          'Showing 20 online results. There may be more: scroll down to load them.',
        ),
        findsOneWidget,
      );
      expect(find.text('20 online results'), findsNothing);

      await search('short');
      expect(find.text('3 online results'), findsOneWidget);
      expect(find.textContaining('There may be more'), findsNothing);
    },
  );

  testWidgets(
    'a ContraDB search that left Advanced params out says so after the count',
    (tester) async {
      final repos = openTestRepositories();
      await _pumpScreen(
        tester,
        repos,
        contraDbOnline: _PartlyAppliedContraDb(),
      );
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('online-search-enable')),
      );
      await tester.tap(find.text('ContraDB'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('collection-search-field')),
        'x',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(
        find.text(
          "1 online result \u00b7 Some Advanced conditions don't exist on ContraDB and were left out.",
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('a ContraDB search that stops short of its total says "of N" '
      'without a hint to scroll', (tester) async {
    final repos = openTestRepositories();
    await _pumpScreen(tester, repos, contraDbOnline: _TotalContraDb());
    await tester.pumpAndSettle();
    await _tapVisible(
      tester,
      find.byKey(const ValueKey('online-search-enable')),
    );
    await tester.tap(find.text('ContraDB'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('collection-search-field')),
      'x',
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    expect(
      // This source answers every page with the same row, so paging adds
      // nothing and stops short of the total: no hint to scroll.
      find.text('Showing 1 of 5 online results.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'two short ContraDB pages merged past 20 rows do not claim there may be '
    'more',
    (tester) async {
      final repos = openTestRepositories();
      String page(int from, int n) {
        final rows = [
          for (var i = from; i < from + n; i++)
            '{"id":$i,"title":"Dance $i","choreographer_name":"",'
                '"formation":"improper"}',
        ].join(',');
        return '{"numberMatching":$n,"dances":[$rows]}';
      }

      // An apostrophe is searched in both spellings and the rows merged: 12
      // from each is 24 rows, but neither response filled a page.
      final contraDb = ContraDbOnline(
        searchFetcher: (request) async =>
            request.query.contains('\u2019') ? page(100, 12) : page(1, 12),
      );
      await _pumpScreen(tester, repos, contraDbOnline: contraDb);
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('online-search-enable')),
      );
      await tester.tap(find.text('ContraDB'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('collection-search-field')),
        "Mary's",
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(find.text('24 online results'), findsOneWidget);
      expect(find.textContaining('There may be more'), findsNothing);
    },
  );

  testWidgets(
    'advanced builder: online ContraDB search sends the figure query, alone '
    'and combined with the title text',
    (tester) async {
      final repos = openTestRepositories();
      final requests = <ContraDbSearchRequest>[];
      final contraDb = ContraDbOnline(
        searchFetcher: (request) async {
          requests.add(request);
          return '{"numberMatching":0,"dances":[]}';
        },
      );
      await repos.dances.create(
        _dance(
          id: 'a',
          title: 'Has Petronella',
          figures: [
            Figure(move: 'petronella', params: const {'beats': 8}),
          ],
        ),
      );

      await _pumpScreen(tester, repos, contraDbOnline: contraDb);
      await tester.pumpAndSettle();

      await _tapVisible(
        tester,
        find.byKey(const ValueKey('online-search-enable')),
      );
      await tester.tap(find.text('ContraDB'));
      await tester.pumpAndSettle();
      // ContraDB takes the query, so the tool is open to use while online.
      expect(
        tester
            .widget<ActionChip>(find.byKey(const ValueKey('advanced-panel')))
            .onPressed,
        isNotNull,
      );

      await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));
      await _tapVisible(tester, find.text('Add'));
      await _tapVisible(tester, find.text('Has figure'));
      final moveField = hasFigureMoveField();
      await tester.ensureVisible(moveField);
      await tester.enterText(moveField, 'petro');
      await tester.pumpAndSettle();
      await tester.tap(find.text('petronella').last);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      // The figure condition alone is a complete search; no text is needed.
      expect(requests, hasLength(1));
      expect(requests.single.expression, ['figure', 'petronella']);

      await tester.enterText(
        find.byKey(const ValueKey('collection-search-field')),
        'rendezvous',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      // Text and the figure query must both hold.
      expect(requests.last.expression, [
        'and',
        ['title', 'rendezvous'],
        ['figure', 'petronella'],
      ]);
    },
  );

  testWidgets('advanced builder: add and remove a condition group', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'a', title: 'Alpha'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));

    // Root group only.
    expect(find.byType(AppDropdownField<GroupKind>), findsOneWidget);

    await _tapVisible(tester, find.text('Add'));
    await _tapVisible(tester, find.text('Condition group'));
    expect(find.byType(AppDropdownField<GroupKind>), findsNWidgets(2));

    // The nested group's remove (minus-circle) button.
    await _tapVisible(tester, find.byIcon(Icons.remove_circle_outline).last);
    expect(find.byType(AppDropdownField<GroupKind>), findsOneWidget);
  });

  testWidgets(
    'advanced builder: two "Has tag" rows find dances with both tags',
    (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't2', name: 'energetic'));
      await repos.dances.create(
        _dance(id: 'a', title: 'Both', tagIds: const ['t1', 't2']),
      );
      await repos.dances.create(
        _dance(id: 'b', title: 'Smooth Only', tagIds: const ['t1']),
      );
      await repos.dances.create(
        _dance(id: 'c', title: 'Energetic Only', tagIds: const ['t2']),
      );

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();

      await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));

      final tagDropdowns = find.byWidgetPredicate((w) {
        final key = w.key;
        return w is AppDropdownField<String?> &&
            key is ValueKey<String> &&
            key.value.startsWith('tag-');
      });
      for (final (index, name) in ['smooth', 'energetic'].indexed) {
        await _tapVisible(tester, find.text('Add'));
        await _tapVisible(tester, find.text('Has tag').last);
        await _tapVisible(tester, tagDropdowns.at(index));
        await tester.tap(dropdownEntry(name));
        await tester.pumpAndSettle();
      }

      expect(_titles(tester), ['Both']);
    },
  );

  testWidgets(
    'choosing ContraDB removes tag rows from the Advanced query, greys out '
    '"Has tag", and leaving it puts the rows back',
    (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
      await repos.dances.create(
        _dance(id: 'a', title: 'Smooth', tagIds: const ['t1']),
      );
      final requests = <ContraDbSearchRequest>[];
      final contraDb = ContraDbOnline(
        searchFetcher: (request) async {
          requests.add(request);
          return '{"numberMatching":0,"dances":[]}';
        },
      );
      await _pumpScreen(tester, repos, contraDbOnline: contraDb);
      await tester.pumpAndSettle();

      // A local Advanced query with one tag row.
      await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));
      await _tapVisible(tester, find.text('Add'));
      await _tapVisible(tester, find.text('Has tag').last);
      expect(find.byType(AppDropdownField<String?>), findsOneWidget);
      await _tapVisible(tester, find.byType(AppDropdownField<String?>).first);
      await tester.tap(dropdownEntry('smooth'));
      await tester.pumpAndSettle();

      // Going online with The Caller's Box leaves the query alone: turning
      // online mode off again finds the tag row still there.
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('online-search-enable')),
      );
      expect(
        find.byType(AppDropdownField<String?>),
        findsNothing,
        reason: 'the panel is closed while The Caller\'s Box is the source',
      );
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('online-search-enable')),
      );
      await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));
      expect(
        find.byType(AppDropdownField<String?>),
        findsOneWidget,
        reason: 'The Caller\'s Box has no Advanced panel to clean up',
      );

      // Choosing ContraDB drops the tag row; "Has tag" is greyed out.
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('online-search-enable')),
      );
      await tester.tap(find.text('ContraDB'));
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is AppDropdownField<String?> &&
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('tag-'),
        ),
        findsNothing,
      );
      await _tapVisible(tester, find.text('Add'));
      expect(find.text('Has tag (not available on ContraDB)'), findsOneWidget);
      expect(requests, isEmpty, reason: 'no empty search is sent');

      // Leaving ContraDB (online mode off) restores the row with its tag.
      await tester.tapAt(const Offset(1, 1));
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('online-search-enable')),
      );
      if (find.byType(AppDropdownField<String?>).evaluate().isEmpty) {
        await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));
      }
      expect(find.byType(AppDropdownField<String?>), findsOneWidget);
      expect(find.text('smooth'), findsWidgets);
    },
  );

  testWidgets(
    'an external tag request while on ContraDB leaves online mode and '
    'restores the tag rows',
    (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
      await repos.dances.create(
        _dance(id: 'a', title: 'Smooth', tagIds: const ['t1']),
      );
      final filterController = CollectionFilterController();
      addTearDown(filterController.dispose);
      final contraDb = ContraDbOnline(
        searchFetcher: (_) async => '{"numberMatching":0,"dances":[]}',
      );
      await _pumpScreen(
        tester,
        repos,
        contraDbOnline: contraDb,
        filterController: filterController,
      );
      await tester.pumpAndSettle();

      await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));
      await _tapVisible(tester, find.text('Add'));
      await _tapVisible(tester, find.text('Has tag').last);
      await _tapVisible(tester, find.byType(AppDropdownField<String?>).first);
      await tester.tap(dropdownEntry('smooth'));
      await tester.pumpAndSettle();

      await _tapVisible(
        tester,
        find.byKey(const ValueKey('online-search-enable')),
      );
      await tester.tap(find.text('ContraDB'));
      await tester.pumpAndSettle();

      // A tag tapped elsewhere in the app takes the screen back to the local
      // library; the Advanced query's tag row comes back with it.
      filterController.filterByTag('t1');
      await tester.pumpAndSettle();
      if (find.byType(AppDropdownField<String?>).evaluate().isEmpty) {
        await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));
      }
      expect(find.byType(AppDropdownField<String?>), findsOneWidget);
    },
  );

  testWidgets('clearing the search on ContraDB forgets the removed tag rows', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
    await repos.dances.create(
      _dance(id: 'a', title: 'Smooth', tagIds: const ['t1']),
    );
    final contraDb = ContraDbOnline(
      searchFetcher: (_) async => '{"numberMatching":0,"dances":[]}',
    );
    await _pumpScreen(tester, repos, contraDbOnline: contraDb);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));
    await _tapVisible(tester, find.text('Add'));
    await _tapVisible(tester, find.text('Has tag').last);
    await _tapVisible(tester, find.byType(AppDropdownField<String?>).first);
    await tester.tap(dropdownEntry('smooth'));
    await tester.pumpAndSettle();

    await _tapVisible(
      tester,
      find.byKey(const ValueKey('online-search-enable')),
    );
    await tester.tap(find.text('ContraDB'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('collection-search-field')),
      'x',
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    // Clear the search: the query, and the rows kept for it, are gone.
    await _tapVisible(tester, find.byIcon(Icons.clear));
    await _tapVisible(
      tester,
      find.byKey(const ValueKey('online-search-enable')),
    );
    if (find.byType(AppDropdownField<String?>).evaluate().isEmpty) {
      await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));
    }
    expect(find.byType(AppDropdownField<String?>), findsNothing);
  });

  group('ContraDB scroll paging', () {
    Future<void> openContraDb(
      WidgetTester tester,
      _PagedContraDb contraDb,
    ) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos, contraDbOnline: contraDb);
      await tester.pumpAndSettle();
      // A short window: the first page does not fill it twice over, so the
      // end of the list is off screen until the test scrolls to it.
      await tester.binding.setSurfaceSize(const Size(800, 600));
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('online-search-enable')),
      );
      await tester.tap(find.text('ContraDB'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('collection-search-field')),
        'dance',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
    }

    Future<void> scrollToEnd(WidgetTester tester) async {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -4000));
      await tester.pumpAndSettle();
    }

    // The count line is the first item of the scroll view, so it is only built
    // while the top is in view.
    Future<void> scrollToTop(WidgetTester tester) async {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 8000));
      await tester.pumpAndSettle();
    }

    String of(int shown) =>
        'Showing $shown of 45 online results. Scroll down to load more.';

    testWidgets('scrolling to the end loads the next page, until all are in', (
      tester,
    ) async {
      final contraDb = _PagedContraDb(total: 45);
      await openContraDb(tester, contraDb);

      expect(contraDb.requests, hasLength(1));
      expect(find.text(of(20)), findsOneWidget);
      expect(find.text('Dance 021'), findsNothing);

      await scrollToEnd(tester);
      expect(contraDb.requests.map((r) => r.offset), [0, 20]);
      await scrollToTop(tester);
      expect(find.text(of(40)), findsOneWidget);

      await scrollToEnd(tester);
      expect(contraDb.requests.map((r) => r.offset), [0, 20, 40]);
      await scrollToTop(tester);
      expect(find.text('45 online results'), findsOneWidget);

      await scrollToEnd(tester);
      expect(contraDb.requests, hasLength(3), reason: 'nothing left to ask');
      expect(find.byKey(const ValueKey('online-more-loading')), findsNothing);
    });

    testWidgets('a short result never asks for a second page', (tester) async {
      final contraDb = _PagedContraDb(total: 7);
      await openContraDb(tester, contraDb);
      expect(find.text('7 online results'), findsOneWidget);
      await scrollToEnd(tester);
      expect(contraDb.requests, hasLength(1));
    });

    testWidgets('a failed page shows a retry; retrying loads it', (
      tester,
    ) async {
      var fail = true;
      final contraDb = _PagedContraDb(
        total: 45,
        failWhen: (request) => fail && request.offset == 20,
      );
      await openContraDb(tester, contraDb);

      await scrollToEnd(tester);
      expect(find.byKey(const ValueKey('online-more-retry')), findsOneWidget);
      expect(contraDb.requests.map((r) => r.offset), [0, 20]);

      // Nothing more is asked while the failure stands, and the count line no
      // longer tells the user to scroll: only Try again loads more.
      await scrollToEnd(tester);
      expect(contraDb.requests, hasLength(2));
      await scrollToTop(tester);
      expect(find.text('Showing 20 of 45 online results.'), findsOneWidget);
      await scrollToEnd(tester);

      fail = false;
      await tester.tap(find.byKey(const ValueKey('online-more-retry')));
      await tester.pumpAndSettle();
      expect(contraDb.requests.map((r) => r.offset), [0, 20, 20]);
      expect(find.byKey(const ValueKey('online-more-retry')), findsNothing);
      await scrollToTop(tester);
      expect(find.text(of(40)), findsOneWidget);
    });

    testWidgets('a failed page with no total still says there may be more', (
      tester,
    ) async {
      final contraDb = _PagedContraDb(
        total: 45,
        reportTotal: false,
        failWhen: (request) => request.offset == 20,
      );
      await openContraDb(tester, contraDb);

      await scrollToEnd(tester);
      expect(find.byKey(const ValueKey('online-more-retry')), findsOneWidget);
      await scrollToTop(tester);
      expect(
        find.text('Showing 20 online results. There may be more.'),
        findsOneWidget,
        reason: 'the plain count would read as a complete result',
      );
    });

    testWidgets('a new search starts again from the first page', (
      tester,
    ) async {
      final contraDb = _PagedContraDb(total: 45);
      await openContraDb(tester, contraDb);
      await scrollToEnd(tester);
      expect(contraDb.requests.map((r) => r.offset), [0, 20]);
      await scrollToTop(tester);

      await tester.enterText(
        find.byKey(const ValueKey('collection-search-field')),
        'dances',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(contraDb.requests.map((r) => r.offset), [0, 20, 0]);
      expect(find.text(of(20)), findsOneWidget);
    });

    testWidgets('a new search after a failed page still loads its own page 2', (
      tester,
    ) async {
      final contraDb = _PagedContraDb(
        total: 45,
        failWhen: (request) => request.query == 'dance' && request.offset == 20,
      );
      await openContraDb(tester, contraDb);
      await scrollToEnd(tester);
      expect(find.byKey(const ValueKey('online-more-retry')), findsOneWidget);

      // The search box sits above the list, so the footer stays built while
      // the query is edited. The new search's first page has as many rows as the old list had, so
      // the footer at the end must be rebuilt, not kept (its state asks once).
      await tester.enterText(
        find.byKey(const ValueKey('collection-search-field')),
        'dancer',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await scrollToEnd(tester);

      expect(contraDb.requests.map((r) => '${r.query}@${r.offset}').take(4), [
        'dance@0',
        'dance@20',
        'dancer@0',
        'dancer@20',
      ]);
    });

    testWidgets('a new search while page 2 is in flight still loads page 2', (
      tester,
    ) async {
      final hold = Completer<void>();
      final contraDb = _PagedContraDb(
        total: 45,
        holdWhen: (request) => request.query == 'dance' && request.offset == 20
            ? hold.future
            : null,
      );
      await openContraDb(tester, contraDb);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -4000));
      // The footer's spinner never settles, so advance by hand.
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(contraDb.requests.map((r) => r.offset), [0, 20]);
      await tester.enterText(
        find.byKey(const ValueKey('collection-search-field')),
        'dancer',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      hold.complete(); // the old page lands after its search was replaced
      // The user is still at the end of the list: its footer must ask for the
      // new search's page 2 by itself, with no further scrolling.
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      expect(contraDb.requests.map((r) => '${r.query}@${r.offset}').take(4), [
        'dance@0',
        'dance@20',
        'dancer@0',
        'dancer@20',
      ]);
    });

    testWidgets('clearing the search drops a page still in flight', (
      tester,
    ) async {
      final hold = Completer<void>();
      final contraDb = _PagedContraDb(
        total: 45,
        holdWhen: (request) => request.query == 'dance' && request.offset == 20
            ? hold.future
            : null,
      );
      await openContraDb(tester, contraDb);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -4000));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(contraDb.requests.map((r) => r.offset), [0, 20]);

      await tester.enterText(
        find.byKey(const ValueKey('collection-search-field')),
        '',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      hold.complete(); // lands after the box was cleared
      await tester.pumpAndSettle();

      // The late page must not merge its rows into the cleared list.
      expect(find.textContaining('Dance 0'), findsNothing);
    });
  });

  testWidgets('an "Any figure" row on ContraDB sends ContraDB\'s wildcard', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final requests = <ContraDbSearchRequest>[];
    final contraDb = ContraDbOnline(
      searchFetcher: (request) async {
        requests.add(request);
        return '{"numberMatching":0,"dances":[]}';
      },
    );
    await _pumpScreen(tester, repos, contraDbOnline: contraDb);
    await tester.pumpAndSettle();
    await _tapVisible(
      tester,
      find.byKey(const ValueKey('online-search-enable')),
    );
    await tester.tap(find.text('ContraDB'));
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));
    await _tapVisible(tester, find.text('Add'));
    await _tapVisible(tester, find.text('Has figure'));
    await _tapVisible(tester, find.text('Any figure'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    expect(requests.single.expression, ['figure', '*']);
  });

  testWidgets('advanced builder: add a "then" sequence row', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'a', title: 'Alpha'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const ValueKey('advanced-panel')));
    await _tapVisible(tester, find.text('Add'));
    await _tapVisible(tester, find.text('Sequence (then)'));

    expect(find.text('then'), findsOneWidget);
    expect(find.text('First'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
  });

  testWidgets('by phrase: match figure in A1 returns only dances with that '
      'figure in A1', (tester) async {
    final repos = openTestRepositories();
    // petronella in A1 (first 16-beat figure).
    await repos.dances.create(
      _dance(
        id: 'a',
        title: 'A1 Petronella',
        figures: [
          Figure(move: 'petronella', params: const {'beats': 16}), // A1
          Figure(move: 'swing', params: const {'beats': 16}), // A2
          Figure(move: 'balance', params: const {'beats': 16}), // B1
          Figure(move: 'long_lines', params: const {'beats': 16}), // B2
        ],
      ),
    );
    // petronella in B1, not A1.
    await repos.dances.create(
      _dance(
        id: 'b',
        title: 'B1 Petronella',
        figures: [
          Figure(move: 'swing', params: const {'beats': 16}), // A1
          Figure(move: 'swing', params: const {'beats': 16}), // A2
          Figure(move: 'petronella', params: const {'beats': 16}), // B1
          Figure(move: 'long_lines', params: const {'beats': 16}), // B2
        ],
      ),
    );

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const ValueKey('by-phrase-panel')));
    await _addPhraseMove(tester, 'match-A1-input-0', 'petro', 'petronella');

    expect(_titles(tester), ['A1 Petronella']);
  });

  testWidgets('by phrase: do not match figure in B1 excludes dances with that '
      'figure in B1', (tester) async {
    final repos = openTestRepositories();
    // balance in B1 → should be excluded.
    await repos.dances.create(
      _dance(
        id: 'a',
        title: 'B1 Balance',
        figures: [
          Figure(move: 'petronella', params: const {'beats': 16}), // A1
          Figure(move: 'swing', params: const {'beats': 16}), // A2
          Figure(move: 'balance', params: const {'beats': 16}), // B1
          Figure(move: 'long_lines', params: const {'beats': 16}), // B2
        ],
      ),
    );
    // balance in A1 (not B1) → survives the B1 exclusion.
    await repos.dances.create(
      _dance(
        id: 'b',
        title: 'A1 Balance',
        figures: [
          Figure(move: 'balance', params: const {'beats': 16}), // A1
          Figure(move: 'swing', params: const {'beats': 16}), // A2
          Figure(move: 'petronella', params: const {'beats': 16}), // B1
          Figure(move: 'long_lines', params: const {'beats': 16}), // B2
        ],
      ),
    );

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const ValueKey('by-phrase-panel')));
    await _addPhraseMove(tester, 'exclude-B1-input-0', 'balance', 'balance');

    expect(_titles(tester), ['A1 Balance']);
  });

  testWidgets('by phrase: composes with a full-text query', (tester) async {
    final repos = openTestRepositories();
    for (final (id, title) in [('a', 'Reel Alpha'), ('b', 'Jig Beta')]) {
      await repos.dances.create(
        _dance(
          id: id,
          title: title,
          figures: [
            Figure(move: 'petronella', params: const {'beats': 16}), // A1
            Figure(move: 'swing', params: const {'beats': 16}), // A2
            Figure(move: 'balance', params: const {'beats': 16}), // B1
            Figure(move: 'long_lines', params: const {'beats': 16}), // B2
          ],
        ),
      );
    }

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await _search(tester, 'Reel');
    await _tapVisible(tester, find.byKey(const ValueKey('by-phrase-panel')));
    await _addPhraseMove(tester, 'match-A1-input-0', 'petro', 'petronella');

    // Both have petronella in A1, but only "Reel Alpha" matches the text.
    expect(_titles(tester), ['Reel Alpha']);
  });

  testWidgets('by phrase: clear resets the by-phrase constraint', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'a',
        title: 'A1 Petronella',
        figures: [
          Figure(move: 'petronella', params: const {'beats': 16}), // A1
          Figure(move: 'swing', params: const {'beats': 16}), // A2
        ],
      ),
    );
    await repos.dances.create(_dance(id: 'b', title: 'No Figures'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const ValueKey('by-phrase-panel')));
    await _addPhraseMove(tester, 'match-A1-input-0', 'petro', 'petronella');
    expect(_titles(tester), ['A1 Petronella']);

    await _tapVisible(
      tester,
      find.byTooltip('Clear text, filters, By phrase and Advanced'),
    );

    expect(_titles(tester)..sort(), ['A1 Petronella', 'No Figures']);
    // The chip is gone after clearing.
    expect(
      find.byKey(const ValueKey('match-A1-chip-petronella')),
      findsNothing,
    );
  });

  testWidgets('by phrase: inputs are labeled and reachable for AT', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'a', title: 'A'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const ValueKey('by-phrase-panel')));

    final matchField = find.descendant(
      of: find.byKey(const ValueKey('match-A1-input-0')),
      matching: find.byType(TextField),
    );
    final excludeField = find.descendant(
      of: find.byKey(const ValueKey('exclude-A1-input-0')),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(matchField);

    expect(
      tester.getSemantics(matchField),
      isSemantics(
        label: 'Contains, first phrase (usually A1)',
        isTextField: true,
      ),
    );
    expect(
      tester.getSemantics(excludeField),
      isSemantics(
        label: 'Must not contain, first phrase (usually A1)',
        isTextField: true,
      ),
    );
  });

  testWidgets('shows a no-match message when nothing matches', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await _search(tester, 'nonexistentword');

    expect(find.text('No dances match your search.'), findsOneWidget);
    expect(find.text('0 dances'), findsOneWidget);

    // Offers a way back, worded like the search field's clear button.
    await tester.tap(find.byKey(const ValueKey('collection-no-results-clear')));
    await tester.pumpAndSettle();
    expect(find.text('No dances match your search.'), findsNothing);
    expect(find.text('Chase the Squirrel'), findsOneWidget);
  });

  testWidgets('surfaces a search error without crashing', (tester) async {
    final repos = openTestRepositories(closeOnTearDown: false);
    Future<void>? closing;
    addTearDown(() async {
      // The test deliberately closes the database before searching. If setup
      // fails before that point, close it here; otherwise the in-flight close
      // is already owned by the test body and must not be closed twice.
      if (closing == null) {
        await repos.db.close();
      }
    });
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    // Simulate a backend failure at query time: close the database so the
    // next search throws. (User input can no longer trigger an FTS syntax
    // error now that queries are sanitized, so we fault the store directly.)
    closing = repos.db.close();
    await closing;
    await _search(tester, 'chase');

    expect(
      find.text('Couldn\'t run the search. Nothing was changed. Try again.'),
      findsOneWidget,
    );
    // The stale count is cleared so the live region matches the error state.
    expect(find.text('0 dances'), findsOneWidget);
    expect(find.byType(DanceListTile), findsNothing);
  });

  testWidgets('a failed search offers Retry, and Retry runs it again', (
    tester,
  ) async {
    final db = openWidgetTestDatabase();
    final dances = _FailOnceSearchDances(db, contraTaxonomy);
    final repos = CompendiumRepositories(db, contraTaxonomy, dances: dances);
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    expect(dances.fired, isTrue, reason: 'the injected failure must fire');
    expect(
      find.text('Couldn\'t run the search. Nothing was changed. Try again.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('load-error-retry')));
    await tester.pumpAndSettle();

    expect(
      find.text('Couldn\'t run the search. Nothing was changed. Try again.'),
      findsNothing,
    );
    expect(find.byType(DanceListTile), findsOneWidget);
  });

  testWidgets('punctuation-only query degrades to no-match, not an error', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    // A lone double quote used to be an FTS MATCH syntax error; sanitized
    // queries now match nothing gracefully instead of surfacing an error.
    await _search(tester, '"');

    expect(
      find.text('Couldn\'t run the search. Nothing was changed. Try again.'),
      findsNothing,
    );
    expect(find.text('No dances match your search.'), findsOneWidget);
    expect(find.text('0 dances'), findsOneWidget);
  });

  testWidgets('tapping a dance navigates to its detail screen', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chase the Squirrel'));
    await tester.pumpAndSettle();

    expect(find.byType(DanceDetailScreen), findsOneWidget);
    expect(find.text('Chase the Squirrel'), findsOneWidget);
  });

  // ── Swipe-to-reveal Delete (issue #352) ────────────────────────────────────

  testWidgets(
    'swiping reveals a Delete button; tapping it removes the dance and shows '
    'undo snackbar',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Swipe Me'));
      await repos.dances.create(_dance(id: 'd2', title: 'Stay Here'));

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();

      expect(find.text('Swipe Me'), findsOneWidget);

      // Swipe left to reveal the Delete action; the swipe alone must NOT delete.
      await tester.drag(
        find.byKey(const ValueKey('slidable-d1')),
        const Offset(-300, 0),
      );
      await tester.pumpAndSettle();

      expect(find.text('Swipe Me'), findsOneWidget);
      var stillThere = await repos.dances.getById('d1');
      expect(stillThere, isNotNull);
      expect(stillThere!.deletedAt, isNull);

      // Tapping the revealed Delete button confirms the delete.
      await tester.tap(find.byKey(const ValueKey('slide-delete-d1')));
      await tester.pumpAndSettle();

      // Dance is gone from the list view.
      expect(find.text('Swipe Me'), findsNothing);
      expect(find.text('Stay Here'), findsOneWidget);

      // Undo snackbar appears.
      expect(find.text('"Swipe Me" deleted.'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      // Dance is soft-deleted in storage, not hard-deleted.
      final deleted = await repos.dances.getById('d1', includeDeleted: true);
      expect(deleted, isNotNull);
      expect(deleted!.deletedAt, isNotNull);

      final visible = await repos.dances.listAll();
      expect(visible.where((d) => d.id == 'd1'), isEmpty);
    },
  );

  testWidgets('undo on the revealed-Delete snackbar restores the dance', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Restore Me'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const ValueKey('slidable-d1')),
      const Offset(-300, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('slide-delete-d1')));
    await tester.pumpAndSettle();

    expect(find.text('Undo'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    final dance = await repos.dances.getById('d1');
    expect(dance, isNotNull);
    expect(dance!.deletedAt, isNull);
  });

  // ── Row action menu (⋮, non-swipe) ─────────────────────────────────────────

  testWidgets(
    'row overflow menu Delete removes the dance and shows the undo snackbar',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Menu Delete'));
      await repos.dances.create(_dance(id: 'd2', title: 'Stay Here'));

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();

      // Open the row's ⋮ menu (no swipe) and invoke Delete.
      await tester.tap(find.byKey(const ValueKey('dance-actions-d1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dance-action-delete')));
      await tester.pumpAndSettle();

      // Same delete + undo flow as the swipe.
      expect(find.text('Menu Delete'), findsNothing);
      expect(find.text('Stay Here'), findsOneWidget);
      expect(find.text('"Menu Delete" deleted.'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      // Soft-deleted in storage, not hard-deleted.
      final deleted = await repos.dances.getById('d1', includeDeleted: true);
      expect(deleted, isNotNull);
      expect(deleted!.deletedAt, isNotNull);
    },
  );

  testWidgets('row overflow menu Duplicate adds a "(copy)" to the list', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Copy Me'));

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('dance-actions-d1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dance-action-duplicate')));
    await tester.pumpAndSettle();

    expect(find.text('Copy Me (copy)'), findsOneWidget);
    final all = await repos.dances.listAll();
    expect(all.where((d) => d.title == 'Copy Me (copy)'), isNotEmpty);
  });

  testWidgets('row overflow menu Add to program opens the picker sheet', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Add Me'));
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Friday Night',
        slots: const [],
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    );

    await _pumpScreen(tester, repos);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('dance-actions-d1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dance-action-add-to-program')));
    await tester.pumpAndSettle();

    // The shared add-to-program sheet lists the existing program.
    expect(find.byKey(const ValueKey('program-pick-p1')), findsOneWidget);
    // Modal pickers use a standard drag-handle bottom sheet (no hand-built
    // header/close button) for consistency across the app's picker flows.
    expect(
      tester.widget<BottomSheet>(find.byType(BottomSheet)).showDragHandle,
      isTrue,
    );
    expect(find.byKey(const ValueKey('add-to-program-close')), findsNothing);
  });

  // ── Recently deleted navigation ────────────────────────────────────────────

  testWidgets(
    'recently-deleted button navigates to the RecentlyDeletedScreen',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Any Dance'));

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('recently-deleted')));
      await tester.pumpAndSettle();

      expect(find.text('Recently deleted'), findsOneWidget);
    },
  );

  // ── Delete from detail screen: collection reloads ──────────────────────────

  testWidgets(
    'deleting from the detail screen removes the dance from the collection',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Delete From Detail'));
      await repos.dances.create(_dance(id: 'd2', title: 'Stay Here'));

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();

      // Navigate to the detail screen via the list tile.
      await tester.tap(find.text('Delete From Detail'));
      await tester.pumpAndSettle();

      expect(find.byType(DanceDetailScreen), findsOneWidget);

      // Delete from the detail screen.
      await tapDanceOverflowAction(tester, 'delete-dance');

      // Back on the collection; deleted dance is gone, other dance remains.
      expect(find.text('Delete From Detail'), findsNothing);
      expect(find.text('Stay Here'), findsOneWidget);
    },
  );

  testWidgets(
    'undo on the detail-delete snackbar restores the dance in the collection',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Undo Detail Delete'));

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();

      // Navigate to detail, delete, then undo.
      await tester.tap(find.text('Undo Detail Delete'));
      await tester.pumpAndSettle();

      await tapDanceOverflowAction(tester, 'delete-dance');

      // Dance is gone from the collection (delete took effect).
      expect(find.text('Undo Detail Delete'), findsNothing);
      expect(find.text('"Undo Detail Delete" deleted.'), findsOneWidget);

      // Tap Undo — triggers restore() + onRestored callback → _boot().
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      // Dance reappears in the collection after reload.
      expect(find.text('Undo Detail Delete'), findsOneWidget);

      // Storage confirms restore.
      final dance = await repos.dances.getById('d1');
      expect(dance, isNotNull);
      expect(dance!.deletedAt, isNull);
    },
  );

  group('group by category (tag)', () {
    Future<void> pickCategory(WidgetTester tester, String tagName) async {
      await tester.tap(find.byKey(const ValueKey('collection-group-by')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tagName).last);
      await tester.pumpAndSettle();
    }

    testWidgets('splits results into the selected tag and Other sections', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'Bouncy'));
      await repos.dances.create(
        _dance(id: 'a', title: 'Apple', tagIds: const ['t1']),
      );
      await repos.dances.create(_dance(id: 'b', title: 'Banana'));
      await repos.dances.create(
        _dance(id: 'c', title: 'Cherry', tagIds: const ['t1']),
      );

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();
      // Flat list before grouping: no section headers.
      expect(find.byKey(const ValueKey('group-header-tag')), findsNothing);

      await pickCategory(tester, 'Bouncy');

      // Both sections render, tagged dances first, then "Other".
      expect(find.byKey(const ValueKey('group-header-tag')), findsOneWidget);
      expect(find.byKey(const ValueKey('group-header-other')), findsOneWidget);
      // Rows are partitioned; within each section the active (title) sort holds,
      // and the tagged section precedes Other in the overall tree order.
      expect(_titles(tester), ['Apple', 'Cherry', 'Banana']);
    });

    testWidgets('omits the Other section when every dance carries the tag', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'Bouncy'));
      await repos.dances.create(
        _dance(id: 'a', title: 'Apple', tagIds: const ['t1']),
      );
      await repos.dances.create(
        _dance(id: 'c', title: 'Cherry', tagIds: const ['t1']),
      );

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();
      await pickCategory(tester, 'Bouncy');

      expect(find.byKey(const ValueKey('group-header-tag')), findsOneWidget);
      expect(find.byKey(const ValueKey('group-header-other')), findsNothing);
      expect(_titles(tester), ['Apple', 'Cherry']);
    });

    testWidgets('No grouping returns to the flat list', (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'Bouncy'));
      await repos.dances.create(
        _dance(id: 'a', title: 'Apple', tagIds: const ['t1']),
      );
      await repos.dances.create(_dance(id: 'b', title: 'Banana'));

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();
      await pickCategory(tester, 'Bouncy');
      expect(find.byKey(const ValueKey('group-header-tag')), findsOneWidget);

      // Re-open the menu and clear the grouping.
      await tester.tap(find.byKey(const ValueKey('collection-group-by')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No grouping').last);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('group-header-tag')), findsNothing);
      expect(_titles(tester), ['Apple', 'Banana']);
    });

    testWidgets('section header exposes an accessible label with a count', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'Bouncy'));
      await repos.dances.create(
        _dance(id: 'a', title: 'Apple', tagIds: const ['t1']),
      );
      await repos.dances.create(
        _dance(id: 'c', title: 'Cherry', tagIds: const ['t1']),
      );
      await repos.dances.create(_dance(id: 'b', title: 'Banana'));

      await _pumpScreen(tester, repos);
      await tester.pumpAndSettle();
      await pickCategory(tester, 'Bouncy');

      // The tagged section announces "Bouncy, 2 dances"; Other "Other, 1 dance".
      expect(find.bySemanticsLabel('Bouncy, 2 dances'), findsOneWidget);
      expect(find.bySemanticsLabel('Other, 1 dance'), findsOneWidget);
    });
  });

  group('hidden filters (#1419)', () {
    Future<CompendiumRepositories> seedStatusAndTag() async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'Classic'));
      await repos.dances.create(
        _dance(id: 'd1', title: 'Chase the Squirrel', tagIds: const ['t1']),
      );
      await repos.dances.create(
        _dance(id: 'd2', title: 'Rambling Reel', status: DanceStatus.draft),
      );
      return repos;
    }

    testWidgets('hiding a filter removes its section from the Filters panel', (
      tester,
    ) async {
      final repos = await seedStatusAndTag();
      final hidden = ValueNotifier<Set<String>>({CollectionFacetIds.status});
      addTearDown(hidden.dispose);

      await _pumpScreen(tester, repos, hiddenFacets: hidden);
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));

      expect(find.byKey(const ValueKey('facet-row-status')), findsNothing);
      expect(find.byKey(const ValueKey('facet-row-tags')), findsWidgets);
    });

    testWidgets('hiding a filter that is narrowing the list clears it', (
      tester,
    ) async {
      final repos = await seedStatusAndTag();
      final hidden = ValueNotifier<Set<String>>(const {});
      addTearDown(hidden.dispose);

      await _pumpScreen(tester, repos, hiddenFacets: hidden);
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
      await _tapVisible(tester, find.byKey(const ValueKey('status-draft')));
      expect(find.text('Rambling Reel'), findsOneWidget);
      expect(find.text('Chase the Squirrel'), findsNothing);
      expect(find.text('Filters · 1'), findsOneWidget);

      // The user hides Status in Settings while the Draft chip is selected.
      hidden.value = {CollectionFacetIds.status};
      await tester.pumpAndSettle();

      // No invisible control is left narrowing the list, and the header count
      // no longer counts a filter nobody can see.
      expect(find.text('Chase the Squirrel'), findsOneWidget);
      expect(find.text('Rambling Reel'), findsOneWidget);
      expect(find.byKey(const ValueKey('facet-row-status')), findsNothing);
      expect(find.text('Filters · 1'), findsNothing);
      expect(find.byKey(const ValueKey('clear-filters')), findsNothing);
    });

    testWidgets('showing the filter again does not resurrect the selection', (
      tester,
    ) async {
      final repos = await seedStatusAndTag();
      final hidden = ValueNotifier<Set<String>>(const {});
      addTearDown(hidden.dispose);

      await _pumpScreen(tester, repos, hiddenFacets: hidden);
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
      await _tapVisible(tester, find.byKey(const ValueKey('status-draft')));

      hidden.value = {CollectionFacetIds.status};
      await tester.pumpAndSettle();
      hidden.value = const {};
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('facet-row-status')), findsWidgets);
      expect(find.text('Chase the Squirrel'), findsOneWidget);
      expect(find.text('Rambling Reel'), findsOneWidget);
    });

    testWidgets('a tag chip still filters while Tags is hidden, and the Tags '
        'section stays visible to clear it', (tester) async {
      final repos = await seedStatusAndTag();
      final hidden = ValueNotifier<Set<String>>({CollectionFacetIds.tags});
      addTearDown(hidden.dispose);
      final filterController = CollectionFilterController();
      addTearDown(filterController.dispose);

      await _pumpScreen(
        tester,
        repos,
        hiddenFacets: hidden,
        filterController: filterController,
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byKey(const ValueKey('filters-panel')));
      expect(find.byKey(const ValueKey('facet-row-tags')), findsNothing);

      // The detail page's tag chip goes through this controller, not the panel.
      filterController.filterByTag('t1');
      await tester.pumpAndSettle();

      expect(find.text('Chase the Squirrel'), findsOneWidget);
      expect(find.text('Rambling Reel'), findsNothing);
      expect(find.byKey(const ValueKey('facet-row-tags')), findsWidgets);
      expect(find.byKey(const ValueKey('tag-t1')), findsOneWidget);
    });

    testWidgets('hiding an unrelated filter keeps a tag selection that is '
        'visible only because it is active', (tester) async {
      final repos = await seedStatusAndTag();
      final hidden = ValueNotifier<Set<String>>({CollectionFacetIds.tags});
      addTearDown(hidden.dispose);
      final filterController = CollectionFilterController();
      addTearDown(filterController.dispose);

      await _pumpScreen(
        tester,
        repos,
        hiddenFacets: hidden,
        filterController: filterController,
      );
      await tester.pumpAndSettle();
      filterController.filterByTag('t1');
      await tester.pumpAndSettle();
      expect(find.text('Rambling Reel'), findsNothing);

      // Only *newly* hidden ids are cleared; `tags` was already hidden.
      hidden.value = {CollectionFacetIds.tags, CollectionFacetIds.status};
      await tester.pumpAndSettle();

      expect(find.text('Chase the Squirrel'), findsOneWidget);
      expect(find.text('Rambling Reel'), findsNothing);
    });
  });

  testWidgets('the last dance scrolls clear of the New dance FAB', (
    tester,
  ) async {
    final repos = openTestRepositories();
    for (var i = 0; i < 30; i++) {
      final n = i.toString().padLeft(2, '0');
      await repos.dances.create(_dance(id: 'd$n', title: 'Dance $n'));
    }
    await _pumpScreen(tester, repos);
    // A phone-sized window, so the FAB floats over the list.
    await tester.binding.setSurfaceSize(const Size(400, 800));
    await tester.pumpAndSettle();

    // Fling well past the end, so the list rests at its maximum extent.
    for (var i = 0; i < 5; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pumpAndSettle();
    }

    final lowestRowBottom = tester
        .widgetList<DanceListTile>(find.byType(DanceListTile))
        .map((t) => tester.getRect(find.byWidget(t)).bottom)
        .reduce((a, b) => a > b ? a : b);
    final fab = tester.getRect(find.byKey(const ValueKey('new-dance')));
    expect(lowestRowBottom, lessThanOrEqualTo(fab.top));
  });
}

/// Fails the first search, then behaves normally.
class _FailOnceSearchDances extends DanceRepository {
  _FailOnceSearchDances(super.db, super.taxonomy);

  bool fired = false;

  @override
  Future<List<String>> search(
    DanceFilter filter, {
    SearchSort sort = SearchSort.title,
    SortDirection? direction,
    Dialect? dialect,
    SearchEnrichment? enrichment,
    bool ignoreLeadingArticles = false,
    String? callerFilter,
    bool performedOnly = false,
    bool requireEventDate = false,
    CallingHistoryTracking tracking = CallingHistoryTracking.defaults,
    String? currentProgramId,
  }) {
    if (!fired) {
      fired = true;
      return Future.error(StateError('injected search failure'));
    }
    return super.search(
      filter,
      sort: sort,
      direction: direction,
      dialect: dialect,
      enrichment: enrichment,
      ignoreLeadingArticles: ignoreLeadingArticles,
      callerFilter: callerFilter,
      performedOnly: performedOnly,
      requireEventDate: requireEventDate,
      tracking: tracking,
      currentProgramId: currentProgramId,
    );
  }
}

class _CountingDances extends DanceRepository {
  _CountingDances(super.db, super.taxonomy);

  int loads = 0;

  @override
  Future<List<Dance>> listAll({bool includeDeleted = false}) {
    loads++;
    return super.listAll(includeDeleted: includeDeleted);
  }
}

/// A [ContraDbOnline] whose commit is observable and always fails, so a
/// ContraDB commit of a Caller's Box preview is a visible error.
class _RecordingContraDbOnline extends ContraDbOnline {
  _RecordingContraDbOnline()
    : super(searchFetcher: (_) async => '{"numberMatching":0,"dances":[]}');

  int importCalls = 0;

  @override
  Future<OnlineImportResult> import(
    CompendiumRepositories repos,
    ImportRecordPlan plan, {
    DateTime? now,
    DedupeResolution? ambiguousResolution,
    List<String> defaultTagIds = const [],
  }) async {
    importCalls++;
    throw const UrlFetchException(UrlFetchFailureReason.contraDbEmptyTitle);
  }
}
