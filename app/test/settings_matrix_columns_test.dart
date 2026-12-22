import 'support/announcements.dart';
import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:compendium_app/src/screens/settings/matrix_column_editor.dart';
import 'package:compendium_app/src/data/program_matrix_column_config_scope.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/show_custom_figures_scope.dart';
import 'package:compendium_app/src/data/show_glossary_scope.dart';
import 'package:compendium_app/src/data/user_figures_scope.dart';
import 'package:compendium_app/src/screens/settings/matrix_column_editor_screen.dart';
import 'package:compendium_app/src/screens/settings/settings_keys.dart';
import 'package:compendium_app/src/theme/app_theme.dart';

import 'support/l10n_harness.dart';
import 'support/real_fonts.dart';
import 'support/test_repositories.dart';
import 'support/whole_text.dart';

/// A small taxonomy (three plain "known" moves) so the editor renders a handful
/// of rows that all fit on screen — the full contra taxonomy has ~100 columns,
/// which is orthogonal to what these tests exercise and forces flaky scrolling.
final _smallTaxonomy = Taxonomy(
  version: contraTaxonomy.version,
  form: contraTaxonomy.form,
  moves: [
    contraTaxonomy.moves['do_si_do']!,
    contraTaxonomy.moves['balance']!,
    contraTaxonomy.moves['facing_star']!,
    contraTaxonomy.moves['petronella']!,
  ],
);

final _parameterizedTaxonomy = Taxonomy(
  version: contraTaxonomy.version,
  form: contraTaxonomy.form,
  moves: [
    contraTaxonomy.moves['swing']!,
    contraTaxonomy.moves['facing_star']!,
    contraTaxonomy.moves['do_si_do']!,
    contraTaxonomy.moves['balance']!,
    contraTaxonomy.moves['petronella']!,
  ],
);

/// Forward and back with its `long_lines` alias (taxonomy v39), plus swing.
final _longLinesTaxonomy = Taxonomy(
  version: contraTaxonomy.version,
  form: contraTaxonomy.form,
  moves: [
    contraTaxonomy.moves['swing']!,
    contraTaxonomy.moves['forward_and_back']!,
  ],
  aliases: [contraTaxonomy.aliases['long_lines']!],
);

/// A stateful harness that renders [MatrixColumnEditor], keeps the edited
/// config in state (so the editor re-reads it after each change, exactly as the
/// real settings pane does), and exposes the latest config to assertions.
class _Harness extends StatefulWidget {
  const _Harness({
    required this.initial,
    required this.onChanged,
    required this.taxonomy,
    this.userFigures = UserFigureCatalog.empty,
  });

  final MatrixColumnConfig initial;
  final ValueChanged<MatrixColumnConfig> onChanged;
  final Taxonomy taxonomy;
  final UserFigureCatalog userFigures;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late MatrixColumnConfig _config = widget.initial;

  @override
  Widget build(BuildContext context) => MatrixColumnEditor(
    config: _config,
    dialect: Dialect.larksRobins,
    taxonomy: widget.taxonomy,
    userFigures: widget.userFigures,
    onConfigChanged: (config) {
      setState(() => _config = config);
      widget.onChanged(config);
    },
  );
}

