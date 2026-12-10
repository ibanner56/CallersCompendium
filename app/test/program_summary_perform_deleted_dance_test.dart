import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/dance_share_fields_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/perform_program_screen.dart';
import 'package:compendium_app/src/screens/program_summary_screen.dart';

import 'support/fake_wakelock.dart';
import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

final _now = DateTime.utc(2026, 1, 1);

/// Guards [ProgramSummaryScreen]'s Perform entry point: it must hand the
/// soft-deleted slot dances it resolves to [PerformProgramScreen.danceOverrides]
/// (the editor's twin is in `program_editor_perform_deleted_dance_test.dart`).
void main() {
  testWidgets('Perform from the summary keeps a soft-deleted slot dance and '
      'marks it deleted', (tester) async {
    installFakeWakelock();
    await tester.binding.setSurfaceSize(const Size(1000, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    await repos.dances.create(
      Dance(
        id: 'd1',
        title: 'Gone Dance',
        figures: [
          Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
        ],
        status: DanceStatus.active,
        createdAt: _now,
        updatedAt: _now,
      ),
    );
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Barn Dance',
        status: ProgramStatus.draft,
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        createdAt: _now,
        updatedAt: _now,
      ),
    );
    await repos.dances.softDelete('d1', at: _now);
    final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
    addTearDown(dialect.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(notifier: dialect, child: child!),
        ),
        home: const ProgramSummaryScreen(programId: 'p1'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('summary-perform')));
    await tester.pumpAndSettle();

    final perform = find.byType(PerformProgramScreen);
    expect(perform, findsOneWidget);
    final l10n = AppLocalizations.of(tester.element(perform));
    expect(tester.widget<PerformProgramScreen>(perform).danceOverrides.keys, [
      'd1',
    ]);
    expect(
      find.text('Gone Dance ${l10n.programsDeletedDanceFallback}'),
      findsOneWidget,
    );
    expect(find.text(l10n.programsDanceUnavailable), findsNothing);
  });

  testWidgets(
    'Perform from the summary shows the author of a soft-deleted slot '
    'dance whose choreographer is also soft-deleted',
    (tester) async {
      installFakeWakelock();
      await tester.binding.setSurfaceSize(const Size(1000, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'c1', name: 'Gene Hubert'),
      );
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Gone Dance',
          authorIds: const ['c1'],
          figures: [
            Figure(move: 'chain', params: {'who': 'role2s', 'beats': 16}),
          ],
          status: DanceStatus.active,
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await repos.dances.softDelete('d1', at: _now);
      await repos.choreographers.delete('c1', at: _now);
      final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
      addTearDown(dialect.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => RepositoriesScope(
            repositories: repos,
            child: ActiveDialectScope(notifier: dialect, child: child!),
          ),
          home: const ProgramSummaryScreen(programId: 'p1'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();

      expect(find.byType(PerformProgramScreen), findsOneWidget);
      expect(find.text('Gene Hubert'), findsOneWidget);
    },
  );

  testWidgets(
    'the copied set list names the author of a soft-deleted dance whose '
    'choreographer is also soft-deleted',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'c1', name: 'Gene Hubert'),
      );
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'c2', name: 'Ann Live'),
      );
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Gone Dance',
          authorIds: const ['c1', 'c2'],
          figures: const [],
          status: DanceStatus.active,
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await repos.dances.softDelete('d1', at: _now);
      await repos.choreographers.delete('c1', at: _now);
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
      addTearDown(dialect.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => RepositoriesScope(
            repositories: repos,
            child: ActiveDialectScope(notifier: dialect, child: child!),
          ),
          home: DanceShareFieldsScope(
            notifier: ValueNotifier(DanceShareField.allExceptTunes),
            child: const ProgramSummaryScreen(programId: 'p1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy set list'));
      await tester.pumpAndSettle();

      // In credit order, the trashed author first.
      expect(copied, contains('by Gene Hubert, Ann Live'));
    },
  );

  testWidgets(
    'the program summary copied card names the interpreter of a soft-deleted dance '
    'whose interpreter is also soft-deleted',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'i1', name: 'Cecil Sharp'),
      );
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Gone Dance',
          form: DanceForm.ecd,
          interpreterIds: const ['i1'],
          interpretedOn: PartialDate(1916),
          figures: [
            Figure(move: 'swing', params: {'who': 'partners', 'beats': 8}),
          ],
          status: DanceStatus.active,
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await repos.dances.softDelete('d1', at: _now);
      await repos.choreographers.delete('i1', at: _now);
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
      addTearDown(dialect.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => RepositoriesScope(
            repositories: repos,
            child: ActiveDialectScope(notifier: dialect, child: child!),
          ),
          home: DanceShareFieldsScope(
            notifier: ValueNotifier(DanceShareField.allExceptTunes),
            child: const ProgramSummaryScreen(programId: 'p1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy set list'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          const ValueKey('program-figures-prompt-set-list-and-figures'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('program-figures-prompt-confirm')),
      );
      await tester.pumpAndSettle();

      expect(copied, contains('Interpreted by Cecil Sharp (1916)'));
    },
  );
}
