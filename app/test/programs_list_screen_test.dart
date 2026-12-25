import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart'
    show UpdateKind, Variable, driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/widgets/brand_mark.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/program_templates.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/app_shell_search_scope.dart';
import 'package:compendium_app/src/screens/contradb_program_import_screen.dart';
import 'package:compendium_app/src/screens/plaintext_program_import_screen.dart';
import 'package:compendium_app/src/screens/programs_list_screen.dart';
import 'package:compendium_app/src/screens/recently_deleted_screen.dart';
import 'package:compendium_app/src/search/program_sort.dart';
import 'package:compendium_app/src/widgets/program_list_tile.dart';
import 'package:compendium_app/src/widgets/weekday_header_strip.dart';

import 'support/fab_clearance.dart';
import 'support/test_repositories.dart';
import 'support/l10n_harness.dart';

final _now = DateTime.utc(2026, 1, 1);

Program _program({
  required String id,
  required String title,
  DateTime? eventDate,
  String? venue,
  ProgramStatus status = ProgramStatus.draft,
  DateTime? updatedAt,
  List<ProgramSlot> slots = const [],
  String? venueId,
}) => Program(
  id: id,
  title: title,
  eventDate: eventDate,
  venue: venue,
  venueId: venueId,
  status: status,
  slots: slots,
  createdAt: _now,
  updatedAt: updatedAt ?? _now,
);

Future<void> _pump(
  WidgetTester tester,
  CompendiumRepositories repos, {
  bool compact = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(600, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,

      builder: (context, child) {
        final scoped = RepositoriesScope(repositories: repos, child: child!);
        return compact
            ? AppShellSearchScope(searchPrograms: () async {}, child: scoped)
            : scoped;
      },
      home: const ProgramsListScreen(),
    ),
  );
  await tester.pumpAndSettle();
}

List<String> _titlesInOrder(WidgetTester tester) => tester
    .widgetList<ProgramListTile>(find.byType(ProgramListTile))
    .map((t) => t.program.title)
    .toList();

/// New program with program templates (#2337): the chooser appears only with
/// two or more templates, and its pick reaches the create flow.
void _templateChooserTests() {
  Future<List<ProgramTemplateChoice>> pumpCapturing(
    WidgetTester tester,
    CompendiumRepositories repos,
  ) async {
    final choices = <ProgramTemplateChoice>[];
    await tester.binding.setSurfaceSize(const Size(600, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) =>
            RepositoriesScope(repositories: repos, child: child!),
        home: ProgramsListScreen(onCreateProgram: choices.add),
      ),
    );
    await tester.pumpAndSettle();
    return choices;
  }

  Future<void> seed(CompendiumRepositories repos, int count) async {
    final ids = <String>[];
    for (var i = 0; i < count; i++) {
      ids.add('t$i');
      await saveProgramTemplate(
        repos.settings,
        ProgramTemplate(id: 't$i', name: 'Template $i'),
      );
    }
    await saveProgramTemplateOrder(repos.settings, ids);
  }

  for (final count in [0, 1]) {
    testWidgets('with $count template(s), New program opens the builder '
        'directly', (tester) async {
      final repos = openTestRepositories();
      await seed(repos, count);
      final choices = await pumpCapturing(tester, repos);
      await tester.tap(find.byKey(const ValueKey('empty-new-program')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('program-template-chooser')),
        findsNothing,
      );
      expect(choices, [const ProgramTemplateChoice.useDefault()]);
    });
  }

  testWidgets('with two or more, New program asks, default first and marked', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await seed(repos, 3);
    await saveProgramTemplateDefault(repos.settings, 't2');
    final choices = await pumpCapturing(tester, repos);
    await tester.tap(find.byKey(const ValueKey('empty-new-program')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('program-template-chooser')),
      findsOneWidget,
    );
    final order = [
      for (final tile in tester.widgetList<ListTile>(
        find.descendant(
          of: find.byKey(const ValueKey('program-template-chooser')),
          matching: find.byType(ListTile),
        ),
      ))
        if (tile.key case ValueKey<String>(:final value)) value,
    ];
    expect(order, [
      'program-template-choice-t2',
      'program-template-choice-t0',
      'program-template-choice-t1',
      'program-template-choice-blank',
    ]);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('program-template-choice-t2')),
        matching: find.text('Default'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('program-template-choice-t1')));
    await tester.pumpAndSettle();
    expect(choices, [const ProgramTemplateChoice.template('t1')]);
  });

  testWidgets('Blank program is first and marked when it is the default, and '
      'dismissing the chooser creates nothing', (tester) async {
    final repos = openTestRepositories();
    await seed(repos, 2);
    final choices = await pumpCapturing(tester, repos);
    await tester.tap(find.byKey(const ValueKey('empty-new-program')));
    await tester.pumpAndSettle();
    final firstChoice = tester
        .widgetList<ListTile>(
          find.descendant(
            of: find.byKey(const ValueKey('program-template-chooser')),
            matching: find.byType(ListTile),
          ),
        )
        .elementAt(1);
    expect(firstChoice.key, const ValueKey('program-template-choice-blank'));

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(choices, isEmpty);

    await tester.tap(find.byKey(const ValueKey('empty-new-program')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('program-template-choice-blank')),
    );
    await tester.pumpAndSettle();
    expect(choices, [const ProgramTemplateChoice.blank()]);
  });

  // Pre-release audit finding D1a-03: New program awaits the template read
  // before it opens anything, so a second activation in that gap must not
  // run it again.
  testWidgets('a double tap on New program opens the builder once', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final choices = await pumpCapturing(tester, repos);
    final button = find.byKey(const ValueKey('empty-new-program'));
    // The second tap lands before the first one's settings read returns: no
    // frame, no route and no barrier in between.
    await tester.tap(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(choices, [const ProgramTemplateChoice.useDefault()]);

    // Once the first has finished, New program works again.
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(choices, hasLength(2));
  });

  testWidgets('with two templates, a double tap on New program asks once', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await seed(repos, 2);
    final choices = await pumpCapturing(tester, repos);
    final button = find.byKey(const ValueKey('empty-new-program'));
    await tester.tap(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(
      find.byKey(
        const ValueKey('program-template-chooser'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('program-template-choice-t1')));
    await tester.pumpAndSettle();
    expect(choices, [const ProgramTemplateChoice.template('t1')]);
    expect(
      find.byKey(
        const ValueKey('program-template-chooser'),
        skipOffstage: false,
      ),
      findsNothing,
    );
  });
}

