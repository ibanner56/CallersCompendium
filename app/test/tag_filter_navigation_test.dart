import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/collection_filter_scope.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/require_performed_for_history_scope.dart';
import 'package:compendium_app/src/screens/app_shell.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/screens/tag_manager_screen.dart';
import 'package:compendium_app/src/widgets/dance_list_tile.dart';
import 'package:compendium_app/src/update/update_controller.dart';
import 'package:compendium_app/src/update/update_scope.dart';
import 'package:compendium_app/src/update/update_service.dart';

import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

Dance _dance({
  required String id,
  required String title,
  List<String> tagIds = const [],
  DanceStatus status = DanceStatus.active,
}) => Dance(
  id: id,
  title: title,
  authorIds: const [],
  tagIds: tagIds,
  form: DanceForm.contra,
  formation: const Formation(FormationShape.dupleImproper),
  status: status,
  figures: const [],
  customFields: const [],
  hook: '',
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

Future<void> _pumpShell(
  WidgetTester tester,
  CompendiumRepositories repos, {
  required Size size,
  ValueNotifier<CollectionFilterController>? filters,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(dialect.dispose);
  final theme = ValueNotifier<AppThemeSelection>(AppThemeSelection.system);
  addTearDown(theme.dispose);
  final requirePerformed = ValueNotifier<bool>(false);
  addTearDown(requirePerformed.dispose);
  final customThemes = CustomThemesController(repos.settings);
  await customThemes.load();
  addTearDown(customThemes.dispose);
  final updateController = UpdateController(
    repos.settings,
    service: UpdateService(fetcher: (_, {client}) async => null),
  );
  addTearDown(updateController.dispose);
  final filterController = CollectionFilterController();
  addTearDown(filterController.dispose);
  final filterOwner = filters ?? ValueNotifier(filterController);
  if (filters == null) addTearDown(filterOwner.dispose);

  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: UpdateScope(
          controller: updateController,
          child: AppThemeScope(
            notifier: theme,
            child: CustomThemesScope(
              controller: customThemes,
              child: ActiveDialectScope(
                notifier: dialect,
                child: RequirePerformedForHistoryScope(
                  notifier: requirePerformed,
                  // Wired above the root navigator (as in main.dart) so a tag
                  // chip on a pushed detail route can reach it.
                  child: ValueListenableBuilder<CollectionFilterController>(
                    valueListenable: filterOwner,
                    child: child!,
                    builder: (_, controller, child) => CollectionFilterScope(
                      controller: controller,
                      child: child!,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      home: const AppShell(),
    ),
  );
  await tester.pumpAndSettle();
}

List<String> _listedTitles(WidgetTester tester) => tester
    .widgetList<DanceListTile>(find.byType(DanceListTile))
    .map((t) => t.entry.title)
    .toList();

Future<void> _openDetail(WidgetTester tester, String title) async {
  await tester.tap(find.text(title).first);
  await tester.pumpAndSettle();
}

/// The tag chip *inside the detail view* (scoped so it never matches the
/// still-mounted list rows, whose chips share the same id-based key).
Finder _detailTagChip(String tagId) => find.descendant(
  of: find.byType(DanceDetailScreen),
  matching: find.byKey(ValueKey('tag-filter-chip-$tagId')),
);

Future<void> _tapDetailTagChip(WidgetTester tester, String tagId) async {
  final chip = _detailTagChip(tagId);
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

void main() {
  setUp(rootBundle.clear);

  testWidgets('replacing the filter controller accepts its first request', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't2', name: 'energetic'));
    await repos.dances.create(
      _dance(id: 'd1', title: 'Both', tagIds: const ['t1', 't2']),
    );
    await repos.dances.create(
      _dance(id: 'd2', title: 'Smooth', tagIds: const ['t1']),
    );
    final first = CollectionFilterController();
    final second = CollectionFilterController();
    final owner = ValueNotifier(first);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    addTearDown(owner.dispose);
    await _pumpShell(
      tester,
      repos,
      size: const Size(1300, 1400),
      filters: owner,
    );
    first.filterByTag('t1');
    await tester.pumpAndSettle();
    expect(_listedTitles(tester).toSet(), {'Both', 'Smooth'});
    owner.value = second;
    await tester.pumpAndSettle();
    second.filterByTag('t2');
    await tester.pumpAndSettle();
    expect(_listedTitles(tester), ['Both']);
    expect(find.text('Filters · 2'), findsOneWidget);
  });

  testWidgets(
    'narrow: tapping a tag on a pushed dance detail pops back and filters '
    'the Collection to that tag',
    (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't2', name: 'energetic'));
      await repos.dances.create(
        _dance(id: 'd1', title: 'Smooth One', tagIds: const ['t1']),
      );
      await repos.dances.create(
        _dance(id: 'd2', title: 'Smooth Two', tagIds: const ['t1']),
      );
      await repos.dances.create(
        _dance(id: 'd3', title: 'Energetic Three', tagIds: const ['t2']),
      );

      await _pumpShell(tester, repos, size: const Size(500, 1400));

      expect(_listedTitles(tester).toSet(), {
        'Smooth One',
        'Smooth Two',
        'Energetic Three',
      });

      await _openDetail(tester, 'Smooth One');
      expect(find.byType(DanceDetailScreen), findsOneWidget);
      await _tapDetailTagChip(tester, 't1');

      // Popped back to the Collection list, filtered to 'smooth'.
      expect(find.byType(DanceDetailScreen), findsNothing);
      expect(_listedTitles(tester).toSet(), {'Smooth One', 'Smooth Two'});
      expect(find.text('Filters · 1'), findsOneWidget);
    },
  );

  testWidgets(
    'wide: tapping a tag in the embedded detail pane filters the list pane',
    (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't2', name: 'energetic'));
      await repos.dances.create(
        _dance(id: 'd1', title: 'Smooth One', tagIds: const ['t1']),
      );
      await repos.dances.create(
        _dance(id: 'd2', title: 'Smooth Two', tagIds: const ['t1']),
      );
      await repos.dances.create(
        _dance(id: 'd3', title: 'Energetic Three', tagIds: const ['t2']),
      );

      await _pumpShell(tester, repos, size: const Size(1300, 1400));

      await _openDetail(tester, 'Smooth One');
      expect(find.byType(DanceDetailScreen), findsOneWidget);
      await _tapDetailTagChip(tester, 't1');

      // List pane is filtered; the detail pane still shows the selected dance.
      expect(_listedTitles(tester).toSet(), {'Smooth One', 'Smooth Two'});
      expect(find.text('Filters · 1'), findsOneWidget);
    },
  );

  testWidgets('the tag filter is clearable, restoring the full list', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
    await repos.dances.create(
      _dance(id: 'd1', title: 'Smooth One', tagIds: const ['t1']),
    );
    await repos.dances.create(_dance(id: 'd2', title: 'Untagged Two'));

    await _pumpShell(tester, repos, size: const Size(500, 1400));

    await _openDetail(tester, 'Smooth One');
    await _tapDetailTagChip(tester, 't1');
    expect(_listedTitles(tester), ['Smooth One']);

    // Open the Filters panel and clear — the full list returns.
    await tester.tap(find.byKey(const ValueKey('filters-panel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('clear-filters')));
    await tester.pumpAndSettle();
    expect(_listedTitles(tester).toSet(), {'Smooth One', 'Untagged Two'});
  });

  testWidgets('filtering by a tag with no other dances shows only that dance', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'unique'));
    await repos.dances.create(
      _dance(id: 'd1', title: 'Lonely Dance', tagIds: const ['t1']),
    );
    await repos.dances.create(_dance(id: 'd2', title: 'Other Dance'));

    await _pumpShell(tester, repos, size: const Size(500, 1400));

    await _openDetail(tester, 'Lonely Dance');
    await _tapDetailTagChip(tester, 't1');

    expect(_listedTitles(tester), ['Lonely Dance']);
    expect(find.text('1 dance'), findsOneWidget);
  });

  testWidgets(
    'a tag whose name has special characters filters by id, not by text',
    (tester) async {
      const trickyName = "O'Neil & <b> 50% \"quote\"";
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: trickyName));
      await repos.dances.create(
        _dance(id: 'd1', title: 'Tagged Dance', tagIds: const ['t1']),
      );
      await repos.dances.create(_dance(id: 'd2', title: 'Plain Dance'));

      await _pumpShell(tester, repos, size: const Size(500, 1400));

      await _openDetail(tester, 'Tagged Dance');
      // The chip renders the special-character name literally.
      expect(
        find.descendant(
          of: find.byType(DanceDetailScreen),
          matching: find.text(trickyName),
        ),
        findsOneWidget,
      );
      await _tapDetailTagChip(tester, 't1');

      expect(_listedTitles(tester), ['Tagged Dance']);
    },
  );

  testWidgets('tapping a tag chip on a list row filters in place', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
    await repos.dances.create(
      _dance(id: 'd1', title: 'Smooth One', tagIds: const ['t1']),
    );
    await repos.dances.create(_dance(id: 'd2', title: 'Untagged Two'));

    // Wide layout keeps the list pane visible while filtering.
    await _pumpShell(tester, repos, size: const Size(1300, 1400));

    expect(_listedTitles(tester).toSet(), {'Smooth One', 'Untagged Two'});
    final rowChip = find.descendant(
      of: find.byType(DanceListTile),
      matching: find.byKey(const ValueKey('tag-filter-chip-t1')),
    );
    await tester.tap(rowChip.first);
    await tester.pumpAndSettle();
    expect(_listedTitles(tester), ['Smooth One']);
  });

  testWidgets(
    'the Untagged chip lists untagged dances and unions with a tag; a tag '
    'chip tapped on a dance keeps it (#1422, FIND-14)',
    (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't2', name: 'energetic'));
      await repos.dances.create(
        _dance(id: 'd1', title: 'Smooth One', tagIds: const ['t1']),
      );
      await repos.dances.create(_dance(id: 'd2', title: 'Plain Two'));
      await repos.dances.create(
        _dance(id: 'd3', title: 'Energetic Three', tagIds: const ['t2']),
      );

      await _pumpShell(tester, repos, size: const Size(500, 1400));

      await tester.tap(find.byKey(const ValueKey('filters-panel')));
      await tester.pumpAndSettle();
      Future<void> tapChip(String key) async {
        final chip = find.byKey(ValueKey(key));
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
      }

      await tapChip('untagged-chip');
      expect(_listedTitles(tester), ['Plain Two']);
      expect(find.text('Filters · 1'), findsOneWidget);

      await tapChip('tag-t2');
      expect(_listedTitles(tester).toSet(), {'Plain Two', 'Energetic Three'});
      expect(find.text('Filters · 2'), findsOneWidget);

      // Tapping an already-selected tag on a dance changes nothing.
      await _openDetail(tester, 'Energetic Three');
      await _tapDetailTagChip(tester, 't2');
      expect(_listedTitles(tester).toSet(), {'Plain Two', 'Energetic Three'});
      expect(find.text('Filters · 2'), findsOneWidget);
      expect(
        tester
            .widget<FilterChip>(find.byKey(const ValueKey('untagged-chip')))
            .selected,
        isTrue,
      );
    },
  );

  testWidgets(
    'a tag chip tapped on a row adds to the search: the text query and other '
    'facets stay, and a second tag narrows by default (FIND-14)',
    (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't2', name: 'energetic'));
      await repos.dances.create(
        _dance(id: 'd1', title: 'Swing Both', tagIds: const ['t1', 't2']),
      );
      await repos.dances.create(
        _dance(id: 'd2', title: 'Swing Smooth', tagIds: const ['t1']),
      );
      await repos.dances.create(
        _dance(id: 'd3', title: 'Swing Energetic', tagIds: const ['t2']),
      );
      await repos.dances.create(
        _dance(id: 'd4', title: 'Other Both', tagIds: const ['t1', 't2']),
      );
      await repos.dances.create(
        _dance(
          id: 'd5',
          title: 'Swing Draft',
          tagIds: const ['t1', 't2'],
          status: DanceStatus.draft,
        ),
      );

      await _pumpShell(tester, repos, size: const Size(1300, 1400));

      await tester.enterText(
        find.byKey(const ValueKey('collection-search-field')),
        'swing',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('filters-panel')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('status-active')));
      await tester.pumpAndSettle();
      expect(_listedTitles(tester).toSet(), {
        'Swing Both',
        'Swing Smooth',
        'Swing Energetic',
      });

      Future<void> tapRowChip(String title, String tagId) async {
        final row = find.ancestor(
          of: find.text(title),
          matching: find.byType(DanceListTile),
        );
        final chip = find.descendant(
          of: row,
          matching: find.byKey(ValueKey('tag-filter-chip-$tagId')),
        );
        // In the 400dp list pane a row's second tag folds into "+N more"
        // (#3095): open it first, as a user would.
        if (chip.evaluate().isEmpty) {
          final id = tester.widget<DanceListTile>(row.first).entry.dance.id;
          final more = find.byKey(ValueKey('dance-row-more-$id'));
          await tester.ensureVisible(more);
          await tester.pumpAndSettle();
          await tester.tap(more);
          await tester.pumpAndSettle();
        }
        // Rows are taller at the platform's own density, so scroll to it.
        await tester.ensureVisible(chip.first);
        await tester.pumpAndSettle();
        await tester.tap(chip.first);
        await tester.pumpAndSettle();
      }

      await tapRowChip('Swing Smooth', 't1');
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('collection-search-field')),
            )
            .controller!
            .text,
        'swing',
      );
      expect(_listedTitles(tester).toSet(), {'Swing Both', 'Swing Smooth'});
      expect(find.text('Filters · 2'), findsOneWidget);

      // The second tag defaults to "all tags": only dances with both.
      await tapRowChip('Swing Both', 't2');
      expect(_listedTitles(tester), ['Swing Both']);
      expect(find.text('Filters · 3'), findsOneWidget);
    },
  );

  testWidgets(
    'a third tag tapped on a dance keeps the "any tag" choice (FIND-14)',
    (tester) async {
      final repos = openTestRepositories();
      for (final (id, name) in [('t1', 'a'), ('t2', 'b'), ('t3', 'c')]) {
        // ignore: unused_result
        await repos.tags.upsert(Tag(id: id, name: name));
      }
      await repos.dances.create(
        _dance(id: 'd1', title: 'Has A and C', tagIds: const ['t1', 't3']),
      );
      await repos.dances.create(
        _dance(id: 'd2', title: 'Has B', tagIds: const ['t2']),
      );
      await repos.dances.create(
        _dance(id: 'd3', title: 'Has C', tagIds: const ['t3']),
      );
      await repos.dances.create(_dance(id: 'd4', title: 'Has None'));

      await _pumpShell(tester, repos, size: const Size(1300, 1400));

      await tester.tap(find.byKey(const ValueKey('filters-panel')));
      await tester.pumpAndSettle();
      for (final key in ['tag-t1', 'tag-t2']) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }
      expect(_listedTitles(tester), isEmpty, reason: 'all of a and b');
      await tester.tap(find.text('Any tag'));
      await tester.pumpAndSettle();
      expect(_listedTitles(tester).toSet(), {'Has A and C', 'Has B'});

      await _openDetail(tester, 'Has A and C');
      await _tapDetailTagChip(tester, 't3');
      expect(_listedTitles(tester).toSet(), {'Has A and C', 'Has B', 'Has C'});
      expect(find.text('Filters · 3'), findsOneWidget);
    },
  );

  testWidgets(
    'a selected tag that no dance carries any more is dropped, so it cannot '
    'hide every dance under "all tags" (FIND-14)',
    (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't2', name: 'energetic'));
      final both = _dance(id: 'd1', title: 'Both', tagIds: const ['t1', 't2']);
      await repos.dances.create(both);
      await repos.dances.create(
        _dance(id: 'd2', title: 'Smooth Only', tagIds: const ['t1']),
      );

      await _pumpShell(tester, repos, size: const Size(1300, 1400));
      await tester.tap(find.byKey(const ValueKey('filters-panel')));
      await tester.pumpAndSettle();
      for (final key in ['tag-t1', 'tag-t2']) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }
      expect(_listedTitles(tester), ['Both']);

      // The only dance with t2 loses it: t2's chip goes, and so does t2.
      final stored = await repos.dances.getById('d1');
      await repos.dances.update(stored!.copyWith(tagIds: const ['t1']));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('tag-t2')), findsNothing);
      expect(_listedTitles(tester).toSet(), {'Both', 'Smooth Only'});
      expect(find.text('Filters · 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('facet-tags-match-mode')), findsNothing);
    },
  );

  testWidgets('a selected tag that is deleted is dropped from the filter '
      '(FIND-14)', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't2', name: 'energetic'));
    await repos.dances.create(
      _dance(id: 'd1', title: 'Both', tagIds: const ['t1', 't2']),
    );
    await repos.dances.create(
      _dance(id: 'd2', title: 'Smooth Only', tagIds: const ['t1']),
    );

    await _pumpShell(tester, repos, size: const Size(1300, 1400));
    await tester.tap(find.byKey(const ValueKey('filters-panel')));
    await tester.pumpAndSettle();
    for (final key in ['tag-t1', 'tag-t2']) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }
    expect(_listedTitles(tester), ['Both']);

    await repos.tags.delete('t2');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tag-t2')), findsNothing);
    expect(_listedTitles(tester).toSet(), {'Both', 'Smooth Only'});
    expect(find.text('Filters · 1'), findsOneWidget);
  });

  // The Tags manager's "Show dances" row action (docs/design/tags-and-people.md,
  // "The manager screens"): the same filterByTag entry a tapped chip uses.
  Future<void> showDancesFromManager(
    WidgetTester tester,
    CompendiumRepositories repos,
    Size size,
    String tagId,
  ) async {
    await _pumpShell(tester, repos, size: size);
    unawaited(
      Navigator.of(
        tester.element(find.byType(AppShell)),
      ).push(MaterialPageRoute<void>(builder: (_) => const TagManagerScreen())),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TagManagerScreen), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('tag-actions-$tagId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('tag-action-show-dances-$tagId')));
    await tester.pumpAndSettle();
  }

  for (final (name, size) in [
    ('narrow', const Size(500, 1400)),
    ('wide', const Size(1300, 1400)),
  ]) {
    testWidgets('$name: Tags manager "Show dances" pops to the Collection '
        'filtered to that one tag', (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't2', name: 'energetic'));
      await repos.dances.create(
        _dance(id: 'd1', title: 'Smooth One', tagIds: const ['t1']),
      );
      await repos.dances.create(
        _dance(id: 'd3', title: 'Energetic Three', tagIds: const ['t2']),
      );

      await showDancesFromManager(tester, repos, size, 't1');

      expect(find.byType(TagManagerScreen), findsNothing);
      expect(_listedTitles(tester), ['Smooth One']);
      expect(find.text('Filters · 1'), findsOneWidget);
    });
  }

  testWidgets('"Show dances" on a tag with no dances shows the empty result '
      'with the tag still selected', (tester) async {
    final repos = openTestRepositories();
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't1', name: 'smooth'));
    // ignore: unused_result
    await repos.tags.upsert(Tag(id: 't9', name: 'unused'));
    await repos.dances.create(
      _dance(id: 'd1', title: 'Smooth One', tagIds: const ['t1']),
    );

    await showDancesFromManager(tester, repos, const Size(500, 1400), 't9');

    expect(find.byType(TagManagerScreen), findsNothing);
    expect(_listedTitles(tester), isEmpty);
    expect(find.text('Filters · 1'), findsOneWidget);
    // Not asserted: a chip for t9. The Filters panel does show a selected
    // tag no live dance carries (#2325), but this is a pick from outside, not
    // a panel state the Collection opened with, so the next data change drops
    // it (retainTags). That is the Collection's existing rule for any
    // external tag filter, and this action does not special-case it.
  });
}
