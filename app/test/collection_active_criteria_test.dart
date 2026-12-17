// The row of active criteria under the Collection's search tools (#3087):
// each Filters criterion as a removable chip on one line, "+N more" for the
// rest, and Advanced as one chip that opens its editor.
import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/collection_filter_scope.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/sort_ignore_articles_scope.dart';
import 'package:compendium_app/src/screens/dance_list_screen.dart';
import 'package:compendium_app/src/widgets/active_criteria_row.dart';
import 'package:compendium_app/src/widgets/advanced_query_builder.dart';
import 'package:compendium_app/src/widgets/by_phrase_panel.dart';
import 'package:compendium_app/src/widgets/dance_list_tile.dart';

import 'support/l10n_harness.dart';
import 'support/real_fonts.dart';
import 'support/test_repositories.dart';

Dance _dance(
  String id,
  String title, {
  List<String> tagIds = const [],
  String a1 = 'petronella',
}) => Dance(
  id: id,
  title: title,
  authorIds: const [],
  tagIds: tagIds,
  form: DanceForm.contra,
  formation: const Formation(FormationShape.dupleImproper),
  status: DanceStatus.active,
  figures: [
    testFigure(move: a1, params: const {'beats': 16}), // A1
    Figure(move: 'swing', params: const {'beats': 16}), // A2
    Figure(move: 'balance', params: const {'beats': 16}), // B1
    Figure(move: 'long_lines', params: const {'beats': 16}), // B2
  ],
  customFields: const [],
  hook: '',
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

/// A [DanceRepository] whose searches wait on [gate] while [hold] is set, so
/// a test can let a later search finish before an earlier one.
class _GatedSearches extends DanceRepository {
  _GatedSearches(super.db, super.taxonomy, {super.taxonomyForForm});

  bool hold = false;
  Completer<void> gate = Completer<void>();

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
  }) async {
    final wait = hold ? gate.future : null;
    final ids = await super.search(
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
    if (wait != null) await wait;
    return ids;
  }
}