void main() {
  group('type filter (ADR-006)', _formFilterTests);
  group('New program and program templates (#2337)', _templateChooserTests);
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('compact import menu uses action labels and opens both sources', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pump(tester, repos, compact: true);

    await tester.tap(find.byKey(const ValueKey('programs-more-actions')));
    await tester.pumpAndSettle();
    expect(find.text('Import from title list'), findsOneWidget);
    expect(find.text('Import from ContraDB'), findsOneWidget);
    expect(find.text('From title list'), findsNothing);
    expect(find.text('From ContraDB'), findsNothing);

    await tester.tap(find.text('Import from title list'));
    await tester.pumpAndSettle();
    expect(find.byType(PlaintextProgramImportScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('programs-more-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import from ContraDB'));
    await tester.pumpAndSettle();
    expect(find.byType(ContraDbProgramImportScreen), findsOneWidget);
  });

  for (final compact in [false, true]) {
    testWidgets('a choice in the open ⋮ menu still counts when the first '
        'program arrives (${compact ? 'compact' : 'wide'})', (tester) async {
      final repos = openTestRepositories();
      await _pump(tester, repos, compact: compact);
      final more = find.byKey(const ValueKey('programs-more-actions'));
      await tester.tap(more);
      await tester.pumpAndSettle();

      await repos.programs.create(_program(id: 'p1', title: 'Barn Dance'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('programs-sort')), findsOneWidget);
      await tester.tap(find.text('Show archived'));
      await tester.pumpAndSettle();

      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(find.text('Hide archived'), findsOneWidget);
    });
  }

  for (final compact in [false, true]) {
    testWidgets('the ⋮ overflow is the last app-bar action '
        '(${compact ? 'compact' : 'wide'})', (tester) async {
      final repos = openTestRepositories();
      // Sorting shows only once there is a program to sort.
      await repos.programs.create(_program(id: 'p1', title: 'Barn Dance'));
      await _pump(tester, repos, compact: compact);

      final more = tester.getCenter(
        find.byKey(const ValueKey('programs-more-actions')),
      );
      for (final key in ['programs-sort', 'programs-sort-direction']) {
        expect(
          more.dx,
          greaterThan(tester.getCenter(find.byKey(ValueKey(key))).dx),
          reason: '⋮ sits after $key, as on the Collection app bar',
        );
      }
    });
  }

  testWidgets('the last program scrolls clear of the New program FAB', (
    tester,
  ) async {
    final repos = openTestRepositories();
    for (var i = 0; i < 30; i++) {
      final n = i.toString().padLeft(2, '0');
      await repos.programs.create(_program(id: 'p$n', title: 'Program $n'));
    }
    await _pump(tester, repos);

    // Fling well past the end, so the list rests at its maximum extent.
    for (var i = 0; i < 5; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pumpAndSettle();
    }

    final lowestRowBottom = tester
        .widgetList<ProgramListTile>(find.byType(ProgramListTile))
        .map((t) => tester.getRect(find.byWidget(t)).bottom)
        .reduce((a, b) => a > b ? a : b);
    final fab = tester.getRect(find.byKey(const ValueKey('new-program')));
    expect(lowestRowBottom, lessThanOrEqualTo(fab.top));
  });

  testWidgets('wide import menu keeps source-only labels', (tester) async {
    final repos = openTestRepositories();
    await _pump(tester, repos);

    await tester.tap(find.byKey(const ValueKey('programs-import')));
    await tester.pumpAndSettle();
    expect(find.text('From title list'), findsOneWidget);
    expect(find.text('From ContraDB'), findsOneWidget);
    expect(find.text('Import from title list'), findsNothing);
    expect(find.text('Import from ContraDB'), findsNothing);
  });

  testWidgets('wide overflow menu opens Recently deleted', (tester) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Gone'));
    await repos.programs.softDelete('p1', at: _now);
    await _pump(tester, repos);

    // The screen is generic, so `find.byType(RecentlyDeletedScreen)` would
    // look for `RecentlyDeletedScreen<dynamic>` and never match the
    // `RecentlyDeletedScreen<Program>` that is pushed.
    final recentlyDeleted = find.byWidgetPredicate(
      (w) => w is RecentlyDeletedScreen<Program>,
    );
    expect(recentlyDeleted, findsNothing);

    await tester.tap(find.byKey(const ValueKey('programs-more-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('programs-recently-deleted')));
    await tester.pumpAndSettle();

    expect(recentlyDeleted, findsOneWidget);
    expect(find.text('Gone'), findsOneWidget);
  });

  testWidgets('empty state teaches and offers New program', (tester) async {
    final repos = openTestRepositories();
    await _pump(tester, repos);

    expect(find.byKey(const ValueKey('empty-state')), findsOneWidget);
    expect(find.text('No programs yet'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('empty-state')),
        matching: find.byType(BrandMark),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('empty-new-program')), findsOneWidget);
  });

  testWidgets('lists non-deleted programs with status chip icon+text', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(id: 'p1', title: 'Friday Night', status: ProgramStatus.draft),
    );
    await repos.programs.create(
      _program(id: 'p2', title: 'Gone', status: ProgramStatus.performed),
    );
    await repos.programs.softDelete('p2', at: _now);

    await _pump(tester, repos);

    expect(find.text('Friday Night'), findsOneWidget);
    expect(find.text('Gone'), findsNothing);
    // Status chip pairs an icon with text.
    expect(find.text('Draft'), findsOneWidget);
    expect(find.byType(ProgramListTile), findsOneWidget);
    expect(find.text('1 program'), findsOneWidget);
  });

  testWidgets(
    'shows the "this week" header strip (ROADMAP G.8 first-day-of-week '
    'consumer)',
    (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Friday Night'));

      await _pump(tester, repos);

      expect(
        find.byKey(const ValueKey('weekday-header-strip')),
        findsOneWidget,
      );
      expect(find.byType(WeekdayHeaderStrip), findsOneWidget);
    },
  );

  testWidgets('sorts by title, recently updated, and event date', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'Zeta',
        eventDate: DateTime.utc(2026, 5, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    );
    await repos.programs.create(
      _program(
        id: 'p2',
        title: 'Alpha',
        eventDate: DateTime.utc(2026, 3, 1),
        updatedAt: DateTime.utc(2026, 2, 1),
      ),
    );
    await _pump(tester, repos);

    // Default: title A→Z.
    expect(_titlesInOrder(tester), ['Alpha', 'Zeta']);

    // Recently updated: p2 (Feb) before p1 (Jan).
    await tester.tap(find.byKey(const ValueKey('programs-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recently updated').last);
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['Alpha', 'Zeta']);

    // Event date: p2 (Mar) before p1 (May).
    await tester.tap(find.byKey(const ValueKey('programs-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Event date').last);
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['Alpha', 'Zeta']);
  });

  group('default and "Last used" sort (issue #895)', () {
    testWidgets('opens in the saved default sort order', (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultProgramSortKey,
        ProgramSort.eventDate.name,
      );
      await repos.programs.create(
        _program(id: 'p1', title: 'Zeta', eventDate: DateTime.utc(2026, 5, 1)),
      );
      await repos.programs.create(
        _program(id: 'p2', title: 'Alpha', eventDate: DateTime.utc(2026, 3, 1)),
      );

      await _pump(tester, repos);

      // No user interaction: the list opens already sorted by event date
      // (p2's March date before p1's May date), not the hardcoded title
      // default — Programs had no such seed at all before issue #895.
      expect(_titlesInOrder(tester), ['Alpha', 'Zeta']);
    });

    testWidgets(
      'opens in the last-used sort AND direction when the default is '
      '"Last used" — even when the stored key equals the historical default',
      (tester) async {
        final repos = openTestRepositories();
        await repos.settings.set(kDefaultProgramSortKey, kLastUsedSortSentinel);
        // The stored last-used KEY is `title` — the same as the screen's
        // initial `_sort` — so a key-only comparison would treat this as
        // "nothing changed" and skip applying the stored DIRECTION, silently
        // opening ascending instead of descending. Mirrors the Collection
        // half-restore trap recorded against `dance_list_screen.dart:589`.
        await repos.settings.set(
          kLastUsedProgramSortKey,
          ProgramSort.title.name,
        );
        await repos.settings.set(
          kLastUsedProgramSortDirectionKey,
          SortDirection.descending.name,
        );
        await repos.programs.create(_program(id: 'p1', title: 'Alpha'));
        await repos.programs.create(_program(id: 'p2', title: 'Zeta'));

        await _pump(tester, repos);

        expect(_titlesInOrder(tester), ['Zeta', 'Alpha']);
      },
    );

    testWidgets('a fixed (non-"Last used") default with no stored direction '
        'opens at its natural direction, regardless of what was last used in '
        'the list', (tester) async {
      final repos = openTestRepositories();
      await repos.settings.set(kDefaultProgramSortKey, ProgramSort.title.name);
      await repos.settings.set(kLastUsedProgramSortKey, ProgramSort.title.name);
      await repos.settings.set(
        kLastUsedProgramSortDirectionKey,
        SortDirection.descending.name,
      );
      await repos.programs.create(_program(id: 'p1', title: 'Alpha'));
      await repos.programs.create(_program(id: 'p2', title: 'Zeta'));

      await _pump(tester, repos);

      expect(_titlesInOrder(tester), ['Alpha', 'Zeta']);
    });

    group('configurable direction of a fixed default (issue #1841)', () {
      Future<void> seedTitles(CompendiumRepositories repos) async {
        await repos.programs.create(_program(id: 'p1', title: 'Alpha'));
        await repos.programs.create(_program(id: 'p2', title: 'Zeta'));
      }

      testWidgets('a fixed default opens in its stored direction', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await repos.settings.set(
          kDefaultProgramSortKey,
          ProgramSort.title.name,
        );
        await repos.settings.set(
          kDefaultProgramSortDirectionKey,
          SortDirection.descending.name,
        );
        await seedTitles(repos);

        await _pump(tester, repos);

        expect(_titlesInOrder(tester), ['Zeta', 'Alpha']);
      });

      testWidgets('a fixed default with a different sort key honours its '
          'stored direction too (Event date, descending)', (tester) async {
        final repos = openTestRepositories();
        await repos.settings.set(
          kDefaultProgramSortKey,
          ProgramSort.eventDate.name,
        );
        await repos.settings.set(
          kDefaultProgramSortDirectionKey,
          SortDirection.descending.name,
        );
        await repos.programs.create(
          _program(
            id: 'p1',
            title: 'Zeta',
            eventDate: DateTime.utc(2026, 5, 1),
          ),
        );
        await repos.programs.create(
          _program(
            id: 'p2',
            title: 'Alpha',
            eventDate: DateTime.utc(2026, 3, 1),
          ),
        );

        await _pump(tester, repos);

        // Ascending would be Alpha (March) then Zeta (May).
        expect(_titlesInOrder(tester), ['Zeta', 'Alpha']);
      });

      for (final bad in <Object?>['sideways', '', 7, true]) {
        testWidgets('an unrecognised stored direction ($bad) falls back to '
            'the natural direction without throwing', (tester) async {
          final repos = openTestRepositories();
          await repos.settings.set(
            kDefaultProgramSortKey,
            ProgramSort.title.name,
          );
          await repos.settings.set(kDefaultProgramSortDirectionKey, bad);
          await seedTitles(repos);

          await _pump(tester, repos);

          expect(tester.takeException(), isNull);
          expect(_titlesInOrder(tester), ['Alpha', 'Zeta']);
        });
      }

      testWidgets('"Last used" ignores the stored default direction', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await repos.settings.set(kDefaultProgramSortKey, kLastUsedSortSentinel);
        await repos.settings.set(
          kDefaultProgramSortDirectionKey,
          SortDirection.descending.name,
        );
        await repos.settings.set(
          kLastUsedProgramSortKey,
          ProgramSort.title.name,
        );
        await repos.settings.set(
          kLastUsedProgramSortDirectionKey,
          SortDirection.ascending.name,
        );
        await seedTitles(repos);

        await _pump(tester, repos);

        expect(_titlesInOrder(tester), ['Alpha', 'Zeta']);
      });

      testWidgets('a late direction read does not clobber a direction the '
          'user already chose in-session', (tester) async {
        final opened = openTestRepositoriesWithDelayedSettingsRead();
        final repos = opened.repos;
        final settings = opened.settings;
        await repos.settings.set(
          kDefaultProgramSortKey,
          ProgramSort.title.name,
        );
        await repos.settings.set(
          kDefaultProgramSortDirectionKey,
          SortDirection.descending.name,
        );
        await seedTitles(repos);

        settings.holdNextRead(kDefaultProgramSortDirectionKey);
        await _pump(tester, repos);
        await settings.readStarted;

        // Flip twice, ending on the natural (ascending) direction the stale
        // read would overwrite with its stored descending.
        await tester.tap(find.byKey(const ValueKey('programs-sort-direction')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('programs-sort-direction')));
        await tester.pumpAndSettle();
        expect(_titlesInOrder(tester), ['Alpha', 'Zeta']);

        settings.releaseRead();
        await tester.pumpAndSettle();

        expect(_titlesInOrder(tester), ['Alpha', 'Zeta']);
      });
    });

    testWidgets('changing the sort in-list persists it as last-used (key and '
        'direction)', (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Alpha'));
      await repos.programs.create(_program(id: 'p2', title: 'Zeta'));
      await _pump(tester, repos);

      await tester.tap(find.byKey(const ValueKey('programs-sort')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Event date').last);
      await tester.pumpAndSettle();

      expect(
        await repos.settings.get(kLastUsedProgramSortKey),
        ProgramSort.eventDate.name,
      );
      expect(
        await repos.settings.get(kLastUsedProgramSortDirectionKey),
        ProgramSort.eventDate.defaultDirection.name,
      );

      await tester.tap(find.byKey(const ValueKey('programs-sort-direction')));
      await tester.pumpAndSettle();

      expect(
        await repos.settings.get(kLastUsedProgramSortKey),
        ProgramSort.eventDate.name,
      );
      expect(
        await repos.settings.get(kLastUsedProgramSortDirectionKey),
        isNot(ProgramSort.eventDate.defaultDirection.name),
      );
    });

    testWidgets(
      'a late default-sort seed read does not clobber a sort the user '
      'already chose in-session',
      (tester) async {
        final opened = openTestRepositoriesWithDelayedSettingsRead();
        final repos = opened.repos;
        final settings = opened.settings;
        // A FIXED (non-"Last used") default that visibly reorders this data,
        // so a stale re-application after the user's own choice is
        // observable rather than incidentally matching it.
        await repos.settings.set(
          kDefaultProgramSortKey,
          ProgramSort.eventDate.name,
        );
        await repos.programs.create(
          _program(id: 'p1', title: 'Alpha', eventDate: DateTime.utc(2026, 5)),
        );
        await repos.programs.create(
          _program(id: 'p2', title: 'Zeta', eventDate: DateTime.utc(2026, 3)),
        );

        settings.holdNextRead(kDefaultProgramSortKey);
        await _pump(tester, repos);
        await settings.readStarted;

        await tester.tap(find.byKey(const ValueKey('programs-sort')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Title').last);
        await tester.pumpAndSettle();
        expect(_titlesInOrder(tester), ['Alpha', 'Zeta']);

        // Let the stale default-sort read resolve. It must not overwrite the
        // user's in-session choice of Title with the fixed `eventDate`
        // default it was reading.
        settings.releaseRead();
        await tester.pumpAndSettle();

        expect(_titlesInOrder(tester), ['Alpha', 'Zeta']);
      },
    );
  });

  testWidgets(
    'swiping reveals a Delete button; tapping it soft-deletes with undo',
    (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Swipe Me'));
      await _pump(tester, repos);

      // Swipe left to reveal the Delete action; the swipe alone must NOT delete.
      await tester.drag(
        find.byKey(const ValueKey('slidable-p1')),
        const Offset(-300, 0),
      );
      await tester.pumpAndSettle();

      expect(find.text('Swipe Me'), findsOneWidget);
      expect((await repos.programs.listAll()), hasLength(1));

      // Tapping the revealed Delete button confirms the delete.
      await tester.tap(find.byKey(const ValueKey('slide-delete-p1')));
      await tester.pumpAndSettle();

      expect(find.text('Swipe Me'), findsNothing);
      expect(
        find.byKey(const ValueKey('program-deleted-snackbar')),
        findsOneWidget,
      );
      expect((await repos.programs.listAll()), isEmpty);

      // Undo restores it.
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect((await repos.programs.listAll()), hasLength(1));
    },
  );

  testWidgets(
    'row overflow menu Delete soft-deletes with the same undo snackbar as swipe',
    (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Menu Delete'));
      await repos.programs.create(_program(id: 'p2', title: 'Stay Here'));
      await _pump(tester, repos);

      // Open the row's ⋮ menu (no swipe) and invoke Delete.
      await tester.tap(find.byKey(const ValueKey('program-actions-p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-action-delete')));
      await tester.pumpAndSettle();

      expect(find.text('Menu Delete'), findsNothing);
      expect(find.text('Stay Here'), findsOneWidget);
      // Identical undo snackbar as the swipe flow.
      expect(
        find.byKey(const ValueKey('program-deleted-snackbar')),
        findsOneWidget,
      );
      expect(find.text('Undo'), findsOneWidget);

      final deleted = await repos.programs.getById('p1', includeDeleted: true);
      expect(deleted, isNotNull);
      expect(deleted!.deletedAt, isNotNull);

      // Undo restores it.
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(await repos.programs.getById('p1'), isNotNull);
    },
  );

  testWidgets('row overflow menu Duplicate creates a "(copy)" program', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Copy Me'));
    await _pump(tester, repos);

    await tester.tap(find.byKey(const ValueKey('program-actions-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('program-action-duplicate')));
    await tester.pumpAndSettle();

    expect(find.text('Copy Me (copy)'), findsOneWidget);
    final all = await repos.programs.listAll();
    expect(all.where((p) => p.title == 'Copy Me (copy)'), isNotEmpty);
  });

  group('issue #768: the list is driven by its data, not by refresh requests', () {
    testWidgets(
      'a program written from OUTSIDE this screen appears without any '
      'refresh request',
      (tester) async {
        // The defect this conversion cures. Program data is written from places
        // that are not the Programs tab — the "add to program" sheet on a
        // Collection row, an import, a share-target bundle — and this list is
        // kept alive in an `IndexedStack`. Every one of those sites had to
        // remember to broadcast, and the ones that forgot left the list showing
        // pre-write data until the app restarted.
        //
        // No scope is mounted here, deliberately: that is what makes this a
        // test of the stream rather than of a broadcast. Before the conversion
        // this screen had no way to learn about the write at all.
        final repos = openTestRepositories();
        await repos.programs.create(_program(id: 'p1', title: 'Existing'));
        await _pump(tester, repos);
        expect(find.text('Existing'), findsOneWidget);

        await repos.programs.create(
          _program(id: 'p2', title: 'Written Elsewhere'),
        );
        await tester.pumpAndSettle();

        expect(find.text('Written Elsewhere'), findsOneWidget);
      },
    );

    testWidgets('a slot added elsewhere updates the row without a rename', (
      tester,
    ) async {
      // Narrower, and the reason the repository declares `program_slots`
      // explicitly: a write that changes what the row renders while leaving the
      // `programs` row untouched. A read set inferred from the outer query
      // alone would leave the count stale here and nowhere else, which is the
      // kind of partial staleness nobody reports as a bug.
      final repos = openTestRepositories();
      for (final id in ['d1', 'd2']) {
        await repos.dances.create(
          Dance(id: id, title: id, createdAt: _now, updatedAt: _now),
        );
      }
      await repos.programs.create(
        _program(
          id: 'p1',
          title: 'Friday',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      await _pump(tester, repos);

      final before = tester.widget<ProgramListTile>(
        find.byType(ProgramListTile),
      );
      expect(before.program.slots, hasLength(1));

      // The slot goes in on its own, touching ONE table.
      // `repos.programs.update` would rewrite the parent `programs` row in the
      // same transaction, and that write alone would wake the stream — so the
      // test would pass with `program_slots` absent from the declared set,
      // asserting the transaction's shape instead of the declaration. An
      // earlier version of this test did exactly that, and its comment claimed
      // the opposite.
      //
      // `customUpdate` with an explicit `updates:` rather than
      // `customStatement`, because a bare statement is invisible to drift's
      // watchers (#932, #940) and this would then fail for the write's reason
      // rather than the stream's.
      await repos.db.customUpdate(
        'INSERT INTO ${repos.db.programSlots.actualTableName} '
        '(id, program_id, position, dance_id) VALUES (?, ?, ?, ?)',
        variables: [
          Variable<String>('s2'),
          Variable<String>('p1'),
          Variable<int>(1),
          Variable<String>('d2'),
        ],
        updates: {repos.db.programSlots},
        updateKind: UpdateKind.insert,
      );
      await tester.pumpAndSettle();

      final after = tester.widget<ProgramListTile>(
        find.byType(ProgramListTile),
      );
      expect(
        after.program.slots,
        hasLength(2),
        reason: 'the added slot must reach the rendered row',
      );
    });

    // NOT TESTED HERE: "an older emit cannot overwrite a newer one".
    //
    // There is nothing left to test. The screen resolves venue labels with
    // `asyncMap`, which holds the subscription until each mapper completes, so
    // two emits cannot be in flight at once. The ordering is a property of the
    // stream rather than a guard in this file.
    //
    // It was a guard first — a sequence number compared after the await. The
    // mutation is what condemned it: deleting the comparison broke nothing in
    // the whole suite. Writing the missing test then proved impossible for a
    // reason worth recording, because it will recur: inverting the order needs
    // the venue read held open, and holding a read open on a
    // single-connection database blocks the very write that would produce the
    // second emit. The test deadlocked rather than failed.
    //
    // So the guard was replaced by a structure that cannot express the defect,
    // rather than kept with a comment apologising for its lack of coverage.

    testWidgets('a delete leaves exactly one row rendered, not zero or two', (
      tester,
    ) async {
      // The optimistic row removal came out with the refresh plumbing: the
      // stream re-emits without the row, so removing it locally as well would
      // render the change twice. Asserting the surviving row rather than the
      // deleted one is what makes this fail in BOTH directions — a list that
      // never updated would show two, and a double-application that dropped the
      // wrong row would show none.
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Keep Me'));
      await repos.programs.create(_program(id: 'p2', title: 'Delete Me'));
      await _pump(tester, repos);
      expect(find.byType(ProgramListTile), findsNWidgets(2));

      await repos.programs.softDelete('p2', at: DateTime.now().toUtc());
      await tester.pumpAndSettle();

      expect(find.byType(ProgramListTile), findsOneWidget);
      expect(find.text('Keep Me'), findsOneWidget);
    });
  });

  group('with no programs', () {
    testWidgets('nothing floats and nothing sorts: the empty state carries '
        'New program', (tester) async {
      final repos = openTestRepositories();
      await _pump(tester, repos);

      expect(find.byKey(const ValueKey('empty-new-program')), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byKey(const ValueKey('programs-sort')), findsNothing);
      expect(
        find.byKey(const ValueKey('programs-sort-direction')),
        findsNothing,
      );
      // Import stays: it is a way to get the first program.
      expect(find.byKey(const ValueKey('programs-import')), findsOneWidget);
    });

    testWidgets('the first program brings New, sort and direction back', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Barn Dance'));
      await _pump(tester, repos);

      expect(find.byKey(const ValueKey('new-program')), findsOneWidget);
      expect(find.byKey(const ValueKey('programs-sort')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('programs-sort-direction')),
        findsOneWidget,
      );
    });
  });

  for (final c in fabClearanceCases) {
    testWidgets('the floating New never covers the last program (${c.name})', (
      tester,
    ) async {
      final repos = openTestRepositories();
      for (var i = 0; i < 30; i++) {
        final n = '$i'.padLeft(2, '0');
        await repos.programs.create(_program(id: 'p$n', title: 'Program $n'));
      }
      await _pump(tester, repos);
      await atPhoneSize(
        tester,
        width: c.width,
        scale: c.scale,
        keyboard: c.keyboard,
      );
      await tester.pumpAndSettle();

      await expectFabClearsLastRow(
        tester,
        list: find.byType(ListView),
        lastRow: find.widgetWithText(ProgramListTile, 'Program 29'),
      );
    });
  }
}

/// The type filter: a program shows the forms of its dances, and a chip per
/// set of forms keeps the programs of exactly that set (ADR-006).
void _formFilterTests() {
  Dance dance(String id, DanceForm form) =>
      Dance(id: id, title: id, form: form, createdAt: _now, updatedAt: _now);

  testWidgets('filters programs by the forms of their dances', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(dance('c', DanceForm.contra));
    await repos.dances.create(dance('e', DanceForm.ecd));
    await repos.programs.create(
      _program(
        id: 'p-contra',
        title: 'Contra night',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'c')],
      ),
    );
    await repos.programs.create(
      _program(
        id: 'p-ecd',
        title: 'English night',
        slots: [ProgramSlot(id: 's2', position: 0, danceId: 'e')],
      ),
    );
    await repos.programs.create(
      _program(
        id: 'p-mixed',
        title: 'Mixed night',
        slots: [
          ProgramSlot(id: 's3', position: 0, danceId: 'c'),
          ProgramSlot(id: 's4', position: 1, danceId: 'e'),
        ],
      ),
    );
    await repos.programs.create(_program(id: 'p-none', title: 'Empty'));
    await _pump(tester, repos);

    expect(find.byKey(const ValueKey('programs-form-filter')), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'^English \(ECD\) · ')),
      findsOneWidget,
      reason: 'the English program row names its form',
    );

    await tester.tap(find.byKey(const ValueKey('programs-form-contra')));
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['Contra night']);

    await tester.tap(find.byKey(const ValueKey('programs-form-contra+ecd')));
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['Mixed night']);

    // Tapping the chosen chip again shows every program.
    await tester.tap(find.byKey(const ValueKey('programs-form-contra+ecd')));
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), hasLength(4));
  });

  testWidgets('offers no filter when every program has one set of forms', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(dance('c', DanceForm.contra));
    await repos.programs.create(
      _program(
        id: 'p1',
        title: 'One',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'c')],
      ),
    );
    await repos.programs.create(_program(id: 'p2', title: 'Two'));
    await _pump(tester, repos);
    expect(find.byKey(const ValueKey('programs-form-filter')), findsNothing);
    expect(find.byKey(const ValueKey('programs-form-match')), findsNothing);
  });

  /// A contra program, an English one and a mixed one.
  Future<void> seed(CompendiumRepositories repos) async {
    await repos.dances.create(dance('c', DanceForm.contra));
    await repos.dances.create(dance('e', DanceForm.ecd));
    await repos.programs.create(
      _program(
        id: 'p-contra',
        title: 'Contra night',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'c')],
      ),
    );
    await repos.programs.create(
      _program(
        id: 'p-ecd',
        title: 'English night',
        slots: [ProgramSlot(id: 's2', position: 0, danceId: 'e')],
      ),
    );
    await repos.programs.create(
      _program(
        id: 'p-mixed',
        title: 'Mixed night',
        slots: [
          ProgramSlot(id: 's3', position: 0, danceId: 'c'),
          ProgramSlot(id: 's4', position: 1, danceId: 'e'),
        ],
      ),
    );
  }

  testWidgets('Includes offers a chip per form and lists every program '
      'that has it', (tester) async {
    final repos = openTestRepositories();
    await seed(repos);
    await repos.programs.create(_program(id: 'p-none', title: 'Empty'));
    await _pump(tester, repos);
    final match = find.byKey(const ValueKey('programs-form-match'));
    final mixedChip = find.byKey(const ValueKey('programs-form-contra+ecd'));
    expect(match, findsOneWidget);

    // Only is the default: Contra leaves out the mixed program.
    await tester.tap(find.byKey(const ValueKey('programs-form-contra')));
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['Contra night']);
    expect(mixedChip, findsOneWidget);

    // Includes keeps the chosen chip and widens it to the mixed program. Its
    // chips are single forms, so the mixed chip goes.
    await tester.tap(
      find.descendant(of: match, matching: find.text('Includes')),
    );
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['Contra night', 'Mixed night']);
    expect(mixedChip, findsNothing);

    await tester.tap(find.byKey(const ValueKey('programs-form-ecd')));
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['English night', 'Mixed night']);

    // Back to Only, with English chosen: the mixed program drops out.
    await tester.tap(find.descendant(of: match, matching: find.text('Only')));
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['English night']);

    // A chip the other mode doesn't offer is dropped, not kept hidden.
    await tester.tap(mixedChip);
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['Mixed night']);
    await tester.tap(
      find.descendant(of: match, matching: find.text('Includes')),
    );
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), hasLength(4));
    // …so switching back to Only doesn't bring it back.
    await tester.tap(find.descendant(of: match, matching: find.text('Only')));
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), hasLength(4));
  });

  testWidgets('Includes offers a form that no program has on its own', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(dance('c', DanceForm.contra));
    await repos.dances.create(dance('e', DanceForm.ecd));
    await repos.programs.create(
      _program(
        id: 'p-ecd',
        title: 'English night',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'e')],
      ),
    );
    await repos.programs.create(
      _program(
        id: 'p-mixed',
        title: 'Mixed night',
        slots: [
          ProgramSlot(id: 's2', position: 0, danceId: 'c'),
          ProgramSlot(id: 's3', position: 1, danceId: 'e'),
        ],
      ),
    );
    // A program with no dances: the only one the English chip can hide.
    await repos.programs.create(_program(id: 'p-none', title: 'Empty'));
    await _pump(tester, repos);
    final contraChip = find.byKey(const ValueKey('programs-form-contra'));
    expect(contraChip, findsNothing, reason: 'no program is contra only');

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('programs-form-match')),
        matching: find.text('Includes'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(contraChip);
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['Mixed night']);
    // Every program with dances has an English one. Its chip is offered all
    // the same, so no type present goes missing from the row.
    await tester.tap(find.byKey(const ValueKey('programs-form-ecd')));
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['English night', 'Mixed night']);
  });

  testWidgets('an Includes filter left without a chip is dropped, not '
      'revived', (tester) async {
    final repos = openTestRepositories();
    await seed(repos);
    await _pump(tester, repos);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('programs-form-match')),
        matching: find.text('Includes'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('programs-form-contra')));
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['Contra night', 'Mixed night']);

    // The only contra dance is deleted: every program with a live dance is
    // English only, so the chips go and every program is listed.
    await repos.dances.softDelete('c', at: _now);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('programs-form-filter')), findsNothing);
    expect(_titlesInOrder(tester), hasLength(3));

    // Restoring it brings the chip back, but not the filter.
    await repos.dances.restore('c', at: _now);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('programs-form-contra')), findsOneWidget);
    expect(_titlesInOrder(tester), hasLength(3));
  });

  testWidgets('the list builds only the rows on screen', (tester) async {
    // Many programs of mixed types (ADR-006): the type line and the chips
    // must not make every row build. A measurement with timings is in
    // programs_list_bench_test.dart.
    final repos = openTestRepositories();
    await repos.dances.create(dance('c', DanceForm.contra));
    await repos.dances.create(dance('e', DanceForm.ecd));
    const count = 200;
    for (var i = 0; i < count; i++) {
      await repos.programs.create(
        _program(
          id: 'p$i',
          title: 'Program ${i.toString().padLeft(3, '0')}',
          slots: [
            if (i % 3 != 1) ProgramSlot(id: 'p$i-c', position: 0, danceId: 'c'),
            if (i % 3 != 0) ProgramSlot(id: 'p$i-e', position: 1, danceId: 'e'),
          ],
        ),
      );
    }
    await _pump(tester, repos);
    int built() => tester
        .widgetList(find.byType(ProgramListTile, skipOffstage: false))
        .length;
    expect(built(), inInclusiveRange(1, 40));
    await tester.tap(find.byKey(const ValueKey('programs-form-contra')));
    await tester.pumpAndSettle();
    expect(built(), inInclusiveRange(1, 40));
    expect(_titlesInOrder(tester).first, 'Program 000');
  });

  testWidgets('a deleted dance stops counting at once', (tester) async {
    final repos = openTestRepositories();
    await seed(repos);
    await _pump(tester, repos);
    expect(find.textContaining('Contra + English (ECD)'), findsWidgets);
    // A write to the dance alone: the programs are untouched.
    await repos.dances.softDelete('e', at: _now);
    await tester.pumpAndSettle();
    expect(find.textContaining('Contra + English (ECD)'), findsNothing);
    expect(
      find.byKey(const ValueKey('programs-form-filter')),
      findsNothing,
      reason: 'every program with a live dance is now contra only',
    );
  });

  testWidgets('the open program stays listed under a filter it fails', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await seed(repos);
    var hidden = 0;
    await tester.binding.setSurfaceSize(const Size(600, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) =>
            RepositoriesScope(repositories: repos, child: child!),
        home: ProgramsListScreen(
          selectedProgramId: 'p-mixed',
          onSelectedProgramHidden: () => hidden++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('programs-form-contra')));
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['Contra night', 'Mixed night']);
    expect(hidden, 0, reason: 'a chip does not close the open program');
  });

  testWidgets('a filter left without a chip is dropped', (tester) async {
    final repos = openTestRepositories();
    await seed(repos);
    await repos.programs.create(_program(id: 'p-none', title: 'Empty'));
    await _pump(tester, repos);
    await tester.tap(find.byKey(const ValueKey('programs-form-contra')));
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['Contra night']);
    // The English dance goes: every program with a dance is contra, so no
    // chips are offered, and the program with no dances is listed again.
    await repos.dances.softDelete('e', at: _now);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('programs-form-filter')), findsNothing);
    expect(_titlesInOrder(tester), hasLength(4));
  });

  testWidgets('a filter left with no programs is dropped, not revived', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await seed(repos);
    await _pump(tester, repos);
    await tester.tap(find.byKey(const ValueKey('programs-form-ecd')));
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), ['English night']);
    // The only English program gains a contra dance: the filter has nothing
    // left to show, so every program is listed.
    final english = (await repos.programs.getById('p-ecd'))!;
    await repos.programs.update(
      english.copyWith(
        slots: [
          ...english.slots,
          ProgramSlot(id: 's5', position: 1, danceId: 'c'),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), hasLength(3));
    // A new English program does not bring the old filter back.
    await repos.programs.create(
      _program(
        id: 'p-ecd2',
        title: 'Another English night',
        slots: [ProgramSlot(id: 's6', position: 0, danceId: 'e')],
      ),
    );
    await tester.pumpAndSettle();
    expect(_titlesInOrder(tester), hasLength(4));
  });
}
