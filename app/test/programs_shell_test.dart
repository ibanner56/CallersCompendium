import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/mark_all_sets_status_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/screens/perform_program_screen.dart';
import 'package:compendium_app/src/screens/program_editor_screen.dart';
import 'package:compendium_app/src/screens/program_summary_screen.dart';
import 'package:compendium_app/src/search/program_sort.dart' show ProgramSort;
import 'package:compendium_app/src/widgets/brand_mark.dart';
import 'package:compendium_app/src/widgets/empty_state.dart';
import 'package:compendium_app/src/widgets/skeleton.dart';
import 'package:compendium_app/src/screens/programs_shell.dart';

import 'support/test_repositories.dart';
import 'support/l10n_harness.dart';

final _now = DateTime.utc(2026, 1, 1);

class _ControlledProgramRepository extends ProgramRepository {
  _ControlledProgramRepository(super.db);

  final updates = StreamController<List<Program>>.broadcast();

  @override
  Stream<List<Program>> watchAll({
    bool includeDeleted = false,
    bool includeVenues = false,
  }) => updates.stream;
}

Program _program({required String id, required String title}) => Program(
  id: id,
  title: title,
  status: ProgramStatus.draft,
  slots: const [],
  createdAt: _now,
  updatedAt: _now,
);

Dance _dance({required String id, required String title, DanceLevel? level}) =>
    Dance(
      id: id,
      title: title,
      authorIds: const [],
      tagIds: const [],
      form: DanceForm.contra,
      formation: const Formation(FormationShape.dupleImproper),
      status: DanceStatus.active,
      level: level,
      figures: const [],
      customFields: const [],
      hook: '',
      createdAt: _now,
      updatedAt: _now,
    );