Future<MatrixColumnConfig Function()> _pumpEditor(
  WidgetTester tester, {
  MatrixColumnConfig initial = MatrixColumnConfig.empty,
  Taxonomy? taxonomy,
  UserFigureCatalog userFigures = UserFigureCatalog.empty,
}) async {
  final activeTaxonomy = taxonomy ?? _smallTaxonomy;
  await tester.binding.setSurfaceSize(const Size(1200, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  var latest = initial;
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(
        body: _Harness(
          initial: initial,
          taxonomy: activeTaxonomy,
          userFigures: userFigures,
          onChanged: (config) => latest = config,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return () => latest;
}

void main() {
  final tax = _smallTaxonomy;
  final catalogIds = [for (final c in builtInColumnCatalog(tax)) c.moveId];

  MatrixColumn columnFor(String id) =>
      builtInColumnCatalog(tax).firstWhere((c) => c.moveId == id);

  group('MatrixColumnEditor', () {
    testWidgets('removing a column adds its id to hidden and the matrix '
        'drops it from display', (tester) async {
      final read = await _pumpEditor(tester);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-remove-do_si_do')),
      );
      await tester.pumpAndSettle();

      final config = read();
      expect(config.hidden, contains('do_si_do'));

      // The matrix honours it: a dance whose only figure is do_si_do no longer
      // shows that column.
      final dance = Dance(
        id: 'd1',
        title: 'D',
        figures: [testFigure(move: 'do_si_do', params: const {})],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        formation: const Formation(FormationShape.dupleImproper),
      );
      final matrix = buildProgramMatrix([dance], taxonomy: tax, config: config);
      expect(matrix.columns.map((c) => c.moveId), isNot(contains('do_si_do')));
    });

    testWidgets('a tap outside keeps the rename dialog once text is typed', (
      tester,
    ) async {
      final read = await _pumpEditor(tester);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-rename-do_si_do')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('matrix-column-rename-field')),
        'Dosido',
      );
      await tester.pump();

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('matrix-column-rename-field')),
        findsOneWidget,
      );
      expect(find.text('Dosido'), findsOneWidget);
      expect(read().renames, isEmpty);
    });

    testWidgets('a tap outside still closes an untouched rename dialog', (
      tester,
    ) async {
      await _pumpEditor(tester);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-rename-do_si_do')),
      );
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('matrix-column-rename-field')),
        findsNothing,
      );
    });

    testWidgets('a tap outside keeps the parameterized column dialog once a '
        'label is typed', (tester) async {
      await _pumpEditor(tester, taxonomy: _parameterizedTaxonomy);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-add-parameterized')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('matrix-parameterized-label')),
        'Partner swing',
      );
      await tester.pump();

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('matrix-parameterized-save')),
        findsOneWidget,
      );
    });

    testWidgets('a tap outside still closes an untouched parameterized column '
        'dialog', (tester) async {
      await _pumpEditor(tester, taxonomy: _parameterizedTaxonomy);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-add-parameterized')),
      );
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('matrix-parameterized-save')),
        findsNothing,
      );
    });

    testWidgets('renaming a column writes renames[id] and changes the header '
        'label used by the table and PDF', (tester) async {
      final read = await _pumpEditor(tester);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-rename-do_si_do')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('matrix-column-rename-field')),
        'Dosido',
      );
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-rename-confirm')),
      );
      await tester.pumpAndSettle();

      final config = read();
      expect(config.renames['do_si_do'], 'Dosido');
      // matrixColumnLabel is the single label path both the on-screen table and
      // the PDF export route through, so a rename there covers both.
      expect(
        matrixColumnLabel(
          columnFor('do_si_do'),
          tax,
          Dialect.larksRobins,
          config: config,
        ),
        'Dosido',
      );
    });

    testWidgets('reordering writes the full displayed order to config.order', (
      tester,
    ) async {
      final read = await _pumpEditor(tester);
      final rlv = tester.widget<ReorderableListView>(
        find.byType(ReorderableListView),
      );
      // Move the first column to index 2 (pre-adjusted onReorderItem semantics).
      rlv.onReorderItem!(0, 2);
      await tester.pumpAndSettle();

      final order = read().order;
      expect(order.length, catalogIds.length);
      final expected = [...catalogIds];
      final moved = expected.removeAt(0);
      expected.insert(2, moved);
      expect(order, expected);
    });

    testWidgets('move buttons reorder a column without dragging', (
      tester,
    ) async {
      final read = await _pumpEditor(tester);

      IconButton button(String id, String dir) => tester.widget<IconButton>(
        find.byKey(ValueKey('matrix-column-$id-move-$dir')),
      );
      expect(button(catalogIds.first, 'up').onPressed, isNull);
      expect(button(catalogIds.last, 'down').onPressed, isNull);

      final announced = recordAnnouncements();
      await tester.tap(
        find.byKey(ValueKey('matrix-column-${catalogIds.first}-move-down')),
      );
      await tester.pumpAndSettle();
      expect(announced, hasLength(1));
      expect(
        announced.single,
        endsWith('moved to position 2 of ${catalogIds.length}'),
      );

      final expected = [...catalogIds];
      expected.insert(1, expected.removeAt(0));
      expect(read().order, expected);
    });

    testWidgets('rows hold every action at a phone width and 2x text', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pumpEditor(tester);
      await tester.binding.setSurfaceSize(const Size(390, 1400));

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final size = tester.getSize(
        find.byKey(ValueKey('matrix-column-${catalogIds.first}-move-down')),
      );
      expect(size.shortestSide, greaterThanOrEqualTo(44));
    });

    testWidgets('restore removed defaults clears hidden, keeps renames, and '
        'appends customs after built-ins by label', (tester) async {
      final initial = MatrixColumnConfig(
        order: const ['do_si_do', 'balance'],
        hidden: const {'petronella'},
        renames: const {'do_si_do': 'Dosido', 'param:z': 'Alpha'},
        parameterized: const [
          ParameterizedColumn(id: 'param:z', baseMove: 'swing'),
        ],
      );
      final read = await _pumpEditor(tester, initial: initial);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-reset-removed')),
      );
      await tester.pumpAndSettle();

      final config = read();
      expect(config.hidden, isEmpty);
      expect(config.renames, {'do_si_do': 'Dosido', 'param:z': 'Alpha'});
      // Built-ins back in catalog order, the one custom appended last.
      expect(config.order, [...catalogIds, 'param:z']);
    });

    testWidgets('restore all defaults asks to confirm, then empties config', (
      tester,
    ) async {
      const initial = MatrixColumnConfig(hidden: {'do_si_do'});
      final read = await _pumpEditor(tester, initial: initial);
      await tester.tap(find.byKey(const ValueKey('matrix-column-reset-true')));
      await tester.pumpAndSettle();
      // Nothing changes until the destructive action is confirmed.
      expect(read().isEmpty, isFalse);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-reset-true-confirm')),
      );
      await tester.pumpAndSettle();
      expect(read().isEmpty, isTrue);
    });

    testWidgets(
      'adds, edits, and labels a parameterized column from taxonomy',
      (tester) async {
        final read = await _pumpEditor(
          tester,
          taxonomy: _parameterizedTaxonomy,
        );
        await tester.tap(
          find.byKey(const ValueKey('matrix-column-add-parameterized')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('matrix-parameterized-move')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('matrix-parameterized-constraint-who')),
        );
        await tester.enterText(
          find.byKey(const ValueKey('matrix-parameterized-label')),
          'Partner swing',
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const ValueKey('matrix-parameterized-save')),
        );
        await tester.pumpAndSettle();

        final added = read().parameterized.single;
        expect(added.baseMove, 'swing');
        expect(added.params, {'who': 'partners'});
        expect(read().renames[added.id], 'Partner swing');

        final editFinder = find.byKey(
          ValueKey('matrix-column-edit-details-${added.id}'),
        );
        await tester.scrollUntilVisible(editFinder, 400);
        await tester.tap(editFinder);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('matrix-parameterized-constraint-prefix')),
        );
        await tester.tap(
          find.byKey(const ValueKey('matrix-parameterized-save')),
        );
        await tester.pumpAndSettle();

        expect(read().parameterized.single.params, {
          'who': 'partners',
          'prefix': 'none',
        });
      },
    );

    testWidgets('parameterized facing star labels who backing up', (
      tester,
    ) async {
      await _pumpEditor(tester, taxonomy: _parameterizedTaxonomy);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-add-parameterized')),
      );
      await tester.pumpAndSettle();

      final moveSelector = tester.widget<AppDropdownField<String>>(
        find.byKey(const ValueKey('matrix-parameterized-move')),
      );
      moveSelector.onChanged!('facing_star');
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey('matrix-parameterized-constraint-who')),
      );
      await tester.pump();

      expect(find.text('backing up'), findsNWidgets(2));
    });

    testWidgets('a hey\'s ricochet constraints name the dancers of the first '
        'pass, once it is set (#3199)', (tester) async {
      await _pumpEditor(
        tester,
        taxonomy: Taxonomy(
          version: contraTaxonomy.version,
          form: contraTaxonomy.form,
          moves: [contraTaxonomy.moves['hey']!],
        ),
      );
      Future<void> tapKey(String key) async {
        await tester.ensureVisible(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }

      for (final (add, prefix) in [
        ('matrix-column-add-parameterized', 'matrix-parameterized-constraint'),
        ('matrix-column-add-compound', 'matrix-compound-step-0-constraint'),
      ]) {
        await tapKey(add);
        // Constraints that say nothing of the passes match heys whoever
        // ricochets.
        await tapKey('$prefix-rico1');
        // The chip, and the switch it adds.
        final inStep = find.text('first pair ricochets, 1st time');
        expect(inStep, findsAtLeast(2), reason: prefix);
        final before = inStep.evaluate().length;
        await tapKey('$prefix-pass1');
        // The active dialect, in the chip, the switch and the pass's own value.
        expect(
          find.text('robins ricochet, 1st time'),
          findsNWidgets(2),
          reason: prefix,
        );
        expect(inStep, findsNWidgets(before - 2), reason: prefix);
        expect(find.text('robins'), findsWidgets, reason: prefix);
        expect(find.text('role2s'), findsNothing, reason: prefix);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('a constraint picked in the dialect\'s words is stored '
        'canonically (#3199)', (tester) async {
      final read = await _pumpEditor(
        tester,
        taxonomy: Taxonomy(
          version: contraTaxonomy.version,
          form: contraTaxonomy.form,
          moves: [contraTaxonomy.moves['hey']!],
        ),
      );
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Finder key(String value) => find.byKey(ValueKey(value));

      Future<void> pickLarks(String prefix, String field) async {
        await tap(key('$prefix-constraint-pass1'));
        await tap(
          find.byWidgetPredicate(
            (w) => w is AppDropdownField && w.key == ValueKey('$field-pass1'),
          ),
        );
        await tap(find.text('larks').last);
      }

      await tap(key('matrix-column-add-parameterized'));
      await pickLarks('matrix-parameterized', 'matrix-parameterized');
      await tester.enterText(key('matrix-parameterized-label'), 'Larks hey');
      await tester.pump();
      await tap(key('matrix-parameterized-save'));
      expect(read().parameterized.single.params, {'pass1': 'role1s'});

      await tap(key('matrix-column-add-compound'));
      await pickLarks('matrix-compound-step-0', 'matrix-compound-step-0');
      await tester.enterText(key('matrix-compound-label'), 'Two heys');
      await tester.pump();
      await tap(key('matrix-compound-save'));
      expect(read().compound.single.steps.first.params, {'pass1': 'role1s'});
    });

    for (final locale in testSupportedLocales) {
      testWidgets('at 2x text on a phone a constraint\'s chip shows its whole '
          'label ($locale, #3199)', (tester) async {
        await loadBundledFonts(tester);
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: _Harness(
                initial: MatrixColumnConfig.empty,
                taxonomy: Taxonomy(
                  version: contraTaxonomy.version,
                  form: contraTaxonomy.form,
                  moves: [contraTaxonomy.moves['hey']!],
                ),
                onChanged: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final (add, prefix) in [
          (
            'matrix-column-add-parameterized',
            'matrix-parameterized-constraint',
          ),
          ('matrix-column-add-compound', 'matrix-compound-step-0-constraint'),
        ]) {
          await tester.ensureVisible(find.byKey(ValueKey(add)));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(ValueKey(add)));
          await tester.pumpAndSettle();
          for (final flag in ['rico1', 'rico2', 'rico3', 'rico4']) {
            final chip = find.byKey(ValueKey('$prefix-$flag'));
            expect(tester.getSize(chip).width, lessThan(360));
            final label = find.descendant(
              of: chip,
              matching: find.text(
                tester
                    .widget<Text>(
                      find.descendant(of: chip, matching: find.byType(Text)),
                    )
                    .data!,
              ),
            );
            expectWhole(tester, label);
            // Its check mark narrows the label.
            await tester.ensureVisible(chip);
            await tester.pumpAndSettle();
            await tester.tap(chip);
            await tester.pumpAndSettle();
            expect(
              tester
                  .widget<FilterChip>(
                    find.descendant(
                      of: chip,
                      matching: find.byType(FilterChip),
                    ),
                  )
                  .selected,
              isTrue,
            );
            expectWhole(tester, label);
          }
          await tester.tap(find.byType(TextButton).first);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('requires a non-empty parameterized column name', (
      tester,
    ) async {
      await _pumpEditor(tester, taxonomy: _parameterizedTaxonomy);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-add-parameterized')),
      );
      await tester.pumpAndSettle();

      TextButton saveButton() => tester.widget(
        find.byKey(const ValueKey('matrix-parameterized-save')),
      );
      expect(saveButton().onPressed, isNull);

      await tester.enterText(
        find.byKey(const ValueKey('matrix-parameterized-label')),
        '   ',
      );
      await tester.pump();
      expect(saveButton().onPressed, isNull);

      await tester.enterText(
        find.byKey(const ValueKey('matrix-parameterized-label')),
        'Partner swing',
      );
      await tester.pump();
      expect(saveButton().onPressed, isNotNull);
    });

    testWidgets('deleting a parameterized column removes all references, '
        'and Undo restores them', (tester) async {
      const id = 'param:partner-swing';
      final initial = MatrixColumnConfig(
        order: const [id],
        hidden: const {id},
        renames: const {id: 'Partner swing'},
        parameterized: const [
          ParameterizedColumn(
            id: id,
            baseMove: 'swing',
            params: {'who': 'partners'},
          ),
        ],
      );
      final read = await _pumpEditor(tester, initial: initial);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-delete-param:partner-swing')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      final config = read();
      expect(config.parameterized, isEmpty);
      expect(config.order, isEmpty);
      expect(config.hidden, isEmpty);
      expect(config.renames, isEmpty);

      // Undo puts every piece back.
      await tester.tap(
        find.byKey(
          const ValueKey('matrix-column-delete-undo-param:partner-swing'),
        ),
      );
      await tester.pumpAndSettle();
      final restored = read();
      expect(restored.parameterized, initial.parameterized);
      expect(restored.order, initial.order);
      expect(restored.hidden, initial.hidden);
      expect(restored.renames, initial.renames);
    });

    testWidgets('a tap outside keeps the compound column dialog once a label '
        'is typed', (tester) async {
      await _pumpEditor(tester);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-add-compound')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('matrix-compound-label')),
        'Dosido then balance',
      );
      await tester.pump();

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('matrix-compound-save')),
        findsOneWidget,
      );
    });

    testWidgets('a tap outside keeps the compound column dialog once a step '
        'is changed', (tester) async {
      await _pumpEditor(tester);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-add-compound')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('matrix-compound-add-step')));
      await tester.pump();

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('matrix-compound-save')),
        findsOneWidget,
      );
    });

    testWidgets('a tap outside still closes an untouched compound column '
        'dialog', (tester) async {
      await _pumpEditor(tester);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-add-compound')),
      );
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('matrix-compound-save')), findsNothing);
    });

    testWidgets('adds and edits an ordered compound column sequence', (
      tester,
    ) async {
      final read = await _pumpEditor(tester);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-add-compound')),
      );
      await tester.pumpAndSettle();

      final moveSelector = tester.widget<AppDropdownField<String>>(
        find.byKey(const ValueKey('matrix-compound-step-move-1')),
      );
      moveSelector.onChanged!('balance');
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('matrix-compound-label')),
        'Dosido then balance',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('matrix-compound-save')));
      await tester.pumpAndSettle();

      final added = read().compound.single;
      expect(added.id, startsWith(compoundColumnIdPrefix));
      expect(added.steps.map((step) => step.move), ['do_si_do', 'balance']);
      expect(read().renames[added.id], 'Dosido then balance');

      await tester.scrollUntilVisible(
        find.byKey(ValueKey('matrix-column-edit-details-${added.id}')),
        400,
      );
      await tester.tap(
        find.byKey(ValueKey('matrix-column-edit-details-${added.id}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('matrix-compound-step-down-0')),
      );
      await tester.tap(find.byKey(const ValueKey('matrix-compound-save')));
      await tester.pumpAndSettle();

      expect(read().compound.single.steps.map((step) => step.move), [
        'balance',
        'do_si_do',
      ]);
    });

    testWidgets('compound facing star labels who backing up', (tester) async {
      await _pumpEditor(tester, taxonomy: _smallTaxonomy);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-add-compound')),
      );
      await tester.pumpAndSettle();

      final moveSelector = tester.widget<AppDropdownField<String>>(
        find.byKey(const ValueKey('matrix-compound-step-move-0')),
      );
      moveSelector.onChanged!('facing_star');
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey('matrix-compound-step-0-constraint-who')),
      );
      await tester.pump();

      expect(find.text('backing up'), findsNWidgets(2));
    });

    testWidgets('does not save an empty or one-step compound sequence', (
      tester,
    ) async {
      await _pumpEditor(tester);
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-add-compound')),
      );
      await tester.pumpAndSettle();

      TextButton saveButton() =>
          tester.widget(find.byKey(const ValueKey('matrix-compound-save')));
      expect(saveButton().onPressed, isNull);
      await tester.enterText(
        find.byKey(const ValueKey('matrix-compound-label')),
        'Sequence',
      );
      await tester.pump();
      expect(saveButton().onPressed, isNotNull);

      await tester.tap(
        find.byKey(const ValueKey('matrix-compound-step-remove-1')),
      );
      await tester.pump();
      expect(saveButton().onPressed, isNull);
    });

    testWidgets('deleting a compound column removes all references, '
        'and Undo restores them', (tester) async {
      const id = 'compound:test-sequence';
      final initial = MatrixColumnConfig(
        order: const [id],
        hidden: const {id},
        renames: const {id: 'Sequence'},
        compound: const [
          CompoundColumn(
            id: id,
            steps: [
              StepMatcher(move: 'do_si_do'),
              StepMatcher(move: 'balance'),
            ],
          ),
        ],
      );
      final read = await _pumpEditor(tester, initial: initial);
      await tester.tap(
        find.byKey(
          const ValueKey('matrix-column-delete-compound:test-sequence'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      final config = read();
      expect(config.compound, isEmpty);
      expect(config.order, isEmpty);
      expect(config.hidden, isEmpty);
      expect(config.renames, isEmpty);

      // Undo puts every piece back.
      await tester.tap(
        find.byKey(
          const ValueKey('matrix-column-delete-undo-compound:test-sequence'),
        ),
      );
      await tester.pumpAndSettle();
      final restored = read();
      expect(restored.compound, initial.compound);
      expect(restored.order, initial.order);
      expect(restored.hidden, initial.hidden);
      expect(restored.renames, initial.renames);
    });

    testWidgets('repairs stale compound steps when editing', (tester) async {
      const id = 'compound:stale-sequence';
      final initial = MatrixColumnConfig(
        order: const [id],
        compound: const [
          CompoundColumn(
            id: id,
            steps: [
              StepMatcher(move: 'removed_move', params: {'removed': 'stale'}),
              StepMatcher(move: 'balance'),
            ],
          ),
        ],
      );
      final read = await _pumpEditor(tester, initial: initial);
      final editFinder = find.byKey(
        const ValueKey('matrix-column-edit-details-compound:stale-sequence'),
      );
      await tester.scrollUntilVisible(editFinder, 400);
      await tester.tap(editFinder);
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<AppDropdownField<String>>(
              find.byKey(const ValueKey('matrix-compound-step-move-0')),
            )
            .initialValue,
        'do_si_do',
      );
      expect(
        find.byKey(const ValueKey('matrix-compound-step-0-constraint-removed')),
        findsNothing,
      );
      await tester.enterText(
        find.byKey(const ValueKey('matrix-compound-label')),
        'Repaired sequence',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('matrix-compound-save')));
      await tester.pumpAndSettle();

      expect(read().compound.single.steps.first.move, 'do_si_do');
      expect(read().compound.single.steps.first.params, isEmpty);
    });

    testWidgets('repairs stale parameterized definitions when editing', (
      tester,
    ) async {
      const id = 'param:stale-column';
      final initial = MatrixColumnConfig(
        order: const [id],
        parameterized: const [
          ParameterizedColumn(
            id: id,
            baseMove: 'removed_move',
            params: {'removed_param': 'stale'},
          ),
        ],
      );
      final read = await _pumpEditor(
        tester,
        initial: initial,
        taxonomy: _parameterizedTaxonomy,
      );
      final editFinder = find.byKey(
        const ValueKey('matrix-column-edit-details-param:stale-column'),
      );
      await tester.scrollUntilVisible(editFinder, 400);
      await tester.tap(editFinder);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('matrix-parameterized-move')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const ValueKey('matrix-parameterized-constraint-removed_param'),
        ),
        findsNothing,
      );
      await tester.enterText(
        find.byKey(const ValueKey('matrix-parameterized-label')),
        'Repaired column',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('matrix-parameterized-save')));
      await tester.pumpAndSettle();

      expect(read().parameterized.single.baseMove, 'swing');
      expect(read().parameterized.single.params, isEmpty);
    });

    testWidgets('a column saved on long lines opens as forward and back in '
        'long lines', (tester) async {
      // Long lines was a move until taxonomy v39; a column saved on it then
      // must keep matching long lines once edited, not reset to another move.
      const id = 'param:forward-only';
      final initial = MatrixColumnConfig(
        order: const [id],
        parameterized: const [
          ParameterizedColumn(
            id: id,
            baseMove: 'long_lines',
            params: {'goBack': false},
          ),
        ],
      );
      final read = await _pumpEditor(
        tester,
        initial: initial,
        taxonomy: _longLinesTaxonomy,
      );
      final editFinder = find.byKey(
        const ValueKey('matrix-column-edit-details-param:forward-only'),
      );
      await tester.scrollUntilVisible(editFinder, 400);
      await tester.tap(editFinder);
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<AppDropdownField<String>>(
              find.byKey(const ValueKey('matrix-parameterized-move')),
            )
            .initialValue,
        'forward_and_back',
      );
      await tester.enterText(
        find.byKey(const ValueKey('matrix-parameterized-label')),
        'Forward only',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('matrix-parameterized-save')));
      await tester.pumpAndSettle();

      // Saved back as a long lines column, which a build before v39 reads.
      expect(read().parameterized.single.baseMove, 'long_lines');
      expect(read().parameterized.single.params, {'goBack': false});
    });

    testWidgets('a compound step saved on long lines keeps its formation', (
      tester,
    ) async {
      const id = 'compound:lines-swing';
      final initial = MatrixColumnConfig(
        order: const [id],
        compound: const [
          CompoundColumn(
            id: id,
            steps: [
              StepMatcher(move: 'long_lines'),
              StepMatcher(move: 'swing'),
            ],
          ),
        ],
      );
      final read = await _pumpEditor(
        tester,
        initial: initial,
        taxonomy: _longLinesTaxonomy,
      );
      final editFinder = find.byKey(
        const ValueKey('matrix-column-edit-details-compound:lines-swing'),
      );
      await tester.scrollUntilVisible(editFinder, 400);
      await tester.tap(editFinder);
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<AppDropdownField<String>>(
              find.byKey(const ValueKey('matrix-compound-step-move-0')),
            )
            .initialValue,
        'forward_and_back',
      );
      await tester.enterText(
        find.byKey(const ValueKey('matrix-compound-label')),
        'Lines then swing',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('matrix-compound-save')));
      await tester.pumpAndSettle();

      final step = read().compound.single.steps.first;
      expect(step.move, 'long_lines');
      expect(step.params, isEmpty);
    });

    testWidgets('reorders parameterized and built-in columns together', (
      tester,
    ) async {
      const id = 'param:partner-swing';
      final initial = MatrixColumnConfig(
        parameterized: const [ParameterizedColumn(id: id, baseMove: 'swing')],
      );
      final read = await _pumpEditor(tester, initial: initial);
      final rlv = tester.widget<ReorderableListView>(
        find.byType(ReorderableListView),
      );
      final parameterizedIndex = catalogIds.length;
      rlv.onReorderItem!(parameterizedIndex, 0);
      await tester.pumpAndSettle();

      expect(read().order.first, id);
      expect(read().order.length, catalogIds.length + 1);
    });

    testWidgets('editing through the live scope rebuilds an open dependent '
        '(matrix)', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final notifier = ValueNotifier<MatrixColumnConfig>(
        MatrixColumnConfig.empty,
      );
      addTearDown(notifier.dispose);

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: ProgramMatrixColumnConfigScope(
              notifier: notifier,
              child: Column(
                children: [
                  // A stand-in for an open matrix: it depends on the scope and
                  // renders the current hidden-column count, so a rebuild driven
                  // by the notifier is observable.
                  Builder(
                    builder: (context) {
                      final config = ProgramMatrixColumnConfigScope.of(context);
                      return Text(
                        'hidden=${config.hidden.length}',
                        key: const ValueKey('probe'),
                      );
                    },
                  ),
                  Expanded(
                    child: Builder(
                      builder: (context) => MatrixColumnEditor(
                        config: ProgramMatrixColumnConfigScope.of(context),
                        dialect: Dialect.larksRobins,
                        taxonomy: _smallTaxonomy,
                        onConfigChanged: (config) => notifier.value = config,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('probe'))).data,
        'hidden=0',
      );

      await tester.tap(
        find.byKey(const ValueKey('matrix-column-remove-do_si_do')),
      );
      await tester.pumpAndSettle();

      // The dependent rebuilt off the notifier — not just the editor.
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('probe'))).data,
        'hidden=1',
      );
    });

    testWidgets('renders the full contra taxonomy (~100 columns) with '
        'semantics enabled without a layout assert', (tester) async {
      // Regression guard: an earlier revision embedded the editor inline in the
      // scrolling settings list, where a shrink-wrapped ReorderableListView of
      // ~100 semantics-wrapped drag handles tripped Flutter's
      // '!childSemantics.renderObject._needsLayout' assert. The editor now owns
      // a full-height list on its own screen; this pumps every built-in column
      // with the semantics tree built to prove that path stays clean.
      final handle = tester.ensureSemantics();
      await tester.binding.setSurfaceSize(const Size(1200, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: MatrixColumnEditor(
              config: MatrixColumnConfig.empty,
              dialect: Dialect.larksRobins,
              onConfigChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final catalogSize = builtInColumnCatalog(contraTaxonomy).length;
      expect(catalogSize, greaterThan(50));
      handle.dispose();
    });
  });

  group('figures of your own (#1023)', () {
    UserGlossaryEntry figure(String id, String name) => UserGlossaryEntry(
      id: id,
      kindName: UserGlossaryEntryKind.customFigure.name,
      name: name,
      definition: 'A figure.',
      description: 'Of your own.',
      payload: const {
        'template': '{move}',
        'defaultBeats': 8,
        'params': <Object?>[],
      },
      createdAt: DateTime.utc(2026, 10, 16),
    );
    final catalog = UserFigureCatalog.fromEntries([
      figure('a-id', 'zoom'),
      figure('larks-id', 'role1s whirl'),
    ]);

    testWidgets('each is a column, by name in the dialect, before the custom '
        'column, and can be hidden and renamed', (tester) async {
      final read = await _pumpEditor(tester, userFigures: catalog);
      final order = [
        for (final element
            in find
                .byWidgetPredicate(
                  (w) =>
                      w.key is ValueKey<String> &&
                      (w.key! as ValueKey<String>).value.startsWith(
                        'matrix-column-remove-',
                      ),
                )
                .evaluate())
          (element.widget.key! as ValueKey<String>).value.substring(
            'matrix-column-remove-'.length,
          ),
      ];
      expect(order.sublist(order.length - 3), [
        'userFigure:larks-id',
        'userFigure:a-id',
        customMove,
      ]);
      expect(find.text('larks whirl'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('matrix-column-remove-userFigure:a-id')),
      );
      await tester.pumpAndSettle();
      expect(read().hidden, contains('userFigure:a-id'));

      await tester.tap(
        find.byKey(const ValueKey('matrix-column-rename-userFigure:larks-id')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('matrix-column-rename-field')),
        'Mine',
      );
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-rename-confirm')),
      );
      await tester.pumpAndSettle();
      expect(read().renames['userFigure:larks-id'], 'Mine');
    });

    testWidgets('none is listed without the catalog', (tester) async {
      await _pumpEditor(tester);
      expect(
        find.byKey(const ValueKey('matrix-column-remove-userFigure:a-id')),
        findsNothing,
      );
    });

    testWidgets('restore removed defaults brings back a removed figure, in '
        'catalog order before the custom column', (tester) async {
      final read = await _pumpEditor(
        tester,
        userFigures: catalog,
        initial: const MatrixColumnConfig(
          order: ['do_si_do'],
          hidden: {'userFigure:a-id'},
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey('matrix-column-reset-removed')),
      );
      await tester.pumpAndSettle();
      final config = read();
      expect(config.hidden, isEmpty);
      expect(config.order, [
        ...catalogIds.where((id) => id != customMove),
        'userFigure:larks-id',
        'userFigure:a-id',
        customMove,
      ]);
    });

    Future<List<String>> reorderFirstToThird(
      WidgetTester tester,
      List<String> initial,
    ) async {
      final read = await _pumpEditor(
        tester,
        initial: MatrixColumnConfig(order: initial),
      );
      tester
          .widget<ReorderableListView>(find.byType(ReorderableListView))
          .onReorderItem!(0, 2);
      await tester.pumpAndSettle();
      return read().order;
    }

    List<String> movedFirstToThird() {
      final moved = [...catalogIds];
      moved.insert(2, moved.removeAt(0));
      return moved;
    }

    testWidgets('reordering while your figures are not listed keeps one '
        'placed first, first', (tester) async {
      expect(
        await reorderFirstToThird(tester, ['userFigure:a-id', ...catalogIds]),
        ['userFigure:a-id', ...movedFirstToThird()],
      );
    });

    testWidgets('reordering while your figures are not listed keeps them '
        'after the column they followed, in their own order', (tester) async {
      // do_si_do moves to third; the two figures stay right after it.
      final moved = movedFirstToThird();
      expect(moved[2], catalogIds.first);
      expect(
        await reorderFirstToThird(tester, [
          catalogIds.first,
          'userFigure:a-id',
          'userFigure:b-id',
          ...catalogIds.skip(1),
        ]),
        [
          ...moved.take(3),
          'userFigure:a-id',
          'userFigure:b-id',
          ...moved.skip(3),
        ],
      );
    });

    testWidgets('the Matrix columns screen lists your figures only while '
        'Custom Figures is on', (tester) async {
      final repos = openTestRepositories();
      await tester.runAsync(
        () => repos.userGlossary.upsert(figure('a-id', 'zoom')),
      );
      final userFigures = UserFiguresController(repos.userGlossary);
      addTearDown(userFigures.dispose);
      unawaited(userFigures.start());
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      final config = ValueNotifier(MatrixColumnConfig.empty);
      final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
      final glossary = ValueNotifier(true);
      final custom = ValueNotifier(false);
      for (final n in <ChangeNotifier>[config, dialect, glossary, custom]) {
        addTearDown(n.dispose);
      }
      await tester.binding.setSurfaceSize(const Size(1200, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: RepositoriesScope(
            repositories: repos,
            child: ProgramMatrixColumnConfigScope(
              notifier: config,
              child: ActiveDialectScope(
                notifier: dialect,
                child: ShowGlossaryScope(
                  notifier: glossary,
                  child: ShowCustomFiguresScope(
                    notifier: custom,
                    child: UserFiguresScope(
                      controller: userFigures,
                      child: const MatrixColumnEditorScreen(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // The full catalog is ~100 rows, so read what the screen hands the
      // editor rather than scrolling to the last rows.
      List<String> listed() => [
        for (final c in userFigureColumnCatalog(
          tester
              .widget<MatrixColumnEditor>(find.byType(MatrixColumnEditor))
              .userFigures,
        ))
          c.moveId,
      ];
      expect(listed(), isEmpty);

      custom.value = true;
      await tester.pumpAndSettle();
      expect(listed(), ['userFigure:a-id']);
    });
  });

  testWidgets('Undo of a column delete still saves after the editor closes', (
    tester,
  ) async {
    const id = 'compound:test-sequence';
    const before = MatrixColumnConfig(
      order: [id],
      renames: {id: 'Sequence'},
      compound: [
        CompoundColumn(
          id: id,
          steps: [
            StepMatcher(move: 'do_si_do'),
            StepMatcher(move: 'balance'),
          ],
        ),
      ],
    );
    final repos = openTestRepositories();
    final config = ValueNotifier(before);
    final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
    addTearDown(config.dispose);
    addTearDown(dialect.dispose);
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // The scopes above the navigator, as the app mounts them.
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ProgramMatrixColumnConfigScope(
            notifier: config,
            child: ActiveDialectScope(notifier: dialect, child: child!),
          ),
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const MatrixColumnEditorScreen(),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final delete = find.byKey(const ValueKey('matrix-column-delete-$id'));
    await tester.ensureVisible(delete);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(config.value.compound, isEmpty);

    // Leave the editor; the Undo prompt stays on the app's messenger.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(MatrixColumnEditorScreen), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('matrix-column-delete-undo-$id')),
    );
    await tester.pumpAndSettle();

    expect(config.value.compound, before.compound);
    expect(config.value.renames, before.renames);
    final stored = await tester.runAsync(
      () => repos.settings.get(kProgramMatrixColumnsKey),
    );
    expect(
      MatrixColumnConfig.decode(stored! as Map<String, Object?>).compound,
      before.compound,
    );
    expect(tester.takeException(), isNull);
  });
}
