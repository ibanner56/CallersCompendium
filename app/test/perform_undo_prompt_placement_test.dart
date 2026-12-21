import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/programs_shell.dart';

import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

/// Fix-B item 9. Perform runs on the root navigator, so its "Program
/// adjusted · Undo" prompt went to the root messenger. In the wide layout the
/// Programs summary pane has a messenger and Scaffold of its own, so the
/// prompt, shown by the shell's Scaffold after Perform closed, lay over the
/// pane's **Edit program** button and the pane's Scaffold could not lift it.
final _now = DateTime.utc(2026, 1, 1);

Dance _dance(String id, String title) => Dance(
  id: id,
  title: title,
  form: DanceForm.contra,
  formation: const Formation(FormationShape.dupleImproper),
  figures: [testFigure(move: 'circle')],
  createdAt: _now,
  updatedAt: _now,
);

Future<void> _openPerformAdjustAndLeave(
  WidgetTester tester,
  Size size, {
  ValueNotifier<bool>? shellShown,
  bool removeShellBeforeExit = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repos = openTestRepositories();
  await repos.dances.create(_dance('d1', 'Chase the Squirrel'));
  await repos.dances.create(_dance('d2', 'Big Circle'));
  await repos.programs.create(
    Program(
      id: 'p1',
      title: 'Barn Dance',
      slots: [
        ProgramSlot(id: 's0', position: 0, danceId: 'd1'),
        ProgramSlot(id: 's1', position: 1, danceId: 'd2'),
      ],
      createdAt: _now,
      updatedAt: _now,
    ),
  );
  final shown = shellShown ?? ValueNotifier<bool>(true);
  addTearDown(shown.dispose);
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
      // The app's own shell Scaffold, which holds the root messenger's prompts
      // once Perform's own Scaffold has gone.
      home: Scaffold(
        body: ValueListenableBuilder<bool>(
          valueListenable: shown,
          builder: (_, show, _) =>
              show ? const ProgramsShell() : const SizedBox.shrink(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Barn Dance'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('summary-perform')));
  await tester.pumpAndSettle();
  // One adjustment: a note after the current slot.
  if (find.byKey(const ValueKey('perform-adjust')).evaluate().isEmpty) {
    // A phone keeps Adjust in the overflow menu.
    await tester.tap(find.byKey(const ValueKey('perform-overflow-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('perform-adjust-menu')));
  } else {
    await tester.tap(find.byKey(const ValueKey('perform-adjust')));
  }
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey('adjust-note-field')),
    'Announce the raffle',
  );
  await tester.tap(find.byKey(const ValueKey('adjust-add-note')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('adjust-done')));
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('perform-adjusted-undo')), findsOneWidget);
  if (removeShellBeforeExit) {
    // The user is taken somewhere else while Perform is open.
    shown.value = false;
    await tester.pump();
  }
  // Leave Perform: the exit is guarded, so confirm it.
  await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
  await tester.pump();
  await tester.pump();
  await tester.pumpAndSettle();
}

void main() {
  const prompt = ValueKey('perform-adjusted-undo');
  const edit = ValueKey('open-builder');

  for (final (name, size) in [
    ('wide', const Size(1280, 800)),
    ('narrow', const Size(390, 844)),
  ]) {
    testWidgets('$name: the Undo prompt left by Perform does not cover Edit '
        'program', (tester) async {
      await _openPerformAdjustAndLeave(tester, size);

      expect(find.byKey(prompt), findsOneWidget, reason: 'Undo is offered');
      final promptRect = tester.getRect(find.byKey(prompt));
      final editRect = tester.getRect(find.byKey(edit));
      expect(
        promptRect.overlaps(editRect),
        isFalse,
        reason: 'prompt $promptRect over Edit program $editRect',
      );
      // It is shown by the Scaffold that holds the button, which lifts it.
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.byKey(edit),
            matching: find.byType(Scaffold),
          ),
          matching: find.byKey(prompt),
        ),
        findsOneWidget,
      );
      if (size.width > 900) {
        expect(
          promptRect.left,
          greaterThanOrEqualTo(ProgramsShell.listPaneWidth),
          reason: 'it stays in the summary pane, off the list pane buttons',
        );
      }
    });
  }

  testWidgets('leaving Perform for somewhere other than the summary still '
      'offers Undo', (tester) async {
    // The summary pane (and its messenger) is gone by the time Perform
    // closes: the prompt stays on the root messenger, as it always has.
    final shell = ValueNotifier<bool>(true);
    await _openPerformAdjustAndLeave(
      tester,
      const Size(1280, 800),
      shellShown: shell,
      removeShellBeforeExit: true,
    );
    expect(find.byKey(prompt), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
