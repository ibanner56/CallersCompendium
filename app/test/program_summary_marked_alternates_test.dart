import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/show_performed_toggles_scope.dart';
import 'package:compendium_app/src/screens/program_summary_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

// #3071: with Hide alternates on, the summary still shows an alternate that is
// marked performed (it counts toward calling history); unmarked alternates stay
// hidden, numbering is unchanged, and output (set list text) is unchanged.

final _now = DateTime.utc(2026, 1, 1);

Dance _dance(String id, String title) => Dance(
  id: id,
  title: title,
  authorIds: const [],
  tagIds: const [],
  form: DanceForm.contra,
  formation: Formation(FormationShape.dupleImproper),
  status: DanceStatus.active,
  figures: const [],
  customFields: const [],
  hook: '',
  createdAt: _now,
  updatedAt: _now,
);

final _titles = {
  'd1': 'Primary One',
  'd2': 'Marked Alt',
  'd3': 'Unmarked Alt',
  'd4': 'Primary Two',
  'd5': 'Unmarked Alt Two',
};

// Slot s2 (primary, unmarked) has the marked alternate s2a and the unmarked
// alternate s2b; s4's alternate s4a is unmarked.
Program _program({required bool hideAlternates}) => Program(
  id: 'p1',
  title: 'Barn Dance',
  status: ProgramStatus.draft,
  hideAlternates: hideAlternates,
  slots: [
    ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
    ProgramSlot(
      id: 's1a',
      position: 1,
      danceId: 'd2',
      isAlt: true,
      performedAt: _now,
    ),
    ProgramSlot(id: 's1b', position: 2, danceId: 'd3', isAlt: true),
    ProgramSlot(id: 's2', position: 3, danceId: 'd4'),
    ProgramSlot(id: 's2a', position: 4, danceId: 'd5', isAlt: true),
  ],
  createdAt: _now,
  updatedAt: _now,
);