/// Reads a keyed Perform [Text] (e.g. the clock or position label), which live
/// inside an [ExcludeSemantics] wrapper but are still in the widget tree.
String _perfText(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

/// Parses a `MM:SS` / `H:MM:SS` clock readout into whole seconds.
int _perfSeconds(String display) {
  final parts = display.split(':').map(int.parse).toList();
  return parts.length == 3
      ? parts[0] * 3600 + parts[1] * 60 + parts[2]
      : parts[0] * 60 + parts[1];
}

Future<void> _pumpWide(
  WidgetTester tester,
  CompendiumRepositories repos, {
  bool markAllSetsStatus = true,
  Size size = const Size(1400, 900),
  Locale locale = const Locale('en'),
  double textScale = 1,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(
          notifier: ValueNotifier<Dialect>(Dialect.canonical),
          child: MarkAllSetsStatusScope(
            notifier: ValueNotifier<bool>(markAllSetsStatus),
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
          ),
        ),
      ),
      home: const ProgramsShell(),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Future<void> _pumpNarrow(
  WidgetTester tester,
  CompendiumRepositories repos,
) async {
  tester.view.physicalSize = const Size(600, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(
          notifier: ValueNotifier<Dialect>(Dialect.canonical),
          child: child!,
        ),
      ),
      home: const ProgramsShell(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('unselected summary guidance (A12)', () {
    const body =
        'When you open a program from the list, its summary appears here.';

    void expectGuidance() {
      expect(find.text('Program summary'), findsOneWidget);
      expect(find.text(body), findsOneWidget);
      expect(find.text('Select a program'), findsNothing);
      expect(find.byType(ProgramSummaryPane), findsNothing);
    }

    testWidgets('empty panes give a possible keyboard creation path', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpWide(tester, repos, size: const Size(1024, 768));
      expect(find.text('No programs yet'), findsOneWidget);
      expectGuidance();
      final create = find.byKey(const ValueKey('empty-new-program'));
      expect(create, findsOneWidget);
      expect(find.byKey(const ValueKey('new-program')), findsNothing);

      final semantics = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.text('Program summary')),
        matchesSemantics(label: 'Program summary', isHeader: true),
      );
      semantics.dispose();
      final focus = Focus.of(tester.element(find.text('New program')));
      for (var i = 0; i < 20 && !focus.hasFocus; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(focus.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(ProgramEditorScreen), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('program-title')),
        'First program',
      );
      await tester.tap(find.byKey(const ValueKey('save-program')));
      await tester.pumpAndSettle();
      expect(find.byType(ProgramSummaryPane), findsOneWidget);
      expect((await repos.programs.listAll()).single.title, 'First program');
      expect(find.text(body), findsNothing);
    });

    testWidgets('zero to one to zero preserves guidance and selection', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpWide(tester, repos);
      expectGuidance();
      await repos.programs.create(_program(id: 'p1', title: 'Barn Dance'));
      await tester.pumpAndSettle();
      expect(find.text('Barn Dance'), findsOneWidget);
      expect(find.text('No programs yet'), findsNothing);
      expectGuidance();
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();
      expect(find.byType(ProgramSummaryPane), findsOneWidget);
      await repos.programs.create(_program(id: 'p2', title: 'Other program'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ProgramSummaryPane>(find.byType(ProgramSummaryPane))
            .programId,
        'p1',
      );
      await repos.programs.softDelete('p2', at: _now);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('summary-delete')));
      await tester.pumpAndSettle();
      expect(find.text('No programs yet'), findsOneWidget);
      expectGuidance();
      tester.view.physicalSize = const Size(600, 900);
      await tester.pumpAndSettle();
      expect(find.text(body), findsNothing);
      expect(find.byKey(const ValueKey('empty-new-program')), findsOneWidget);
      tester.view.physicalSize = const Size(1024, 768);
      await tester.pumpAndSettle();
      expectGuidance();
      expect(tester.takeException(), isNull);
    });

    testWidgets('archived-only recovery still opens the summary', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Archived dance'));
      await repos.programs.archive('p1', at: _now);
      await _pumpWide(tester, repos);
      expect(find.text('All your programs are archived.'), findsOneWidget);
      expect(find.text('No programs yet'), findsNothing);
      expectGuidance();
      await tester.tap(find.byKey(const ValueKey('empty-show-archived')));
      await tester.pumpAndSettle();
      expect(find.text('Archived dance'), findsOneWidget);
      expectGuidance();
      await tester.tap(find.text('Archived dance'));
      await tester.pumpAndSettle();
      expect(find.byType(ProgramSummaryPane), findsOneWidget);
      expect(find.text(body), findsNothing);
    });

    testWidgets('loading and load errors do not claim an empty library', (
      tester,
    ) async {
      final db = openWidgetTestDatabase();
      final programs = _ControlledProgramRepository(db);
      addTearDown(programs.updates.close);
      final repos = CompendiumRepositories(
        db,
        shippedTaxonomies.anyForm,
        taxonomyForForm: shippedTaxonomies.forForm,
        programs: programs,
      );
      await _pumpWide(tester, repos, settle: false);
      expect(find.byType(SkeletonListView), findsOneWidget);
      expect(find.text('No programs yet'), findsNothing);
      expect(find.byKey(const ValueKey('new-program')), findsNothing);
      expect(find.byKey(const ValueKey('empty-new-program')), findsNothing);
      expect(
        find.textContaining(AppLocalizationsEn().programsNewProgram),
        findsNothing,
        reason: 'The loading state has no creation action to point to.',
      );
      expectGuidance();
      programs.updates.addError(StateError('injected list failure'));
      await tester.pumpAndSettle();
      expect(
        find.text(AppLocalizationsEn().programsListLoadError),
        findsOneWidget,
      );
      expect(find.text('No programs yet'), findsNothing);
      expect(find.byKey(const ValueKey('new-program')), findsNothing);
      expect(find.byKey(const ValueKey('empty-new-program')), findsNothing);
      expect(
        find.textContaining(AppLocalizationsEn().programsNewProgram),
        findsNothing,
        reason: 'The error state has no creation action to point to.',
      );
      expectGuidance();
    });

    for (final locale in testSupportedLocales) {
      testWidgets(
        '${locale.languageCode} guidance fits at 2x and narrow resize',
        (tester) async {
          final repos = openTestRepositories();
          await _pumpWide(
            tester,
            repos,
            size: const Size(1024, 768),
            locale: locale,
            textScale: 2,
          );
          final l10n = AppLocalizations.of(
            tester.element(find.byType(ProgramsShell)),
          );
          final title = find.text(l10n.programsSelectTitle);
          final guidance = find.text(l10n.programsSelectBody);
          expect(title, findsOneWidget);
          expect(guidance, findsOneWidget);
          expect(find.text(l10n.programsEmptyTitle), findsOneWidget);
          for (final text in [title, guidance]) {
            expect(tester.widget<Text>(text).maxLines, isNull);
            expect(tester.getRect(text).right, lessThanOrEqualTo(1024));
            expect(tester.getRect(text).bottom, lessThanOrEqualTo(768));
          }
          expect(tester.takeException(), isNull);
          tester.view.physicalSize = const Size(600, 900);
          await tester.pumpAndSettle();
          expect(guidance, findsNothing);
          expect(
            find.byKey(const ValueKey('empty-new-program')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  testWidgets('the empty-detail pane carries the brand mark', (tester) async {
    final repos = openTestRepositories();
    await _pumpWide(tester, repos);
    final pane = find.ancestor(
      of: find.text(AppLocalizationsEn().programsSelectTitle),
      matching: find.byType(EmptyState),
    );
    expect(
      find.descendant(of: pane, matching: find.byType(BrandMark)),
      findsOneWidget,
    );
  });

  testWidgets('empty-detail pane body text uses onSurfaceVariant (AA)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpWide(tester, repos);

    final bodyText = AppLocalizationsEn().programsSelectBody;
    final finder = find.text(bodyText);
    expect(finder, findsOneWidget);

    // Body text must use a text colour role (onSurfaceVariant, >=4.5:1), not
    // the hairline outlineVariant role (~1.5:1 against the pane).
    final textWidget = tester.widget<Text>(finder);
    final scheme = Theme.of(tester.element(finder)).colorScheme;
    expect(textWidget.style?.color, scheme.onSurfaceVariant);
    expect(textWidget.style?.color, isNot(scheme.outlineVariant));
  });

  testWidgets(
    'wide split-pane list and summary FABs coexist and survive a route '
    'transition without a duplicate hero-tag crash',
    (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Barn Dance'));

      await _pumpWide(tester, repos);

      // Select the program so the summary pane (and its "Open builder" FAB)
      // renders alongside the list pane's "New program" FAB.
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      // Both default-styled FABs are present in the same subtree. Before the
      // fix they shared the default Hero tag, which crashed on the next route
      // transition with "multiple heroes that share the same tag".
      expect(find.byKey(const ValueKey('new-program')), findsOneWidget);
      expect(find.byKey(const ValueKey('open-builder')), findsOneWidget);

      // Opening the builder pushes a full-screen route, driving a Hero
      // transition that scans the outgoing subtree for heroes.
      await tester.tap(find.byKey(const ValueKey('open-builder')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(ProgramEditorScreen), findsOneWidget);
    },
  );

  testWidgets('the summary set-list heading names a note apart from the '
      'dances (#3121 P4)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Petronella'));
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Barn Dance',
        status: ProgramStatus.draft,
        slots: [
          ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's1', position: 1, text: 'Waltz'),
        ],
        createdAt: _now,
        updatedAt: _now,
      ),
    );
    await _pumpWide(tester, repos);
    await tester.tap(find.text('Barn Dance'));
    await tester.pumpAndSettle();
    expect(find.text('Set list (1 dance · 1 note)'), findsOneWidget);
  });

  testWidgets(
    'summary pane renders the set list in order with ALT alternates indented '
    'under their primary and free-text slots as text',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'd1',
          title: 'Chase the Squirrel',
          level: DanceLevel.beginner,
        ),
      );
      await repos.dances.create(_dance(id: 'd2', title: 'Petronella'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [
            ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's1', position: 1, danceId: 'd2', isAlt: true),
            ProgramSlot(id: 's2', position: 2, text: 'Break'),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      // Section header carries the planned dance count: the alternate and
      // the break are not dances the evening is planned for (GIG-10).
      expect(find.text('Set list (1 dance)'), findsOneWidget);

      // Only the planned dance is numbered: the alternate shows ALT and the
      // break has no number, as in the set list's text and PDF (GIG-10).
      // Scoped to the summary pane: the program list beside it carries a
      // "this week" calendar strip whose day numbers come from the wall clock
      // and collide with '1'/'2' in the week around the 1st and 2nd.
      final summary = find.byType(ProgramSummaryPane);
      expect(
        find.descendant(of: summary, matching: find.text('1')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: summary, matching: find.text('2')),
        findsNothing,
      );

      // All three slots render.
      expect(find.text('Chase the Squirrel'), findsOneWidget);
      expect(find.text('Petronella'), findsOneWidget);
      expect(find.text('Break'), findsOneWidget);

      // The dance rows are tappable; the free-text slot is not.
      expect(find.byKey(const ValueKey('summary-slot-s0')), findsOneWidget);
      expect(find.byKey(const ValueKey('summary-slot-s1')), findsOneWidget);
      expect(find.byKey(const ValueKey('summary-slot-s2')), findsNothing);

      // Primary secondary line surfaces formation + level.
      expect(find.text('Improper · Beginner'), findsOneWidget);

      // The alternate (s1) renders indented (extra left padding) relative to
      // its primary (s0) and shows an "Alt" label + icon, never colour alone.
      expect(find.text('Alt'), findsOneWidget);
      expect(find.byIcon(Icons.subdirectory_arrow_right), findsOneWidget);
      final primaryLeft = tester
          .getTopLeft(find.byKey(const ValueKey('summary-slot-s0')))
          .dx;
      final altLeft = tester
          .getTopLeft(find.byKey(const ValueKey('summary-slot-s1')))
          .dx;
      expect(altLeft, greaterThan(primaryLeft));

      // Position order: primary dance sits above its alternate, which sits
      // above the trailing free-text slot.
      final primaryTop = tester.getTopLeft(find.text('Chase the Squirrel')).dy;
      final altTop = tester.getTopLeft(find.text('Petronella')).dy;
      final breakTop = tester.getTopLeft(find.text('Break')).dy;
      expect(primaryTop, lessThan(altTop));
      expect(altTop, lessThan(breakTop));
    },
  );

  testWidgets('summary pane omits ALT alternates when hideAlternates is set', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'd1', title: 'Chase the Squirrel', level: DanceLevel.beginner),
    );
    await repos.dances.create(_dance(id: 'd2', title: 'Petronella'));
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Barn Dance',
        status: ProgramStatus.draft,
        hideAlternates: true,
        slots: [
          ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's1', position: 1, danceId: 'd2', isAlt: true),
          ProgramSlot(id: 's2', position: 2, text: 'Break'),
        ],
        createdAt: _now,
        updatedAt: _now,
      ),
    );

    await _pumpWide(tester, repos);
    await tester.tap(find.text('Barn Dance'));
    await tester.pumpAndSettle();

    // The primary and free-text slots still render; the ALT is omitted.
    expect(find.text('Chase the Squirrel'), findsOneWidget);
    expect(find.text('Break'), findsOneWidget);
    expect(find.text('Petronella'), findsNothing);
    expect(find.byKey(const ValueKey('summary-slot-s1')), findsNothing);
    expect(find.text('Alt'), findsNothing);
  });

  testWidgets(
    'tapping a dance row in the summary set list opens DanceDetailScreen',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      expect(find.byType(DanceDetailScreen), findsNothing);

      await tester.tap(find.byKey(const ValueKey('summary-slot-s0')));
      await tester.pumpAndSettle();

      expect(find.byType(DanceDetailScreen), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reimport-dance')), findsOneWidget);
    },
  );

  testWidgets(
    'a dance row exposes a single button semantics node (role + label + '
    'focusable + tap action)',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.byKey(const ValueKey('summary-slot-s0'))),
        isSemantics(
          label:
              'Chase the Squirrel. Improper. No figures, notes or walkthrough',
          isButton: true,
          isFocusable: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    },
  );

  testWidgets(
    'a dance in Recently deleted keeps its title, marked as deleted, and its '
    'row opens nothing (GIG-11)',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      // The dance is soft-deleted after the program references it. It is
      // still restorable, so the caller must be able to tell which dance it
      // is, as in Perform.
      await repos.dances.softDelete('d1', at: _now);

      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      expect(find.text('Chase the Squirrel (deleted dance)'), findsOneWidget);
      expect(find.text('Dance unavailable'), findsNothing);
      // The dance details read live dances only, so the row is not a button.
      final row = find.byKey(const ValueKey('summary-slot-s0'));
      expect(tester.widget<InkWell>(row).onTap, isNull);
      expect(
        find.descendant(of: row, matching: find.byIcon(Icons.chevron_right)),
        findsNothing,
      );
    },
  );

  testWidgets('a dance id that resolves to nothing renders a non-tappable '
      '"Dance unavailable" fallback', (tester) async {
    final repos = openTestRepositories();
    // A slot whose dance id names no row at all: only reachable with the
    // foreign key off, as from an older or damaged database.
    await repos.db.customStatement('PRAGMA foreign_keys = OFF');
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Barn Dance',
        status: ProgramStatus.draft,
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'gone')],
        createdAt: _now,
        updatedAt: _now,
      ),
    );
    await repos.db.customStatement('PRAGMA foreign_keys = ON');

    await _pumpWide(tester, repos);
    await tester.tap(find.text('Barn Dance'));
    await tester.pumpAndSettle();

    expect(find.text('Dance unavailable'), findsOneWidget);
    expect(find.byKey(const ValueKey('summary-slot-s0')), findsNothing);
  });

  testWidgets('an empty program shows the teaching empty state', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Barn Dance'));

    await _pumpWide(tester, repos);
    await tester.tap(find.text('Barn Dance'));
    await tester.pumpAndSettle();

    expect(find.text('Set list (0 dances)'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('summary-set-list-empty')),
      findsOneWidget,
    );
  });

  testWidgets(
    'the summary pane renders a reachable "Perform this program" action for a '
    'program with slots, and tapping it opens PerformProgramScreen',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('summary-perform')), findsOneWidget);
      expect(find.byType(PerformProgramScreen), findsNothing);

      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();

      // The current saved program is handed to the Perform view.
      expect(find.byType(PerformProgramScreen), findsOneWidget);
      expect(find.text('Chase the Squirrel'), findsOneWidget);
    },
  );

  testWidgets(
    'the summary Perform launcher resumes position + clock on re-entry (#434)',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'First Dance'));
      await repos.dances.create(_dance(id: 'd2', title: 'Second Dance'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [
            ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's1', position: 1, danceId: 'd2'),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      // Launch Perform from the summary pane's own launcher.
      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();
      expect(find.byType(PerformProgramScreen), findsOneWidget);

      // Advance to slot 2 and let the clock run.
      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pump();
      expect(_perfText(tester, 'perform-position'), 'Slot 2 of 2');
      await tester.pump(const Duration(seconds: 8));
      final clockBefore = _perfSeconds(_perfText(tester, 'perform-clock'));
      expect(clockBefore, greaterThanOrEqualTo(8));

      // Guarded exit back to the summary.
      await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
      await tester.pumpAndSettle();
      expect(find.byType(PerformProgramScreen), findsNothing);

      // Re-launch from the summary: the independently owned in-memory snapshot
      // resumes at slot 2 with the clock preserved, not reset to slot 1.
      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();
      expect(find.byType(PerformProgramScreen), findsOneWidget);
      expect(_perfText(tester, 'perform-position'), 'Slot 2 of 2');
      expect(
        _perfSeconds(_perfText(tester, 'perform-clock')),
        greaterThanOrEqualTo(clockBefore),
      );
    },
  );

  testWidgets(
    'the summary Perform launcher keeps the dance-start mark on re-entry '
    '(#1659)',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'First Dance'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [
            ProgramSlot(
              id: 's0',
              position: 0,
              danceId: 'd1',
              walkthroughMinutes: 2,
              danceMinutes: 3,
            ),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();

      await tester.pump(const Duration(seconds: 10));
      await tester.tap(find.byKey(const ValueKey('perform-dance-start')));
      await tester.pump();
      final before = _perfText(tester, 'perform-walkthrough-actual');

      await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
      await tester.pumpAndSettle();
      expect(find.byType(PerformProgramScreen), findsNothing);

      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('perform-dance-start')),
            )
            .isSelected,
        isTrue,
      );
      expect(_perfText(tester, 'perform-walkthrough-actual'), before);
    },
  );

  testWidgets(
    'the "Perform this program" action is disabled for a program with no slots',
    (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Barn Dance'));

      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      // The action is present but a dead-button guard is in place: the button
      // is disabled (no tap action exposed to AT), never absent-and-tappable.
      final finder = find.byKey(const ValueKey('summary-perform'));
      expect(finder, findsOneWidget);

      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(finder),
        isSemantics(
          tooltip: 'Add at least one slot to perform this program',
          isButton: true,
          isEnabled: false,
          hasEnabledState: true,
          hasTapAction: false,
        ),
      );
      handle.dispose();
    },
  );

  testWidgets(
    'the enabled "Perform this program" action exposes a single button node '
    '(role + tooltip + focusable + tap action)',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.byKey(const ValueKey('summary-perform'))),
        isSemantics(
          tooltip: 'Perform this program',
          isButton: true,
          isFocusable: true,
          isEnabled: true,
          hasEnabledState: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    },
  );

  testWidgets('the summary pane FAB is labelled "Edit program"', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(_program(id: 'p1', title: 'Barn Dance'));

    await _pumpWide(tester, repos);
    await tester.tap(find.text('Barn Dance'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('open-builder')), findsOneWidget);
    expect(find.text('Edit program'), findsOneWidget);
  });

  testWidgets(
    'mark-all-performed marks every dance slot performed and persists',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('mark-all-performed')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();

      // Feedback is announced and the change is written through immediately —
      // the summary shows a saved program, not a draft.
      expect(
        find.text(
          'Marked all dances performed and set the status to Performed.',
        ),
        findsOneWidget,
      );
      final saved = await repos.programs.getById('p1');
      expect(saved!.slots.single.performedAt, isNotNull);
    },
  );

  // F5: an alternate counts as called only once it is marked by hand
  // (maintainer ruling, 2026-10-28), so Mark all performed skips it and says so.
  testWidgets('summary mark-all skips alternates and says so', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'chorus', title: 'Chorus Jig'));
    await repos.dances.create(_dance(id: 'hulls', title: "Hull's Victory"));
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Barn Dance',
        status: ProgramStatus.draft,
        slots: [
          ProgramSlot(id: 's0', position: 0, danceId: 'chorus'),
          ProgramSlot(id: 's1', position: 1, danceId: 'hulls', isAlt: true),
        ],
        createdAt: _now,
        updatedAt: _now,
      ),
    );

    await _pumpWide(tester, repos);
    await tester.tap(find.text('Barn Dance'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Marked all dances performed except alternates, and set the status '
        'to Performed. Mark an alternate yourself if you called it.',
      ),
      findsOneWidget,
    );
    final saved = (await repos.programs.getById('p1'))!;
    expect(saved.slots[0].performedAt, isNotNull);
    expect(saved.slots[1].performedAt, isNull);
  });

  // #3121 P2 (maintainer): after Mark all performed, a position whose
  // alternate was already marked by hand now has both marked. The rule is
  // unchanged (both stay marked); a non-blocking cue says so, with Review
  // beside Undo.
  group('both the planned dance and its alternate marked (#3121 P2)', () {
    const cue =
        '1 position now has both the planned dance and its alternate marked.';

    Future<CompendiumRepositories> seed({
      required bool alternateMarked,
      int filler = 0,
    }) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'chorus', title: 'Chorus Jig'));
      await repos.dances.create(_dance(id: 'hulls', title: "Hull's Victory"));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [
            for (var i = 0; i < filler; i++)
              ProgramSlot(id: 'f$i', position: i, text: 'Note $i'),
            ProgramSlot(id: 's0', position: filler, danceId: 'chorus'),
            ProgramSlot(
              id: 's1',
              position: filler + 1,
              danceId: 'hulls',
              isAlt: true,
              performedAt: alternateMarked
                  ? DateTime.utc(2026, 1, 1, 20)
                  : null,
            ),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      return repos;
    }

    testWidgets('the summary says so, beside Review and Undo, and keeps both '
        'marks', (tester) async {
      final repos = await seed(alternateMarked: true);
      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();

      expect(find.textContaining(cue), findsOneWidget);
      expect(find.byKey(const ValueKey('mark-all-review')), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
      final saved = (await repos.programs.getById('p1'))!;
      expect(saved.slots.every((s) => s.performedAt != null), isTrue);
    });

    testWidgets('no cue when the alternate was not marked', (tester) async {
      final repos = await seed(alternateMarked: false);
      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();

      expect(find.textContaining('position'), findsNothing);
      expect(find.byKey(const ValueKey('mark-all-review')), findsNothing);
      expect(find.text('Undo'), findsOneWidget);
    });

    testWidgets('Review brings the position into view and keeps Undo', (
      tester,
    ) async {
      final repos = await seed(alternateMarked: true, filler: 40);
      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('summary-slot-s0'));
      expect(row.hitTestable(), findsNothing);

      await tester.tap(find.byKey(const ValueKey('mark-all-review')));
      await tester.pumpAndSettle();
      expect(row.hitTestable(), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
    });
  });

  testWidgets('summary mark-all explains an alternate left unmarked', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final called = DateTime.utc(2025, 12, 31, 20);
    await repos.dances.create(_dance(id: 'chorus', title: 'Chorus Jig'));
    await repos.dances.create(_dance(id: 'hulls', title: "Hull's Victory"));
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Barn Dance',
        status: ProgramStatus.draft,
        slots: [
          ProgramSlot(
            id: 's0',
            position: 0,
            danceId: 'chorus',
            performedAt: called,
          ),
          ProgramSlot(id: 's1', position: 1, danceId: 'hulls', isAlt: true),
        ],
        createdAt: _now,
        updatedAt: _now,
      ),
    );

    // With the status left alone (GIG-12's setting off) there is nothing at
    // all to do; the status-setting case is covered by the GIG-12 group.
    await _pumpWide(tester, repos, markAllSetsStatus: false);
    await tester.tap(find.text('Barn Dance'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Marked all dances performed except alternates. '
        'Mark an alternate yourself if you called it.',
      ),
      findsOneWidget,
    );
    final stored = (await repos.programs.getById('p1'))!;
    expect(stored.slots.map((s) => s.performedAt), [called, null]);
  });

  testWidgets(
    'summary mark-all Undo preserves prior stamps and intervening edits',
    (tester) async {
      final repos = openTestRepositories();
      final prior = DateTime.utc(2025, 12, 31, 20);
      final later = DateTime.utc(2026, 1, 2, 20);
      await repos.dances.create(_dance(id: 'd1', title: 'Already Called'));
      await repos.dances.create(_dance(id: 'd2', title: 'Newly Called'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [
            ProgramSlot(
              id: 's0',
              position: 0,
              danceId: 'd1',
              performedAt: prior,
            ),
            ProgramSlot(id: 's1', position: 1, danceId: 'd2'),
            ProgramSlot(id: 's2', position: 2, text: 'Break'),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();

      final marked = await repos.programs.getById('p1');
      await repos.programs.update(
        marked!.copyWith(
          title: 'Edited while Undo was available',
          slots: [
            marked.slots[0],
            marked.slots[1].copyWith(performedAt: later),
            marked.slots[2],
          ],
          updatedAt: later,
        ),
      );

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      final saved = await repos.programs.getById('p1');
      expect(saved!.title, 'Edited while Undo was available');
      expect(saved.slots[0].performedAt, prior);
      expect(saved.slots[1].performedAt, later);
      expect(saved.slots[2].performedAt, isNull);
    },
  );

  // GIG-12 (maintainer decision 2026-10-29, with the note): Mark all
  // performed also sets the status, behind a setting that is on by default,
  // and Undo puts the marks and the status back together.
  group('summary mark-all and the program status (GIG-12)', () {
    Future<CompendiumRepositories> seed({
      required ProgramStatus status,
      DateTime? performedAt,
    }) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: status,
          slots: [
            ProgramSlot(
              id: 's0',
              position: 0,
              danceId: 'd1',
              performedAt: performedAt,
            ),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      return repos;
    }

    Future<void> markAll(WidgetTester tester) async {
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
      await tester.pumpAndSettle();
    }

    testWidgets('sets Performed, and Undo puts the status back', (
      tester,
    ) async {
      final repos = await seed(status: ProgramStatus.finalized);
      await _pumpWide(tester, repos);
      await markAll(tester);

      expect(
        find.text(
          'Marked all dances performed and set the status to Performed.',
        ),
        findsOneWidget,
      );
      final marked = (await repos.programs.getById('p1'))!;
      expect(marked.status, ProgramStatus.performed);
      expect(marked.slots.single.performedAt, isNotNull);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      final undone = (await repos.programs.getById('p1'))!;
      expect(undone.status, ProgramStatus.finalized);
      expect(undone.slots.single.performedAt, isNull);
    });

    testWidgets('sets Performed when every dance was already marked', (
      tester,
    ) async {
      final called = DateTime.utc(2025, 12, 31, 20);
      final repos = await seed(
        status: ProgramStatus.draft,
        performedAt: called,
      );
      await _pumpWide(tester, repos);
      await markAll(tester);

      final marked = (await repos.programs.getById('p1'))!;
      expect(marked.status, ProgramStatus.performed);
      expect(marked.slots.single.performedAt, called);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      final undone = (await repos.programs.getById('p1'))!;
      expect(undone.status, ProgramStatus.draft);
      expect(undone.slots.single.performedAt, called);
    });

    testWidgets('Undo keeps a status changed since', (tester) async {
      final repos = await seed(status: ProgramStatus.draft);
      await _pumpWide(tester, repos);
      await markAll(tester);

      final marked = (await repos.programs.getById('p1'))!;
      await repos.programs.update(
        marked.copyWith(status: ProgramStatus.finalized),
      );
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      final undone = (await repos.programs.getById('p1'))!;
      expect(undone.status, ProgramStatus.finalized);
      expect(undone.slots.single.performedAt, isNull);
    });

    testWidgets('leaves the status alone with the setting off', (tester) async {
      final repos = await seed(status: ProgramStatus.draft);
      await _pumpWide(tester, repos, markAllSetsStatus: false);
      await markAll(tester);

      expect(find.text('Marked all dances performed.'), findsOneWidget);
      final marked = (await repos.programs.getById('p1'))!;
      expect(marked.status, ProgramStatus.draft);
      expect(marked.slots.single.performedAt, isNotNull);
    });
  });

  testWidgets('summary navigation invalidates the bulk Undo action', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Barn Dance',
        status: ProgramStatus.draft,
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        createdAt: _now,
        updatedAt: _now,
      ),
    );

    await _pumpWide(tester, repos);
    await tester.tap(find.text('Barn Dance'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('summary-perform')));
    await tester.pumpAndSettle();

    expect(find.byType(PerformProgramScreen), findsOneWidget);
    expect(find.text('Undo', skipOffstage: false), findsNothing);
  });

  testWidgets('summary Edit invalidates the bulk Undo action', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Barn Dance',
        status: ProgramStatus.draft,
        slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
        createdAt: _now,
        updatedAt: _now,
      ),
    );

    await _pumpWide(tester, repos);
    await tester.tap(find.text('Barn Dance'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mark-all-performed')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-builder')));
    await tester.pumpAndSettle();

    expect(find.byType(ProgramEditorScreen), findsOneWidget);
    expect(find.text('Undo', skipOffstage: false), findsNothing);
  });

  testWidgets(
    'wide split-pane: an in-pane Perform adjustment that changes the slot '
    'count refreshes the coexisting program list without a manual reload',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Chase the Squirrel'));
      await repos.dances.create(_dance(id: 'd2', title: 'Inserted Reel'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      await _pumpWide(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();

      // The left list tile starts at a single dance.
      expect(find.text('Contra · 1 dance'), findsOneWidget);

      // Enter the Perform view from the summary pane (Perform-first, no edit
      // mode) and grow the program via the in-event "adjust" sheet.
      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();
      expect(find.byType(PerformProgramScreen), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('perform-adjust')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('adjust-insert-dance')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('picker-add-d2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('adjust-done')));
      await tester.pumpAndSettle();

      // The adjustment persisted a second slot ...
      final saved = await repos.programs.getById('p1');
      expect(saved!.slots, hasLength(2));

      // ... and the coexisting list pane (still mounted beneath the Perform
      // route) reflects the new count with no back-navigation or manual
      // reload. Before the fix the tile stayed "1 dance" until re-navigated,
      // because the in-pane mutation never bumped the shared list refresh.
      expect(
        find.text('Contra · 2 dances', skipOffstage: false),
        findsOneWidget,
      );
      expect(find.text('Contra · 1 dance', skipOffstage: false), findsNothing);
    },
  );

  testWidgets('mark-all-performed is hidden when no slot has a dance', (
    tester,
  ) async {
    final repos = openTestRepositories();
    // A program whose only slot is free text (no dance) — nothing to mark.
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Barn Dance',
        status: ProgramStatus.draft,
        slots: [ProgramSlot(id: 's0', position: 0, text: 'Welcome')],
        createdAt: _now,
        updatedAt: _now,
      ),
    );

    await _pumpWide(tester, repos);
    await tester.tap(find.text('Barn Dance'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('mark-all-performed')), findsNothing);
  });

  group('narrow read-focused summary', () {
    testWidgets(
      'tapping a saved program opens a read-focused summary (not the edit '
      'builder) with a Perform-first action reachable in <=2 taps, without '
      'entering edit mode',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(
          _dance(id: 'd1', title: 'Chase the Squirrel'),
        );
        await repos.programs.create(
          Program(
            id: 'p1',
            title: 'Barn Dance',
            status: ProgramStatus.draft,
            slots: [ProgramSlot(id: 's0', position: 0, danceId: 'd1')],
            createdAt: _now,
            updatedAt: _now,
          ),
        );

        await _pumpNarrow(tester, repos);

        // Tap 1: open the program.
        await tester.tap(find.text('Barn Dance'));
        await tester.pumpAndSettle();

        // A read-focused summary — never the edit builder.
        expect(find.byType(ProgramSummaryScreen), findsOneWidget);
        expect(find.byType(ProgramEditorScreen), findsNothing);

        // A prominent, full-width Perform action plus an Edit action.
        expect(find.byKey(const ValueKey('summary-perform')), findsOneWidget);
        expect(find.text('Perform this program'), findsOneWidget);
        expect(find.byKey(const ValueKey('open-builder')), findsOneWidget);
        expect(find.text('Edit program'), findsOneWidget);

        // Tap 2: Perform — reachable without entering edit mode.
        await tester.tap(find.byKey(const ValueKey('summary-perform')));
        await tester.pumpAndSettle();

        expect(find.byType(PerformProgramScreen), findsOneWidget);
        expect(find.byType(ProgramEditorScreen), findsNothing);
        expect(find.text('Chase the Squirrel'), findsOneWidget);
      },
    );

    testWidgets('the summary Edit action opens the full-screen builder', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program(id: 'p1', title: 'Barn Dance'));

      await _pumpNarrow(tester, repos);

      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();
      expect(find.byType(ProgramEditorScreen), findsNothing);

      await tester.tap(find.byKey(const ValueKey('open-builder')));
      await tester.pumpAndSettle();

      expect(find.byType(ProgramEditorScreen), findsOneWidget);
    });

    testWidgets(
      'the prominent Perform action is disabled for a program with no slots',
      (tester) async {
        final repos = openTestRepositories();
        await repos.programs.create(_program(id: 'p1', title: 'Barn Dance'));

        await _pumpNarrow(tester, repos);

        await tester.tap(find.text('Barn Dance'));
        await tester.pumpAndSettle();

        final finder = find.byKey(const ValueKey('summary-perform'));
        expect(finder, findsOneWidget);
        // A dead-button guard: present but disabled (no tap action), never
        // absent-and-tappable.
        expect(tester.widget<FilledButton>(finder).onPressed, isNull);

        // The explanatory tooltip is still reachable (wraps the button).
        expect(
          find.byTooltip('Add at least one slot to perform this program'),
          findsOneWidget,
        );

        final handle = tester.ensureSemantics();
        expect(
          tester.getSemantics(finder),
          isSemantics(
            isButton: true,
            isEnabled: false,
            hasEnabledState: true,
            hasTapAction: false,
          ),
        );
        handle.dispose();
      },
    );
  });

  group('rotation across the split-pane breakpoint (issue #895)', () {
    /// Rotating a tablet crosses [AppBreakpoints.split] (900px): the
    /// narrow branch builds a bare [ProgramsListScreen]
    /// (`programs_shell.dart:70`) while the wide branch builds one nested in
    /// `Row > SizedBox > ScaffoldMessenger` (`:82-89`) — structurally
    /// different tree positions, so before the fix Flutter discards the old
    /// Element/State and mounts a fresh one there rather than reusing it. An
    /// in-list sort choice is therefore silently lost on rotation, a second
    /// and distinct defect from the "no persistence" gap #895 reports (there
    /// is nothing to "restore" here — the State itself is destroyed).
    testWidgets(
      'an in-list sort choice survives crossing the breakpoint from wide to '
      'narrow',
      (tester) async {
        final repos = openTestRepositories();
        await repos.programs.create(_program(id: 'p1', title: 'Zeta'));
        await repos.programs.create(_program(id: 'p2', title: 'Alpha'));

        await _pumpWide(tester, repos);

        // Switch off the Title default so a reset is observable.
        await tester.tap(find.byKey(const ValueKey('programs-sort')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Event date').last);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<PopupMenuButton<ProgramSort>>(
                find.byKey(const ValueKey('programs-sort')),
              )
              .initialValue,
          ProgramSort.eventDate,
        );

        // Cross the breakpoint downward (simulating a rotation) without
        // rebuilding the whole widget tree from scratch.
        tester.view.physicalSize = const Size(600, 1200);
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<PopupMenuButton<ProgramSort>>(
                find.byKey(const ValueKey('programs-sort')),
              )
              .initialValue,
          ProgramSort.eventDate,
          reason:
              'Crossing the breakpoint must reparent the existing '
              'ProgramsListScreen State, not rebuild it from scratch — '
              'losing the in-list sort choice is exactly the "rotation '
              'resets the list" defect this guard exists to catch.',
        );
      },
    );

    testWidgets(
      'an in-list sort choice survives crossing the breakpoint from narrow '
      'to wide',
      (tester) async {
        final repos = openTestRepositories();
        await repos.programs.create(_program(id: 'p1', title: 'Zeta'));
        await repos.programs.create(_program(id: 'p2', title: 'Alpha'));

        await _pumpNarrow(tester, repos);

        await tester.tap(find.byKey(const ValueKey('programs-sort')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Recently updated').last);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<PopupMenuButton<ProgramSort>>(
                find.byKey(const ValueKey('programs-sort')),
              )
              .initialValue,
          ProgramSort.recentlyUpdated,
        );

        tester.view.physicalSize = const Size(1400, 900);
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<PopupMenuButton<ProgramSort>>(
                find.byKey(const ValueKey('programs-sort')),
              )
              .initialValue,
          ProgramSort.recentlyUpdated,
          reason:
              'Same hazard in the other direction: narrow -> wide also '
              'swaps tree position (`programs_shell.dart:70` vs `:82-89`) '
              'and must reparent rather than rebuild.',
        );
      },
    );
  });

  group('Perform resume across the split-pane breakpoint (GIG-14)', () {
    Future<void> seedTwoSlotProgram(CompendiumRepositories repos) async {
      await repos.dances.create(_dance(id: 'd1', title: 'First Dance'));
      await repos.dances.create(_dance(id: 'd2', title: 'Second Dance'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [
            ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's1', position: 1, danceId: 'd2'),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
    }

    /// Opens Perform from the wide summary pane, moves to slot 2 and lets the
    /// clock run; returns the clock reading.
    Future<int> performToSlotTwo(WidgetTester tester) async {
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pump();
      expect(_perfText(tester, 'perform-position'), 'Slot 2 of 2');
      await tester.pump(const Duration(seconds: 8));
      return _perfSeconds(_perfText(tester, 'perform-clock'));
    }

    Future<void> exitPerform(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
      await tester.pumpAndSettle();
      expect(find.byType(PerformProgramScreen), findsNothing);
    }

    testWidgets('rotating to narrow mid-set keeps the place for the narrow '
        'summary', (tester) async {
      final repos = openTestRepositories();
      await seedTwoSlotProgram(repos);
      await _pumpWide(tester, repos);
      final clockBefore = await performToSlotTwo(tester);

      // The rotation rebuilds the shell's layout under Perform, disposing the
      // summary pane that launched it.
      tester.view.physicalSize = const Size(600, 1200);
      await tester.pumpAndSettle();
      expect(find.byType(PerformProgramScreen), findsOneWidget);
      await exitPerform(tester);

      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();
      expect(_perfText(tester, 'perform-position'), 'Slot 2 of 2');
      expect(
        _perfSeconds(_perfText(tester, 'perform-clock')),
        greaterThanOrEqualTo(clockBefore),
      );
    });

    testWidgets('leaving Perform after a rotation, then rotating back, keeps '
        'the place for the wide pane', (tester) async {
      final repos = openTestRepositories();
      await seedTwoSlotProgram(repos);
      await _pumpWide(tester, repos);
      await performToSlotTwo(tester);

      // The shell under Perform is laid out again, narrow, only once Perform
      // has gone, which is when the wide pane is disposed.
      tester.view.physicalSize = const Size(600, 1200);
      await tester.pumpAndSettle();
      await exitPerform(tester);
      expect(find.byType(ProgramSummaryPane), findsNothing);
      tester.view.physicalSize = const Size(1400, 900);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();
      expect(_perfText(tester, 'perform-position'), 'Slot 2 of 2');
    });

    testWidgets('rotating mid-set keeps the alternate that was showing '
        '(#3084)', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'First Dance'));
      await repos.dances.create(_dance(id: 'd2', title: 'Second Dance'));
      await repos.dances.create(_dance(id: 'd3', title: 'Alternate Dance'));
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Barn Dance',
          status: ProgramStatus.draft,
          slots: [
            ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's1', position: 1, danceId: 'd2'),
            ProgramSlot(id: 's1a', position: 2, danceId: 'd3', isAlt: true),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await _pumpWide(tester, repos);
      await performToSlotTwo(tester);
      await tester.tap(find.byKey(const ValueKey('perform-alt-swap')));
      await tester.pump();
      final position = _perfText(tester, 'perform-position');
      expect(position, 'Slot 2 of 2 · alternate 1 of 1');

      // Across the breakpoint and back while Perform is open.
      tester.view.physicalSize = const Size(600, 1200);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(1400, 900);
      await tester.pumpAndSettle();
      expect(_perfText(tester, 'perform-position'), position);
      await exitPerform(tester);

      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();
      expect(_perfText(tester, 'perform-position'), position);
      expect(
        find.descendant(
          of: find.byType(PerformProgramScreen),
          matching: find.text('Alternate Dance'),
        ),
        findsWidgets,
      );
    });

    testWidgets('closing the program still starts the next Perform fresh', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await seedTwoSlotProgram(repos);
      await repos.programs.create(_program(id: 'p2', title: 'Another Night'));
      await _pumpWide(tester, repos);
      await performToSlotTwo(tester);
      await exitPerform(tester);

      // Another program selected closes this one (perform.md, "Leaving
      // Perform").
      await tester.tap(find.text('Another Night'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();
      expect(_perfText(tester, 'perform-position'), 'Slot 1 of 2');
    });

    testWidgets('leaving the narrow summary still starts the next Perform '
        'fresh', (tester) async {
      final repos = openTestRepositories();
      await seedTwoSlotProgram(repos);
      await _pumpNarrow(tester, repos);
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perform-next')));
      await tester.pump();
      await exitPerform(tester);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Barn Dance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('summary-perform')));
      await tester.pumpAndSettle();
      expect(_perfText(tester, 'perform-position'), 'Slot 1 of 2');
    });
  });
}
