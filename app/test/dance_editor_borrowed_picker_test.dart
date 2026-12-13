import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';

import 'figures_support.dart';
import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

/// ADR-010 §4.3, end to end: the dance editor's figure picker offers an
/// English figure in a contra dance, and choosing it makes a row of that
/// figure with its own form's parameters, which saves as it is.
void main() {
  final created = DateTime.utc(2026, 12, 13);

  testWidgets('choosing "siding" in a contra dance saves ECD\'s siding with '
      'its own parameters', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 3600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    await repos.dances.create(
      Dance(
        id: 'd1',
        title: 'Borrowing',
        form: DanceForm.contra,
        figures: [
          Figure(move: 'swing', params: const {'who': 'partners', 'beats': 8}),
        ],
        createdAt: created,
        updatedAt: created,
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
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const ValueKey('open-editor'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<String>(
                  builder: (_) => const DanceEditorScreen(danceId: 'd1'),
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

    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-move-input')),
      'siding',
    );
    await tester.pumpAndSettle();
    final option = find.byKey(
      const ValueKey('figure-0-move-option-ecd_siding'),
    );
    expect(option, findsOneWidget);
    expect(find.text('siding · English (ECD)'), findsOneWidget);
    await tester.tap(option);
    await tester.pumpAndSettle();

    // The row shows its move by name, as any row does.
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('figure-0-move-input')))
          .controller!
          .text,
      'siding',
    );

    await tester.ensureVisible(find.byKey(const ValueKey('save-dance')));
    await tester.tap(find.byKey(const ValueKey('save-dance')));
    await tester.pumpAndSettle();

    final ecd = shippedTaxonomies.forForm(DanceForm.ecd);
    final saved = figuresOf((await repos.dances.getById('d1'))!).single;
    expect(saved.move, 'ecd_siding');
    // Its parameters are ECD's: what picking it in an English dance enters,
    // with ECD's count, and nothing ECD's siding would refuse.
    expect(saved.params, ecd.entryParams('ecd_siding'));
    // Controls: contra's own taxonomy knows no siding, so these could only
    // have come from ECD's; and ECD's siding states a count.
    expect(
      shippedTaxonomies.forForm(DanceForm.contra).resolve('ecd_siding'),
      isNull,
    );
    expect(saved.params['beats'], isNotNull);
    expect(saved.params['beats'], ecd.defaultParamValue('ecd_siding', 'beats'));
    expect(
      ecd
          .validateFigure(saved)
          .where((i) => i.severity == ValidationSeverity.error),
      isEmpty,
    );
  });
}
