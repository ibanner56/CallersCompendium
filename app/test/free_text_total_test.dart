import 'dart:convert';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/settings_keys.dart';
import 'package:compendium_app/src/editor/editor_draft_codec.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/screens/dance_editor/dance_editor_controller.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

/// A line the app can't recognize, with no count, is worth its default 8 beats
/// ([FigureDraft.seedTextCount]) from the moment it becomes a row, by each way a
/// typed line gets into a dance: the total, the warnings and a save made at
/// once all read the count before the row is drawn.
void main() {
  final now = DateTime.utc(2026, 1, 1);
  Finder k(String key) => find.byKey(ValueKey(key));

  Future<CompendiumRepositories> pumpEditor(
    WidgetTester tester, {
    required bool freeTextEntry,
    bool uncounted = false,
  }) async {
    final repos = openTestRepositories();
    await repos.settings.set(kFreeTextEntryKey, freeTextEntry);
    await repos.dances.create(
      Dance(
        id: 'd1',
        title: 'Four Swings',
        form: DanceForm.contra,
        figures: [
          for (var i = 0; i < 4; i++)
            Figure(
              move: 'swing',
              params: const {'who': 'neighbors', 'beats': 16},
            ),
          if (uncounted)
            testFigure(move: customMove, params: const {'text': 'qwerty zzz'}),
        ],
        createdAt: now,
        updatedAt: now,
      ),
    );
    await tester.binding.setSurfaceSize(const Size(1200, 3600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
        home: const DanceEditorScreen(danceId: 'd1'),
      ),
    );
    await tester.pumpAndSettle();
    if (uncounted) return repos;
    expect(find.textContaining('64 / 64'), findsOneWidget);
    expect(find.textContaining('The figures total'), findsNothing);
    return repos;
  }

  Future<void> addMenu(WidgetTester tester, String item) async {
    await tester.ensureVisible(k('figure-add'));
    await tester.tap(k('figure-add'));
    await tester.pumpAndSettle();
    await tester.tap(k(item));
    await tester.pumpAndSettle();
  }

  void expectTotal(int beats) {
    expect(find.textContaining('$beats / 64'), findsOneWidget);
    expect(
      find.textContaining('The figures total $beats beats'),
      findsOneWidget,
    );
  }

  testWidgets('from the Add figures from text sheet', (tester) async {
    await pumpEditor(tester, freeTextEntry: false);
    for (final total in [72, 80]) {
      await addMenu(tester, 'figure-add-from-text');
      await tester.enterText(k('figure-text-sheet-field'), 'qwerty zzz');
      await tester.pumpAndSettle();
      await tester.ensureVisible(k('figure-text-sheet-add'));
      await tester.tap(k('figure-text-sheet-add'));
      await tester.pumpAndSettle();
      expectTotal(total);
    }
  });

  testWidgets('from the free-text box', (tester) async {
    await pumpEditor(tester, freeTextEntry: true);
    await addMenu(tester, 'figure-add-figure');
    for (final total in [72, 80]) {
      await tester.enterText(k('figure-free-text-field'), 'qwerty zzz');
      await tester.tap(k('figure-free-text-submit'));
      await tester.pumpAndSettle();
      expect(find.textContaining('$total / 64'), findsOneWidget);
    }
    await tester.tap(find.text('Finish adding'));
    await tester.pumpAndSettle();
    expectTotal(80);
  });

  testWidgets("typed over a figure in its Move box", (tester) async {
    await pumpEditor(tester, freeTextEntry: true);
    await tester.tap(k('figure-0-summary'));
    await tester.pumpAndSettle();
    await tester.enterText(k('figure-0-move-input'), 'qwerty zzz');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    // The 16-beat swing gives way to an 8-beat custom row.
    expectTotal(56);
  });

  testWidgets('saved with the line still in the free-text box', (tester) async {
    final repos = await pumpEditor(tester, freeTextEntry: true);
    await addMenu(tester, 'figure-add-figure');
    await tester.enterText(k('figure-free-text-field'), 'qwerty zzz');
    await tester.tap(k('save-dance'));
    await tester.pumpAndSettle();
    final figures = switch ((await repos.dances.getById('d1'))!.figuresSource) {
      DecodedFigures(:final figures) => figures,
      UnreadableFigures() => fail('unreadable figures'),
    };
    expect(figures, hasLength(5));
    expect(figures.last.params['beats'], 8);
  });

  testWidgets('in a dance stored without the count, as it opens', (
    tester,
  ) async {
    await pumpEditor(tester, freeTextEntry: false, uncounted: true);
    expectTotal(72);
  });

  test('in a draft autosaved without the count, as it is restored', () async {
    final controller = DanceEditorController(
      repositories: openTestRepositories(),
      danceId: null,
      dialects: DialectsByForm.all(Dialect.larksRobins),
    );
    addTearDown(controller.dispose);
    await controller.load(dance: null, fieldDefs: const []);
    controller.figureDrafts
      ..clear()
      ..add(
        FigureDraft.fromFigure(
          testFigure(move: customMove, params: const {'text': 'qwerty zzz'}),
        ),
      );
    final draft = decodeDraft(
      jsonDecode(encodeDraft(controller.captureSnapshot())),
    );
    controller.applyRestoredDraft(draft);
    expect(controller.figureDrafts.single.beats, 8);
  });

  test('a row built from a typed line has its count before it is drawn', () {
    final draft = FigureDraft.fromFreeTextFigure(
      testFigure(move: customMove, params: const {'text': 'qwerty zzz'}),
      contraTaxonomy,
    );
    expect(draft.beats, 8);
    expect(draft.beatsTouched, isFalse);
  });
}
