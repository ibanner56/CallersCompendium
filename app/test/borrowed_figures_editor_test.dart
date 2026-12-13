import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/settings_keys.dart';
import 'package:compendium_app/src/data/shorthand_mappings_controller.dart';
import 'package:compendium_app/src/data/shorthand_mappings_scope.dart';
import 'package:compendium_app/src/data/show_custom_figures_scope.dart';
import 'package:compendium_app/src/data/show_glossary_scope.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_app/src/widgets/figure_param_editors.dart';

import 'figures_support.dart';
import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

/// ADR-010 §4.2 and §4.5: a figure borrowed from another form, in a contra
/// dance, is shown and edited with its home form's definition, and the row of
/// one contra has no counterpart for says its form. The picker still offers
/// only contra's figures (offering English ones is a later step).
void main() {
  final created = DateTime.utc(2026, 12, 12, 9);

  final contraFigures = [
    // No contra figure is named siding: not shadowed.
    Figure(move: 'ecd_siding', params: const {'beats': 8}),
    // Contra's circle is its namesake: shadowed.
    Figure(move: 'ecd_circle', params: const {'beats': 8}),
    Figure(move: 'swing', params: const {'beats': 16}),
  ];

  Future<CompendiumRepositories> pump(
    WidgetTester tester, {
    DanceForm form = DanceForm.contra,
    List<Figure>? figures,
    bool freeTextEntry = false,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1200, 3200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    final controller = ShorthandMappingsController(repos.settings);
    addTearDown(controller.dispose);
    await tester.runAsync(() async {
      if (freeTextEntry) await repos.settings.set(kFreeTextEntryKey, true);
      await repos.dances.create(
        Dance(
          id: 'borrowing',
          title: 'Borrowing',
          form: form,
          formation: Formation(
            form == DanceForm.ecd
                ? FormationShape.longways
                : FormationShape.dupleImproper,
          ),
          figures: figures ?? contraFigures,
          createdAt: created,
          updatedAt: created,
        ),
      );
    });
    final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
    final glossary = ValueNotifier<bool>(true);
    final custom = ValueNotifier<bool>(true);
    for (final n in [glossary, custom]) {
      addTearDown(n.dispose);
    }
    addTearDown(dialect.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(
            notifier: dialect,
            child: ShowGlossaryScope(
              notifier: glossary,
              child: ShowCustomFiguresScope(
                notifier: custom,
                child: ShorthandMappingsScope(
                  controller: controller,
                  child: child!,
                ),
              ),
            ),
          ),
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const ValueKey('open-editor'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<String>(
                  builder: (_) => const DanceEditorScreen(danceId: 'borrowing'),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-editor')));
    await tester.pumpAndSettle();
    return repos;
  }

  String rowText(WidgetTester tester, int row) => tester
      .widgetList<Text>(
        find.descendant(
          of: find.byKey(ValueKey('figure-$row-summary')),
          matching: find.byType(Text),
        ),
      )
      .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
      .join(' ');

  testWidgets('an English siding in a contra dance is labelled and editable', (
    tester,
  ) async {
    await pump(tester);
    expect(rowText(tester, 0), contains('siding · English (ECD)'));
    // A figure contra has a namesake for stands on its own: no label.
    expect(rowText(tester, 1), isNot(contains('English (ECD)')));
    expect(rowText(tester, 2), isNot(contains('English (ECD)')));

    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Its home form's definition edits it: not the read-only unknown panel.
    expect(find.byKey(const ValueKey('figure-0-unknown-move')), findsNothing);
    expect(find.byType(FigureParamEditor), findsWidgets);
  });

  testWidgets('the picker still offers only the contra figures', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('figure-2-summary')));
    await tester.pumpAndSettle();
    final field = find.descendant(
      of: find.byKey(const ValueKey('figure-2-move')),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'sid');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('figure-2-move-option-ecd_siding')),
      findsNothing,
    );
    // A positive control: the same field offers a contra figure it matches.
    await tester.enterText(field, 'swi');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('figure-2-move-option-swing')),
      findsOneWidget,
    );
  });

  testWidgets('a line typed in a contra dance is read with contra figures', (
    tester,
  ) async {
    // ECD's hey for four must not shadow contra's reading of the words:
    // text is read with the dance's own figures first, and another form's
    // only for a line they leave unrecognized (ADR-010 §4.2, §4.4).
    final repos = await pump(tester, freeTextEntry: true);
    await tester.ensureVisible(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-add-figure')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('figure-free-text-field')),
      'hey for four',
    );
    await tester.tap(find.byKey(const ValueKey('figure-free-text-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();
    final dance = (await tester.runAsync(
      () => repos.dances.getById('borrowing'),
    ))!;
    expect(
      [for (final f in figuresOf(dance)) f.move],
      ['ecd_siding', 'ecd_circle', 'swing', 'hey'],
    );
  });

  testWidgets('an English-only line typed in a contra dance is the English '
      'figure, labelled on its row', (tester) async {
    final repos = await pump(
      tester,
      freeTextEntry: true,
      figures: [
        Figure(move: 'swing', params: const {'beats': 16}),
      ],
    );
    // Control: contra's grammar alone leaves the line unrecognized.
    expect(
      parseFreeTextFigureEntry(
        'siding',
        taxonomy: shippedTaxonomies.forForm(DanceForm.contra),
      ).single.isCustom,
      isTrue,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-add-figure')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('figure-free-text-field')),
      'siding',
    );
    await tester.tap(find.byKey(const ValueKey('figure-free-text-submit')));
    await tester.pumpAndSettle();
    expect(rowText(tester, 1), contains('siding · English (ECD)'));

    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();
    final dance = (await tester.runAsync(
      () => repos.dances.getById('borrowing'),
    ))!;
    expect([for (final f in figuresOf(dance)) f.move], ['swing', 'ecd_siding']);
    // Its row was built with ECD's definition (ADR-010 §4.2), so it is seeded
    // with each of ECD's siding's values, as one typed in an English dance
    // is, not left with only its count.
    final siding = shippedTaxonomies
        .forForm(DanceForm.ecd)
        .resolve('ecd_siding')!;
    const seeded = ['who', 'shoulder', 'beats'];
    expect(siding.params.keys, containsAll(seeded));
    expect(figuresOf(dance).last.params.keys, containsAll(seeded));
  });

  testWidgets('in an English dance a contra figure English lacks is '
      'labelled, and the stand still placeholder is not', (tester) async {
    await pump(
      tester,
      form: DanceForm.ecd,
      figures: [
        Figure(move: 'stand_still', params: const {'beats': 8}),
        Figure(move: 'give_and_take', params: const {'beats': 8}),
      ],
    );
    expect(rowText(tester, 0), isNot(contains('·')));
    expect(rowText(tester, 1), contains('· Contra'));
  });
}
