import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/sort_ignore_articles_scope.dart';
import 'package:compendium_app/src/screens/programs_list_screen.dart';
import 'package:compendium_app/src/widgets/program_list_tile.dart';

import '../support/test_repositories.dart';
import '../support/l10n_harness.dart';

/// The Programs list sort-direction toggle (issue #349). Verifies the default
/// (ascending) matches the historical order and that flipping reverses it —
/// directly covering the reporter's "Event date, latest first" case.
void main() {
  Program program(String id, String title, DateTime eventDate) {
    final now = DateTime.utc(2026);
    return Program(
      id: id,
      title: title,
      eventDate: eventDate,
      slots: const [],
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<CompendiumRepositories> seed() async {
    final repos = openTestRepositories();
    await repos.ensureMigrated();
    // Event-date order (B < C < A) deliberately differs from title order so the
    // assertions prove we sort by event date, not alphabetically.
    await repos.programs.create(program('a', 'A', DateTime.utc(2026, 3)));
    await repos.programs.create(program('b', 'B', DateTime.utc(2026, 1)));
    await repos.programs.create(program('c', 'C', DateTime.utc(2026, 2)));
    return repos;
  }

  Future<void> pumpList(
    WidgetTester tester,
    CompendiumRepositories repos,
  ) async {
    await tester.pumpWidget(
      RepositoriesScope(
        repositories: repos,
        child: const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: ProgramsListScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<String> tileTitles(WidgetTester tester) => [
    for (final tile in tester.widgetList<ProgramListTile>(
      find.byType(ProgramListTile),
    ))
      tile.program.title,
  ];

  Future<void> selectEventDateSort(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('programs-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Event date').last);
    await tester.pumpAndSettle();
  }

  testWidgets('event date defaults to ascending (soonest first)', (
    tester,
  ) async {
    final repos = await seed();
    await pumpList(tester, repos);

    await selectEventDateSort(tester);

    expect(tileTitles(tester), ['B', 'C', 'A']);
    // The toggle starts in the ascending state for event date.
    expect(
      tester
          .widget<IconButton>(
            find.byKey(const ValueKey('programs-sort-direction')),
          )
          .icon,
      isA<Icon>().having((i) => i.icon, 'icon', Icons.arrow_upward),
    );
  });

  testWidgets('flipping event date to descending shows latest first', (
    tester,
  ) async {
    final repos = await seed();
    await pumpList(tester, repos);

    await selectEventDateSort(tester);
    await tester.tap(find.byKey(const ValueKey('programs-sort-direction')));
    await tester.pumpAndSettle();

    // Reporter's case: latest event first.
    expect(tileTitles(tester), ['A', 'C', 'B']);
    expect(
      tester
          .widget<IconButton>(
            find.byKey(const ValueKey('programs-sort-direction')),
          )
          .icon,
      isA<Icon>().having((i) => i.icon, 'icon', Icons.arrow_downward),
    );
  });

  testWidgets('changing the sort key resets direction to that key default', (
    tester,
  ) async {
    final repos = await seed();
    await pumpList(tester, repos);

    // Flip title to descending first…
    await tester.tap(find.byKey(const ValueKey('programs-sort-direction')));
    await tester.pumpAndSettle();
    expect(tileTitles(tester), ['C', 'B', 'A']);

    // …then switch to Event date: direction resets to its (ascending) default.
    await selectEventDateSort(tester);
    expect(tileTitles(tester), ['B', 'C', 'A']);
    expect(
      tester
          .widget<IconButton>(
            find.byKey(const ValueKey('programs-sort-direction')),
          )
          .icon,
      isA<Icon>().having((i) => i.icon, 'icon', Icons.arrow_upward),
    );
  });

  group('title sort and "Ignore leading articles" (PRES-9)', () {
    Future<void> pumpWithSetting(
      WidgetTester tester, {
      required bool ignoreArticles,
    }) async {
      final repos = openTestRepositories();
      await repos.ensureMigrated();
      final when = DateTime.utc(2026, 3);
      await repos.programs.create(program('a', 'Autumn Ball', when));
      await repos.programs.create(program('b', 'The Spring Fling', when));
      await repos.programs.create(program('c', 'Summer Social', when));
      // FIND-15: É files with E, not after Z.
      await repos.programs.create(program('d', 'Éclat Gala', when));
      final notifier = ValueNotifier<bool>(ignoreArticles);
      addTearDown(notifier.dispose);
      await tester.pumpWidget(
        SortIgnoreArticlesScope(
          notifier: notifier,
          child: RepositoriesScope(
            repositories: repos,
            child: const MaterialApp(
              localizationsDelegates: testLocalizationsDelegates,
              supportedLocales: testSupportedLocales,
              home: ProgramsListScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('files "The Spring Fling" under S when the setting is on', (
      tester,
    ) async {
      await pumpWithSetting(tester, ignoreArticles: true);
      expect(tileTitles(tester), [
        'Autumn Ball',
        'Éclat Gala',
        'The Spring Fling',
        'Summer Social',
      ]);
    });

    testWidgets('files it under T when the setting is off', (tester) async {
      await pumpWithSetting(tester, ignoreArticles: false);
      expect(tileTitles(tester), [
        'Autumn Ball',
        'Éclat Gala',
        'Summer Social',
        'The Spring Fling',
      ]);
    });
  });
}
