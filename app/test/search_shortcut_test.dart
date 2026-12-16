import 'dart:async';

import 'package:compendium_app/main.dart';
import 'package:compendium_app/src/data/app_database.dart';
import 'package:compendium_app/src/data/collection_filter_scope.dart';
import 'package:compendium_app/src/screens/app_shell.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_app/src/screens/perform_dance_screen.dart';
import 'package:compendium_app/src/screens/perform_program_screen.dart';
import 'package:compendium_app/src/screens/program_editor_screen.dart';
import 'package:compendium_app/src/screens/settings_screen.dart'
    show kAutoCommitProgramChangesKey;
import 'package:compendium_app/src/widgets/dance_list_tile.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/full_app_harness.dart';

const _palette = ValueKey('command-palette');

Future<AppData> _pump(
  WidgetTester tester, {
  bool autoCommitProgram = false,
}) async {
  // Narrow, so the dance detail is a pushed route rather than the inline pane.
  await tester.binding.setSurfaceSize(const Size(500, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final appData = openTestAppData();
  final repos = appData.repositories;
  await repos.settings.set(kAutoCommitProgramChangesKey, autoCommitProgram);
  final stamp = DateTime.utc(2026, 1, 1);
  // ignore: unused_result
  await repos.tags.upsert(Tag(id: 'workshop', name: 'Workshop'));
  await repos.dances.create(
    Dance(
      id: 'd1',
      title: 'Petronella',
      tagIds: const ['workshop'],
      status: DanceStatus.active,
      createdAt: stamp,
      updatedAt: stamp,
    ),
  );
  await repos.dances.create(
    Dance(
      id: 'd2',
      title: 'Petronella Other',
      status: DanceStatus.active,
      createdAt: stamp,
      updatedAt: stamp,
    ),
  );
  await repos.programs.create(
    Program(
      id: 'p1',
      title: 'Autumn Ball',
      slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      createdAt: stamp,
      updatedAt: stamp,
    ),
  );
  await tester.pumpWidget(
    CompendiumApp(
      appData: appData,
      windowService: NoopWindowService(repos.settings),
      integrityCheck: () async => true,
    ),
  );
  await tester.pumpAndSettle();
  return appData;
}

Future<void> _chord(WidgetTester tester, LogicalKeyboardKey modifier) async {
  await tester.sendKeyDownEvent(modifier);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
  await tester.sendKeyUpEvent(modifier);
  await tester.pumpAndSettle();
}

Future<void> _openProgramSummary(WidgetTester tester) async {
  await tester.tap(find.text('Programs'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Autumn Ball'));
  await tester.pumpAndSettle();
}

Future<void> _quickSearchTag(WidgetTester tester) async {
  await _chord(tester, LogicalKeyboardKey.controlLeft);
  await tester.tap(find.byKey(const ValueKey('command-result-dance-d1')));
  await tester.pumpAndSettle();
  final chip = find.descendant(
    of: find.byType(DanceDetailScreen),
    matching: find.byKey(const ValueKey('tag-filter-chip-workshop')),
  );
  await tester.ensureVisible(chip);
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(rootBundle.clear);

  for (final discard in [false, true]) {
    testWidgets(
      'Quick-search tag ${discard ? 'continues once after Discard' : 'cancels without a hidden filter'}',
      (tester) async {
        await _pump(tester);
        final shell = tester.state<AppShellState>(find.byType(AppShell));
        final filter = CollectionFilterScope.maybeOf(shell.context)!;
        var accepted = 0;
        filter.addListener(() => accepted++);
        await tester.enterText(
          find.byKey(const ValueKey('collection-search-field')),
          'pet',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('filters-panel')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('status-active')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('filters-panel')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Programs'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('new-program')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('program-title')),
          'Unsaved workshop program',
        );
        await tester.pumpAndSettle();

        // Ordinary Back and the tag must reach the same existing decision.
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('discard-cancel')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('discard-cancel')));
        await tester.pumpAndSettle();

        await _quickSearchTag(tester);

        expect(find.byKey(const ValueKey('discard-cancel')), findsOneWidget);
        expect(accepted, 0, reason: 'No filter before route authorization');
        expect(filter.pending, isNull);
        // Repeated requests while the decision is open must not close it,
        // queue another tag, or apply the same tag twice.
        filter.filterByTag('workshop');
        filter.filterByTag('another-tag');
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('discard-cancel')), findsOneWidget);
        await tester.tap(
          find.byKey(ValueKey(discard ? 'discard-confirm' : 'discard-cancel')),
        );
        await tester.pumpAndSettle();
        if (!discard) {
          expect(find.byType(ProgramEditorScreen), findsOneWidget);
          expect(
            tester
                .widget<TextFormField>(
                  find.byKey(const ValueKey('program-title')),
                )
                .controller!
                .text,
            'Unsaved workshop program',
          );
          expect(accepted, 0);
          expect(filter.pending, isNull);
          await tester.pageBack();
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('discard-confirm')));
          await tester.pumpAndSettle();
          shell.showSettings();
          await tester.pumpAndSettle();
          await tester.tap(find.text('Collection').last);
          await tester.pumpAndSettle();
          expect(accepted, 0);
          expect(filter.pending, isNull);
        } else {
          expect(find.byType(ProgramEditorScreen), findsNothing);
          expect(accepted, 1);
          expect(filter.pending?.tagId, 'workshop');
        }
        expect(
          tester
              .widgetList<DanceListTile>(find.byType(DanceListTile))
              .map((tile) => tile.entry.title)
              .toSet(),
          discard ? {'Petronella'} : {'Petronella', 'Petronella Other'},
        );
        expect(
          tester
              .widget<TextField>(
                find.byKey(const ValueKey('collection-search-field')),
              )
              .controller!
              .text,
          'pet',
        );
        expect(find.text('Filters · ${discard ? 2 : 1}'), findsOneWidget);
      },
    );
  }

  for (final discard in [false, true]) {
    testWidgets(
      'Quick-search tag respects dirty dance editor ${discard ? 'Discard' : 'Keep editing'}',
      (tester) async {
        await _pump(tester);
        final shell = tester.state<AppShellState>(find.byType(AppShell));
        final filter = CollectionFilterScope.maybeOf(shell.context)!;
        shell.newDance();
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('title-field')),
          'Unsaved dance',
        );
        await tester.pumpAndSettle();
        await _quickSearchTag(tester);
        expect(find.byKey(const ValueKey('discard-cancel')), findsOneWidget);
        expect(filter.pending, isNull);
        await tester.tap(
          find.byKey(ValueKey(discard ? 'discard-confirm' : 'discard-cancel')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byType(DanceEditorScreen),
          discard ? findsNothing : findsOneWidget,
        );
        if (!discard) {
          expect(find.text('Unsaved dance'), findsOneWidget);
          expect(filter.pending, isNull);
        } else {
          expect(filter.pending?.seq, 1);
        }
      },
    );
  }

  for (final autoCommit in [false, true]) {
    testWidgets(
      'Quick-search tag leaves a ${autoCommit ? 'auto-saved' : 'clean'} program without a discard prompt',
      (tester) async {
        final data = await _pump(tester, autoCommitProgram: autoCommit);
        await _openProgramSummary(tester);
        await tester.tap(find.byKey(const ValueKey('open-builder')));
        await tester.pumpAndSettle();
        if (autoCommit) {
          await tester.enterText(
            find.byKey(const ValueKey('program-title')),
            'Auto-saved program',
          );
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();
          expect(
            (await data.repositories.programs.getById('p1'))?.title,
            'Auto-saved program',
          );
        }
        await _quickSearchTag(tester);
        expect(find.byKey(const ValueKey('discard-cancel')), findsNothing);
        expect(find.byType(ProgramEditorScreen), findsNothing);
        expect(find.text('Filters · 1'), findsOneWidget);
      },
    );
  }

  for (final discardLowerEditor in [false, true]) {
    testWidgets(
      'stacked dirty editors ask each in turn and ${discardLowerEditor ? 'continue once' : 'cancel at Keep editing'}',
      (tester) async {
        await _pump(tester);
        final shell = tester.state<AppShellState>(find.byType(AppShell));
        final filter = CollectionFilterScope.maybeOf(shell.context)!;
        shell.newDance();
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('title-field')),
          'Lower unsaved dance',
        );
        await tester.pumpAndSettle();
        await _chord(tester, LogicalKeyboardKey.controlLeft);
        await tester.tap(
          find.byKey(const ValueKey('command-result-program-p1')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('open-builder')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('program-title')),
          'Upper unsaved program',
        );
        await tester.pumpAndSettle();
        await _quickSearchTag(tester);
        expect(find.byKey(const ValueKey('discard-confirm')), findsOneWidget);
        expect(filter.pending, isNull);
        await tester.tap(find.byKey(const ValueKey('discard-confirm')));
        await tester.pumpAndSettle();
        expect(find.byType(ProgramEditorScreen), findsNothing);
        expect(find.byKey(const ValueKey('discard-confirm')), findsOneWidget);
        expect(filter.pending, isNull);
        await tester.tap(
          find.byKey(
            ValueKey(discardLowerEditor ? 'discard-confirm' : 'discard-cancel'),
          ),
        );
        await tester.pumpAndSettle();
        if (discardLowerEditor) {
          expect(find.byType(DanceEditorScreen), findsNothing);
          expect(filter.pending?.seq, 1);
          expect(find.text('Filters · 1'), findsOneWidget);
        } else {
          expect(find.text('Lower unsaved dance'), findsOneWidget);
          expect(filter.pending, isNull);
          await tester.pageBack();
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('discard-confirm')));
          await tester.pumpAndSettle();
          expect(filter.pending, isNull);
          expect(find.text('Filters · 1'), findsNothing);
        }
      },
    );
  }

  testWidgets('tag navigation never dismisses a modal or replays after it', (
    tester,
  ) async {
    await _pump(tester);
    final shell = tester.state<AppShellState>(find.byType(AppShell));
    final filter = CollectionFilterScope.maybeOf(shell.context)!;
    unawaited(
      showDialog<void>(
        context: shell.context,
        builder: (context) => AlertDialog(
          title: const Text('A task in progress'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    filter.filterByTag('workshop');
    await tester.pumpAndSettle();
    expect(find.text('A task in progress'), findsOneWidget);
    expect(filter.pending, isNull);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(filter.pending, isNull);
    expect(find.text('Filters · 1'), findsNothing);
  });

  testWidgets('disposing the app during a tag decision never publishes it', (
    tester,
  ) async {
    await _pump(tester);
    final shell = tester.state<AppShellState>(find.byType(AppShell));
    final filter = CollectionFilterScope.maybeOf(shell.context)!;
    shell.newDance();
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('title-field')),
      'Unsaved dance',
    );
    await tester.pumpAndSettle();
    await _quickSearchTag(tester);
    expect(find.byKey(const ValueKey('discard-cancel')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(filter.pending, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Ctrl-K opens the palette from a pushed DanceDetailScreen (narrow layout)',
    (tester) async {
      await _pump(tester);
      await tester.tap(find.text('Petronella'));
      await tester.pumpAndSettle();
      expect(find.byType(DanceDetailScreen), findsOneWidget);

      await _chord(tester, LogicalKeyboardKey.controlLeft);

      expect(find.byKey(_palette), findsOneWidget);
    },
  );

  testWidgets('Cmd-K (meta) opens the palette from a pushed editor', (
    tester,
  ) async {
    await _pump(tester);
    await _openProgramSummary(tester);
    await tester.tap(find.byKey(const ValueKey('open-builder')));
    await tester.pumpAndSettle();
    expect(find.byType(ProgramEditorScreen), findsOneWidget);

    await _chord(tester, LogicalKeyboardKey.metaLeft);

    expect(find.byKey(_palette), findsOneWidget);
  });

  testWidgets('picking a result from a pushed route lands on that item', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Petronella'));
    await tester.pumpAndSettle();

    await _chord(tester, LogicalKeyboardKey.controlLeft);
    await tester.tap(find.byKey(const ValueKey('command-result-program-p1')));
    await tester.pumpAndSettle();

    expect(find.byKey(_palette), findsNothing);
    expect(find.text('Perform this program'), findsWidgets);
  });

  testWidgets('a repeated Ctrl-K does not stack a second palette', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Petronella'));
    await tester.pumpAndSettle();

    await _chord(tester, LogicalKeyboardKey.controlLeft);
    await _chord(tester, LogicalKeyboardKey.controlLeft);

    expect(find.byKey(_palette), findsOneWidget);
  });

  testWidgets('Ctrl-K does nothing while PerformProgramScreen is on top', (
    tester,
  ) async {
    await _pump(tester);
    await _openProgramSummary(tester);
    await tester.tap(find.byKey(const ValueKey('summary-perform')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformProgramScreen), findsOneWidget);

    await _chord(tester, LogicalKeyboardKey.controlLeft);

    expect(find.byKey(_palette), findsNothing);
  });

  testWidgets('Ctrl-K does nothing over a dialog opened from Perform', (
    tester,
  ) async {
    await _pump(tester);
    await _openProgramSummary(tester);
    await tester.tap(find.byKey(const ValueKey('summary-perform')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('perform-exit-dialog')), findsOneWidget);

    await _chord(tester, LogicalKeyboardKey.controlLeft);

    expect(find.byKey(_palette), findsNothing);
  });

  testWidgets('Ctrl-K works again after leaving Perform', (tester) async {
    await _pump(tester);
    await _openProgramSummary(tester);
    await tester.tap(find.byKey(const ValueKey('summary-perform')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('perform-program-exit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('perform-exit-confirm')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformProgramScreen), findsNothing);

    await _chord(tester, LogicalKeyboardKey.controlLeft);

    expect(find.byKey(_palette), findsOneWidget);
  });

  testWidgets('Ctrl-K does nothing while PerformDanceScreen is on top', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Petronella'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('perform-dance')));
    await tester.pumpAndSettle();
    expect(find.byType(PerformDanceScreen), findsOneWidget);

    await _chord(tester, LogicalKeyboardKey.controlLeft);

    expect(find.byKey(_palette), findsNothing);
  });
}