Future<void> _pump(
  WidgetTester tester, {
  required bool hideAlternates,
  double textScale = 1.0,
  Size size = const Size(1000, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  final repos = openTestRepositories();
  for (final e in _titles.entries) {
    await repos.dances.create(_dance(e.key, e.value));
  }
  await repos.programs.create(_program(hideAlternates: hideAlternates));
  final dialect = ValueNotifier<Dialect>(Dialect.canonical);
  addTearDown(dialect.dispose);
  // The read-only indicator is what rows show with the toggles off.
  final toggles = ValueNotifier<bool>(false);
  addTearDown(toggles.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: ShowPerformedTogglesScope(
          notifier: toggles,
          child: RepositoriesScope(
            repositories: repos,
            child: ActiveDialectScope(notifier: dialect, child: child!),
          ),
        ),
      ),
      home: const ProgramSummaryScreen(programId: 'p1'),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _row(String slotId) => find.byKey(ValueKey('summary-slot-$slotId'));

Future<void> _pumpProgram(WidgetTester tester, Program program) async {
  final repos = openTestRepositories();
  for (final e in _titles.entries) {
    await repos.dances.create(_dance(e.key, e.value));
  }
  await repos.programs.create(program);
  tester.view.physicalSize = const Size(1000, 2400);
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
      home: const ProgramSummaryScreen(programId: 'p1'),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Hide alternates on: shows primaries and the marked alternate, '
      'not unmarked alternates', (tester) async {
    await _pump(tester, hideAlternates: true);

    expect(_row('s1'), findsOneWidget);
    expect(_row('s2'), findsOneWidget);
    expect(_row('s1a'), findsOneWidget, reason: 'marked alternate shows');
    expect(_row('s1b'), findsNothing);
    expect(_row('s2a'), findsNothing);

    // The marked alternate sits under its own primary, before the next one.
    double y(String id) => tester.getTopLeft(_row(id)).dy;
    expect(y('s1'), lessThan(y('s1a')));
    expect(y('s1a'), lessThan(y('s2')));

    // It reads as an alternate (badge) and as performed (indicator), and the
    // unmarked primary above it carries no performed indicator.
    expect(
      find.descendant(of: _row('s1a'), matching: find.text('Alt')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _row('s1a'),
        matching: find.byIcon(Icons.check_circle_outline),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _row('s1'),
        matching: find.byIcon(Icons.check_circle_outline),
      ),
      findsNothing,
    );
  });

  testWidgets('Hide alternates on: numbering counts only planned primaries', (
    tester,
  ) async {
    await _pump(tester, hideAlternates: true);
    String? ordinalOf(String id) {
      final texts = find
          .descendant(of: _row(id), matching: find.byType(Text))
          .evaluate()
          .map((e) => (e.widget as Text).data);
      return texts.firstWhere(
        (t) => RegExp(r'^\d+$').hasMatch(t ?? ''),
        orElse: () => null,
      );
    }

    expect(ordinalOf('s1'), '1');
    expect(ordinalOf('s2'), '2');
    expect(ordinalOf('s1a'), isNull);
  });

  testWidgets('Hide alternates off: every alternate shows, as before', (
    tester,
  ) async {
    await _pump(tester, hideAlternates: false);
    for (final id in ['s1', 's1a', 's1b', 's2', 's2a']) {
      expect(_row(id), findsOneWidget, reason: id);
    }
  });

  testWidgets('2x text at 360 dp: marked alternate does not overflow', (
    tester,
  ) async {
    await _pump(
      tester,
      hideAlternates: true,
      textScale: 2.0,
      size: const Size(360, 2400),
    );
    expect(_row('s1a'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('set list text still omits every alternate with Hide alternates on', () {
    final text = programToPlainText(
      _program(hideAlternates: true),
      titleFor: (id) => _titles[id],
    );
    expect(text, contains('Primary One'));
    expect(text, contains('Primary Two'));
    for (final t in ['Marked Alt', 'Unmarked Alt']) {
      expect(text, isNot(contains(t)));
    }
  });

  testWidgets('orphaned leading ALT run: a marked alternate shows after an '
      'unmarked orphan, and a later marked alternate shows', (tester) async {
    final repos = openTestRepositories();
    for (final e in _titles.entries) {
      await repos.dances.create(_dance(e.key, e.value));
    }
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Barn Dance',
        status: ProgramStatus.draft,
        hideAlternates: true,
        slots: [
          ProgramSlot(id: 'o1', position: 0, danceId: 'd3', isAlt: true),
          ProgramSlot(
            id: 'o2',
            position: 1,
            danceId: 'd2',
            isAlt: true,
            performedAt: _now,
          ),
          ProgramSlot(id: 's1', position: 2, danceId: 'd1'),
          ProgramSlot(
            id: 'o3',
            position: 3,
            danceId: 'd5',
            isAlt: true,
            performedAt: _now,
          ),
        ],
        createdAt: _now,
        updatedAt: _now,
      ),
    );
    tester.view.physicalSize = const Size(1000, 2400);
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
        home: const ProgramSummaryScreen(programId: 'p1'),
      ),
    );
    await tester.pumpAndSettle();

    expect(_row('o1'), findsNothing);
    expect(_row('o2'), findsOneWidget);
    expect(_row('s1'), findsOneWidget);
    expect(_row('o3'), findsOneWidget);
  });

  testWidgets('orphaned leading ALT run: a marked first orphan shows, '
      'unnumbered', (tester) async {
    await _pumpProgram(
      tester,
      Program(
        id: 'p1',
        title: 'Barn Dance',
        status: ProgramStatus.draft,
        hideAlternates: true,
        slots: [
          ProgramSlot(
            id: 'o1',
            position: 0,
            danceId: 'd3',
            isAlt: true,
            performedAt: _now,
          ),
          ProgramSlot(id: 'o2', position: 1, danceId: 'd2', isAlt: true),
          ProgramSlot(id: 's1', position: 2, danceId: 'd1'),
        ],
        createdAt: _now,
        updatedAt: _now,
      ),
    );
    expect(_row('o1'), findsOneWidget);
    expect(_row('o2'), findsNothing);
    expect(_row('s1'), findsOneWidget);
    // The orphan is not a planned dance, so the real primary is still no. 1.
    expect(
      find.descendant(of: _row('s1'), matching: find.text('1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _row('o1'), matching: find.text('1')),
      findsNothing,
    );
  });
}
