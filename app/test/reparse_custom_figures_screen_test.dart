import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/wording_lessons_controller.dart';
import 'package:compendium_app/src/data/wording_lessons_scope.dart';
import 'package:compendium_app/src/screens/reparse_custom_figures_screen.dart';
import 'package:compendium_app/src/screens/settings_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_repositories.dart';
import 'support/l10n_harness.dart';
import 'figures_support.dart';

/// An import-gap custom figure carrying [text] as its stored scrubbed source.
Figure _importGap(String text) =>
    customFigure(text, origin: CustomOrigin.importGap);

Dance _dance({
  required String id,
  required String title,
  required List<Figure> figures,
}) {
  final now = DateTime.utc(2026, 1, 1);
  return Dance(
    id: id,
    title: title,
    figures: figures,
    createdAt: now,
    updatedAt: now,
  );
}

Future<void> _pumpScreen(
  WidgetTester tester,
  CompendiumRepositories repos, {
  ValueNotifier<Dialect>? dialect,
  WordingLessonsController? lessons,
  bool overAnother = false,
}) async {
  final notifier = dialect ?? ValueNotifier(Dialect.larksRobins);
  addTearDown(notifier.dispose);
  await tester.pumpWidget(
    RepositoriesScope(
      repositories: repos,
      child: ActiveDialectScope(
        notifier: notifier,
        child: MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: lessons == null
              ? null
              : (context, child) =>
                    WordingLessonsScope(controller: lessons, child: child!),
          home: overAnother
              ? const Scaffold()
              : const ReparseCustomFiguresScreen(),
        ),
      ),
    ),
  );
  if (overAnother) {
    // So the message shown as the screen closes has somewhere to be.
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => const ReparseCustomFiguresScreen(),
          ),
        )
        .ignore();
  }
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows the empty state when nothing can be upgraded', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'a', title: 'Alpha', figures: [_importGap('hey for four')]),
    );

    await _pumpScreen(tester, repos);

    expect(find.byKey(const ValueKey('reparse-customs-empty')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('reparse-customs-apply-button')),
      findsNothing,
    );
  });

  testWidgets('previews the dances that would be upgraded', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'a', title: 'Alpha', figures: [_importGap('Neighbor swing')]),
    );
    await repos.dances.create(
      _dance(id: 'b', title: 'Bravo', figures: [_importGap('hey for four')]),
    );

    await _pumpScreen(tester, repos);

    // Only the upgradeable dance is listed.
    expect(find.byKey(const ValueKey('reparse-dance-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('reparse-dance-b')), findsNothing);
    expect(find.text('Alpha'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('reparse-customs-apply-button')),
      findsOneWidget,
    );
  });

  testWidgets('applying requires confirmation and upgrades on confirm', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'a', title: 'Alpha', figures: [_importGap('Neighbor swing')]),
    );

    await _pumpScreen(tester, repos);

    await tester.tap(
      find.byKey(const ValueKey('reparse-customs-apply-button')),
    );
    await tester.pumpAndSettle();

    // A confirmation dialog appears; nothing has changed yet.
    expect(find.byKey(const ValueKey('reparse-confirm-apply')), findsOneWidget);
    expect(
      figuresOf((await repos.dances.getById('a'))!).single.isCustom,
      isTrue,
    );

    await tester.tap(find.byKey(const ValueKey('reparse-confirm-apply')));
    await tester.pumpAndSettle();

    final figure = figuresOf((await repos.dances.getById('a'))!).single;
    expect(figure.isCustom, isFalse);
    expect(figure.move, 'swing');
  });

  group('lines that read as headings (ADR-014 §7)', () {
    Finder key(String key) => find.byKey(ValueKey(key));
    Future<void> tap(WidgetTester tester, String name) async {
      await tester.ensureVisible(key(name));
      await tester.pumpAndSettle();
      await tester.tap(key(name));
      await tester.pumpAndSettle();
    }

    Future<List<Figure>> stored(
      CompendiumRepositories repos,
      String id,
    ) async => figuresOf((await repos.dances.getById(id))!);

    testWidgets('are listed, and only the checked ones change', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'a',
          title: 'Alpha',
          figures: [
            _importGap('*Part 1*'),
            _importGap('hey for four'),
            _importGap('Part 2'),
          ],
        ),
      );
      final before = await stored(repos, 'a');
      await _pumpScreen(tester, repos, overAnother: true);

      expect(key('reparse-dance-a'), findsNothing);
      expect(find.text('Part 1'), findsOneWidget);
      expect(find.text('Part 2'), findsOneWidget);
      expect(find.text('hey for four'), findsNothing);

      await tap(tester, 'reparse-heading-a-0');
      await tap(tester, 'reparse-customs-apply-button');
      expect(
        find.text(
          '1 line becomes a heading.\n\n'
          'Everything else in your dances stays as it is.',
        ),
        findsOneWidget,
      );
      expect(await stored(repos, 'a'), before);
      await tap(tester, 'reparse-confirm-apply');

      expect(find.text('Made 1 line a heading.'), findsOneWidget);
      expect(await stored(repos, 'a'), [
        before[0],
        before[1],
        figureLineOf(FigureLineKind.heading, text: 'Part 2'),
      ]);
    });

    testWidgets('can all be unchecked, and there is then nothing to do', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(id: 'a', title: 'Alpha', figures: [_importGap('Chorus')]),
      );
      await _pumpScreen(tester, repos, overAnother: true);
      FilledButton button() =>
          tester.widget(key('reparse-customs-apply-button'));
      expect(button().onPressed, isNotNull);
      await tap(tester, 'reparse-heading-a-0');
      expect(button().onPressed, isNull);
      await tap(tester, 'reparse-heading-a-0');
      expect(button().onPressed, isNotNull);
    });

    testWidgets('start unchecked when they have a count, which is shown', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final line = _importGap('Part 2');
      await repos.dances.create(
        _dance(
          id: 'a',
          title: 'Alpha',
          figures: [
            _importGap('Part 1'),
            line.copyWith(params: {...line.params, 'beats': 8}),
          ],
        ),
      );
      await _pumpScreen(tester, repos, overAnother: true);
      bool? checked(int row) =>
          tester.widget<CheckboxListTile>(key('reparse-heading-a-$row')).value;
      expect([checked(0), checked(1)], [true, false]);
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Alpha\n8 beats'), findsOneWidget);

      await tap(tester, 'reparse-heading-a-0');
      await tap(tester, 'reparse-heading-a-1');
      await tap(tester, 'reparse-customs-apply-button');
      await tap(tester, 'reparse-confirm-apply');
      expect(
        [for (final figure in await stored(repos, 'a')) figure.isStep],
        [true, false],
      );
    });

    testWidgets('can be checked or unchecked all at once', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'a',
          title: 'Alpha',
          figures: [_importGap('Part 1'), _importGap('Part 2')],
        ),
      );
      await _pumpScreen(tester, repos, overAnother: true);
      List<bool?> checked() => [
        for (final row in [0, 1])
          tester.widget<CheckboxListTile>(key('reparse-heading-a-$row')).value,
      ];
      final toggle = key('reparse-headings-toggle-all');
      Finder says(String text) =>
          find.descendant(of: toggle, matching: find.text(text));
      await tap(tester, 'reparse-heading-a-0');
      expect(says('Uncheck all'), findsOneWidget);
      await tap(tester, 'reparse-headings-toggle-all');
      expect(checked(), [false, false]);
      expect(says('Check all'), findsOneWidget);
      await tap(tester, 'reparse-headings-toggle-all');
      expect(checked(), [true, true]);
    });

    testWidgets('that have changed since the scan are left, and it says so', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final dance = _dance(
        id: 'a',
        title: 'Alpha',
        figures: [_importGap('Part 1')],
      );
      await repos.dances.create(dance);
      await _pumpScreen(tester, repos, overAnother: true);
      final edited = [_importGap('Circle in a ring')];
      await repos.dances.update(dance.copyWith(figures: edited));
      await tap(tester, 'reparse-customs-apply-button');
      await tap(tester, 'reparse-confirm-apply');
      expect(find.text('Nothing was changed.'), findsOneWidget);
      expect(await stored(repos, 'a'), edited);
    });

    testWidgets('are changed beside the figures upgraded, at large text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          id: 'a',
          title: 'Alpha',
          figures: [_importGap('Part 1'), _importGap('Neighbor swing')],
        ),
      );
      await _pumpScreen(tester, repos, overAnother: true);
      await tester.scrollUntilVisible(
        key('reparse-heading-a-0'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(key('reparse-customs-apply-button'));
      await tester.pumpAndSettle();
      // Not that only figures change, which is what it says without a line.
      expect(
        find.text(
          '1 figure in 1 dance will be upgraded.\n\n'
          '1 line becomes a heading.\n\n'
          'Everything else in your dances stays as it is.',
        ),
        findsOneWidget,
      );
      await tap(tester, 'reparse-confirm-apply');
      final [heading, swing] = await stored(repos, 'a');
      expect(heading.lineKind, FigureLineKind.heading);
      expect(swing.move, 'swing');
      expect(
        find.text(
          'Upgraded unrecognized figures in 1 dance. Made 1 line a heading.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets("reads stored text in the caller's dialect, in the scan and "
      'when applied', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        id: 'a',
        title: 'Alpha',
        figures: [_importGap('follows allemande left 1½')],
      ),
    );

    // Control: in another dialect the line reads as nothing.
    await _pumpScreen(tester, repos);
    expect(find.byKey(const ValueKey('reparse-customs-empty')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());

    final dialect = ValueNotifier(Dialect.leadsFollows);
    await _pumpScreen(tester, repos, dialect: dialect);
    // What the caller was shown is what is applied, whatever is chosen since.
    dialect.value = Dialect.larksRobins;
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey('reparse-customs-apply-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reparse-confirm-apply')));
    await tester.pumpAndSettle();

    final figure = figuresOf((await repos.dances.getById('a'))!).single;
    expect((figure.move, figure.params['who']), ('allemande', 'role2s'));
  });

  testWidgets('reads a line as the lines that the caller explained say, in the '
      'scan and when applied', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'a', title: 'Alpha', figures: [_importGap('zork')]),
    );
    final lessons = WordingLessonsController(
      WordingLessonRepository(repos.settings),
    );
    addTearDown(lessons.dispose);

    // Control: the app doesn't know the word.
    await _pumpScreen(tester, repos, lessons: lessons);
    expect(find.byKey(const ValueKey('reparse-customs-empty')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());

    Figure swing(String who) =>
        testFigure(move: 'swing', params: {'who': who, 'beats': 8});
    Future<void> explain(String who) => tester.runAsync(
      () => lessons.teach(
        text: 'zork',
        figures: [swing(who)],
        form: DanceForm.contra,
      ),
    );
    await explain('partners');
    await _pumpScreen(tester, repos, lessons: lessons);
    // What the caller was shown is what is applied, whatever a sync brings.
    await explain('neighbors');
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey('reparse-customs-apply-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reparse-confirm-apply')));
    await tester.pumpAndSettle();

    expect(figuresOf((await repos.dances.getById('a'))!), [swing('partners')]);
    expect(await repos.wordingLessons.lastUsed(), hasLength(1));
  });

  testWidgets('cancelling the confirmation leaves figures untouched', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'a', title: 'Alpha', figures: [_importGap('Neighbor swing')]),
    );

    await _pumpScreen(tester, repos);

    await tester.tap(
      find.byKey(const ValueKey('reparse-customs-apply-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(
      figuresOf((await repos.dances.getById('a'))!).single.isCustom,
      isTrue,
    );
  });

  testWidgets('Settings → General shows the re-check entry and opens it', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repos = openTestRepositories();
    final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
    final theme = ValueNotifier<AppThemeSelection>(AppThemeSelection.system);
    final customThemes = CustomThemesController(repos.settings);
    await customThemes.load();
    addTearDown(dialect.dispose);
    addTearDown(theme.dispose);
    addTearDown(customThemes.dispose);

    await tester.pumpWidget(
      RepositoriesScope(
        repositories: repos,
        child: AppThemeScope(
          notifier: theme,
          child: CustomThemesScope(
            controller: customThemes,
            child: ActiveDialectScope(
              notifier: dialect,
              child: const MaterialApp(
                localizationsDelegates: testLocalizationsDelegates,
                supportedLocales: testSupportedLocales,
                home: SettingsScreen(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-nav-general')));
    await tester.pumpAndSettle();

    final button = find.byKey(const ValueKey('reparse-custom-figures-button'));
    expect(button, findsOneWidget);

    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('reparse-customs-appbar')),
      findsOneWidget,
    );
  });

  testWidgets('shows a retryable error state when the preview load fails', (
    tester,
  ) async {
    final repos = openTestRepositories();

    var attempt = 0;
    await tester.pumpWidget(
      RepositoriesScope(
        repositories: repos,
        child: MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: ReparseCustomFiguresScreen(
            previewLoader: (r) async {
              attempt++;
              if (attempt == 1) throw StateError('boom');
              return const <CustomReparsePreview>[];
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Error UI with retry, not a stuck spinner.
    expect(find.byKey(const ValueKey('reparse-customs-error')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.tap(find.byKey(const ValueKey('load-error-retry')));
    await tester.pumpAndSettle();

    // Second attempt succeeds → empty state (no lingering error).
    expect(find.byKey(const ValueKey('reparse-customs-error')), findsNothing);
    expect(find.byKey(const ValueKey('reparse-customs-empty')), findsOneWidget);
  });

  testWidgets('apply failure re-enables the button and shows an error', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(id: 'a', title: 'Alpha', figures: [_importGap('Neighbor swing')]),
    );

    await tester.pumpWidget(
      RepositoriesScope(
        repositories: repos,
        child: MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: ReparseCustomFiguresScreen(
            applier: (r, upgrade, headings) async =>
                throw StateError('write failed'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('reparse-customs-apply-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reparse-confirm-apply')));
    await tester.pumpAndSettle();

    // Still on the screen with an error snackbar, and the button is usable
    // again (not permanently disabled).
    expect(
      find.byKey(const ValueKey('reparse-customs-appbar')),
      findsOneWidget,
    );
    expect(
      find.text('Couldn\'t upgrade the figures. Try again.'),
      findsOneWidget,
    );
    final button = tester.widget<FilledButton>(
      find.byKey(const ValueKey('reparse-customs-apply-button')),
    );
    expect(button.onPressed, isNotNull);
  });
}
