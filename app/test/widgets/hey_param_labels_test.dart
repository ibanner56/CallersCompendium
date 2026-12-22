// The contra hey's fields in the dance editor (#3199): the ricochet switches
// name the dancers the figure's line names, wrap at large text, and are
// announced once each. A compound figure's slots, which have the same labels,
// show them whole too.
import 'dart:ui' show Tristate;

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/show_custom_figures_scope.dart';
import 'package:compendium_app/src/data/show_glossary_scope.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/screens/glossary/compound_editor_screen.dart';
import 'package:compendium_app/src/search/facet_labels.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';
import '../support/screen_size.dart';
import '../support/test_repositories.dart';
import '../support/whole_text.dart';

const _flags = ['rico1', 'rico2', 'rico3', 'rico4'];

Future<void> _pump(
  WidgetTester tester,
  FigureDraft draft, {
  Dialect? dialect,
  Size size = const Size(900, 1600),
  double scale = 1,
  Locale locale = const Locale('en'),
  TextDirection? direction,
}) async {
  await setScreenSize(tester, size);
  final notifier = ValueNotifier<Dialect>(dialect ?? Dialect.larksRobins);
  addTearDown(notifier.dispose);
  await tester.pumpWidget(
    MaterialApp(
      // A fresh editor for each pump of a loop.
      key: UniqueKey(),
      locale: locale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      theme: AppTheme.light,
      builder: (context, child) => ActiveDialectScope(
        notifier: notifier,
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: Directionality(
            textDirection: direction ?? Directionality.of(context),
            child: child!,
          ),
        ),
      ),
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => SingleChildScrollView(
            child: FigureListEditor(
              drafts: [draft],
              phraseStructure: PhraseStructure.standard,
              taxonomy: contraTaxonomy,
              dialect: notifier.value,
              onChanged: () => setState(() {}),
              onAdd: () {},
              onDelete: (_) {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
  await tester.pumpAndSettle();
  await tester.ensureVisible(
    find.byKey(const ValueKey('figure-0-more-options')),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
  await tester.pumpAndSettle();
}

/// The label beside [flag]'s switch.
Finder _labelOf(String flag) => find.descendant(
  of: find
      .ancestor(
        of: find.byKey(ValueKey('figure-0-$flag')),
        matching: find.byType(Row),
      )
      .first,
  matching: find.byType(Text),
);

void main() {
  setUpAll(registerBundledFonts);

  List<String?> shown(WidgetTester tester) => [
    for (final flag in _flags) tester.widget<Text>(_labelOf(flag)).data,
  ];

  testWidgets('a hey that leaves its first pass out names the dancers its '
      'line names', (tester) async {
    // An older or imported row may state neither pass: the line reads the
    // taxonomy's own, and so do the labels.
    await _pump(tester, FigureDraft(move: 'hey'));
    expect(shown(tester), [
      'robins ricochet, 1st time',
      'larks ricochet, 1st time',
      'robins ricochet, 2nd time',
      'larks ricochet, 2nd time',
    ]);
    expect(find.text('first pass'), findsOneWidget);
    expect(find.text('second pass'), findsOneWidget);
  });

  testWidgets('the switches follow the passes and the dialect', (tester) async {
    final dialect = Dialect(
      name: 'Gents/Ladies',
      roles: const {
        'role1': RoleTerm('gent'),
        'role2': RoleTerm('lady', plural: 'ladies'),
      },
    );
    await _pump(
      tester,
      FigureDraft(
        move: 'hey',
        params: {'pass1': 'partners', 'pass2': 'role1s'},
      ),
      dialect: dialect,
    );
    expect(shown(tester).take(2), [
      'gents ricochet, 1st time',
      'ladies ricochet, 1st time',
    ]);

    // Neither pass is a pair.
    await _pump(
      tester,
      FigureDraft(move: 'hey', params: {'pass1': 'partners'}),
      dialect: dialect,
    );
    expect(shown(tester).take(2), [
      'partners ricochet, 1st time',
      'others ricochet, 1st time',
    ]);
  });

  for (final locale in testSupportedLocales) {
    for (final direction in TextDirection.values) {
      testWidgets('at 2x text on a phone each switch\'s label is shown whole '
          '($locale, ${direction.name})', (tester) async {
        await _pump(
          tester,
          // The longest dancers a first pass takes.
          FigureDraft(move: 'hey', params: {'pass1': 'oppositeNeighbors'}),
          size: const Size(360, 780),
          scale: 2,
          locale: locale,
          direction: direction,
        );
        expect(tester.takeException(), isNull);
        for (final flag in _flags) {
          final label = tester.getRect(_labelOf(flag));
          expect(label.left, greaterThanOrEqualTo(0), reason: flag);
          expect(label.right, lessThanOrEqualTo(360), reason: flag);
          expectWhole(tester, _labelOf(flag));
        }
      });
    }
  }

  testWidgets('a screen reader hears each switch once, by its label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, FigureDraft(move: 'hey'));
    const label = 'robins ricochet, 1st time';
    expect(find.bySemanticsLabel(label), findsOneWidget);
    final node = tester.getSemantics(find.bySemanticsLabel(label));
    expect(
      node.flagsCollection.isToggled,
      isNot(Tristate.none),
      reason: 'the label is on the switch itself, not beside a nameless one',
    );
    handle.dispose();
  });

  group('a compound figure\'s slots at 2x text on a phone', () {
    for (final locale in testSupportedLocales) {
      testWidgets('each label is shown whole and read once ($locale)', (
        tester,
      ) async {
        await loadBundledFonts(tester);
        final semantics = tester.ensureSemantics();
        await setScreenSize(tester, const Size(360, 4000));
        final repos = openTestRepositories();
        final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
        final off = ValueNotifier<bool>(false);
        addTearDown(dialect.dispose);
        addTearDown(off.dispose);
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            theme: AppTheme.light,
            builder: (context, child) => RepositoriesScope(
              repositories: repos,
              child: ActiveDialectScope(
                notifier: dialect,
                child: ShowGlossaryScope(
                  notifier: off,
                  child: ShowCustomFiguresScope(
                    notifier: off,
                    child: MediaQuery(
                      data: MediaQuery.of(
                        context,
                      ).copyWith(textScaler: const TextScaler.linear(2)),
                      child: child!,
                    ),
                  ),
                ),
              ),
            ),
            home: CompoundEditorScreen(
              initial: UserGlossaryEntry(
                id: 'h',
                kindName: UserGlossaryEntryKind.compound.name,
                name: 'any hey',
                definition: 'A hey.',
                description: 'A hey.',
                // A bound first pass, so the labels name no dancers: the
                // longest they get.
                payload: CompoundDefinition(
                  params: const [
                    CompoundParam(key: 'who', kind: ParamKind.dancerSet),
                  ],
                  figures: [
                    testFigure(
                      move: 'hey',
                      params: const {'pass1': 'role2s', 'length': 'half'},
                    ),
                  ],
                  bindings: const [
                    CompoundSlotBinding(
                      figureIndex: 0,
                      slotKey: 'pass1',
                      paramKey: 'who',
                    ),
                  ],
                ).toJson(),
                createdAt: DateTime.utc(2026, 10, 14, 9),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final card = find.byKey(const ValueKey('compound-bindings-0'));
        await tester.scrollUntilVisible(
          card,
          500,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        final l10n = lookupAppLocalizations(locale);
        for (final slot in ['pass1', ..._flags]) {
          final label = figureParamKeyLabel(l10n, slot, moveId: 'hey');
          final shown = find.descendant(of: card, matching: find.text(label));
          expect(shown, findsWidgets, reason: label);
          await tester.ensureVisible(shown.first);
          await tester.pumpAndSettle();
          for (var i = 0; i < shown.evaluate().length; i++) {
            expectWhole(tester, shown.at(i));
          }
          expect(
            find.semantics.byPredicate((node) => node.label.contains(label)),
            findsOne,
            reason: label,
          );
        }
        semantics.dispose();
      });
    }
  });
}