Future<CollectionFilterController> _pumpScreen(
  WidgetTester tester,
  CompendiumRepositories repos, {
  Size size = const Size(1200, 2000),
  double textScale = 1,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(dialect.dispose);
  final theme = ValueNotifier<AppThemeSelection>(AppThemeSelection.system);
  addTearDown(theme.dispose);
  final customThemes = CustomThemesController(repos.settings);
  await customThemes.load();
  addTearDown(customThemes.dispose);
  final ignoreArticles = ValueNotifier<bool>(true);
  addTearDown(ignoreArticles.dispose);
  final filter = CollectionFilterController();
  addTearDown(filter.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: RepositoriesScope(
          repositories: repos,
          child: AppThemeScope(
            notifier: theme,
            child: CustomThemesScope(
              controller: customThemes,
              child: ActiveDialectScope(
                notifier: dialect,
                child: SortIgnoreArticlesScope(
                  notifier: ignoreArticles,
                  child: CollectionFilterScope(
                    controller: filter,
                    child: child!,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      home: const DanceListScreen(),
    ),
  );
  await tester.pumpAndSettle();
  return filter;
}

DanceListCommands _list(WidgetTester tester) =>
    tester.state(find.byType(DanceListScreen)) as DanceListCommands;

Set<String> _listedIds(WidgetTester tester) => {
  for (final tile in tester.widgetList<DanceListTile>(
    find.byType(DanceListTile),
  ))
    tile.entry.dance.id,
};

Finder _criterion(String id) => find.byKey(ValueKey('criterion-$id'));

String _fieldText(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const ValueKey('collection-search-field')))
    .controller!
    .text;

Future<void> _seedTags(CompendiumRepositories repos) async {
  for (final (id, name) in [
    ('t1', 'Workshop'),
    ('t2', 'Easy'),
    ('t3', 'Gala'),
  ]) {
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: id, name: name));
  }
}

/// Text "Lantern", the tag Easy, By phrase "petronella in A1", and an
/// Advanced group nested inside the root: "any of Gala, or a tag nobody has".
CollectionPanelState _builtSearch() {
  final byPhrase = ByPhraseSelections();
  byPhrase.match['A1'] = ['petronella'];
  final facets = FacetSelections()..setTag('t2', selected: true);
  return CollectionPanelState(
    text: 'Lantern',
    facets: facets,
    byPhrase: byPhrase,
    advanced: BuilderGroup(
      children: [
        BuilderGroup(
          kind: GroupKind.any,
          children: [
            BuilderTag(tagId: 't3'),
            BuilderTag(tagId: 'nobody'),
          ],
        ),
      ],
    ),
  );
}

void main() {
  setUp(rootBundle.clear);

  testWidgets('a tag followed from a dance is named without opening Filters, '
      'and its chip removes only that tag', (tester) async {
    final repos = openTestRepositories();
    await _seedTags(repos);
    // Each dance but the first fails exactly one part of the search.
    await repos.dances.create(
      _dance('d1', 'Lantern Waltz', tagIds: ['t1', 't2', 't3']),
    );
    await repos.dances.create(
      _dance('d2', 'Lantern Reel', tagIds: ['t2', 't3']), // not Workshop
    );
    await repos.dances.create(
      _dance('d3', 'Lantern Jig', tagIds: ['t1', 't2']), // not Advanced
    );
    await repos.dances.create(
      _dance('d4', 'Lantern Swing', tagIds: ['t1', 't2', 't3'], a1: 'swing'),
    ); // not By phrase
    await repos.dances.create(
      _dance('d5', 'Other Dance', tagIds: ['t1', 't2', 't3']), // not text
    );
    await repos.dances.create(
      _dance('d6', 'Lantern Hall', tagIds: ['t1', 't3']), // not Easy
    );
    final filter = await _pumpScreen(tester, repos);
    _list(tester).applyPanelState(_builtSearch());
    await tester.pumpAndSettle();
    expect(_listedIds(tester), {'d1', 'd2'});

    filter.filterByTag('t1');
    await tester.pumpAndSettle();
    expect(_listedIds(tester), {'d1'});

    // Named in the row, with Filters closed.
    expect(find.byKey(const ValueKey('facet-row-tags')), findsNothing);
    expect(
      find.descendant(
        of: _criterion('tag-t1'),
        matching: find.text('Tag: Workshop'),
      ),
      findsOneWidget,
    );
    expect(_criterion('tag-t2'), findsOneWidget);
    expect(find.byKey(const ValueKey('criteria-advanced')), findsOneWidget);

    await tester.tap(_criterion('tag-t1'));
    await tester.pumpAndSettle();

    expect(_listedIds(tester), {'d1', 'd2'});
    expect(_criterion('tag-t1'), findsNothing);
    expect(_fieldText(tester), 'Lantern');
    expect(
      find.descendant(
        of: _criterion('tag-t2'),
        matching: find.text('Tag: Easy'),
      ),
      findsOneWidget,
    );
    expect(find.text('Filters · 1'), findsOneWidget);
    expect(find.text('By phrase · 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('criteria-by-phrase')), findsOneWidget);
    expect(find.text('Advanced (on)'), findsOneWidget);
    expect(find.byKey(const ValueKey('criteria-advanced')), findsOneWidget);
  });

  testWidgets('By phrase is one chip that opens its panel; removing a filter '
      'announces it and leaves By phrase as it was', (tester) async {
    final semantics = tester.ensureSemantics();
    final repos = openTestRepositories();
    await _seedTags(repos);
    await repos.dances.create(
      _dance('d1', 'Lantern Waltz', tagIds: ['t1', 't2', 't3']),
    );
    await repos.dances.create(
      _dance('d4', 'Lantern Swing', tagIds: ['t2', 't3'], a1: 'swing'),
    );
    await _pumpScreen(tester, repos);
    final search = _builtSearch();
    search.byPhrase.exclude['B2'] = ['petronella'];
    search.facets.setTag('t1', selected: true);
    _list(tester).applyPanelState(search);
    await tester.pumpAndSettle();
    expect(_listedIds(tester), {'d1'});

    // One chip for the whole of By phrase, after the filters, never split.
    final byPhrase = find.byKey(const ValueKey('criteria-by-phrase'));
    expect(byPhrase, findsOneWidget);
    expect(
      find.descendant(of: byPhrase, matching: find.text('By phrase')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('By phrase search is on. Edit it'),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(byPhrase).dx,
      greaterThan(tester.getTopLeft(_criterion('tag-t2')).dx),
    );
    expect(find.byType(InputChip), findsNWidgets(2));

    final announcements = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
      SystemChannels.accessibility,
      (message) async {
        final data = (message as Map)['data'] as Map;
        if (data['message'] case final String text) announcements.add(text);
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<dynamic>(
            SystemChannels.accessibility,
            null,
          ),
    );
    expect(find.bySemanticsLabel('Remove Tag: Workshop'), findsOneWidget);
    await tester.tap(_criterion('tag-t1'));
    await tester.pumpAndSettle();
    expect(announcements, ['Tag: Workshop removed']);
    expect(_listedIds(tester), {'d1'});
    expect(find.text('By phrase · 2'), findsOneWidget);
    expect(byPhrase, findsOneWidget);

    expect(find.byType(ByPhrasePanel), findsNothing);
    await tester.tap(byPhrase);
    await tester.pumpAndSettle();
    expect(find.byType(ByPhrasePanel), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a chip with symbols is spelled out for screen readers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Lantern Waltz'));
    await _pumpScreen(tester, repos);
    final facets = FacetSelections()
      ..minRating = 3
      ..setTempo(min: 100, max: 120);
    _list(tester).applyPanelState(CollectionPanelState(facets: facets));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: _criterion('min-rating'),
        matching: find.text('Minimum rating: ≥3★'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Remove Minimum rating: at least 3 stars'),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _criterion('tempo'),
        matching: find.text('Tempo: 100–120 BPM'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Remove Tempo: 100 to 120 BPM'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('a tag followed from a dance leads the row at 360dp, ahead of '
      'filters already on, so it is not folded away', (tester) async {
    await loadBundledFonts(tester);
    final repos = openTestRepositories();
    await _seedTags(repos);
    await repos.dances.create(
      _dance('d1', 'Lantern Waltz', tagIds: ['t1', 't2']),
    );
    final filter = await _pumpScreen(tester, repos, size: const Size(360, 800));
    final facets = FacetSelections()
      ..forms.add(DanceForm.contra)
      ..formations.add(FormationShape.dupleImproper)
      ..statuses.add(DanceStatus.active)
      ..setTag('t2', selected: true);
    _list(tester).applyPanelState(CollectionPanelState(facets: facets));
    await tester.pumpAndSettle();

    filter.filterByTag('t1');
    await tester.pumpAndSettle();
    final chip = _criterion('tag-t1');
    expect(chip, findsOneWidget);
    expect(tester.getTopLeft(chip).dx, 16);
    expect(find.byKey(const ValueKey('criteria-more')), findsOneWidget);

    // Removed, then picked again by hand in Filters: it no longer leads.
    Future<void> pickByHand(String key) async {
      final filters = find.byKey(const ValueKey('filters-panel'));
      await tester.tap(filters);
      await tester.pumpAndSettle();
      final tag = find.byKey(ValueKey(key));
      await tester.ensureVisible(tag);
      await tester.pumpAndSettle();
      await tester.tap(tag);
      await tester.pumpAndSettle();
      await tester.ensureVisible(filters);
      await tester.pumpAndSettle();
      await tester.tap(filters);
      await tester.pumpAndSettle();
    }

    await tester.tap(chip);
    await tester.pumpAndSettle();
    await pickByHand('tag-t1');
    expect(tester.getTopLeft(_criterion('form-contra')).dx, 16);

    // Followed again, then the whole search cleared: picked by hand
    // afterwards, it does not lead either.
    filter.filterByTag('t2');
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_criterion('tag-t2')).dx, 16);
    await tester.tap(
      find.byTooltip('Clear text, filters, By phrase and Advanced'),
    );
    await tester.pumpAndSettle();
    await pickByHand('form-contra');
    await pickByHand('tag-t2');
    expect(tester.getTopLeft(_criterion('form-contra')).dx, 16);
  });

  testWidgets('at 360dp several criteria stay on one line, filling it, with '
      'the right "+N more", which opens Filters', (tester) async {
    await loadBundledFonts(tester);
    final repos = openTestRepositories();
    final names = [
      'Workshop',
      'Easy',
      'Gala',
      'Contra corners',
      'Big set',
      'Family dance',
    ];
    for (var i = 0; i < names.length; i++) {
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't$i', name: names[i]));
    }
    await repos.dances.create(
      _dance('d1', 'Everything', tagIds: [for (var i = 0; i < 6; i++) 't$i']),
    );
    await repos.dances.create(_dance('d2', 'Nothing'));
    await _pumpScreen(tester, repos, size: const Size(360, 800));
    final facets = FacetSelections();
    for (var i = 0; i < names.length; i++) {
      facets.setTag('t$i', selected: true);
    }
    _list(tester).applyPanelState(CollectionPanelState(facets: facets));
    await tester.pumpAndSettle();
    expect(_listedIds(tester), {'d1'});

    final shown = [
      for (var i = 0; i < names.length; i++)
        if (_criterion('tag-t$i').evaluate().isNotEmpty) i,
    ];
    final more = find.byKey(const ValueKey('criteria-more'));
    expect(more, findsOneWidget);
    expect(shown, isNotEmpty);
    // In order, and "+N more" counts exactly the rest.
    expect(shown, [for (var i = 0; i < shown.length; i++) i]);
    expect(
      find.descendant(
        of: more,
        matching: find.text('+${names.length - shown.length} more'),
      ),
      findsOneWidget,
    );
    // One line: every chip at the same height, the last ending flush with
    // the row's 16dp gutter.
    final row = find.byKey(const ValueKey('criteria-row'));
    final tops = {
      for (final i in shown) tester.getTopLeft(_criterion('tag-t$i')).dy,
      tester.getTopLeft(more).dy,
    };
    expect(tops, hasLength(1));
    expect(tester.getTopLeft(_criterion('tag-t0')).dx, 16);
    expect(tester.getTopRight(more).dx, closeTo(360 - 16, 0.5));
    expect(tester.getSize(row).height, lessThan(60));

    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('facet-row-tags')), findsWidgets);
  });

  testWidgets('Advanced is one chip that opens its editor', (tester) async {
    final repos = openTestRepositories();
    await _seedTags(repos);
    await repos.dances.create(_dance('d1', 'Lantern Waltz', tagIds: ['t3']));
    await _pumpScreen(tester, repos, size: const Size(360, 800));
    _list(
      tester,
    ).applyPanelState(CollectionPanelState(advanced: _builtSearch().advanced));
    await tester.pumpAndSettle();

    expect(find.byType(InputChip), findsNothing);
    final chip = find.byKey(const ValueKey('criteria-advanced'));
    expect(chip, findsOneWidget);
    expect(find.byType(AdvancedQueryBuilder), findsNothing);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.byType(AdvancedQueryBuilder), findsOneWidget);
  });

  testWidgets('with no filters the row takes no space; zero results still '
      'offer the way back', (tester) async {
    final repos = openTestRepositories();
    await _seedTags(repos);
    await repos.dances.create(_dance('d1', 'Lantern Waltz', tagIds: ['t1']));
    await repos.dances.create(_dance('d2', 'Other Dance'));
    await _pumpScreen(tester, repos, size: const Size(360, 800));

    expect(tester.getSize(find.byType(ActiveCriteriaRow)).height, 0);
    expect(find.byKey(const ValueKey('criteria-row')), findsNothing);

    final facets = FacetSelections()..setTag('t2', selected: true);
    _list(tester).applyPanelState(CollectionPanelState(facets: facets));
    await tester.pumpAndSettle();
    expect(_listedIds(tester), isEmpty);
    expect(_criterion('tag-t2'), findsOneWidget);
    final back = find.byKey(const ValueKey('collection-no-results-clear'));
    await tester.ensureVisible(back);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(_listedIds(tester), {'d1', 'd2'});
    expect(tester.getSize(find.byType(ActiveCriteriaRow)).height, 0);
  });

  testWidgets('the field\'s clear resets the whole search, and a search '
      'still running cannot bring the cleared filters back', (tester) async {
    final db = openWidgetTestDatabase();
    final dances = _GatedSearches(
      db,
      shippedTaxonomies.anyForm,
      taxonomyForForm: shippedTaxonomies.forForm,
    );
    final repos = CompendiumRepositories(
      db,
      shippedTaxonomies.anyForm,
      taxonomyForForm: shippedTaxonomies.forForm,
      dances: dances,
    );
    await _seedTags(repos);
    await repos.dances.create(
      _dance('d1', 'Lantern Waltz', tagIds: ['t1', 't2', 't3']),
    );
    await repos.dances.create(_dance('d2', 'Other Dance'));
    await _pumpScreen(tester, repos);

    // The filtered search is held while the clear's own search finishes.
    dances.hold = true;
    _list(tester).applyPanelState(_builtSearch());
    await tester.pump();
    dances.hold = false;
    final clear = find.byTooltip('Clear text, filters, By phrase and Advanced');
    expect(clear, findsOneWidget);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    dances.gate.complete();
    await tester.pumpAndSettle();

    expect(_listedIds(tester), {'d1', 'd2'});
    expect(_fieldText(tester), isEmpty);
    expect(find.byType(InputChip), findsNothing);
    expect(find.byKey(const ValueKey('criteria-advanced')), findsNothing);
    expect(find.text('Filters'), findsOneWidget);
    expect(find.text('By phrase'), findsOneWidget);
    expect(find.text('Advanced'), findsOneWidget);
  });

  testWidgets('removing a chip leaves a loaded saved search as it was saved', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _seedTags(repos);
    await repos.dances.create(
      _dance('d1', 'Lantern Waltz', tagIds: ['t1', 't2']),
    );
    final facets = FacetSelections()
      ..setTag('t1', selected: true)
      ..setTag('t2', selected: true);
    final saved = SavedSearch(
      id: 's1',
      name: 'Workshop and easy',
      spec: SavedSearchSpec.fromPanelState(
        CollectionPanelState(facets: facets),
        today: DateTime.utc(2026, 1, 1),
      ).value!,
    );
    await SavedSearchRepository(repos.settings).save(saved);
    Future<Object?> stored() => repos.settings.get('${savedSearchKeyPrefix}s1');
    final before = await stored();
    expect(before, isNotNull);
    await _pumpScreen(tester, repos);
    // Loaded through the search field's dropdown, as a user loads one.
    await tester.tap(find.byKey(const ValueKey('collection-search-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('saved-search-row-s1')));
    await tester.pumpAndSettle();
    expect(_listedIds(tester), {'d1'});
    expect(_criterion('tag-t1'), findsOneWidget);

    await tester.tap(_criterion('tag-t1'));
    await tester.pumpAndSettle();
    expect(_criterion('tag-t1'), findsNothing);
    expect(_criterion('tag-t2'), findsOneWidget);
    expect(await stored(), before);
    // Still the loaded search, now changed from it: Update is offered, not
    // done.
    await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<PopupMenuItem<Object>>(
            find.byKey(const ValueKey('saved-search-update')),
          )
          .enabled,
      isTrue,
    );
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byTooltip('Clear text, filters, By phrase and Advanced'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(InputChip), findsNothing);
    expect(await stored(), before);
  });

  testWidgets('removing the focused chip moves focus to the next one, then to '
      'the Filters button', (tester) async {
    final repos = openTestRepositories();
    await _seedTags(repos);
    await repos.dances.create(
      _dance('d1', 'Lantern Waltz', tagIds: ['t1', 't2']),
    );
    await _pumpScreen(tester, repos);
    final facets = FacetSelections()
      ..setTag('t1', selected: true)
      ..setTag('t2', selected: true);
    _list(tester).applyPanelState(CollectionPanelState(facets: facets));
    await tester.pumpAndSettle();

    FocusNode focusOf(Finder chip) => Focus.of(
      tester.element(
        find.descendant(of: chip, matching: find.byType(Text)).first,
      ),
    );
    focusOf(_criterion('tag-t1')).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_criterion('tag-t1'), findsNothing);
    expect(focusOf(_criterion('tag-t2')).hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(InputChip), findsNothing);
    final filters = find.byKey(const ValueKey('filters-panel'));
    expect(
      Focus.of(
        tester.element(
          find.descendant(of: filters, matching: find.byType(Text)).first,
        ),
      ).hasFocus,
      isTrue,
    );
  });

  for (final (width, phrase, chevrons) in [
    (360.0, true, false),
    (360.0, false, false),
    (412.0, false, true),
  ]) {
    testWidgets('at ${width}dp and default text, with By phrase '
        '${phrase ? 'on' : 'off'}, the tools share one row '
        '${chevrons ? 'with' : 'without'} their chevrons', (tester) async {
      await loadBundledFonts(tester);
      final repos = openTestRepositories();
      await _seedTags(repos);
      await repos.dances.create(
        _dance('d1', 'Lantern Waltz', tagIds: ['t1', 't2', 't3']),
      );
      await _pumpScreen(tester, repos, size: Size(width, 800));
      final search = _builtSearch();
      if (!phrase) search.byPhrase.match.clear();
      search.facets
        ..setTag('t1', selected: true)
        ..setTag('t3', selected: true);
      _list(tester).applyPanelState(search);
      await tester.pumpAndSettle();

      expect(find.text('Filters · 3'), findsOneWidget);
      expect(find.text(phrase ? 'By phrase · 1' : 'By phrase'), findsOneWidget);
      expect(find.text('Advanced (on)'), findsOneWidget);
      final tools = [
        find.byKey(const ValueKey('filters-panel')),
        find.byKey(const ValueKey('by-phrase-panel')),
        find.byKey(const ValueKey('advanced-panel')),
        find.byKey(const ValueKey('online-search-enable')),
      ];
      for (final tool in tools.take(3)) {
        expect(
          find.descendant(of: tool, matching: find.byIcon(Icons.expand_more)),
          chevrons ? findsOneWidget : findsNothing,
        );
      }
      final rects = [for (final tool in tools) tester.getRect(tool)];
      expect({for (final r in rects) r.center.dy}, hasLength(1));
      for (var i = 1; i < rects.length; i++) {
        expect(rects[i].left, greaterThan(rects[i - 1].left));
      }
    });
  }
}
