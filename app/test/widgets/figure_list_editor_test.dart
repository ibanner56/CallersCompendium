import 'dart:async';

import 'package:compendium_app/src/theme/app_theme_extension.dart';
import 'package:compendium_app/src/data/aggressive_beats_update_scope.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/editor/free_text_composer_controller.dart';
import 'package:compendium_app/src/search/facet_labels.dart';
import 'package:compendium_app/src/widgets/dashed_border.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_app/src/widgets/figure_param_editors.dart';
import 'package:compendium_app/src/widgets/import_gap_badge.dart';
import 'package:compendium_app/src/widgets/lingo_text_editing_controller.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';

// A taxonomy where the custom move's beats default is 16, not the standard 8.
// The divergent value means any hardcoded ?? 8 or
// ParamSpec(ParamKind.beats, defaultValue: 8) will produce the wrong value
// in the test that verifies the editor tracks the taxonomy rather than a copy.
final _tweakedBeatsTaxonomy = Taxonomy(
  version: contraTaxonomy.version,
  form: contraTaxonomy.form,
  moves: contraTaxonomy.moves.entries
      .map(
        (e) => e.key == customMoveId
            ? const MoveDef(
                id: customMoveId,
                displayName: 'custom',
                params: {
                  'text': ParamSpec(ParamKind.text, defaultValue: ''),
                  'beats': ParamSpec(ParamKind.beats, defaultValue: 16),
                },
                renderTemplate: '{text}',
              )
            : e.value,
      )
      .toList(),
  aliases: contraTaxonomy.aliases.values.toList(),
);

/// Host that owns a mutable draft list so the editor's in-place edits and
/// add/delete callbacks drive real rebuilds, mirroring the dance editor screen.
class _Host extends StatefulWidget {
  _Host({
    required this.drafts,
    Taxonomy? taxonomy,
    this.phrase = PhraseStructure.standard,
    this.wireDuplicate = true,
    this.wireReorder = true,
    this.moveParamDefaults,
    this.mixer = false,
    this.formationShape,
    this.freeTextEntry = false,
    this.wireMeanwhile = true,
    this.wireAddMeanwhile = false,
    this.wireAddModifier = false,
    this.meanwhileAdder,
    this.freeTextAdder,
    this.freeTextReplacer,
    this.allowAdding = true,
    this.allowDuplicating = true,
    this.allowModifierSelection = true,
    this.showPhraseStructure = true,
    this.aggressiveBeatsUpdate = false,
    this.showWordingOverride = false,
    this.requireStatedParams = false,
    this.dialect,
    this.barTiming,
  }) : taxonomy = taxonomy ?? contraTaxonomy;

  final List<FigureDraft> drafts;
  final Taxonomy taxonomy;
  final PhraseStructure phrase;
  final bool wireDuplicate;
  final bool wireReorder;
  final Map<String, Map<String, Object?>>? moveParamDefaults;
  final bool mixer;
  final FormationShape? formationShape;
  final bool freeTextEntry;
  final bool wireMeanwhile;
  final bool wireAddMeanwhile;
  final bool wireAddModifier;
  final Future<String?> Function(List<FigureDraft> drafts)? meanwhileAdder;
  final int Function(List<Figure> figures)? freeTextAdder;
  final int Function(FigureDraft draft, List<Figure> figures)? freeTextReplacer;
  final bool allowAdding;
  final bool allowDuplicating;
  final bool allowModifierSelection;
  final bool showPhraseStructure;

  /// Wraps the editor in an [AggressiveBeatsUpdateScope] set to this value
  /// (issue #689). Defaults to `false` so existing tests exercise today's
  /// behavior unchanged.
  final bool aggressiveBeatsUpdate;
  final bool showWordingOverride;
  final bool requireStatedParams;
  final Dialect? dialect;
  final BarTiming? barTiming;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late final ValueNotifier<bool> _aggressiveBeatsUpdateNotifier = ValueNotifier(
    widget.aggressiveBeatsUpdate,
  );

  @override
  void didUpdateWidget(_Host oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Keep the scope's live notifier in sync when a test re-pumps this host
    // with a different `aggressiveBeatsUpdate` value (mirrors how the other
    // rebuildable test props are threaded straight through `widget.*`).
    if (widget.aggressiveBeatsUpdate != oldWidget.aggressiveBeatsUpdate) {
      _aggressiveBeatsUpdateNotifier.value = widget.aggressiveBeatsUpdate;
    }
  }

  @override
  void dispose() {
    _aggressiveBeatsUpdateNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: AggressiveBeatsUpdateScope(
        notifier: _aggressiveBeatsUpdateNotifier,
        child: Scaffold(
          body: SingleChildScrollView(
            child: FigureListEditor(
              drafts: widget.drafts,
              taxonomy: widget.taxonomy,
              phraseStructure: widget.phrase,
              moveParamDefaults: widget.moveParamDefaults,
              mixer: widget.mixer,
              formationShape: widget.formationShape,
              freeTextEntry: widget.freeTextEntry,
              dialect: widget.dialect,
              showWordingOverride: widget.showWordingOverride,
              requireStatedParams: widget.requireStatedParams,
              allowAdding: widget.allowAdding,
              allowDuplicating: widget.allowDuplicating,
              allowModifierSelection: widget.allowModifierSelection,
              showPhraseStructure: widget.showPhraseStructure,
              barTimingOf: () => widget.barTiming,
              onChanged: () => setState(() {}),
              onAdd: () => setState(() => widget.drafts.add(FigureDraft())),
              onAddMeanwhile: widget.wireAddMeanwhile
                  ? () {
                      final draft = FigureDraft(
                        meanwhileSides: [FigureDraft(), FigureDraft()],
                      );
                      if (widget.meanwhileAdder != null) {
                        return widget.meanwhileAdder!(widget.drafts);
                      }
                      setState(() => widget.drafts.add(draft));
                      return Future.value(draft.id);
                    }
                  : null,
              onAddModifier: widget.wireAddModifier
                  ? () {
                      final draft = FigureDraft(
                        modifierFigures: [FigureDraft(), FigureDraft()],
                      );
                      setState(() => widget.drafts.add(draft));
                      return Future.value(draft.id);
                    }
                  : null,
              onAddFreeText: widget.freeTextEntry
                  ? (figures) {
                      if (widget.freeTextAdder != null) {
                        return widget.freeTextAdder!(figures);
                      }
                      setState(
                        () => widget.drafts.addAll(
                          figures.map(FigureDraft.fromFigure),
                        ),
                      );
                      return figures.length;
                    }
                  : null,
              onReplaceWithFreeText: widget.freeTextEntry
                  ? (draft, figures) {
                      if (widget.freeTextReplacer != null) {
                        return widget.freeTextReplacer!(draft, figures);
                      }
                      final index = widget.drafts.indexOf(draft);
                      setState(
                        () => widget.drafts.replaceRange(index, index + 1, [
                          for (final figure in figures)
                            FigureDraft.fromFigure(figure),
                        ]),
                      );
                      return figures.length;
                    }
                  : null,
              onDelete: (d) => setState(() => widget.drafts.remove(d)),
              onDuplicate: widget.wireDuplicate
                  ? (d) => setState(() {
                      final i = widget.drafts.indexOf(d);
                      if (i == -1) return;
                      widget.drafts.insert(
                        i + 1,
                        FigureDraft(
                          move: d.move,
                          params: Map<String, Object?>.of(d.params),
                          note: d.note,
                          progression: d.progression,
                          schemaVersion: d.schemaVersion,
                        ),
                      );
                    })
                  : null,
              onReorder: widget.wireReorder
                  ? (oldIndex, newIndex) => setState(() {
                      final draft = widget.drafts.removeAt(oldIndex);
                      widget.drafts.insert(newIndex, draft);
                    })
                  : null,
              onGroupWithNext: widget.wireMeanwhile
                  ? (draft) => setState(() {
                      final index = widget.drafts.indexOf(draft);
                      if (index == -1 || index >= widget.drafts.length - 1) {
                        return;
                      }
                      final first = widget.drafts[index];
                      final second = widget.drafts[index + 1];
                      final group = FigureDraft(
                        meanwhileSides: [first, second],
                      );
                      group.params['beats'] = first.beats;
                      group.beatsTouched = first.beatsTouched;
                      widget.drafts
                        ..removeAt(index + 1)
                        ..removeAt(index)
                        ..insert(index, group);
                    })
                  : null,
              onCollapseMeanwhileGroup: widget.wireMeanwhile
                  ? (groupDraft, remainingSide) => setState(() {
                      final index = widget.drafts.indexOf(groupDraft);
                      if (index == -1) return;
                      widget.drafts[index] = remainingSide;
                    })
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  List<FigureDraft> drafts, {
  PhraseStructure phrase = PhraseStructure.standard,
  bool wireDuplicate = true,
  bool wireReorder = true,
  Map<String, Map<String, Object?>>? moveParamDefaults,
  bool mixer = false,
  FormationShape? formationShape,
  bool freeTextEntry = false,
  bool wireMeanwhile = true,
  bool wireAddMeanwhile = false,
  bool wireAddModifier = false,
  Future<String?> Function(List<FigureDraft> drafts)? meanwhileAdder,
  int Function(List<Figure> figures)? freeTextAdder,
  int Function(FigureDraft draft, List<Figure> figures)? freeTextReplacer,
  bool allowAdding = true,
  bool allowDuplicating = true,
  bool allowModifierSelection = true,
  bool showPhraseStructure = true,
  bool aggressiveBeatsUpdate = false,
  bool showWordingOverride = false,
  bool requireStatedParams = false,
  Dialect? dialect,
  BarTiming? barTiming,
  Taxonomy? taxonomy,
  Size surfaceSize = const Size(1200, 2400),
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  tester.view.physicalSize = surfaceSize * tester.view.devicePixelRatio;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    return tester.binding.setSurfaceSize(null);
  });
  await tester.pumpWidget(
    _Host(
      drafts: drafts,
      taxonomy: taxonomy,
      phrase: phrase,
      wireDuplicate: wireDuplicate,
      wireReorder: wireReorder,
      moveParamDefaults: moveParamDefaults,
      mixer: mixer,
      formationShape: formationShape,
      freeTextEntry: freeTextEntry,
      wireMeanwhile: wireMeanwhile,
      wireAddMeanwhile: wireAddMeanwhile,
      wireAddModifier: wireAddModifier,
      meanwhileAdder: meanwhileAdder,
      freeTextAdder: freeTextAdder,
      freeTextReplacer: freeTextReplacer,
      allowAdding: allowAdding,
      allowDuplicating: allowDuplicating,
      allowModifierSelection: allowModifierSelection,
      showPhraseStructure: showPhraseStructure,
      aggressiveBeatsUpdate: aggressiveBeatsUpdate,
      showWordingOverride: showWordingOverride,
      requireStatedParams: requireStatedParams,
      dialect: dialect,
      barTiming: barTiming,
    ),
  );
  await tester.pumpAndSettle();
}

/// Expands the accordion editor for the figure at [index] by tapping its
/// collapsed summary row. No-op if the editor is already open.
Future<void> _openFigure(WidgetTester tester, int index) async {
  if (find.byKey(ValueKey('figure-$index-move-input')).evaluate().isNotEmpty) {
    return;
  }
  await tester.tap(find.byKey(ValueKey('figure-$index-summary')));
  await tester.pumpAndSettle();
}

/// Opens the ⋮ overflow menu for the figure at [index].
Future<void> _openMenu(WidgetTester tester, int index) async {
  await tester.tap(find.byKey(ValueKey('figure-$index-menu')));
  await tester.pumpAndSettle();
}

/// Dismisses the MoveAutocomplete options overlay (shown while its field is
/// focused) so widgets beneath the field become hittable in a test.
Future<void> _dismissAutocomplete(WidgetTester tester) async {
  tester.binding.focusManager.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

/// Opens the ⋮ menu for [index] and taps the item with the given [suffix]
/// (e.g. 'move-up', 'move-down', 'cut', 'delete', 'duplicate',
/// 'toggle-progression').
Future<void> _tapMenuItem(WidgetTester tester, int index, String suffix) async {
  await _openMenu(tester, index);
  await tester.tap(find.byKey(ValueKey('figure-$index-$suffix')));
  await tester.pumpAndSettle();
}

Future<void> _selectMove(
  WidgetTester tester,
  int index,
  String typed,
  String optionId,
) async {
  // The Move field only mounts when the figure's editor is expanded.
  await _openFigure(tester, index);
  await tester.enterText(
    find.byKey(ValueKey('figure-$index-move-input')),
    typed,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('figure-$index-move-option-$optionId')));
  await tester.pumpAndSettle();
}

/// Opens the dropdown param editor keyed [fieldKey] (e.g. `figure-0-prefix`)
/// and taps the menu item whose (humanized) label matches [optionLabel].
Future<void> _selectDropdownOption(
  WidgetTester tester,
  String fieldKey,
  String optionLabel,
) async {
  // The MoveAutocomplete options overlay can occlude taps; drop focus first.
  await _dismissAutocomplete(tester);
  await tester.tap(find.byKey(ValueKey(fieldKey)));
  await tester.pumpAndSettle();
  await tester.tap(find.text(optionLabel).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('empty list shows a placeholder and an add button', (
    tester,
  ) async {
    await _pump(tester, []);
    expect(find.text('No figures yet.'), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-add')), findsOneWidget);
  });

  testWidgets('facing star names its who parameter backing up', (tester) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'fac', 'facing_star');

    expect(find.text('backing up'), findsOneWidget);
  });

  testWidgets('picking forward and back starts a long lines (taxonomy v39)', (
    tester,
  ) async {
    // Its default formation is long lines, and a forward and back in long
    // lines is stored as long lines, so the row is one from the start.
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'forward and back', 'forward_and_back');

    expect(drafts.single.move, 'long_lines');
    // The figure it stores carries no formation: a build before taxonomy v39
    // rejects the key, and drops a synced shorthand holding it.
    final figure = drafts.single.toFigure()!;
    expect(figure.move, 'long_lines');
    expect(figure.params, isNot(contains('formation')));
  });

  group('pass by and pass through (taxonomy v40)', () {
    testWidgets('picking either asks for who and where until they are chosen', (
      tester,
    ) async {
      for (final (typed, id) in [
        ('pass by', 'pass_by'),
        ('pass through', 'pass_through'),
      ]) {
        final drafts = <FigureDraft>[FigureDraft()];
        await _pump(tester, drafts, requireStatedParams: true);
        await _selectMove(tester, 0, typed, id);

        final draft = drafts.single;
        expect(draft.move, id);
        expect(draft.enteredNew, isTrue);
        expect(draft.params['who'], ParamVocab.unspecified);
        expect(draft.params['where'], ParamVocab.unspecified);
        expect(
          find.byKey(const ValueKey('figure-0-needs-values')),
          findsOneWidget,
          reason: id,
        );

        await _selectDropdownOption(tester, 'figure-0-who', 'neighbors');
        expect(
          find.byKey(const ValueKey('figure-0-needs-values')),
          findsOneWidget,
          reason: '$id: where is still empty',
        );
        await _selectDropdownOption(tester, 'figure-0-where', 'across');
        expect(
          find.byKey(const ValueKey('figure-0-needs-values')),
          findsNothing,
          reason: id,
        );
        // Neither id stores the pass type: its id says it.
        expect(draft.toFigure()!.params, isNot(contains('passType')));
      }
    });

    testWidgets('a pass by loaded with the dance shows its neighbors and asks '
        'for nothing', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(Figure(move: 'pass_by')),
      ];
      await _pump(tester, drafts, requireStatedParams: true);
      await _openFigure(tester, 0);

      expect(find.byKey(const ValueKey('figure-0-needs-values')), findsNothing);
      // The omitted `who` of a stored pass by means neighbors, not its
      // target's unstated default.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('figure-0-who')),
          matching: find.text('neighbors'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the pass type under More options switches the figure and '
        'keeps its values', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(move: 'pass_by', params: const {'shoulder': 'left'}),
        ),
      ];
      await _pump(tester, drafts, requireStatedParams: true);
      await _openFigure(tester, 0);
      expect(find.byKey(const ValueKey('figure-0-passType')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
      await tester.pumpAndSettle();
      await _selectDropdownOption(tester, 'figure-0-passType', 'through');

      final draft = drafts.single;
      expect(draft.move, 'pass_through');
      final effective = contraTaxonomy.effectiveParams(draft.toFigure()!);
      expect(effective['who'], 'neighbors');
      expect(effective['where'], ParamVocab.unspecified);
      expect(effective['shoulder'], 'left');
      // Not a figure entered in this edit, so nothing is asked for.
      expect(find.byKey(const ValueKey('figure-0-needs-values')), findsNothing);
    });

    testWidgets('a closed row says it still needs values', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFreeTextFigure(
          Figure(move: 'pass_through'),
          contraTaxonomy,
        )..enteredNew = true,
      ];
      await _pump(tester, drafts, requireStatedParams: true);
      expect(find.byKey(const ValueKey('figure-0-move-input')), findsNothing);
      expect(
        find.byKey(const ValueKey('figure-0-summary-needs-values')),
        findsOneWidget,
      );
    });

    testWidgets('a group side entered without values says so on its side '
        'and on the closed row', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(
          meanwhileSides: [
            FigureDraft(
              move: 'pass_through',
              params: contraTaxonomy.entryParams('pass_through'),
            )..enteredNew = true,
            FigureDraft(move: 'swing', params: {'beats': 8, 'who': 'partners'}),
          ],
        )..params['beats'] = 8,
      ];
      await _pump(tester, drafts, requireStatedParams: true);
      expect(
        find.byKey(const ValueKey('figure-0-summary-needs-values')),
        findsOneWidget,
      );
      await _openFigure(tester, 0);
      expect(
        find.byKey(const ValueKey('figure-0-side-0-needs-values')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('figure-0-side-1-needs-values')),
        findsNothing,
      );
    });

    testWidgets('an editor that does not require values says nothing', (
      tester,
    ) async {
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(tester, drafts);
      await _selectMove(tester, 0, 'pass by', 'pass_by');
      expect(find.byKey(const ValueKey('figure-0-needs-values')), findsNothing);
      // And it starts as a pass by always did, not with blanks to fill in.
      expect(drafts.single.params['who'], 'neighbors');
      expect(drafts.single.toFigure()!.params, isNot(contains('where')));
      expect(
        find.byKey(const ValueKey('figure-0-summary-needs-values')),
        findsNothing,
      );
    });
  });

  testWidgets('a forward and back default applies when the pick routes', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(
      tester,
      drafts,
      moveParamDefaults: const {
        'forward_and_back': {'goBack': false},
      },
    );
    await _selectMove(tester, 0, 'forward and back', 'forward_and_back');

    expect(drafts.single.move, 'long_lines');
    expect(drafts.single.params['goBack'], isFalse);
  });

  testWidgets('picking a figure 8 does not apply a saved double (#2894)', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(
      tester,
      drafts,
      moveParamDefaults: const {
        'figure_8': {figure8DoubleParam: true, 'where': 'below'},
      },
    );
    await _selectMove(tester, 0, 'figure 8', 'figure_8');

    expect(drafts.single.params.containsKey(figure8DoubleParam), isFalse);
    // Positive control: the move's other saved default applies.
    expect(drafts.single.params['where'], 'below');
  });

  testWidgets("picking a Rory O'More does not apply a saved two places", (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(
      tester,
      drafts,
      moveParamDefaults: const {
        'rory_o_more': {roryTwoPlacesParam: 'ones', 'slide': 'left'},
      },
    );
    await _selectMove(tester, 0, "Rory O'More", 'rory_o_more');

    expect(drafts.single.params.containsKey(roryTwoPlacesParam), isFalse);
    expect(drafts.single.params['slide'], 'left');
  });

  testWidgets('a forward and back default formation keeps the pick', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(
      tester,
      drafts,
      moveParamDefaults: const {
        'forward_and_back': {'formation': 'inARing'},
      },
    );
    await _selectMove(tester, 0, 'forward and back', 'forward_and_back');

    expect(drafts.single.move, 'forward_and_back');
    expect(drafts.single.params['formation'], 'inARing');
  });

  testWidgets('move selector initializes modifier children', (tester) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'modifier', modifierMove);

    final modifier = drafts.single;
    expect(modifier.isModifierGroup, isTrue);
    expect(modifier.modifierFigures, hasLength(2));
    expect(
      modifier.modifierFigures!.every((child) => child.move == null),
      isTrue,
    );
  });

  testWidgets('ordinary-only editors hide the modifier selector option', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts, allowModifierSelection: false);
    await _openFigure(tester, 0);
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-move-input')),
      'modifier',
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('figure-0-move-option-modifier')),
      findsNothing,
    );
  });

  testWidgets('wording override is opt-in, previews, trims, and resets', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'who': 'partners'}),
    ];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);
    expect(
      find.byKey(const ValueKey('figure-0-add-wording-override')),
      findsNothing,
    );

    await tester.pumpWidget(_Host(drafts: drafts, showWordingOverride: true));
    await tester.pumpAndSettle();
    await _openFigure(tester, 0);
    final add = find.byKey(const ValueKey('figure-0-add-wording-override'));
    expect(add, findsOneWidget);
    await tester.tap(add);
    await tester.pumpAndSettle();

    final field = find.byKey(const ValueKey('figure-0-wording-override'));
    await tester.enterText(field, '  custom wording  ');
    expect(find.textContaining('Preview:'), findsOneWidget);
    expect(drafts.single.wordingOverride, '  custom wording  ');

    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(drafts.single.wordingOverride, 'custom wording');

    await _openFigure(tester, 0);
    await tester.tap(
      find.byKey(const ValueKey('figure-0-wording-override-clear')),
    );
    await tester.pumpAndSettle();
    expect(drafts.single.wordingOverride, isNull);
    expect(
      find.byKey(const ValueKey('figure-0-add-wording-override')),
      findsOneWidget,
    );
  });

  testWidgets('fresh containers offer a wording override', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(
        modifierFigures: [
          FigureDraft(move: 'swing'),
          FigureDraft(move: 'roll_away'),
        ],
      )..params['beats'] = 8,
    ];
    await _pump(tester, drafts, showWordingOverride: true);
    await _openFigure(tester, 0);

    expect(
      find.byKey(const ValueKey('figure-0-add-wording-override')),
      findsOneWidget,
    );
  });

  testWidgets('add creates an empty figure row', (tester) async {
    final drafts = <FigureDraft>[];
    await _pump(tester, drafts);
    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-move-input')), findsOneWidget);
    expect(drafts, hasLength(1));
  });

  testWidgets('Add menu inserts an empty meanwhile container', (tester) async {
    final drafts = <FigureDraft>[];
    await _pump(tester, drafts, wireAddMeanwhile: true);

    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-add-meanwhile')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('figure-add-meanwhile')));
    await tester.pumpAndSettle();

    expect(drafts, hasLength(1));
    expect(drafts.single.isMeanwhileGroup, isTrue);
    expect(drafts.single.meanwhileSides, hasLength(2));
    expect(find.byKey(const ValueKey('figure-0-add-side')), findsOneWidget);
  });

  group('Add menu is operable from the keyboard alone (#1821)', () {
    const addKey = ValueKey('figure-add');

    // Focus the Add button by Tab from the top of the page, then open the
    // menu with Space — no pointer event anywhere.
    Future<void> openAddMenuByKeyboard(WidgetTester tester) async {
      var guard = 0;
      while (!(FocusManager.instance.primaryFocus?.debugLabel ?? '').contains(
            'figure-add',
          ) &&
          guard++ < 80) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        contains('figure-add'),
        reason: 'Tab should reach the Add button',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('figure-add-figure')), findsOneWidget);
    }

    testWidgets(
      'Enter on the first item reaches the free-text box from an empty dance',
      (tester) async {
        final drafts = <FigureDraft>[];
        await _pump(
          tester,
          drafts,
          freeTextEntry: true,
          wireAddMeanwhile: true,
        );
        await openAddMenuByKeyboard(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        final field = find.byKey(const ValueKey('figure-free-text-field'));
        expect(field, findsOneWidget);
        final editable = tester.state<EditableTextState>(
          find.descendant(of: field, matching: find.byType(EditableText)),
        );
        expect(editable.widget.focusNode.hasFocus, isTrue);
      },
    );

    testWidgets('Down + Enter adds a meanwhile container', (tester) async {
      final drafts = <FigureDraft>[];
      await _pump(tester, drafts, freeTextEntry: true, wireAddMeanwhile: true);
      await openAddMenuByKeyboard(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(drafts, hasLength(1));
      expect(drafts.single.isMeanwhileGroup, isTrue);
    });

    testWidgets('Escape closes the menu and returns focus to Add', (
      tester,
    ) async {
      await _pump(tester, <FigureDraft>[], wireAddMeanwhile: true);
      await openAddMenuByKeyboard(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('figure-add-figure')), findsNothing);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        contains('figure-add'),
      );
      expect(find.byKey(addKey), findsOneWidget);
    });
  });

  group('Row ⋮ menu is operable from the keyboard alone (#1831)', () {
    // Tab until the focused widget sits under the ⋮ button of row [index], then
    // open the menu with Space — no pointer event anywhere.
    Future<void> openRowMenuByKeyboard(WidgetTester tester, int index) async {
      final menuKey = ValueKey('figure-$index-menu');
      bool onMenuButton() {
        var found = false;
        FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
          if (e.widget.key == menuKey) found = true;
          return !found;
        });
        return found;
      }

      var guard = 0;
      while (!onMenuButton() && guard++ < 120) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(onMenuButton(), isTrue, reason: 'Tab should reach the ⋮ button');
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('figure-$index-cut')), findsOneWidget);
    }

    testWidgets('Enter activates the first enabled item (Move down on row 0)', (
      tester,
    ) async {
      final drafts = [
        FigureDraft(move: 'balance', params: {'beats': 4}),
        FigureDraft(move: 'swing', params: {'beats': 8}),
      ];
      await _pump(tester, drafts);
      await openRowMenuByKeyboard(tester, 0);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(drafts.map((d) => d.move), ['swing', 'balance']);
    });

    testWidgets(
      'Down skips disabled items and Enter activates the one reached (Duplicate)',
      (tester) async {
        final drafts = [
          FigureDraft(move: 'balance', params: {'beats': 4}),
          FigureDraft(move: 'swing', params: {'beats': 8}),
        ];
        await _pump(tester, drafts);
        await openRowMenuByKeyboard(tester, 1);

        // Row 1 opens on Move up; Move down is disabled on the last row, so Down
        // goes to Cut and Down again to Duplicate.
        for (var i = 0; i < 2; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pump();
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(drafts.map((d) => d.move), ['balance', 'swing', 'swing']);
      },
    );

    testWidgets('Escape closes the menu and returns focus to the ⋮ button', (
      tester,
    ) async {
      await _pump(tester, [FigureDraft(move: 'balance')]);
      await openRowMenuByKeyboard(tester, 0);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('figure-0-cut')), findsNothing);
      final focus = FocusManager.instance.primaryFocus!;
      var onButton = false;
      focus.context!.visitAncestorElements((e) {
        if (e.widget.key == const ValueKey('figure-0-menu')) onButton = true;
        return !onButton;
      });
      expect(onButton, isTrue);
    });
  });

  testWidgets('Add menu hides unavailable container actions', (tester) async {
    final drafts = <FigureDraft>[];
    await _pump(tester, drafts, wireAddModifier: true);

    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('figure-add-meanwhile')), findsNothing);
    expect(find.byKey(const ValueKey('figure-add-modifier')), findsOneWidget);
  });

  testWidgets('async meanwhile insertion opens the returned draft', (
    tester,
  ) async {
    final drafts = <FigureDraft>[];
    final pending = Completer<String?>();
    final meanwhile = FigureDraft(
      meanwhileSides: [FigureDraft(), FigureDraft()],
    );
    await _pump(
      tester,
      drafts,
      wireAddMeanwhile: true,
      meanwhileAdder: (_) => pending.future,
    );

    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-add-meanwhile')));
    await tester.pump();

    drafts.add(FigureDraft());
    await tester.pumpWidget(
      _Host(
        drafts: drafts,
        wireAddMeanwhile: true,
        meanwhileAdder: (_) => pending.future,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-move-input')), findsNothing);

    drafts.add(meanwhile);
    pending.complete(meanwhile.id);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('figure-0-move-input')), findsNothing);
    expect(find.byKey(const ValueKey('figure-1-add-side')), findsOneWidget);
  });

  testWidgets('can suppress phrase labels and beat summary', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'who': 'partners'}),
    ];
    await _pump(tester, drafts, showPhraseStructure: false);

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('figure-0-label'))).data,
      isEmpty,
    );
    expect(find.byKey(const ValueKey('figure-beats-total')), findsNothing);
  });

  testWidgets('hides insertion and duplicate actions when capped', (
    tester,
  ) async {
    final drafts = List<FigureDraft>.generate(
      6,
      (_) => FigureDraft(move: 'swing', params: {'who': 'partners'}),
    );
    await _pump(tester, drafts, allowAdding: false, allowDuplicating: false);

    expect(find.byKey(const ValueKey('figure-add')), findsNothing);
    await _openMenu(tester, 0);
    expect(find.byKey(const ValueKey('figure-0-duplicate')), findsNothing);
  });

  testWidgets('selecting a move seeds the taxonomy default params', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'sw', 'swing');

    // Default params surface as concrete editors.
    expect(find.byKey(const ValueKey('figure-0-who')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-0-beats')), findsOneWidget);
    expect(drafts.single.move, 'swing');
    expect(drafts.single.params['who'], 'partners');
    expect(drafts.single.params['beats'], 8);
  });

  testWidgets('changing the move resets beats to the new default', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);

    await _selectMove(tester, 0, 'sw', 'swing');
    expect(drafts.single.beats, 8);
    expect(drafts.single.beatsTouched, isFalse);

    // A genuine move change adopts the new move's canonical default.
    await _selectMove(tester, 0, 'ba', 'balance');
    expect(drafts.single.move, 'balance');
    expect(drafts.single.beats, 4);
    expect(drafts.single.beatsTouched, isFalse);
  });

  group('chain hand seeding (#976)', () {
    testWidgets('selecting the chain move seeds the role-implied hand, not '
        'unspecified', (tester) async {
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(tester, drafts);
      await _selectMove(tester, 0, 'chain', 'chain');

      // Guards against seeding only in the `who` change branch (a first
      // draft's design, #976 §6.1): a freshly created chain (default
      // who=role2s) must store the concrete role-implied hand, not
      // ParamVocab.unspecified, so it matches an imported bare "ladies
      // chain" byte-for-byte.
      expect(drafts.single.move, 'chain');
      expect(drafts.single.params['who'], 'role2s');
      expect(drafts.single.params['hand'], 'right');
    });

    testWidgets('changing chain.who rewrites the role-implied hand', (
      tester,
    ) async {
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(tester, drafts);
      await _selectMove(tester, 0, 'chain', 'chain');
      expect(drafts.single.params['who'], 'role2s');
      expect(drafts.single.params['hand'], 'right');

      // Guards the cross-param reaction in core's applyParamChange:
      // deleting it would leave the stale "right" surviving a flip to
      // who=role1s, and "right" is not role1s's implied side.
      await _selectDropdownOption(tester, 'figure-0-who', 'larks');
      expect(drafts.single.params['who'], 'role1s');
      expect(drafts.single.params['hand'], 'left');
    });

    testWidgets(
      'a saved per-move default overriding chain.who reseeds hand from the '
      'NEW who, not the pre-override one',
      (tester) async {
        final drafts = <FigureDraft>[FigureDraft()];
        await _pump(
          tester,
          drafts,
          moveParamDefaults: {
            'chain': {'who': 'role1s'},
          },
        );
        await _selectMove(tester, 0, 'chain', 'chain');

        // Guards the seed/overlay ORDER: the taxonomy default seeds
        // who=role2s (hand=right) before the saved default overrides who to
        // role1s. Seeding hand from the pre-override who would store
        // who=role1s with the WRONG hand="right" (role1s implies "left") —
        // a self-contradictory figure that could never come from an import.
        expect(drafts.single.params['who'], 'role1s');
        expect(drafts.single.params['hand'], 'left');
      },
    );

    testWidgets("a saved per-move default that itself sets chain.hand isn't "
        'clobbered by role-implied seeding', (tester) async {
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(
        tester,
        drafts,
        moveParamDefaults: {
          'chain': {'hand': 'left'},
        },
      );
      await _selectMove(tester, 0, 'chain', 'chain');

      // who stays at the taxonomy default (role2s, implying "right"), but
      // the user's saved default explicitly wants "left" — a deliberately
      // contradictory, hyphenated chain. Re-seeding after the overlay
      // would silently discard this saved override.
      expect(drafts.single.params['who'], 'role2s');
      expect(drafts.single.params['hand'], 'left');
    });
  });

  testWidgets('a manually-set beats value survives a non-move param change', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'sw', 'swing');
    expect(drafts.single.beats, 8);
    expect(drafts.single.beatsTouched, isFalse);

    // Editing the beats field directly takes ownership of the value.
    await tester.enterText(find.byKey(const ValueKey('figure-0-beats')), '16');
    await tester.pumpAndSettle();
    expect(drafts.single.beats, 16);
    expect(drafts.single.beatsTouched, isTrue);

    // Changing a non-beats param must not disturb the manual override.
    await _selectDropdownOption(tester, 'figure-0-prefix', 'meltdown');
    expect(drafts.single.params['prefix'], 'meltdown');
    expect(drafts.single.beats, 16);
  });

  testWidgets('toggling balance on a flag move removes then adds 4 beats', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'box the', 'box_the_gnat');
    // Entry is the balanced, 8-beat box (taxonomy v38).
    expect(drafts.single.params['balance'], true);
    expect(drafts.single.beats, 8);

    await tester.tap(find.byKey(const ValueKey('figure-0-balance')));
    await tester.pumpAndSettle();
    expect(drafts.single.params['balance'], false);
    expect(drafts.single.beats, 4);

    await tester.tap(find.byKey(const ValueKey('figure-0-balance')));
    await tester.pumpAndSettle();
    expect(drafts.single.params['balance'], true);
    expect(drafts.single.beats, 8);
  });

  testWidgets('balance toggle shifts a manually-set beats value by 4', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'box the', 'box_the_gnat');
    // Entry is balanced; untick it so the toggle under test turns balance on.
    await tester.tap(find.byKey(const ValueKey('figure-0-balance')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('figure-0-beats')), '6');
    await tester.pumpAndSettle();
    expect(drafts.single.beatsTouched, isTrue);

    await tester.tap(find.byKey(const ValueKey('figure-0-balance')));
    await tester.pumpAndSettle();
    expect(drafts.single.beats, 10);
    expect(drafts.single.beatsTouched, isTrue);
  });

  testWidgets('balance toggle keeps beats within 0..64', (tester) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'box the', 'box_the_gnat');
    // Entry is balanced; untick it so the first toggle below turns balance on.
    await tester.tap(find.byKey(const ValueKey('figure-0-balance')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('figure-0-beats')), '64');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('figure-0-balance')));
    await tester.pumpAndSettle();
    expect(drafts.single.beats, 64);

    await tester.enterText(find.byKey(const ValueKey('figure-0-beats')), '2');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-0-balance')));
    await tester.pumpAndSettle();
    expect(drafts.single.beats, 0);
  });

  testWidgets('a loaded figure preserves its beats through a non-beats edit', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft.fromFigure(
        Figure(move: 'swing', params: const {'who': 'partners', 'beats': 12}),
      ),
    ];
    // A loaded dance's authored beats are treated as user-owned.
    expect(drafts.single.beatsTouched, isTrue);

    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    await _selectDropdownOption(tester, 'figure-0-prefix', 'meltdown');
    expect(drafts.single.params['prefix'], 'meltdown');
    expect(drafts.single.beats, 12);
  });

  testWidgets('a loaded figure without beats adopts the canonical default', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft.fromFigure(
        Figure(move: 'swing', params: const {'who': 'partners'}),
      ),
    ];
    // No explicit beats were loaded, so the value is not treated as user-owned.
    expect(drafts.single.beatsTouched, isFalse);

    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    // A non-beats edit resyncs beats to the move's canonical value. Selecting
    // the "meltdown" prefix drives the swing to its ContraDB 16-beat duration
    // (prefixed swings are 16), rather than leaving beats stuck at 0.
    await _selectDropdownOption(tester, 'figure-0-prefix', 'meltdown');
    expect(drafts.single.beats, 16);
  });

  test('taxonomy beats defaults match canonical values', () {
    int beatsFor(String move) =>
        contraTaxonomy.effectiveParams(testFigure(move: move))['beats'] as int;
    expect(beatsFor('swing'), 8);
    expect(beatsFor('balance'), 4);
  });

  group('assumed-subject clearing (#460)', () {
    testWidgets('picking a move clears an inherited assumed-subject flag', (
      tester,
    ) async {
      // A row seeded with an assumed subject that then has a move explicitly
      // chosen becomes user-authored — the marker must not linger.
      final drafts = <FigureDraft>[FigureDraft()..assumedSubject = true];
      await _pump(tester, drafts);
      await _selectMove(tester, 0, 'sw', 'swing');
      expect(drafts.single.move, 'swing');
      expect(drafts.single.assumedSubject, isFalse);
    });

    testWidgets('editing the who param clears the assumed-subject flag', (
      tester,
    ) async {
      // Loading an imported figure keeps the marker; explicitly changing the
      // subject makes it a stated choice, so the marker is dropped.
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'swing',
            params: const {'who': 'partners', 'beats': 8},
            assumedSubject: true,
          ),
        ),
      ];
      expect(drafts.single.assumedSubject, isTrue);

      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      await _selectDropdownOption(tester, 'figure-0-who', 'neighbors');

      expect(drafts.single.params['who'], 'neighbors');
      expect(drafts.single.assumedSubject, isFalse);
    });

    testWidgets('a non-subject edit leaves the assumed-subject flag intact', (
      tester,
    ) async {
      // Editing an unrelated param must not launder the provenance marker —
      // only an explicit subject/move choice clears it.
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'swing',
            params: const {'who': 'partners', 'beats': 8},
            assumedSubject: true,
          ),
        ),
      ];

      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      await _selectDropdownOption(tester, 'figure-0-prefix', 'meltdown');

      expect(drafts.single.params['prefix'], 'meltdown');
      expect(drafts.single.assumedSubject, isTrue);
    });
  });

  group('swing end facing (#543)', () {
    testWidgets(
      'the endFacing dropdown surfaces under More options and round-trips',
      (tester) async {
        final drafts = <FigureDraft>[
          FigureDraft.fromFigure(
            Figure(
              move: 'swing',
              params: const {'who': 'partners', 'beats': 8},
            ),
          ),
        ];
        await _pump(tester, drafts);
        await _openFigure(tester, 0);

        // endFacing is swing's 4th param, so it sits behind the progressive
        // "More options" disclosure rather than inline.
        expect(find.byKey(const ValueKey('figure-0-endFacing')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('figure-0-endFacing')),
          findsOneWidget,
        );

        await _selectDropdownOption(tester, 'figure-0-endFacing', 'up');
        expect(drafts.single.params['endFacing'], 'up');
      },
    );
  });

  group('hey meetTarget (#576)', () {
    testWidgets('meetTarget is offered on every length and round-trips', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(move: 'hey', params: const {'length': 'half', 'beats': 8}),
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);

      // half (default): behind "More options", so the first three fields
      // inline are pass1, length and shoulder.
      expect(find.byKey(const ValueKey('figure-0-shoulder')), findsOneWidget);
      expect(find.byKey(const ValueKey('figure-0-meetTarget')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('figure-0-meetTarget')), findsOneWidget);
      expect(find.text('ends facing'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
      await tester.pumpAndSettle();

      // Switch to a partial length: inline, right after length, and shoulder
      // makes room for it.
      await _selectDropdownOption(tester, 'figure-0-length', 'less than half');
      expect(find.byKey(const ValueKey('figure-0-meetTarget')), findsOneWidget);
      expect(find.byKey(const ValueKey('figure-0-shoulder')), findsNothing);

      expect(find.text('until meeting'), findsOneWidget);

      // Pick a target pair and confirm it lands on the draft.
      await _selectDropdownOption(tester, 'figure-0-meetTarget', 'neighbors');
      expect(drafts.single.params['meetTarget'], 'neighbors');

      // A half hey keeps the value: whom it ends facing (taxonomy v42).
      await _selectDropdownOption(tester, 'figure-0-length', 'half');
      expect(find.byKey(const ValueKey('figure-0-meetTarget')), findsNothing);
      expect(drafts.single.params['meetTarget'], 'neighbors');
    });
  });

  group('a hall walk ending face (#2911, taxonomy v41)', () {
    testWidgets('whom it faces shows only beside face, and goes with it', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'up_the_hall',
            params: const {'who': 'everyone', 'ender': 'none', 'beats': 8},
          ),
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('figure-0-faceWhom')), findsNothing);

      await _selectDropdownOption(tester, 'figure-0-ender', 'face');
      expect(drafts.single.params['ender'], 'face');
      expect(find.byKey(const ValueKey('figure-0-faceWhom')), findsOneWidget);
      // Nothing is seeded: a line may face someone it does not name.
      expect(drafts.single.params.containsKey('faceWhom'), isFalse);

      await _selectDropdownOption(tester, 'figure-0-faceWhom', 'neighbors');
      expect(drafts.single.params['faceWhom'], 'neighbors');

      // Another ender hides the field and drops whom.
      await _selectDropdownOption(tester, 'figure-0-ender', 'circle');
      expect(find.byKey(const ValueKey('figure-0-faceWhom')), findsNothing);
      expect(drafts.single.params.containsKey('faceWhom'), isFalse);
    });
  });

  group('mirror figures (#2829, taxonomy v41)', () {
    testWidgets('the center shows only on a mirror, and goes with it', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'allemande',
            params: const {
              'who': 'neighbors',
              'hand': 'right',
              'travel': 1.5,
              'beats': 8,
            },
          ),
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
      await tester.pumpAndSettle();

      // A plain allemande has no pair splitting another.
      expect(find.byKey(const ValueKey('figure-0-center')), findsNothing);

      await _selectDropdownOption(tester, 'figure-0-hand', 'mirror');
      expect(drafts.single.params['hand'], 'mirror');
      expect(find.byKey(const ValueKey('figure-0-center')), findsOneWidget);
      // Nothing is seeded: a mirror need not name who splits whom.
      expect(drafts.single.params.containsKey('center'), isFalse);

      await _selectDropdownOption(tester, 'figure-0-center', 'ones');
      expect(drafts.single.params['center'], 'ones');

      // Leaving the mirror hides the field and drops the stored center.
      await _selectDropdownOption(tester, 'figure-0-hand', 'left');
      expect(find.byKey(const ValueKey('figure-0-center')), findsNothing);
      expect(drafts.single.params.containsKey('center'), isFalse);
    });

    testWidgets('a meanwhile side shows the center only on a mirror', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft(
          meanwhileSides: [
            FigureDraft(
              move: 'allemande',
              params: {'who': 'neighbors', 'hand': 'right', 'beats': 8},
            ),
            FigureDraft(move: 'swing', params: {'beats': 8, 'who': 'partners'}),
          ],
        )..params['beats'] = 8,
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);

      expect(
        find.byKey(const ValueKey('figure-0-side-0-center')),
        findsNothing,
      );
      await _selectDropdownOption(tester, 'figure-0-side-0-hand', 'mirror');
      expect(
        find.byKey(const ValueKey('figure-0-side-0-center')),
        findsOneWidget,
      );
      final side = drafts.single.meanwhileSides!.first;
      await _selectDropdownOption(tester, 'figure-0-side-0-center', 'ones');
      expect(side.params['center'], 'ones');

      // Leaving the mirror drops the stored center, as at the top level.
      await _selectDropdownOption(tester, 'figure-0-side-0-hand', 'left');
      expect(
        find.byKey(const ValueKey('figure-0-side-0-center')),
        findsNothing,
      );
      expect(side.params.containsKey('center'), isFalse);
    });
  });

  group('a custom forward and back formation (#2808, taxonomy v41)', () {
    testWidgets('its words show only while the formation is custom', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(Figure(move: 'long_lines')),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      const words = ValueKey('figure-0-formationText');

      // A listed formation: no words field.
      expect(find.byKey(words), findsNothing);

      // Picking custom moves a long lines to forward and back, and shows the
      // field, labelled, with nothing stored until words are typed.
      await _selectDropdownOption(tester, 'figure-0-formation', 'custom');
      expect(drafts.single.move, 'forward_and_back');
      expect(drafts.single.params['formation'], 'custom');
      expect(find.byKey(words), findsOneWidget);
      expect(find.text('formation or dancers'), findsOneWidget);
      expect(drafts.single.params.containsKey('formationText'), isFalse);

      await tester.enterText(find.byKey(words), 'lines of eight');
      await tester.pumpAndSettle();
      expect(drafts.single.params['formationText'], 'lines of eight');
      expect(
        drafts.single.toFigure()!.params['formationText'],
        'lines of eight',
      );

      // Blanking the words stores none.
      await tester.enterText(find.byKey(words), '  ');
      await tester.pumpAndSettle();
      expect(drafts.single.params.containsKey('formationText'), isFalse);

      // A listed formation again: the field goes and the words with it.
      await tester.enterText(find.byKey(words), 'ring of six');
      await tester.pumpAndSettle();
      await _selectDropdownOption(tester, 'figure-0-formation', 'in a ring');
      expect(find.byKey(words), findsNothing);
      expect(drafts.single.params['formation'], 'inARing');
      expect(drafts.single.params.containsKey('formationText'), isFalse);
    });
  });

  group('fraction amount (#2120, taxonomy v39)', () {
    testWidgets('the amount shows only for other, which seeds and keeps one', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'figure_8',
            params: const {'fraction': 'half', 'where': 'above', 'beats': 8},
          ),
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
      await tester.pumpAndSettle();

      // A named fraction: no amount field.
      expect(find.byKey(const ValueKey('figure-0-amount-value')), findsNothing);

      // Picking "other amount…" stores other WITH an amount, never without.
      await _selectDropdownOption(tester, 'figure-0-fraction', 'other amount…');
      expect(drafts.single.params['fraction'], 'other');
      expect(drafts.single.params['amount'], 1.5);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('figure-0-amount-value')))
            .data,
        '1.5×',
      );

      // Stepping the amount up. (Beats derived from the amount are pinned in
      // core's param_change_rules_test; this figure states its beats, which
      // the editor keeps as the caller's own.)
      await tester.tap(find.byKey(const ValueKey('figure-0-amount-inc')));
      await tester.pumpAndSettle();
      expect(drafts.single.params['amount'], 1.75);

      // Back to a named fraction: the field goes and the amount with it.
      await _selectDropdownOption(tester, 'figure-0-fraction', 'full');
      expect(find.byKey(const ValueKey('figure-0-amount-value')), findsNothing);
      expect(drafts.single.params.containsKey('amount'), isFalse);
    });

    testWidgets('a poussette shows the amount beside its inline fraction', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'poussette',
            params: const {'fraction': 'half', 'beats': 6},
          ),
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      // Without expanding "More options": the fraction is inline here, and
      // the amount it reveals must be too.
      await _selectDropdownOption(tester, 'figure-0-fraction', 'other amount…');
      expect(
        find.byKey(const ValueKey('figure-0-amount-value')),
        findsOneWidget,
      );
    });

    testWidgets('a legacy poussette asks for its amount without expanding', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'poussette',
            params: const {'fraction': 'other', 'beats': 6},
          ),
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('figure-0-amount-value')))
            .data,
        'choose a value',
      );
    });

    testWidgets('the stepper never steps down into a named fraction', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'poussette',
            params: const {'fraction': 'other', 'amount': 1.25, 'beats': 6},
          ),
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
      await tester.pumpAndSettle();
      final dec = tester.widget<IconButton>(
        find.byKey(const ValueKey('figure-0-amount-dec')),
      );
      expect(dec.onPressed, isNull);
    });

    testWidgets('a legacy other with no amount asks for one, filling nothing', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'figure_8',
            params: const {'fraction': 'other', 'where': 'above', 'beats': 8},
          ),
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
      await tester.pumpAndSettle();

      final label = tester.widget<Text>(
        find.byKey(const ValueKey('figure-0-amount-value')),
      );
      expect(label.data, 'choose a value');
      // Opening the editor stores nothing on the caller's behalf.
      expect(drafts.single.params.containsKey('amount'), isFalse);
      expect(drafts.single.params['fraction'], 'other');

      // The first step adopts the seed amount, not the 1¼ floor.
      await tester.tap(find.byKey(const ValueKey('figure-0-amount-inc')));
      await tester.pumpAndSettle();
      expect(drafts.single.params['amount'], 1.5);
    });
  });

  group('a balance shows one of formation and hand (#2809, taxonomy v41)', () {
    Finder field(String key) => find.byKey(ValueKey('figure-0-$key'));

    testWidgets('formation for everyone, hand otherwise; hidden is cleared', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'balance',
            params: const {'who': 'neighbors', 'hand': 'right', 'beats': 4},
          ),
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      expect(field('hand'), findsOneWidget);
      expect(field('formation'), findsNothing);
      expect(field('formationText'), findsNothing);

      await _selectDropdownOption(tester, 'figure-0-who', 'everyone');
      expect(field('hand'), findsNothing);
      expect(field('formation'), findsOneWidget);
      expect(drafts.single.params.containsKey('hand'), isFalse);

      // A star keeps its hand (the maintainer, 2026-12-09).
      await _selectDropdownOption(tester, 'figure-0-formation', 'star');
      expect(field('hand'), findsOneWidget);

      // A custom shape asks for its words, and stores them.
      await _selectDropdownOption(tester, 'figure-0-formation', 'custom');
      expect(field('hand'), findsNothing);
      expect(field('formationText'), findsOneWidget);
      // Its own label: forward and back's "formation or dancers" (#2808)
      // names dancers, which a balance's shape does not.
      expect(find.text('formation text'), findsOneWidget);
      expect(find.text('formation or dancers'), findsNothing);
      await tester.enterText(field('formationText'), 'wave of two');
      await tester.pumpAndSettle();
      expect(drafts.single.params['formation'], 'custom');
      expect(drafts.single.params['formationText'], 'wave of two');

      // Leaving everyone clears the shape and its words.
      await _selectDropdownOption(tester, 'figure-0-who', 'partners');
      expect(field('formation'), findsNothing);
      expect(field('hand'), findsOneWidget);
      expect(drafts.single.params.containsKey('formationText'), isFalse);
      expect(drafts.single.move, 'balance');
    });

    // Mutation caught: hiding by the rule alone, which leaves a hand a build
    // before v41 stored on an everyone balance with no field to show it.
    testWidgets('a stated hand on everyone is shown, so it can be cleared', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'balance',
            params: const {'who': 'everyone', 'hand': 'right', 'beats': 4},
          ),
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      expect(field('hand'), findsOneWidget);
      expect(field('formation'), findsOneWidget);
    });

    testWidgets('a balance the ring put in a diamond is a balance', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(move: 'balance_the_ring', params: const {'beats': 4}),
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      expect(field('formation'), findsOneWidget);
      expect(field('hand'), findsNothing);

      await _selectDropdownOption(tester, 'figure-0-formation', 'diamond');
      expect(drafts.single.move, 'balance');
      expect(drafts.single.params['who'], 'everyone');
      expect(drafts.single.params['formation'], 'diamond');
    });

    testWidgets('a meanwhile side clears what it hides too', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(
          meanwhileSides: [
            FigureDraft(
              move: 'balance',
              params: {'who': 'neighbors', 'hand': 'left', 'beats': 4},
            ),
            FigureDraft(move: 'swing', params: {'beats': 8, 'who': 'partners'}),
          ],
        )..params['beats'] = 8,
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      expect(field('side-0-formation'), findsNothing);

      await _selectDropdownOption(tester, 'figure-0-side-0-who', 'everyone');
      final side = drafts.single.meanwhileSides!.first;
      expect(side.params.containsKey('hand'), isFalse);
      expect(field('side-0-hand'), findsNothing);
      expect(field('side-0-formation'), findsOneWidget);
    });
  });

  group('fraction amount beside the top level (#2120)', () {
    testWidgets('a meanwhile side never stores other without an amount', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft(
          meanwhileSides: [
            FigureDraft(
              move: 'figure_8',
              params: {'fraction': 'half', 'where': 'above', 'beats': 8},
            ),
            FigureDraft(move: 'swing', params: {'beats': 8, 'who': 'partners'}),
          ],
        )..params['beats'] = 8,
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);

      await _selectDropdownOption(
        tester,
        'figure-0-side-0-fraction',
        'other amount…',
      );
      final side = drafts.single.meanwhileSides!.first;
      expect(side.params['fraction'], 'other');
      expect(side.params['amount'], 1.5);

      await _selectDropdownOption(tester, 'figure-0-side-0-fraction', 'full');
      expect(side.params['fraction'], 'full');
      expect(side.params.containsKey('amount'), isFalse);
    });

    testWidgets(
      'a meanwhile side keeps a contra corners full by no key (v41)',
      (tester) async {
        // A full contra corners stores no `fraction` (#2847), on a side as at
        // the top level, so a v40 peer meets no key it rejects.
        final drafts = <FigureDraft>[
          FigureDraft(
            meanwhileSides: [
              FigureDraft(
                move: 'contra_corners',
                params: {'who': 'ones', 'beats': 16},
              ),
              FigureDraft(
                move: 'swing',
                params: {'beats': 8, 'who': 'partners'},
              ),
            ],
          )..params['beats'] = 16,
        ];
        await _pump(tester, drafts);
        await _openFigure(tester, 0);
        final side = drafts.single.meanwhileSides!.first;

        await _selectDropdownOption(tester, 'figure-0-side-0-fraction', 'half');
        expect(side.params['fraction'], 'half');

        await _selectDropdownOption(tester, 'figure-0-side-0-fraction', 'full');
        expect(side.params.containsKey('fraction'), isFalse);
      },
    );

    testWidgets('a saved other default is not applied to a new figure', (
      tester,
    ) async {
      final drafts = [FigureDraft()];
      await _pump(
        tester,
        drafts,
        moveParamDefaults: {
          'figure_8': {'fraction': 'other', 'who': 'twos'},
        },
      );
      await _selectMove(tester, 0, 'figure 8', 'figure_8');
      expect(drafts.single.params['who'], 'twos');
      expect(drafts.single.params['fraction'], isNot('other'));
      expect(drafts.single.params.containsKey('amount'), isFalse);
    });
  });

  group('promenade direction/destination visibility & reset (#989, v30)', () {
    testWidgets('direction resets outside the across/along plane', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'promenade',
            params: const {
              'where': 'along',
              'direction': 'clockwise',
              'destination': 'nextNeighbors',
              'beats': 8,
            },
          ),
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);
      await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
      await tester.pumpAndSettle();

      // where=='along': direction is visible (a rotation is meaningful
      // travelling along the set) and destination is visible
      // (where != 'across').
      expect(find.byKey(const ValueKey('figure-0-direction')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('figure-0-destination')),
        findsOneWidget,
      );

      // Switching where to 'in' (rotationless): direction disappears AND is
      // reset to the sentinel — not merely removed, since `direction`'s
      // spec default is the concrete 'counterclockwise' and removal would
      // fall back to it. destination stays visible: the render gate is
      // `where != 'across'`
      // (Q3), and 'in' satisfies that just as much as 'along' did — only
      // `across` (the default) hides it.
      await _selectDropdownOption(tester, 'figure-0-where', 'in');
      expect(find.byKey(const ValueKey('figure-0-direction')), findsNothing);
      expect(
        find.byKey(const ValueKey('figure-0-destination')),
        findsOneWidget,
      );
      expect(drafts.single.params['direction'], ParamVocab.unspecified);
      expect(drafts.single.params['destination'], 'nextNeighbors');

      // Switching to 'across' (the default): destination disappears (its
      // render gate no longer holds) but its stored value survives
      // untouched — Q3's "keeps the param, loses the clause" ruling, not a
      // migration. direction reappears (rotation is meaningful again at
      // across) and stays at the sentinel it was reset to, never
      // fabricated back to the concrete default.
      await _selectDropdownOption(tester, 'figure-0-where', 'across');
      expect(find.byKey(const ValueKey('figure-0-direction')), findsOneWidget);
      expect(find.byKey(const ValueKey('figure-0-destination')), findsNothing);
      expect(drafts.single.params['direction'], ParamVocab.unspecified);
      expect(drafts.single.params['destination'], 'nextNeighbors');
    });
  });

  group('ECD double figure eight crosses and casts (#2863)', () {
    testWidgets('offered only while double, and cleared with it', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'ecd_figure_eight',
            params: const {
              'double': true,
              'crosses': 'ones',
              'casts': 'twos',
              'beats': 8,
            },
          ),
        ),
      ];
      await _pump(
        tester,
        drafts,
        taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
      );
      await _openFigure(tester, 0);
      await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('figure-0-crosses')), findsOneWidget);
      expect(find.byKey(const ValueKey('figure-0-casts')), findsOneWidget);

      await tester.ensureVisible(find.byKey(const ValueKey('figure-0-double')));
      await tester.tap(find.byKey(const ValueKey('figure-0-double')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('figure-0-crosses')), findsNothing);
      expect(find.byKey(const ValueKey('figure-0-casts')), findsNothing);
      expect(drafts.single.params['double'], isFalse);
      expect(drafts.single.params.containsKey('crosses'), isFalse);
      expect(drafts.single.params.containsKey('casts'), isFalse);

      // Turned back on, the fields return empty: nothing was kept hidden.
      await tester.tap(find.byKey(const ValueKey('figure-0-double')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('figure-0-crosses')), findsOneWidget);
      expect(drafts.single.params.containsKey('crosses'), isFalse);
    });

    testWidgets('a meanwhile side follows the same rule', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(
          meanwhileSides: [
            FigureDraft(
              move: 'ecd_figure_eight',
              params: {
                'double': true,
                'crosses': 'ones',
                'casts': 'twos',
                'beats': 8,
              },
            ),
            FigureDraft(
              move: 'ecd_set',
              params: {
                'who': ['threes'],
                'beats': 8,
              },
            ),
          ],
        )..params['beats'] = 8,
      ];
      await _pump(
        tester,
        drafts,
        taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
      );
      await _openFigure(tester, 0);
      expect(
        find.byKey(const ValueKey('figure-0-side-0-crosses')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('figure-0-side-0-double')),
      );
      await tester.tap(find.byKey(const ValueKey('figure-0-side-0-double')));
      await tester.pumpAndSettle();
      final side = drafts.single.meanwhileSides!.first;
      expect(side.params['double'], isFalse);
      expect(side.params.containsKey('crosses'), isFalse);
      expect(side.params.containsKey('casts'), isFalse);
      expect(
        find.byKey(const ValueKey('figure-0-side-0-crosses')),
        findsNothing,
      );
    });
  });

  group('an ECD set\'s both-sides switch (#2850)', () {
    /// Opens figure [index]'s further fields when they are folded away.
    Future<void> showAll(WidgetTester tester, String prefix) async {
      final more = find.byKey(ValueKey('$prefix-more-options'));
      if (more.evaluate().isNotEmpty) {
        await tester.tap(more);
        await tester.pumpAndSettle();
      }
    }

    /// The label shown beside the switch whose key is [key].
    String labelOf(WidgetTester tester, String key) {
      final row = find.ancestor(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(Row),
      );
      return tester
          .widgetList<Text>(
            find.descendant(of: row.first, matching: find.byType(Text)),
          )
          .map((t) => t.data)
          .join();
    }

    testWidgets('names the side after the one the set starts on, and follows '
        'a change of side', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(
            move: 'ecd_set',
            params: const {
              'who': ['partners'],
              'direction': 'left',
              'beats': 4,
            },
          ),
        ),
      ];
      await _pump(
        tester,
        drafts,
        taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
      );
      await _openFigure(tester, 0);
      await showAll(tester, 'figure-0');
      expect(labelOf(tester, 'figure-0-bothSides'), 'and right');

      await _selectDropdownOption(tester, 'figure-0-direction', 'right');
      expect(drafts.single.params['direction'], 'right');
      expect(labelOf(tester, 'figure-0-bothSides'), 'and left');
    });

    testWidgets('a sequence step names it too', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure.sequence(
            figures: [
              Figure(
                move: 'ecd_set',
                params: const {
                  'who': ['partners'],
                  'direction': 'right',
                  'beats': 4,
                },
              ),
              Figure(move: 'ecd_turn_single', params: const {'beats': 4}),
            ],
            beats: 8,
          ),
        ),
      ];
      await _pump(
        tester,
        drafts,
        taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
      );
      await _openFigure(tester, 0);
      final key = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.endsWith('-bothSides'),
      );
      expect(key, findsOneWidget);
      final id = (tester.widget(key).key! as ValueKey<String>).value;
      expect(labelOf(tester, id), 'and left');
    });
  });

  group('per-move insert defaults (DD.3)', () {
    testWidgets('overlay overrides the taxonomy default on select', (
      tester,
    ) async {
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(
        tester,
        drafts,
        moveParamDefaults: {
          'circle': {'direction': 'right'},
        },
      );
      await _selectMove(tester, 0, 'circle', 'circle');

      expect(drafts.single.move, 'circle');
      // Overridden param takes the configured value...
      expect(drafts.single.params['direction'], 'right');
      // ...while non-overridden params keep their taxonomy defaults.
      expect(drafts.single.params['places'], 3);
      expect(drafts.single.params['beats'], 8);
    });

    testWidgets('no override for the move uses pure taxonomy defaults', (
      tester,
    ) async {
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(
        tester,
        drafts,
        moveParamDefaults: {
          'star': {'places': 2},
        },
      );
      await _selectMove(tester, 0, 'circle', 'circle');

      expect(drafts.single.params['direction'], 'left');
      expect(drafts.single.params['places'], 3);
    });

    testWidgets('stale v34 override key not in the move schema is ignored', (
      tester,
    ) async {
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(
        tester,
        drafts,
        moveParamDefaults: {
          'circle': {'turn': 'right', 'not_a_param': 'x'},
        },
      );
      await _selectMove(tester, 0, 'circle', 'circle');

      expect(drafts.single.params['direction'], 'left');
      expect(drafts.single.params.containsKey('not_a_param'), isFalse);
    });

    testWidgets('a saved value kept only while stated is not seeded', (
      tester,
    ) async {
      // Saved by a build whose Settings still recorded them: an unstated
      // Rory O'More `twoPlaces` (v40) and a figure 8 that is not double. An
      // older peer rejects either key, so neither reaches the figure.
      final drafts = <FigureDraft>[FigureDraft(), FigureDraft()];
      await _pump(
        tester,
        drafts,
        moveParamDefaults: {
          'rory_o_more': {'twoPlaces': 'unspecified', 'slide': 'left'},
          'figure_8': {'double': false},
        },
      );
      await _selectMove(tester, 0, 'rory', 'rory_o_more');
      await _selectMove(tester, 1, 'figure 8', 'figure_8');

      expect(drafts[0].params['slide'], 'left');
      expect(drafts[0].params.containsKey('twoPlaces'), isFalse);
      expect(drafts[1].params.containsKey('double'), isFalse);
    });

    testWidgets('null moveParamDefaults leaves behavior unchanged', (
      tester,
    ) async {
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(tester, drafts);
      await _selectMove(tester, 0, 'circle', 'circle');

      expect(drafts.single.params['direction'], 'left');
      expect(drafts.single.params['places'], 3);
    });

    testWidgets(
      'a balanceable move is seeded balanced, with the balanced beats',
      (tester) async {
        final drafts = <FigureDraft>[FigureDraft()];
        await _pump(tester, drafts);
        await _selectMove(tester, 0, 'gnat', 'box_the_gnat');

        // Entry offers the balanced, 8-beat box; the taxonomy default (what a
        // figure that omits the param means) is unbalanced and 4 beats.
        expect(drafts.single.params['balance'], isTrue);
        expect(drafts.single.params['beats'], 8);
        expect(drafts.single.params['who'], 'neighbors');
      },
    );

    testWidgets('long waves are seeded balanced at 4 beats', (tester) async {
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(tester, drafts);
      await _selectMove(tester, 0, 'long waves', 'form_long_waves');

      expect(drafts.single.params['balance'], isTrue);
      expect(drafts.single.params['beats'], 4);
    });

    testWidgets('a saved per-move default still wins over the entry default', (
      tester,
    ) async {
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(
        tester,
        drafts,
        moveParamDefaults: {
          'box_the_gnat': {'balance': false, 'beats': 4},
        },
      );
      await _selectMove(tester, 0, 'gnat', 'box_the_gnat');

      expect(drafts.single.params['balance'], isFalse);
      expect(drafts.single.params['beats'], 4);
    });
  });

  testWidgets('selecting an alias keeps the alias identity and pins', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'see', 'see_saw');

    expect(drafts.single.move, 'see_saw');
    // Alias pins the do-si-do shoulder to left.
    expect(drafts.single.params['shoulder'], 'left');
  });

  testWidgets('changing shoulder reroutes dosido and updates the preview', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(
        move: 'do_si_do',
        params: {
          'who': 'neighbors',
          'shoulder': 'right',
          'travel': 1.0,
          'beats': 8,
        },
      ),
    ];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    await _selectDropdownOption(tester, 'figure-0-shoulder', 'left');

    expect(drafts.single.move, 'see_saw');
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('figure-0-move-input')))
          .controller
          ?.text,
      'seesaw',
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('figure-0-summary')),
        matching: find.textContaining('seesaw'),
      ),
      findsOneWidget,
    );

    await _selectDropdownOption(tester, 'figure-0-shoulder', 'right');

    expect(drafts.single.move, 'do_si_do');
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('figure-0-move-input')))
          .controller
          ?.text,
      'dosido',
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('figure-0-summary')),
        matching: find.textContaining('dosido'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('changing hand reroutes box the gnat and updates the preview', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(
        move: 'box_the_gnat',
        params: {
          'who': 'partners',
          'hand': 'right',
          'balance': false,
          'beats': 4,
        },
      ),
    ];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    await _selectDropdownOption(tester, 'figure-0-hand', 'left');

    expect(drafts.single.move, 'swat_the_flea');
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('figure-0-move-input')))
          .controller
          ?.text,
      'swat the flea',
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('figure-0-summary')),
        matching: find.textContaining('swat the flea'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('meanwhile side parameter edits reroute its alias live', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(
        meanwhileSides: [
          FigureDraft(
            move: 'do_si_do',
            params: {
              'who': 'neighbors',
              'shoulder': 'right',
              'travel': 1.0,
              'beats': 8,
            },
          ),
          FigureDraft(move: 'swing', params: {'beats': 8, 'who': 'partners'}),
        ],
      )..params['beats'] = 8,
    ];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    await _selectDropdownOption(tester, 'figure-0-side-0-shoulder', 'left');

    expect(drafts.single.meanwhileSides!.first.move, 'see_saw');
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('figure-0-side-0-move-input')),
          )
          .controller
          ?.text,
      'seesaw',
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('figure-0-summary')),
        matching: find.textContaining('seesaw'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('unmatched text creates a custom figure', (tester) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    await tester.enterText(
      find.byKey(const ValueKey('figure-0-move-input')),
      'scoop them up',
    );
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(drafts.single.move, customMove);
    expect(drafts.single.params['text'], 'scoop them up');
    expect(find.byKey(const ValueKey('figure-0-text')), findsOneWidget);
  });

  // A custom figure never renders a wording override (renderer.dart:
  // `figure.isCustom ? null : _renderWordingOverride`) and the editor hides the
  // field for it, so an override left behind by a move change is invisible,
  // persisted data. Every path that changes a draft's move must clear it (#1394).
  testWidgets('top-level custom creation clears the wording override', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'who': 'partners'})
        ..wordingOverride = 'old wording',
    ];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    await tester.enterText(
      find.byKey(const ValueKey('figure-0-move-input')),
      'scoop them up',
    );
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(drafts.single.move, customMove);
    expect(drafts.single.wordingOverride, isNull);
  });

  for (final group in const ['meanwhile', 'modifier']) {
    testWidgets('$group child custom creation clears the wording override', (
      tester,
    ) async {
      List<FigureDraft> children() => [
        FigureDraft(move: 'swing', params: {'who': 'partners', 'beats': 8})
          ..wordingOverride = 'old wording',
        FigureDraft(move: 'roll_away', params: {'beats': 8}),
      ];
      final drafts = <FigureDraft>[
        group == 'meanwhile'
            ? FigureDraft(meanwhileSides: children())
            : FigureDraft(modifierFigures: children()),
      ]..single.params['beats'] = 8;
      FigureDraft side() =>
          (drafts.single.meanwhileSides ?? drafts.single.modifierFigures!)[0];
      await _pump(tester, drafts, showWordingOverride: true);
      await _openFigure(tester, 0);

      await tester.enterText(
        find.byKey(const ValueKey('figure-0-side-0-move-input')),
        'scoop them up',
      );
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(side().move, customMove);
      expect(side().params['text'], 'scoop them up');
      expect(side().wordingOverride, isNull);
    });
  }

  testWidgets('whitespace-only submission does not create a custom figure', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    await tester.enterText(
      find.byKey(const ValueKey('figure-0-move-input')),
      '   ',
    );
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(drafts.single.move, isNull);
  });

  testWidgets('custom figure text is trimmed', (tester) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    await tester.enterText(
      find.byKey(const ValueKey('figure-0-move-input')),
      '  scoop them up  ',
    );
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(drafts.single.move, customMove);
    expect(drafts.single.params['text'], 'scoop them up');
  });

  testWidgets('running beat total warns on underflow', (tester) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'sw', 'swing');

    // One swing = 8 beats against the standard 64.
    expect(find.byKey(const ValueKey('figure-beats-total')), findsOneWidget);
    expect(find.text('Total: 8 / 64 beats'), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-beats-warning')), findsOneWidget);
    expect(find.text('Under by 56 beats'), findsOneWidget);
  });

  testWidgets('a heading takes no time in the total or the phrases', (
    tester,
  ) async {
    // Given a count by a build that takes it for a step.
    FigureDraft heading(String text) => FigureDraft(
      move: customMove,
      params: {'text': text, 'beats': 8, lineKindParam: 'heading'},
    );
    FigureDraft swing() => FigureDraft(move: 'swing', params: {'beats': 16});
    final drafts = [heading('Part 1'), swing(), heading('Part 2'), swing()];
    await _pump(tester, drafts);

    expect(
      find.text(
        '32 beats, 32 beats less than once through the phrase structure',
      ),
      findsOneWidget,
    );
    // The second swing starts A2, not eight or sixteen beats further on.
    expect(find.text('A1'), findsOneWidget);
    expect(find.text('A2'), findsOneWidget);
    expect(find.text('B1'), findsNothing);
    // And it is the swing that starts it, not the heading above the swing.
    expect(
      tester.getTopLeft(find.text('A2')).dy,
      greaterThan(tester.getTopLeft(find.text('Part 2')).dy),
    );
  });

  testWidgets('rewording a heading gives it no count', (tester) async {
    final drafts = [
      FigureDraft(
        move: customMove,
        params: {'text': 'Part 1', lineKindParam: 'heading'},
      ),
      FigureDraft(move: customMove, params: {'text': 'Rest'}),
    ];
    await _pump(tester, drafts);
    for (final i in [0, 1]) {
      await _openFigure(tester, i);
      await tester.enterText(find.byKey(ValueKey('figure-$i-text')), 'Part 2');
      await tester.pumpAndSettle();
      expect(drafts[i].params['text'], 'Part 2');
    }
    expect(drafts.first.params, isNot(contains('beats')));
    // The control: a free-text step has one.
    expect(drafts.last.params, contains('beats'));
  });

  testWidgets('with a heading the total is information, not a warning', (
    tester,
  ) async {
    FigureDraft swing(int beats) =>
        FigureDraft(move: 'swing', params: {'beats': beats});
    FigureDraft line(String kind, String text) => FigureDraft(
      move: customMove,
      params: {'text': text, 'beats': 0, lineKindParam: kind},
    );
    final warning = find.byKey(const ValueKey('figure-beats-warning'));

    await _pump(tester, [line('heading', 'Part 1'), swing(64), swing(64)]);
    expect(
      find.text('128 beats, twice through the phrase structure'),
      findsOneWidget,
    );
    expect(warning, findsNothing);
    expect(find.byIcon(Icons.warning_amber_outlined), findsNothing);

    // A comment divides nothing, and a heading with no words isn't saved, so
    // either leaves the warning.
    for (final other in [line('comment', 'Slowly'), line('heading', '')]) {
      await _pump(tester, [other, swing(64), swing(64)]);
      expect(find.text('Total: 128 / 64 beats'), findsOneWidget);
      expect(find.text('Over by 64 beats'), findsOneWidget);
      expect(warning, findsOneWidget);
    }
  });

  testWidgets('a list of headings alone shows no total', (tester) async {
    await _pump(tester, [
      FigureDraft(
        move: customMove,
        params: {'text': 'Part 1', 'beats': 0, lineKindParam: 'heading'},
      ),
    ]);
    expect(find.text('Part 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-beats-total')), findsNothing);
  });

  testWidgets('opening a heading stored without a count gives it none', (
    tester,
  ) async {
    FigureDraft text(String? kind) => FigureDraft(
      move: customMove,
      params: {'text': 'Part 1', lineKindParam: ?kind},
    );
    final drafts = [text('heading'), text(null)];
    await _pump(tester, drafts);
    expect(drafts.first.params, isNot(contains('beats')));
    // The control: a free-text step stored without one gets the default.
    expect(drafts.last.params, contains('beats'));
  });

  testWidgets('editing beats updates the running total', (tester) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'sw', 'swing');

    await tester.enterText(find.byKey(const ValueKey('figure-0-beats')), '16');
    await tester.pumpAndSettle();
    expect(find.text('Total: 16 / 64 beats'), findsOneWidget);
    expect(drafts.single.beats, 16);
  });

  testWidgets('derived section labels advance with beats', (tester) async {
    // Two 16-beat figures land in A1 then A2 under the standard structure.
    final drafts = <FigureDraft>[FigureDraft(), FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'sw', 'swing');
    await tester.enterText(find.byKey(const ValueKey('figure-0-beats')), '16');
    await tester.pumpAndSettle();
    await _selectMove(tester, 1, 'sw', 'swing');
    await tester.enterText(find.byKey(const ValueKey('figure-1-beats')), '16');
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('figure-0-label'))).data,
      'A1',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('figure-1-label'))).data,
      'A2',
    );
  });

  testWidgets('a group that will not be saved is left out of the Total', (
    tester,
  ) async {
    // One side filled: the group builds no figure, so Save drops it, and its
    // beats must not appear in the Total either (AUTH-2).
    final halfFilled = FigureDraft(
      meanwhileSides: [
        FigureDraft(move: 'swing'),
        FigureDraft(),
      ],
    )..params['beats'] = 8;
    final drafts = <FigureDraft>[
      halfFilled,
      FigureDraft(move: 'swing', params: {'beats': 16}),
    ];

    await _pump(tester, drafts);

    expect(find.text('Total: 16 / 64 beats'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('figure-1-label'))).data,
      'A1',
    );
  });

  testWidgets(
    'modifier drafts count toward phrase beats before materialization',
    (tester) async {
      final modifier = FigureDraft(
        modifierFigures: [
          FigureDraft(move: 'swing'),
          FigureDraft(move: 'roll'),
        ],
      )..params['beats'] = 16;
      final drafts = <FigureDraft>[
        modifier,
        FigureDraft(move: 'swing', params: {'beats': 16}),
      ];

      await _pump(tester, drafts);

      expect(find.text('Total: 32 / 64 beats'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('figure-0-label'))).data,
        'A1',
      );
    },
  );

  testWidgets('nested container children have parent reorder controls', (
    tester,
  ) async {
    FigureDraft nested(String move) => FigureDraft(
      meanwhileSides: [
        FigureDraft(move: move),
        FigureDraft(move: 'roll_away'),
      ],
    )..params['beats'] = 8;

    final core = nested('swing');
    final modifier = FigureDraft(modifierFigures: [core, nested('orbit')])
      ..params['beats'] = 16;
    final drafts = <FigureDraft>[modifier];

    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    final moveDown = find.byKey(const ValueKey('figure-0-nested-0-move-down'));
    expect(moveDown, findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.byKey(const ValueKey('figure-0-nested-0-remove')),
          )
          .tooltip,
      'Remove core figure',
    );

    await tester.tap(moveDown);
    await tester.pumpAndSettle();

    expect(modifier.modifierFigures!.first, isNot(same(core)));
    expect(modifier.modifierFigures!.first.meanwhileSides!.first.move, 'orbit');
  });

  testWidgets('nested collapse keeps the surviving child schema version', (
    tester,
  ) async {
    final surviving = FigureDraft(
      move: 'swing',
      schemaVersion: 99,
      params: {'beats': 8},
    );
    final nested = FigureDraft(
      meanwhileSides: [
        surviving,
        FigureDraft(move: 'roll_away', params: {'beats': 8}),
      ],
    )..params['beats'] = 8;
    final modifier = FigureDraft(
      modifierFigures: [
        nested,
        FigureDraft(move: 'orbit', params: {'beats': 8}),
      ],
    )..params['beats'] = 16;

    await _pump(tester, [modifier]);
    await _openFigure(tester, 0);
    await tester.tap(find.byKey(const ValueKey('figure-0-nested-0-0-summary')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('figure-0-nested-0-0-side-1-remove')),
    );
    await tester.pumpAndSettle();

    expect(modifier.modifierFigures, hasLength(2));
    expect(modifier.modifierFigures!.first, same(surviving));
    expect(modifier.modifierFigures!.first.schemaVersion, 99);
    expect(modifier.modifierFigures!.first.isContainerDraft, isFalse);
  });

  testWidgets('nested collapse rejects an illegal alternating-kind promotion', (
    tester,
  ) async {
    final nestedMeanwhile = FigureDraft(
      meanwhileSides: [
        FigureDraft(),
        FigureDraft(move: 'swing'),
      ],
    )..params['beats'] = 8;
    final nestedModifier = FigureDraft(
      modifierFigures: [
        FigureDraft(move: 'orbit'),
        nestedMeanwhile,
      ],
    )..params['beats'] = 16;
    final outerMeanwhile = FigureDraft(
      meanwhileSides: [
        nestedModifier,
        FigureDraft(move: 'swing'),
      ],
    )..params['beats'] = 24;

    await _pump(tester, [outerMeanwhile]);
    await _openFigure(tester, 0);
    await tester.tap(find.byKey(const ValueKey('figure-0-nested-0-0-summary')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('figure-0-nested-0-0-side-0-remove')),
    );
    await tester.pumpAndSettle();

    expect(outerMeanwhile.meanwhileSides!.first, same(nestedModifier));
    expect(nestedModifier.isModifierGroup, isTrue);
    expect(nestedModifier.modifierFigures, hasLength(2));
    expect(() => outerMeanwhile.toFigure(), returnsNormally);
  });

  testWidgets('nested container menu can ungroup within the parent cap', (
    tester,
  ) async {
    final nested = FigureDraft(
      meanwhileSides: [
        FigureDraft(move: 'swing'),
        FigureDraft(move: 'roll_away'),
      ],
    )..params['beats'] = 8;
    final modifier = FigureDraft(
      modifierFigures: [
        nested,
        FigureDraft(move: 'orbit'),
      ],
    )..params['beats'] = 16;
    final drafts = <FigureDraft>[modifier];

    await _pump(tester, drafts);
    await _openFigure(tester, 0);
    await tester.tap(find.byKey(const ValueKey('figure-0-nested-0-0-summary')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-0-nested-0-0-menu')));
    await tester.pumpAndSettle();

    final ungroup = find.byKey(
      const ValueKey('figure-0-nested-0-0-ungroup-container'),
    );
    expect(ungroup, findsOneWidget);
    await tester.tap(ungroup);
    await tester.pumpAndSettle();

    expect(modifier.modifierFigures, hasLength(3));
    expect(modifier.modifierFigures![0].move, 'swing');
    expect(modifier.modifierFigures![1].move, 'roll_away');
    expect(modifier.modifierFigures![2].move, 'orbit');
  });

  testWidgets('nested container ungroup is hidden when it would exceed cap', (
    tester,
  ) async {
    final nested = FigureDraft(
      meanwhileSides: [
        FigureDraft(move: 'swing'),
        FigureDraft(move: 'roll_away'),
      ],
    )..params['beats'] = 8;
    final modifier = FigureDraft(
      modifierFigures: [
        nested,
        for (var i = 0; i < kMaxMeanwhileSides - 1; i++)
          FigureDraft(move: 'orbit'),
      ],
    )..params['beats'] = 16;

    await _pump(tester, [modifier]);
    await _openFigure(tester, 0);
    await tester.tap(find.byKey(const ValueKey('figure-0-nested-0-0-summary')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-0-nested-0-0-menu')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('figure-0-nested-0-0-ungroup-container')),
      findsNothing,
    );
    expect(modifier.modifierFigures, hasLength(kMaxMeanwhileSides));
  });

  testWidgets('modifier child editors expose role-specific removal text', (
    tester,
  ) async {
    final modifier = FigureDraft(
      modifierFigures: [
        FigureDraft(move: 'swing'),
        FigureDraft(move: 'roll_away'),
      ],
    )..params['beats'] = 16;
    await _pump(tester, [modifier]);
    await _openFigure(tester, 0);

    expect(
      tester
          .widget<IconButton>(
            find.byKey(const ValueKey('figure-0-side-0-remove')),
          )
          .tooltip,
      'Remove core figure',
    );
    expect(
      tester
          .widget<IconButton>(
            find.byKey(const ValueKey('figure-0-side-1-remove')),
          )
          .tooltip,
      'Remove modifier figure',
    );
  });

  testWidgets('progression toggle flips the draft flag', (tester) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'sw', 'swing');

    expect(drafts.single.progression, isFalse);
    await tester.tap(find.byKey(const ValueKey('figure-0-progression')));
    await tester.pumpAndSettle();
    expect(drafts.single.progression, isTrue);
  });

  testWidgets(
    'no info icon nudge appears next to the Progression toggle (#551)',
    (tester) async {
      // swing and allemande formerly set progressionCapable, which drove an
      // automatic info-icon/tooltip nudge beside the Progression toggle.
      // That nudge was removed; only the manual toggle remains. Scope the
      // assertion to the toggle's own row so an unrelated info icon
      // elsewhere in the editor can't mask a regression here.
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(tester, drafts);
      await _selectMove(tester, 0, 'sw', 'swing');

      final progressionRow = find.byKey(
        const ValueKey('figure-0-progression-row'),
      );
      expect(
        find.descendant(
          of: progressionRow,
          matching: find.byIcon(Icons.info_outline),
        ),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('figure-0-progression')));
      await tester.pumpAndSettle();
      expect(drafts.single.progression, isTrue);
      expect(
        find.descendant(
          of: progressionRow,
          matching: find.byIcon(Icons.info_outline),
        ),
        findsNothing,
      );
    },
  );

  testWidgets('note field records a note on the draft', (tester) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'sw', 'swing');

    // The note field is on-demand — reveal it via the "+ Add note" button.
    await tester.tap(find.byKey(const ValueKey('figure-0-add-note')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('figure-0-note')),
      'big and smooth',
    );
    await tester.pumpAndSettle();
    expect(drafts.single.note, 'big and smooth');
  });

  testWidgets('delete removes a figure row', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
    ];
    await _pump(tester, drafts);
    // Two collapsed summary rows at rest.
    expect(find.byKey(const ValueKey('figure-0-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-1-summary')), findsOneWidget);

    await _tapMenuItem(tester, 0, 'delete');

    expect(drafts, hasLength(1));
    expect(drafts.single.move, 'balance');
  });

  testWidgets('a seeded draft renders its editors and values', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(
        move: 'allemande',
        params: {
          'who': 'neighbors',
          'hand': 'right',
          'travel': 1.0,
          'beats': 8,
        },
      ),
    ];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    expect(find.byKey(const ValueKey('figure-0-hand')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-0-travel-value')), findsOneWidget);
    // toFigure preserves the seeded values.
    final figure = drafts.single.toFigure()!;
    expect(figure.move, 'allemande');
    expect(figure.params['hand'], 'right');
  });

  // -------------------------------------------------------------------------
  // Lingo-line controller unit tests (run inside a minimal widget context)
  // -------------------------------------------------------------------------

  /// Builds a [LingoTextEditingController], calls [buildTextSpan], and returns
  /// the result synchronously via a callback executed during the widget's build.
  Future<TextSpan> buildLingoSpan(
    WidgetTester tester, {
    required String text,
    required Dialect dialect,
    Taxonomy? taxonomy,
  }) async {
    TextSpan? captured;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            final ctrl = LingoTextEditingController(
              text: text,
              dialect: dialect,
              taxonomy: taxonomy,
            );
            captured = ctrl.buildTextSpan(
              context: context,
              style: null,
              withComposing: false,
            );
            return Container();
          },
        ),
      ),
    );
    return captured!;
  }

  /// Flattens a [TextSpan] tree into a list of (text, decoration?, decorationStyle?) triples.
  List<(String, TextDecoration?, TextDecorationStyle?)> flattenSpan(
    TextSpan span,
  ) {
    final result = <(String, TextDecoration?, TextDecorationStyle?)>[];
    void visit(InlineSpan s) {
      if (s is TextSpan) {
        if (s.children != null) {
          for (final child in s.children!) {
            visit(child);
          }
        } else if (s.text != null && s.text!.isNotEmpty) {
          result.add((s.text!, s.style?.decoration, s.style?.decorationStyle));
        }
      }
    }

    if (span.children != null) {
      for (final child in span.children!) {
        visit(child);
      }
    } else {
      result.add((
        span.text ?? '',
        span.style?.decoration,
        span.style?.decorationStyle,
      ));
    }
    return result;
  }

  testWidgets('lingo: discouraged term gets lineThrough decoration', (
    tester,
  ) async {
    final span = await buildLingoSpan(
      tester,
      text: 'gents cross',
      dialect: Dialect.larksRobins,
    );
    final parts = flattenSpan(span);
    final discPart = parts.firstWhere(
      (p) => p.$1.toLowerCase() == 'gents',
      orElse: () => ('', null, null),
    );
    expect(discPart.$2, TextDecoration.lineThrough);
  });

  testWidgets('lingo: role synonym (larks) gets underline decoration', (
    tester,
  ) async {
    final span = await buildLingoSpan(
      tester,
      text: 'larks lead',
      dialect: Dialect.canonical,
    );
    final parts = flattenSpan(span);
    final rolePart = parts.firstWhere(
      (p) => p.$1.toLowerCase() == 'larks',
      orElse: () => ('', null, null),
    );
    expect(rolePart.$2, TextDecoration.underline);
  });

  testWidgets('lingo: role underline uses the theme dialectAccent color', (
    tester,
  ) async {
    const accent = Color(0xFF12AB34);
    TextSpan? captured;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: [
            AppThemeExtension.fromColorScheme(
              const ColorScheme.light(),
            ).copyWith(dialectAccent: accent),
          ],
        ),
        home: Builder(
          builder: (context) {
            final ctrl = LingoTextEditingController(
              text: 'larks lead',
              dialect: Dialect.canonical,
            );
            captured = ctrl.buildTextSpan(
              context: context,
              style: null,
              withComposing: false,
            );
            return const SizedBox();
          },
        ),
      ),
    );

    // Walk the span tree collecting (text, decoration, decorationColor).
    final parts = <(String, TextDecoration?, Color?)>[];
    void visit(InlineSpan s) {
      if (s is! TextSpan) return;
      if (s.children != null) {
        for (final child in s.children!) {
          visit(child);
        }
      } else if (s.text != null && s.text!.isNotEmpty) {
        parts.add((s.text!, s.style?.decoration, s.style?.decorationColor));
      }
    }

    visit(captured!);
    final role = parts.firstWhere(
      (p) => p.$1.toLowerCase() == 'larks',
      orElse: () => ('', null, null),
    );
    expect(role.$2, TextDecoration.underline);
    expect(role.$3, accent);
  });

  testWidgets('lingo: canonical role token (role1) gets underline', (
    tester,
  ) async {
    final span = await buildLingoSpan(
      tester,
      text: 'role1 and role2s',
      dialect: Dialect.canonical,
    );
    final parts = flattenSpan(span);
    final r1 = parts.firstWhere(
      (p) => p.$1 == 'role1',
      orElse: () => ('', null, null),
    );
    final r2s = parts.firstWhere(
      (p) => p.$1 == 'role2s',
      orElse: () => ('', null, null),
    );
    expect(r1.$2, TextDecoration.underline);
    expect(r2s.$2, TextDecoration.underline);
  });

  testWidgets('lingo: plain text has no decoration', (tester) async {
    final span = await buildLingoSpan(
      tester,
      text: 'swing your neighbor',
      dialect: Dialect.canonical,
    );
    final parts = flattenSpan(span);
    for (final part in parts) {
      expect(part.$2, isNot(TextDecoration.lineThrough));
      expect(part.$2, isNot(TextDecoration.underline));
    }
  });

  testWidgets('lingo: offsets stay correct after mid-string edit', (
    tester,
  ) async {
    // "hello gents world" — gents at offset 6.
    final spanBefore = await buildLingoSpan(
      tester,
      text: 'hello gents world',
      dialect: Dialect.larksRobins,
    );
    final partsBefore = flattenSpan(spanBefore);
    // Verify gents is in the output with strikethrough.
    expect(
      partsBefore.any(
        (p) =>
            p.$1.toLowerCase() == 'gents' && p.$2 == TextDecoration.lineThrough,
      ),
      isTrue,
    );

    // After inserting 2 chars before "gents": "hello xygents world"
    final spanAfter = await buildLingoSpan(
      tester,
      text: 'hello xygents world',
      dialect: Dialect.larksRobins,
    );
    final partsAfter = flattenSpan(spanAfter);
    // "xygents" is not a word-boundary match for "gents" — no strikethrough.
    expect(
      partsAfter.any(
        (p) =>
            p.$1.toLowerCase().contains('gents') &&
            p.$2 == TextDecoration.lineThrough,
      ),
      isFalse,
    );
  });

  testWidgets('lingo: updateDialect triggers redraw', (tester) async {
    // Start with an explicit clean dialect. The canonical dialect intentionally
    // flags the shipped discouraged vocabulary for editor guidance.
    final cleanDialect = Dialect(name: 'Clean');
    final ctrl = LingoTextEditingController(
      text: 'gents cross',
      dialect: cleanDialect,
    );
    TextSpan? firstSpan;
    TextSpan? secondSpan;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            firstSpan ??= ctrl.buildTextSpan(
              context: context,
              style: null,
              withComposing: false,
            );
            return Container();
          },
        ),
      ),
    );

    // Switch to larksRobins (which has "gents" as discouraged).
    ctrl.updateDialect(Dialect.larksRobins);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            secondSpan = ctrl.buildTextSpan(
              context: context,
              style: null,
              withComposing: false,
            );
            return Container();
          },
        ),
      ),
    );

    // After dialect change, "gents" should now be struck through.
    final parts = flattenSpan(secondSpan!);
    expect(
      parts.any(
        (p) =>
            p.$1.toLowerCase() == 'gents' && p.$2 == TextDecoration.lineThrough,
      ),
      isTrue,
    );
  });

  testWidgets(
    'lingo: term that is both discouraged and role synonym always gets '
    'strikethrough (not underline)',
    (tester) async {
      // "gents" is both a legacy role synonym AND in defaultDiscouragedTerms.
      // Strikethrough must win because discouraged has higher priority.
      final span = await buildLingoSpan(
        tester,
        text: 'gents swing',
        dialect: Dialect.larksRobins,
      );
      final parts = flattenSpan(span);
      final gentsPart = parts.firstWhere(
        (p) => p.$1.toLowerCase() == 'gents',
        orElse: () => ('', null, null),
      );
      expect(
        gentsPart.$2,
        TextDecoration.lineThrough,
        reason: 'discouraged takes priority over role at the same position',
      );
    },
  );

  testWidgets(
    'lingo: cut banner shows single-quoted name for custom figure (no doubled '
    'quotes)',
    (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(
          move: customMove,
          params: {'text': 'my custom step', 'beats': 8},
        ),
        FigureDraft(move: 'balance', params: {'beats': 4}),
      ];
      await _pump(tester, drafts);

      await _tapMenuItem(tester, 0, 'cut');

      // Banner text should be '"my custom step" is cut …' — one pair of quotes.
      final bannerFinder = find.byKey(const ValueKey('cut-banner'));
      expect(bannerFinder, findsOneWidget);
      final bannerText = tester.widget<Text>(bannerFinder).data ?? '';
      // Must contain the name in quotes exactly once — not doubled.
      expect(bannerText, contains('"my custom step"'));
      expect(bannerText, isNot(contains('""')));
    },
  );

  testWidgets('lingo: drag handles are absent while cut mode is active', (
    tester,
  ) async {
    // When cut is active the list switches to a plain Column without a
    // ReorderableListView, so no ReorderableDragStartListener is present.
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
    ];
    await _pump(tester, drafts);

    // Confirm drag-start listeners exist in normal mode.
    expect(find.byType(ReorderableDragStartListener), findsWidgets);

    await _tapMenuItem(tester, 0, 'cut');

    // In cut mode — no drag handles (plain Column is used instead).
    expect(find.byType(ReorderableDragStartListener), findsNothing);
  });

  // -------------------------------------------------------------------------
  // Widget tests: lingo hint in the custom figure text field
  // -------------------------------------------------------------------------

  testWidgets(
    'custom figure text field shows lingo hint for discouraged term',
    (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(
          move: customMove,
          params: {'text': 'gents cross', 'beats': 8},
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);

      // The accessible lingo hint should be visible.
      expect(
        find.byKey(const ValueKey('figure-0-text-lingo-hint')),
        findsOneWidget,
      );
      expect(find.textContaining('gents'), findsWidgets);
    },
  );

  testWidgets(
    'custom figure text field shows no hint without discouraged terms',
    (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(
          move: customMove,
          params: {'text': 'shadow step', 'beats': 8},
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);

      expect(
        find.byKey(const ValueKey('figure-0-text-lingo-hint')),
        findsNothing,
      );
    },
  );

  testWidgets('custom figure text field lingo hint updates live on edit', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    // Create a custom figure by typing text with a discouraged term.
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-move-input')),
      'swing with ladies',
    );
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    // Now it's a custom figure; the text field exists.
    expect(find.byKey(const ValueKey('figure-0-text')), findsOneWidget);

    // "ladies" is in defaultDiscouragedTerms — hint should appear.
    expect(
      find.byKey(const ValueKey('figure-0-text-lingo-hint')),
      findsOneWidget,
    );

    // Edit to remove the discouraged term.
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-text')),
      'swing with larks',
    );
    await tester.pumpAndSettle();
    // "larks" is a role term but not discouraged — hint should be gone.
    expect(
      find.byKey(const ValueKey('figure-0-text-lingo-hint')),
      findsNothing,
    );
  });

  // -------------------------------------------------------------------------
  // Rewriting an unparsed custom's text (AUTH-14, October behaviour audit)
  // -------------------------------------------------------------------------

  testWidgets(
    'editing an import-gap custom\'s text makes it the caller\'s own',
    (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(
          move: customMove,
          params: {'text': 'petronella twice', 'beats': 8},
          customOrigin: CustomOrigin.importGap,
        ),
      ];
      await _pump(tester, drafts);
      expect(find.byType(ImportGapBadge), findsOneWidget);
      await _openFigure(tester, 0);

      await tester.enterText(
        find.byKey(const ValueKey('figure-0-text')),
        'petronella, two full turns',
      );
      await tester.pumpAndSettle();

      expect(drafts.single.customOrigin, CustomOrigin.userEntered);
      expect(drafts.single.toFigure()!.customOrigin, CustomOrigin.userEntered);
      expect(find.byType(ImportGapBadge), findsNothing);
    },
  );

  for (final group in const ['meanwhile', 'modifier']) {
    testWidgets('editing an import-gap $group child\'s text makes it the '
        'caller\'s own', (tester) async {
      final drafts = <FigureDraft>[
        group == 'meanwhile'
            ? FigureDraft(
                meanwhileSides: [
                  FigureDraft(
                    move: customMove,
                    params: {'text': 'larks orbit', 'beats': 8},
                    customOrigin: CustomOrigin.importGap,
                  ),
                  FigureDraft(move: 'swing', params: {'who': 'partners'}),
                ],
              )
            : FigureDraft(
                modifierFigures: [
                  FigureDraft(move: 'swing', params: {'who': 'partners'}),
                  FigureDraft(
                    move: customMove,
                    params: {'text': 'larks orbit', 'beats': 8},
                    customOrigin: CustomOrigin.importGap,
                  ),
                ],
              ),
      ]..single.params['beats'] = 8;
      final children =
          drafts.single.meanwhileSides ?? drafts.single.modifierFigures!;
      final child = group == 'meanwhile' ? children[0] : children[1];
      final index = group == 'meanwhile' ? 0 : 1;
      await _pump(tester, drafts);
      await _openFigure(tester, 0);

      await tester.enterText(
        find.byKey(ValueKey('figure-0-side-$index-text')),
        'larks orbit once',
      );
      await tester.pumpAndSettle();

      expect(child.customOrigin, CustomOrigin.userEntered);
    });
  }

  // -------------------------------------------------------------------------
  // Custom figure beats editor (#795)
  // -------------------------------------------------------------------------

  testWidgets('custom figure shows a beats field', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(
        move: customMove,
        params: {'text': 'shadow step', 'beats': 8},
      ),
    ];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    // The beats field must be visible for a custom figure (#795).
    expect(find.byKey(const ValueKey('figure-0-beats')), findsOneWidget);
  });

  testWidgets('editing beats on a custom figure updates the draft', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(
        move: customMove,
        params: {'text': 'shadow step', 'beats': 8},
      ),
    ];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    await tester.enterText(find.byKey(const ValueKey('figure-0-beats')), '12');
    await tester.pumpAndSettle();

    expect(drafts.single.params['beats'], 12);
    expect(drafts.single.beatsTouched, isTrue);
  });

  testWidgets('custom figure beats field default tracks the taxonomy spec, '
      'not a hardcoded constant', (tester) async {
    // A draft without an explicit 'beats' key exercises the fallback path.
    // The tweaked taxonomy's custom-move default is 16, so a hardcoded
    // ?? 8 (or ParamSpec defaultValue: 8) diverges and the test catches it.
    final drafts = <FigureDraft>[
      FigureDraft(move: customMove, params: {'text': 'shadow step'}),
    ];
    await _pump(tester, drafts, taxonomy: _tweakedBeatsTaxonomy);
    await _openFigure(tester, 0);

    final taxonomyDefault =
        _tweakedBeatsTaxonomy.resolve(customMove)!.params['beats']!.defaultValue
            as int;
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('figure-0-beats')),
    );
    // The field must reflect what the taxonomy says, not a copy of 8.
    expect(field.controller!.text, taxonomyDefault.toString());
  });

  testWidgets(
    'custom figure without saved beats seeds the default so save matches display',
    (tester) async {
      // Simulate old data: a draft loaded without a 'beats' key.
      // The editor displays the taxonomy default; without seeding the draft
      // that value is never written to params, so toFigure().beats reads 0.
      final drafts = <FigureDraft>[
        FigureDraft(move: customMove, params: {'text': 'shadow step'}),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);

      // Pin the relationship: saved beats must equal the taxonomy default,
      // not 0 (missing) and not a hardcoded constant.
      final def = contraTaxonomy.resolve(customMoveId)!;
      final expectedBeats = def.params['beats']!.defaultValue as int;
      expect(drafts.single.toFigure()!.beats, expectedBeats);
    },
  );

  // -------------------------------------------------------------------------
  // Reordering tests
  // -------------------------------------------------------------------------

  testWidgets('move-up menu item is disabled for the first figure', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
    ];
    await _pump(tester, drafts);

    await _openMenu(tester, 0);
    final upBtn = tester.widget<MenuItemButton>(
      find.byKey(const ValueKey('figure-0-move-up')),
    );
    expect(upBtn.onPressed, isNull);
    // Close and inspect the second figure's menu.
    await _openMenu(tester, 0);

    await _openMenu(tester, 1);
    final upBtn1 = tester.widget<MenuItemButton>(
      find.byKey(const ValueKey('figure-1-move-up')),
    );
    expect(upBtn1.onPressed, isNotNull);
  });

  testWidgets('move-down menu item is disabled for the last figure', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
    ];
    await _pump(tester, drafts);

    await _openMenu(tester, 1);
    final downBtn = tester.widget<MenuItemButton>(
      find.byKey(const ValueKey('figure-1-move-down')),
    );
    expect(downBtn.onPressed, isNull);
    await _openMenu(tester, 1);

    await _openMenu(tester, 0);
    final downBtn0 = tester.widget<MenuItemButton>(
      find.byKey(const ValueKey('figure-0-move-down')),
    );
    expect(downBtn0.onPressed, isNotNull);
  });

  testWidgets('move actions are disabled when reordering is not wired', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
    ];
    await _pump(tester, drafts, wireReorder: false);

    await _openMenu(tester, 1);
    expect(
      tester
          .widget<MenuItemButton>(
            find.byKey(const ValueKey('figure-1-move-up')),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<MenuItemButton>(
            find.byKey(const ValueKey('figure-1-move-down')),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('move-up menu item reorders the draft list', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
    ];
    await _pump(tester, drafts);

    await _tapMenuItem(tester, 1, 'move-up');

    expect(drafts[0].move, 'balance');
    expect(drafts[1].move, 'swing');
  });

  testWidgets('move-down menu item reorders the draft list', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
    ];
    await _pump(tester, drafts);

    await _tapMenuItem(tester, 0, 'move-down');
    await tester.pumpAndSettle();

    expect(drafts[0].move, 'balance');
    expect(drafts[1].move, 'swing');
  });

  testWidgets('section labels recompute after move-down', (tester) async {
    // Two 16-beat figures: initially A1 then A2.
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 16}),
      FigureDraft(move: 'balance', params: {'beats': 16}),
    ];
    await _pump(tester, drafts);

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('figure-0-label'))).data,
      'A1',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('figure-1-label'))).data,
      'A2',
    );

    await _tapMenuItem(tester, 0, 'move-down');

    // After swap the order is the same (16+16 beats), labels stay A1/A2, but
    // the figures should be in the new order.
    expect(drafts[0].move, 'balance');
    expect(drafts[1].move, 'swing');
  });

  testWidgets('cut shows banner; cancel clears it', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
    ];
    await _pump(tester, drafts);

    expect(find.byKey(const ValueKey('cut-banner')), findsNothing);

    await _tapMenuItem(tester, 0, 'cut');

    expect(find.byKey(const ValueKey('cut-banner')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cut-cancel')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('cut-banner')), findsNothing);
  });

  testWidgets('a cut figure is not faded; its state is a Cut badge, a dashed '
      'outline and its semantics', (tester) async {
    final handle = tester.ensureSemantics();
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
    ];
    await _pump(tester, drafts);

    String summaryLabel(int i) => tester
        .getSemantics(find.byKey(ValueKey('figure-$i-summary')))
        .getSemanticsData()
        .label;
    expect(find.byKey(const ValueKey('figure-0-cut-badge')), findsNothing);
    expect(summaryLabel(0), isNot(contains('Cut')));

    await _tapMenuItem(tester, 0, 'cut');

    // Full opacity: no Opacity widget above the row dims its text (a fade took
    // the text below 4.5:1).
    final row = find.byKey(const ValueKey('figure-0-summary'));
    for (final opacity in tester.widgetList<Opacity>(
      find.ancestor(of: row, matching: find.byType(Opacity)),
    )) {
      expect(opacity.opacity, 1.0);
    }
    // The state is carried by a Cut badge, a dashed outline, and semantics.
    expect(find.byKey(const ValueKey('figure-0-cut-badge')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('figure-0-cut-badge')),
        matching: find.text('Cut'),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widgetList<DashedBorder>(
            find.ancestor(of: row, matching: find.byType(DashedBorder)),
          )
          .single
          .dashed,
      isTrue,
    );
    expect(summaryLabel(0), contains('Cut'));
    // The other figure is untouched.
    expect(find.byKey(const ValueKey('figure-1-cut-badge')), findsNothing);
    expect(summaryLabel(1), isNot(contains('Cut')));
    handle.dispose();
  });

  testWidgets('cut menu item is disabled on the cut figure itself', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
    ];
    await _pump(tester, drafts);

    await _tapMenuItem(tester, 0, 'cut');

    // Re-open the cut figure's menu — its Cut item is now disabled.
    await _openMenu(tester, 0);
    final cutBtn = tester.widget<MenuItemButton>(
      find.byKey(const ValueKey('figure-0-cut')),
    );
    expect(cutBtn.onPressed, isNull);
  });

  testWidgets('paste-end moves cut figure to end of list', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
      FigureDraft(move: 'petronella', params: {'beats': 8}),
    ];
    await _pump(tester, drafts);

    // Cut the first figure (swing).
    await _tapMenuItem(tester, 0, 'cut');

    // Paste at end.
    await tester.tap(find.byKey(const ValueKey('paste-end')));
    await tester.pumpAndSettle();

    expect(drafts[0].move, 'balance');
    expect(drafts[1].move, 'petronella');
    expect(drafts[2].move, 'swing');
  });

  testWidgets('cut/paste: cut last figure, paste before first', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
      FigureDraft(move: 'petronella', params: {'beats': 8}),
    ];
    await _pump(tester, drafts);

    // Cut the last figure (petronella).
    await _tapMenuItem(tester, 2, 'cut');

    // Paste before first figure.
    await tester.tap(find.byKey(const ValueKey('paste-top')));
    await tester.pumpAndSettle();

    expect(drafts[0].move, 'petronella');
    expect(drafts[1].move, 'swing');
    expect(drafts[2].move, 'balance');
  });

  testWidgets('cut/paste beat count and warnings recompute correctly', (
    tester,
  ) async {
    // swing=16, balance=4 → total 20.  After swap: balance=4, swing=16 → same total.
    // Use 3 figures where reorder changes the section layout.
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 16}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
    ];
    await _pump(tester, drafts);

    await _tapMenuItem(tester, 0, 'cut');
    await tester.tap(find.byKey(const ValueKey('paste-end')));
    await tester.pumpAndSettle();

    // Total beats unchanged — still 20.
    expect(find.text('Total: 20 / 64 beats'), findsOneWidget);
    // Order is now balance, swing.
    expect(drafts[0].move, 'balance');
    expect(drafts[1].move, 'swing');
  });

  testWidgets('toFigure order matches draft order after reorder', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8, 'who': 'partners'}),
      FigureDraft(move: 'balance', params: {'beats': 4, 'who': 'partners'}),
      FigureDraft(move: 'petronella', params: {'beats': 8}),
    ];
    await _pump(tester, drafts);

    await _tapMenuItem(tester, 2, 'move-up');
    await _tapMenuItem(tester, 1, 'move-up');

    // petronella should now be first.
    expect(drafts[0].move, 'petronella');
    expect(drafts[1].move, 'swing');
    expect(drafts[2].move, 'balance');

    final figures = [for (final d in drafts) ?d.toFigure()];
    expect(figures[0].move, 'petronella');
    expect(figures[1].move, 'swing');
    expect(figures[2].move, 'balance');
  });

  // -------------------------------------------------------------------------
  // Lingo: move-keyword dotted-underline (defer-lingo-movekw)
  // -------------------------------------------------------------------------

  testWidgets('lingo: recognized move keyword (swing) gets dotted-underline', (
    tester,
  ) async {
    final span = await buildLingoSpan(
      tester,
      text: 'swing your neighbor',
      dialect: Dialect.canonical,
      taxonomy: contraTaxonomy,
    );
    final parts = flattenSpan(span);
    final swingPart = parts.firstWhere(
      (p) => p.$1.toLowerCase() == 'swing',
      orElse: () => ('', null, null),
    );
    expect(swingPart.$2, TextDecoration.underline);
    expect(swingPart.$3, TextDecorationStyle.dotted);
  });

  testWidgets(
    'lingo: move keyword is distinct from role term (different style)',
    (tester) async {
      final span = await buildLingoSpan(
        tester,
        text: 'larks swing',
        dialect: Dialect.canonical,
        taxonomy: contraTaxonomy,
      );
      final parts = flattenSpan(span);
      // Role term "larks": solid underline (no decorationStyle override).
      final larksPart = parts.firstWhere(
        (p) => p.$1.toLowerCase() == 'larks',
        orElse: () => ('', null, null),
      );
      expect(larksPart.$2, TextDecoration.underline);
      expect(
        larksPart.$3,
        isNot(TextDecorationStyle.dotted),
        reason: 'role term uses solid underline (no dotted style)',
      );

      // Move keyword "swing": dotted underline.
      final swingPart = parts.firstWhere(
        (p) => p.$1.toLowerCase() == 'swing',
        orElse: () => ('', null, null),
      );
      expect(swingPart.$2, TextDecoration.underline);
      expect(swingPart.$3, TextDecorationStyle.dotted);
    },
  );

  testWidgets('lingo: discouraged term wins over move keyword for same token', (
    tester,
  ) async {
    // "gypsy" is a search keyword for shoulder_round AND is in the
    // discouraged-terms list for larksRobins dialect. Strikethrough must win.
    final span = await buildLingoSpan(
      tester,
      text: 'gypsy neighbors',
      dialect: Dialect.larksRobins,
      taxonomy: contraTaxonomy,
    );
    final parts = flattenSpan(span);
    final gypsyPart = parts.firstWhere(
      (p) => p.$1.toLowerCase() == 'gypsy',
      orElse: () => ('', null, null),
    );
    expect(
      gypsyPart.$2,
      TextDecoration.lineThrough,
      reason: 'discouraged-strike has higher priority than move-keyword',
    );
  });

  testWidgets(
    'lingo: non-keyword text has no dotted underline; recognized move keyword does',
    (tester) async {
      // Text with no known move keyword — no dotted underline expected.
      final spanBefore = await buildLingoSpan(
        tester,
        text: 'step step',
        dialect: Dialect.canonical,
        taxonomy: contraTaxonomy,
      );
      final beforeParts = flattenSpan(spanBefore);
      expect(
        beforeParts.any((p) => p.$3 == TextDecorationStyle.dotted),
        isFalse,
      );

      // Text containing a recognized move keyword — dotted underline expected.
      final spanAfter = await buildLingoSpan(
        tester,
        text: 'petronella here',
        dialect: Dialect.canonical,
        taxonomy: contraTaxonomy,
      );
      final afterParts = flattenSpan(spanAfter);
      expect(
        afterParts.any(
          (p) =>
              p.$1.toLowerCase() == 'petronella' &&
              p.$2 == TextDecoration.underline &&
              p.$3 == TextDecorationStyle.dotted,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'lingo: move keyword offset stays correct after mid-string position',
    (tester) async {
      // "do a petronella" — "petronella" starts at offset 5.
      final span = await buildLingoSpan(
        tester,
        text: 'do a petronella',
        dialect: Dialect.canonical,
        taxonomy: contraTaxonomy,
      );
      final parts = flattenSpan(span);
      // Preceding text "do a " should not have a dotted underline.
      final preceding = parts.firstWhere(
        (p) => p.$1 == 'do a ',
        orElse: () => ('', null, null),
      );
      expect(preceding.$3, isNot(TextDecorationStyle.dotted));

      // "petronella" itself should.
      final pet = parts.firstWhere(
        (p) => p.$1.toLowerCase() == 'petronella',
        orElse: () => ('', null, null),
      );
      expect(pet.$2, TextDecoration.underline);
      expect(pet.$3, TextDecorationStyle.dotted);
    },
  );

  testWidgets('lingo: no move-keyword decoration when taxonomy is null', (
    tester,
  ) async {
    final span = await buildLingoSpan(
      tester,
      text: 'swing your neighbor',
      dialect: Dialect.canonical,
      // taxonomy omitted — no move-keyword highlighting.
    );
    final parts = flattenSpan(span);
    expect(parts.any((p) => p.$3 == TextDecorationStyle.dotted), isFalse);
  });

  testWidgets('lingo: no false positive for substring of a move keyword', (
    tester,
  ) async {
    // "swinging" is not a word-boundary match for "swing".
    final span = await buildLingoSpan(
      tester,
      text: 'they were swinging',
      dialect: Dialect.canonical,
      taxonomy: contraTaxonomy,
    );
    final parts = flattenSpan(span);
    expect(parts.any((p) => p.$3 == TextDecorationStyle.dotted), isFalse);
  });

  testWidgets(
    'lingo: custom figure text field shows dotted-underline for move keyword',
    (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(
          move: customMove,
          params: {'text': 'petronella and swing', 'beats': 8},
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);

      // The field should be visible.
      expect(find.byKey(const ValueKey('figure-0-text')), findsOneWidget);
      // The helper text should mention dotted underline for moves.
      expect(find.textContaining('dotted'), findsOneWidget);
    },
  );

  // -------------------------------------------------------------------------
  // Collapse-to-sentence accordion redesign
  // -------------------------------------------------------------------------

  testWidgets('collapsed rows show no param editors or note field at rest', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(
        move: 'swing',
        params: {'who': 'partners', 'beats': 8},
        note: 'smooth',
      ),
      FigureDraft(move: 'balance', params: {'who': 'neighbors', 'beats': 4}),
    ];
    await _pump(tester, drafts);

    // Summaries present; no editor widgets in the tree at rest.
    expect(find.byKey(const ValueKey('figure-0-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-1-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-0-move-input')), findsNothing);
    expect(find.byKey(const ValueKey('figure-0-who')), findsNothing);
    expect(find.byKey(const ValueKey('figure-0-note')), findsNothing);
    expect(find.byKey(const ValueKey('figure-0-progression')), findsNothing);
    // Rendered sentence + beats show on the summary.
    expect(find.textContaining('swing'), findsWidgets);
    expect(find.text('8 beats'), findsOneWidget);
    // The only always-visible per-row control is the ⋮ menu.
    expect(find.byKey(const ValueKey('figure-0-menu')), findsOneWidget);
  });

  testWidgets('collapsed empty draft shows placeholder and no beats', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);

    expect(find.text('(empty — choose a move)'), findsOneWidget);
    expect(find.textContaining('beats'), findsNothing);
  });

  testWidgets('collapsed summary renders the swing balance prefix', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(
        move: 'swing',
        params: {'who': 'partners', 'prefix': 'balance', 'beats': 16},
      ),
    ];
    await _pump(tester, drafts);

    // The collapse-to-sentence row surfaces the prefix via FigureRenderer.
    expect(find.textContaining('balance & swing'), findsOneWidget);
  });

  testWidgets('collapsed row exposes button semantics with composite label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final drafts = <FigureDraft>[
      FigureDraft(
        move: 'swing',
        params: {'who': 'partners', 'beats': 16},
        progression: true,
        note: 'smooth',
      ),
    ];
    await _pump(tester, drafts);

    final data = tester
        .getSemantics(find.byKey(const ValueKey('figure-0-summary')))
        .getSemanticsData();
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.label, contains('progression'));
    expect(data.label, contains('16 beats'));
    expect(data.label, contains('Figure 1 of 1'));
    expect(data.label, contains('note: smooth'));
    expect(data.hint, 'Activate to edit');
    handle.dispose();
  });

  testWidgets('accordion opens one editor at a time', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'who': 'partners', 'beats': 8}),
      FigureDraft(move: 'balance', params: {'who': 'neighbors', 'beats': 4}),
    ];
    await _pump(tester, drafts);

    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-move-input')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-1-move-input')), findsNothing);

    // Opening figure 1 auto-collapses figure 0.
    await tester.tap(find.byKey(const ValueKey('figure-1-summary')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-move-input')), findsNothing);
    expect(find.byKey(const ValueKey('figure-1-move-input')), findsOneWidget);
  });

  testWidgets('opening a figure focuses its Move field', (tester) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);

    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();

    final editable = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('figure-0-move-input')),
        matching: find.byType(EditableText),
      ),
    );
    expect(editable.focusNode.hasFocus, isTrue);
  });

  testWidgets('opening a figure does not scroll the list viewport', (
    tester,
  ) async {
    // Regression guard: expanding a figure must NOT animate the list to a new
    // scroll offset (the old behavior scrolled the row to alignment 0.1, which
    // felt like the viewport "jumping" on every open).
    await tester.binding.setSurfaceSize(const Size(900, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final drafts = List<FigureDraft>.generate(
      14,
      (_) =>
          FigureDraft(move: 'swing', params: {'who': 'partners', 'beats': 8}),
    );
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            controller: controller,
            child: FigureListEditor(
              drafts: drafts,
              taxonomy: contraTaxonomy,
              phraseStructure: PhraseStructure.standard,
              onChanged: () {},
              onAdd: () {},
              onDelete: (_) {},
              onReorder: (_, _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Scroll partway down so an upper-middle figure is visible with room to
    // scroll in either direction — the old ensureVisible(alignment: 0.1) would
    // have changed the offset here.
    controller.jumpTo(150);
    await tester.pumpAndSettle();
    final before = controller.offset;

    final summary = find.byKey(const ValueKey('figure-3-summary'));
    expect(summary, findsOneWidget);
    await tester.tap(summary);
    await tester.pumpAndSettle();

    // Editor is open (Move field mounted) but the viewport did not move.
    expect(find.byKey(const ValueKey('figure-3-move-input')), findsOneWidget);
    expect(controller.offset, before);
  });

  testWidgets('add auto-opens the new figure and focuses its Move field', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
    ];
    await _pump(tester, drafts);
    // The existing figure is collapsed.
    expect(find.byKey(const ValueKey('figure-0-move-input')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('figure-1-move-input')), findsOneWidget);
    final editable = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('figure-1-move-input')),
        matching: find.byType(EditableText),
      ),
    );
    expect(editable.focusNode.hasFocus, isTrue);
  });

  testWidgets(
    'activating a stand_still figure opens the Move field focused and cleared',
    (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(move: 'stand_still', params: {'beats': 8}),
      ];
      await _pump(tester, drafts);
      // The collapsed summary still reads the placeholder move.
      expect(find.text('stand still'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
      await tester.pumpAndSettle();

      final editable = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(const ValueKey('figure-0-move-input')),
          matching: find.byType(EditableText),
        ),
      );
      // Field is focused so the caller can type immediately...
      expect(editable.focusNode.hasFocus, isTrue);
      // ...and blank so they don't have to delete the "stand still" placeholder.
      expect(editable.controller.text, isEmpty);
      // The stored draft is NOT mutated: collapsing as-is keeps stand_still × 8.
      expect(drafts.single.move, 'stand_still');
      expect(drafts.single.params['beats'], 8);
    },
  );

  testWidgets(
    'dismissing a compact stand_still picker retains the stored figure',
    (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(move: 'stand_still', params: {'beats': 8}),
      ];
      await _pump(tester, drafts, surfaceSize: const Size(360, 720));

      await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);

      await tester.tapAt(const Offset(180, 10));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(drafts.single.move, 'stand_still');
      expect(drafts.single.params['beats'], 8);
    },
  );

  testWidgets(
    'selecting stand_still in a compact picker closes without reopening',
    (tester) async {
      final drafts = <FigureDraft>[];
      await _pump(tester, drafts, surfaceSize: const Size(360, 720));

      await tester.tap(find.byKey(const ValueKey('figure-add')));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('figure-0-move-input')),
        'stand still',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('figure-0-move-option-stand_still')),
      );
      await tester.pumpAndSettle();

      expect(drafts.single.move, 'stand_still');
      expect(find.byType(BottomSheet), findsNothing);
    },
  );

  testWidgets('activating a real figure keeps its Move field text', (
    tester,
  ) async {
    // Clearing on open must apply ONLY to stand_still — a real move must never
    // be wiped out from under the caller.
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'who': 'partners', 'beats': 8}),
    ];
    await _pump(tester, drafts);

    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();

    final editable = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('figure-0-move-input')),
        matching: find.byType(EditableText),
      ),
    );
    expect(editable.controller.text, 'swing');
    // An already-set move opens for PARAM edits, not re-entry: the Move text
    // field must NOT steal focus (autofocus is gated to blank/stand_still).
    expect(editable.focusNode.hasFocus, isFalse);
  });

  testWidgets(
    'cold start: add-figure and stand_still-activate both focus the Move '
    'field without any prior manual focus',
    (tester) async {
      // Regression for the PR #140 cold-start gotcha: on a freshly opened
      // editor where nothing has been focused yet, the enclosing FocusScope is
      // not the active scope, so a queued `TextField.autofocus` request is
      // dropped and the Move field opens UNfocused. The bug only healed itself
      // after the user manually tapped some field once. MoveAutocomplete now
      // explicitly requestFocus()es its FocusNode after the first frame, which
      // activates the ancestor scopes and works from a cold start.
      FocusNode moveFocusNode(int index) => tester
          .widget<EditableText>(
            find.descendant(
              of: find.byKey(ValueKey('figure-$index-move-input')),
              matching: find.byType(EditableText),
            ),
          )
          .focusNode;

      final drafts = <FigureDraft>[
        FigureDraft(move: 'stand_still', params: {'beats': 8}),
      ];
      await _pump(tester, drafts);

      // Open path 1: activate the existing stand_still chip. The field must be
      // focused AND cleared, straight from the cold state.
      await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
      await tester.pumpAndSettle();
      expect(moveFocusNode(0).hasFocus, isTrue);
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: find.byKey(const ValueKey('figure-0-move-input')),
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        isEmpty,
      );

      // Collapse it again so the next open is the Add path.
      await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
      await tester.pumpAndSettle();

      // Open path 2: add a new figure — its Move field auto-focuses too.
      await tester.tap(find.byKey(const ValueKey('figure-add')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('figure-1-move-input')), findsOneWidget);
      expect(moveFocusNode(1).hasFocus, isTrue);
    },
  );

  testWidgets('more than 3 params hide extras behind "More options"', (
    tester,
  ) async {
    // allemande has 4 params (who, hand, travel, beats): first 3 inline, the
    // 4th (beats) behind the disclosure.
    final drafts = <FigureDraft>[
      FigureDraft(
        move: 'allemande',
        params: {
          'who': 'neighbors',
          'hand': 'right',
          'travel': 1.0,
          'beats': 8,
        },
      ),
    ];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);
    // Dismiss the autocomplete options overlay so the params are hittable.
    await _dismissAutocomplete(tester);

    expect(find.byKey(const ValueKey('figure-0-who')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-0-hand')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-0-travel-value')), findsOneWidget);
    // 4th param hidden until the disclosure is expanded.
    expect(find.byKey(const ValueKey('figure-0-beats')), findsNothing);
    expect(find.byKey(const ValueKey('figure-0-more-options')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-beats')), findsOneWidget);
  });

  testWidgets('a petronella\'s two-person, who, places and direction sit '
      'behind "More options" and are stored only while stated (contra v41)', (
    tester,
  ) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);
    await _selectMove(tester, 0, 'petronella', 'petronella');
    await _dismissAutocomplete(tester);

    // A new petronella states none of the new params.
    for (final key in ['twoPerson', 'who', 'places', 'direction']) {
      expect(drafts.single.params.containsKey(key), isFalse, reason: key);
    }
    for (final key in ['twoPerson', 'who', 'places', 'direction']) {
      expect(find.byKey(ValueKey('figure-0-$key')), findsNothing, reason: key);
    }
    expect(find.byKey(const ValueKey('figure-0-beats')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-twoPerson')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-0-places')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-0-who')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-0-direction')), findsOneWidget);

    await _selectDropdownOption(tester, 'figure-0-direction', 'left');
    expect(drafts.single.params['direction'], 'left');
    await _selectDropdownOption(tester, 'figure-0-direction', 'right');
    expect(drafts.single.params.containsKey('direction'), isFalse);
  });

  testWidgets('3 or fewer params render inline with no disclosure', (
    tester,
  ) async {
    // two_hand_turn has 3 params (who, travel, beats) — all inline, no
    // disclosure. (chain gained a 4th param, `hand`, in #976, and
    // star_promenade a 4th and 5th, `center` and `centerHand`, in #2789, so
    // neither demonstrates the ≤3 case this test is about any more.)
    final drafts = <FigureDraft>[
      FigureDraft(
        move: 'two_hand_turn',
        params: {'who': 'partners', 'travel': 1.0, 'beats': 8},
      ),
    ];
    await _pump(tester, drafts);
    await _openFigure(tester, 0);

    expect(find.byKey(const ValueKey('figure-0-who')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-0-beats')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-0-more-options')), findsNothing);
  });

  testWidgets('Alt+ArrowDown on a focused row reorders it', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
      FigureDraft(move: 'balance', params: {'beats': 4}),
    ];
    await _pump(tester, drafts);

    // Focus the first collapsed row (its enclosing row FocusNode).
    Focus.of(
      tester.element(find.byKey(const ValueKey('figure-0-summary'))),
    ).requestFocus();
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();

    expect(drafts[0].move, 'balance');
    expect(drafts[1].move, 'swing');
  });

  testWidgets('duplicate menu item clones the figure after the source', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(
        move: 'swing',
        params: {'who': 'partners', 'beats': 8},
        note: 'smooth',
        progression: true,
      ),
      FigureDraft(move: 'balance', params: {'beats': 4}),
    ];
    await _pump(tester, drafts);

    await _tapMenuItem(tester, 0, 'duplicate');

    expect(drafts, hasLength(3));
    // Clone inserted right after the source.
    expect(drafts[1].move, 'swing');
    expect(drafts[1].note, 'smooth');
    expect(drafts[1].progression, isTrue);
    // Fresh id + independent params map.
    expect(drafts[1].id, isNot(drafts[0].id));
    expect(identical(drafts[1].params, drafts[0].params), isFalse);
  });

  testWidgets('duplicate menu item is absent when onDuplicate is not wired', (
    tester,
  ) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
    ];
    await _pump(tester, drafts, wireDuplicate: false);

    await _openMenu(tester, 0);
    expect(find.byKey(const ValueKey('figure-0-duplicate')), findsNothing);
    // Other items remain present.
    expect(find.byKey(const ValueKey('figure-0-delete')), findsOneWidget);
  });

  testWidgets('toggle-progression menu item flips the flag', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'beats': 8}),
    ];
    await _pump(tester, drafts);
    expect(drafts.single.progression, isFalse);

    await _tapMenuItem(tester, 0, 'toggle-progression');

    expect(drafts.single.progression, isTrue);
    // The progression marker glyph now shows on the collapsed summary.
    expect(find.byIcon(progressionIcon), findsOneWidget);
  });

  testWidgets('Escape collapses the open editor', (tester) async {
    final drafts = <FigureDraft>[FigureDraft()];
    await _pump(tester, drafts);

    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-move-input')), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-move-input')), findsNothing);
  });

  testWidgets('Escape in a parameter dropdown closes its menu, then the '
      'editor', (tester) async {
    final drafts = <FigureDraft>[
      FigureDraft(move: 'swing', params: {'who': 'partners'}),
    ];
    await _pump(tester, drafts);
    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    final who = find.byKey(const ValueKey('figure-0-who'));
    await tester.tap(who);
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsWidgets);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNothing);
    expect(who, findsOneWidget, reason: 'the first Esc only closes the menu');

    // With the menu closed, Esc is the figure editor's, as from its other
    // controls: it collapses.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-move-input')), findsNothing);
    expect(who, findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('Ctrl+Enter commits and opens the next figure', (tester) async {
    final drafts = <FigureDraft>[FigureDraft(), FigureDraft()];
    await _pump(tester, drafts);

    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-move-input')), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    // Figure 0 collapsed, figure 1 now open.
    expect(find.byKey(const ValueKey('figure-0-move-input')), findsNothing);
    expect(find.byKey(const ValueKey('figure-1-move-input')), findsOneWidget);
  });

  group('param-value-dependent beats (ContraDB paramBeats)', () {
    // hey's `length` (4th param) and `beats` (10th) live behind the ">3 params"
    // More-options disclosure, so reveal it before touching them.
    Future<void> revealMore(WidgetTester tester, int index) async {
      await _dismissAutocomplete(tester);
      await tester.tap(find.byKey(ValueKey('figure-$index-more-options')));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'changing hey length half->full recomputes 8->16 when untouched',
      (tester) async {
        final drafts = <FigureDraft>[FigureDraft()];
        await _pump(tester, drafts);
        await _selectMove(tester, 0, 'hey', 'hey');
        // The default half hey derives 8 beats and stays unowned.
        expect(drafts.single.move, 'hey');
        expect(drafts.single.beats, 8);
        expect(drafts.single.beatsTouched, isFalse);

        await revealMore(tester, 0);
        await _selectDropdownOption(tester, 'figure-0-length', 'full');
        // A full hey re-derives to 16 (ContraDB meetTimes 2 * 8).
        expect(drafts.single.params['length'], 'full');
        expect(drafts.single.beats, 16);
        expect(drafts.single.beatsTouched, isFalse);
      },
    );

    testWidgets('a manual beats override survives a hey length change', (
      tester,
    ) async {
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(tester, drafts);
      await _selectMove(tester, 0, 'hey', 'hey');
      await revealMore(tester, 0);

      // Editing beats directly takes ownership of the value.
      await tester.enterText(
        find.byKey(const ValueKey('figure-0-beats')),
        '12',
      );
      await tester.pumpAndSettle();
      expect(drafts.single.beats, 12);
      expect(drafts.single.beatsTouched, isTrue);

      // Flipping length must not clobber the manual override.
      await _selectDropdownOption(tester, 'figure-0-length', 'full');
      expect(drafts.single.params['length'], 'full');
      expect(drafts.single.beats, 12);
    });

    testWidgets(
      'a full move change resets beats after a param-driven recompute',
      (tester) async {
        final drafts = <FigureDraft>[FigureDraft()];
        await _pump(tester, drafts);
        await _selectMove(tester, 0, 'hey', 'hey');
        await revealMore(tester, 0);
        await _selectDropdownOption(tester, 'figure-0-length', 'full');
        expect(drafts.single.beats, 16);

        // Switching moves resets to the new move's canonical default and
        // clears ownership (preserving #131 behavior).
        await _selectMove(tester, 0, 'ba', 'balance');
        expect(drafts.single.move, 'balance');
        expect(drafts.single.beats, 4);
        expect(drafts.single.beatsTouched, isFalse);
      },
    );

    testWidgets(
      'toggling rory_o_more balance recomputes beats 8<->4 when untouched',
      (tester) async {
        final drafts = <FigureDraft>[FigureDraft()];
        await _pump(tester, drafts);
        await _selectMove(tester, 0, 'rory', 'rory_o_more');
        // A balanced Rory O'More derives 8 beats and stays unowned.
        expect(drafts.single.move, 'rory_o_more');
        expect(drafts.single.params['balance'], true);
        expect(drafts.single.beats, 8);
        expect(drafts.single.beatsTouched, isFalse);

        // Dropping the balance (a flag param) re-derives to 4 beats.
        await _dismissAutocomplete(tester);
        await tester.tap(find.byKey(const ValueKey('figure-0-balance')));
        await tester.pumpAndSettle();
        expect(drafts.single.params['balance'], false);
        expect(drafts.single.beats, 4);
        expect(drafts.single.beatsTouched, isFalse);
      },
    );
  });

  group('#262 snap beats only when the default actually changes', () {
    testWidgets(
      'snap branch: swing prefix none->balance snaps 8->16 when untouched',
      (tester) async {
        final drafts = <FigureDraft>[FigureDraft()];
        await _pump(tester, drafts);
        await _selectMove(tester, 0, 'sw', 'swing');
        expect(drafts.single.beats, 8);
        expect(drafts.single.beatsTouched, isFalse);

        // Adding a balance prefix moves the default 8->16, so beats snaps.
        await _selectDropdownOption(tester, 'figure-0-prefix', 'balance');
        expect(drafts.single.params['prefix'], 'balance');
        expect(drafts.single.beats, 16);
        expect(drafts.single.beatsTouched, isFalse);
      },
    );

    testWidgets('no-snap: a circle direction change leaves beats untouched', (
      tester,
    ) async {
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(tester, drafts);
      await _selectMove(tester, 0, 'circle', 'circle');
      expect(drafts.single.params['direction'], 'left');
      expect(drafts.single.beats, 8);
      expect(drafts.single.beatsTouched, isFalse);

      // Circle has no paramBeats: the default stays 8 regardless of the
      // direction, so beats must not be re-snapped.
      await _selectDropdownOption(tester, 'figure-0-direction', 'right');
      expect(drafts.single.params['direction'], 'right');
      expect(drafts.single.beats, 8);
      expect(drafts.single.beatsTouched, isFalse);
    });

    testWidgets(
      'opt-out: a manual beats edit survives a default-changing param change',
      (tester) async {
        final drafts = <FigureDraft>[FigureDraft()];
        await _pump(tester, drafts);
        await _selectMove(tester, 0, 'sw', 'swing');

        // The user pins beats to 10, taking ownership of the value.
        await tester.enterText(
          find.byKey(const ValueKey('figure-0-beats')),
          '10',
        );
        await tester.pumpAndSettle();
        expect(drafts.single.beats, 10);
        expect(drafts.single.beatsTouched, isTrue);

        // A balance prefix would normally snap 8->16, but the manual override
        // is never overwritten.
        await _selectDropdownOption(tester, 'figure-0-prefix', 'balance');
        expect(drafts.single.params['prefix'], 'balance');
        expect(drafts.single.beats, 10);
        expect(drafts.single.beatsTouched, isTrue);
      },
    );

    testWidgets(
      'seeds missing beats from the default on a no-default-change edit',
      (tester) async {
        // Older/partial data: a loaded figure with no explicit beats is unowned
        // and reads back as 0 until it's seeded.
        final drafts = <FigureDraft>[
          FigureDraft.fromFigure(
            Figure(move: 'circle', params: const {'direction': 'left'}),
          ),
        ];
        expect(drafts.single.beatsTouched, isFalse);
        expect(drafts.single.beats, 0);

        await _pump(tester, drafts);
        await _openFigure(tester, 0);

        // Changing direction doesn't move circle's (paramBeats-free) default, but a
        // missing count is still seeded to the canonical 8 rather than left at
        // 0.
        await _selectDropdownOption(tester, 'figure-0-direction', 'right');
        expect(drafts.single.params['direction'], 'right');
        expect(drafts.single.beats, 8);
        expect(drafts.single.beatsTouched, isFalse);
      },
    );
  });

  group('#689 aggressive beats update setting', () {
    testWidgets(
      'ON: overrides a manual beats override on a beats-affecting change',
      (tester) async {
        final drafts = <FigureDraft>[FigureDraft()];
        await _pump(tester, drafts, aggressiveBeatsUpdate: true);
        await _selectMove(tester, 0, 'sw', 'swing');

        // The user pins beats to 10, taking ownership of the value — same
        // manual override as the #262 opt-out test.
        await tester.enterText(
          find.byKey(const ValueKey('figure-0-beats')),
          '10',
        );
        await tester.pumpAndSettle();
        expect(drafts.single.beats, 10);
        expect(drafts.single.beatsTouched, isTrue);

        // With aggressive mode ON, a balance prefix (which shifts the default
        // 8->16) recomputes beats even though it was manually overridden —
        // the owner-locked #689 decision.
        await _selectDropdownOption(tester, 'figure-0-prefix', 'balance');
        expect(drafts.single.params['prefix'], 'balance');
        expect(drafts.single.beats, 16);
        // beatsTouched itself is left alone; aggressive mode overrides its
        // EFFECT (whether the value is protected), not the flag's value.
        expect(drafts.single.beatsTouched, isTrue);
      },
    );

    testWidgets('ON: a non-default-shifting param change leaves a manual '
        'beats override alone', (tester) async {
      final drafts = <FigureDraft>[FigureDraft()];
      await _pump(tester, drafts, aggressiveBeatsUpdate: true);
      await _selectMove(tester, 0, 'circle', 'circle');

      // Circle has 4 params, so `beats` is hidden behind "More options";
      // set the manual override directly on the draft (equivalent to what
      // the hidden field would do) rather than driving the disclosed UI.
      drafts.single.params['beats'] = 12;
      drafts.single.beatsTouched = true;
      expect(drafts.single.beats, 12);
      expect(drafts.single.beatsTouched, isTrue);

      // Circle's direction carries no paramBeats, so the canonical
      // default doesn't move (still 8). Aggressive mode only overrides a
      // manual override when the param change actually shifts the derived
      // default — matching the "a param that affects timing" UI copy — so
      // the manual 12 survives this change untouched.
      await _selectDropdownOption(tester, 'figure-0-direction', 'right');
      expect(drafts.single.params['direction'], 'right');
      expect(drafts.single.beats, 12);
    });

    testWidgets(
      'ON + beatsTouched false: behaves exactly like the untouched path',
      (tester) async {
        final drafts = <FigureDraft>[FigureDraft()];
        await _pump(tester, drafts, aggressiveBeatsUpdate: true);
        await _selectMove(tester, 0, 'sw', 'swing');
        expect(drafts.single.beats, 8);
        expect(drafts.single.beatsTouched, isFalse);

        await _selectDropdownOption(tester, 'figure-0-prefix', 'balance');
        expect(drafts.single.params['prefix'], 'balance');
        expect(drafts.single.beats, 16);
        expect(drafts.single.beatsTouched, isFalse);
      },
    );

    testWidgets(
      'OFF (default): a manual beats override is never touched — regression',
      (tester) async {
        final drafts = <FigureDraft>[FigureDraft()];
        await _pump(tester, drafts); // aggressiveBeatsUpdate defaults false
        await _selectMove(tester, 0, 'sw', 'swing');
        await tester.enterText(
          find.byKey(const ValueKey('figure-0-beats')),
          '10',
        );
        await tester.pumpAndSettle();
        expect(drafts.single.beatsTouched, isTrue);

        await _selectDropdownOption(tester, 'figure-0-prefix', 'balance');
        expect(drafts.single.beats, 10);
        expect(drafts.single.beatsTouched, isTrue);
      },
    );
  });

  group('unknown move (#358)', () {
    testWidgets(
      'opens read-only without throwing and preserves the stored data',
      (tester) async {
        // A figure authored in a newer version / carrying a since-removed move.
        final drafts = <FigureDraft>[
          FigureDraft.fromFigure(
            // invalid-fixture: move is deliberately outside the taxonomy — opens read-only without throwing and preserves the stored data
            Figure(
              move: 'a_move_from_the_future',
              params: const {'beats': 12, 'flavor': 'spicy'},
            ),
          ),
        ];
        await _pump(tester, drafts);

        // Best-effort text (raw id) shows in the collapsed summary already.
        expect(find.text('a_move_from_the_future'), findsWidgets);

        // Expanding the editor must not throw and must show the read-only
        // unrecognized-move panel instead of the editable move field / params.
        await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('figure-0-unknown-move')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('figure-0-move-input')), findsNothing);
        expect(find.byType(FigureParamEditor), findsNothing);

        // The stored move + params are untouched by opening the editor.
        expect(drafts.single.move, 'a_move_from_the_future');
        expect(drafts.single.params, {'beats': 12, 'flavor': 'spicy'});
      },
    );

    testWidgets('reorder and delete remain available for an unknown move', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(Figure(move: 'swing', params: const {})),
        FigureDraft.fromFigure(
          // invalid-fixture: move is deliberately outside the taxonomy — reorder and delete remain available for an unknown move
          Figure(move: 'a_move_from_the_future', params: const {'beats': 12}),
        ),
      ];
      await _pump(tester, drafts);

      // Move the unknown figure up, then delete it — both via the ⋮ menu.
      await _tapMenuItem(tester, 1, 'move-up');
      expect(drafts.first.move, 'a_move_from_the_future');
      expect(tester.takeException(), isNull);

      await _tapMenuItem(tester, 0, 'delete');
      expect(drafts, hasLength(1));
      expect(drafts.single.move, 'swing');
    });

    testWidgets('recovers to a normal editable figure once the move is known', (
      tester,
    ) async {
      // Same figure id, but rendered against a taxonomy that knows the move:
      // params editors surface and the move is no longer read-only.
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(move: 'swing', params: const {'beats': 8}),
        ),
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);

      expect(find.byKey(const ValueKey('figure-0-move-input')), findsOneWidget);
      expect(find.byKey(const ValueKey('figure-0-unknown-move')), findsNothing);
      expect(find.byType(FigureParamEditor), findsWidgets);
    });
  });

  group('a typed bar range where phrases differ in beats per bar (#2303)', () {
    const fieldKey = ValueKey('figure-free-text-field');
    const submitKey = ValueKey('figure-free-text-submit');
    // A1 and A2 are 4 bars of 3 beats (0-24), B is 8 bars of 2 (24-40).
    final structure = PhraseStructure.parse('A:2*4*3 + B:1*8*2');
    final timing = BarTiming.byPhrase(structure);

    FigureDraft figureOf(int beats) =>
        FigureDraft.fromFigure(customFigure('stand', beats: beats));

    Future<List<Figure>> typeLine(
      WidgetTester tester,
      List<FigureDraft> drafts,
      String line,
    ) async {
      final typed = <Figure>[];
      await _pump(
        tester,
        drafts,
        freeTextEntry: true,
        taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
        phrase: structure,
        barTiming: timing,
        freeTextAdder: (figures) {
          typed.addAll(figures);
          return figures.length;
        },
      );
      await tester.tap(find.byKey(const ValueKey('figure-add')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(fieldKey), line);
      await tester.tap(find.byKey(submitKey));
      await tester.pumpAndSettle();
      return typed;
    }

    testWidgets('counts from where the line is placed, after the rows '
        'before it', (tester) async {
      // 18 beats put the line at the end of A2: bars at 18 (3), 21 (3), 24
      // (2), 26 (2).
      final typed = await typeLine(tester, [figureOf(18)], '1-4 circle left');
      expect(typed.single.params['beats'], 10);
    });

    testWidgets('a Move-box replace counts from the rows before the row it '
        'replaces, not its own', (tester) async {
      final typed = <Figure>[];
      // 18 beats, then the row replaced (6 beats), then another.
      final drafts = [figureOf(18), figureOf(6), figureOf(4)];
      await _pump(
        tester,
        drafts,
        freeTextEntry: true,
        taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
        phrase: structure,
        barTiming: timing,
        freeTextReplacer: (_, figures) {
          typed.addAll(figures);
          return figures.length;
        },
      );
      await _openFigure(tester, 1);
      await tester.enterText(
        find.byKey(const ValueKey('figure-1-move-input')),
        '1-2 circle left',
      );
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      // From 18: bars of 3 and 3, not from 24 (2 and 2).
      expect(typed.single.params['beats'], 6);
    });

    testWidgets('a row Save would not write does not move the start', (
      tester,
    ) async {
      // A row given beats but no move builds no figure, so the saved dance
      // lacks it: the line still starts at 18, not 26.
      final unfinished = FigureDraft()..params['beats'] = 8;
      expect(unfinished.savesAsFigure, isFalse);
      final typed = await typeLine(tester, [
        figureOf(18),
        unfinished,
      ], '1-4 circle left');
      expect(typed.single.params['beats'], 10);
    });
  });

  group('free-text entry (#419)', () {
    const fieldKey = ValueKey('figure-free-text-field');
    const submitKey = ValueKey('figure-free-text-submit');
    const doneKey = ValueKey('figure-free-text-done');
    const addKey = ValueKey('figure-add');

    testWidgets('Add opens a free-text field instead of a blank draft when '
        'enabled', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(move: 'swing', params: const {'beats': 8}),
        ),
      ];
      await _pump(tester, drafts, freeTextEntry: true);

      // The composer is not shown until Add is pressed.
      expect(find.byKey(fieldKey), findsNothing);
      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();

      // A free-text field appeared and NO blank structured draft was appended.
      expect(find.byKey(fieldKey), findsOneWidget);
      expect(drafts, hasLength(1));
    });

    testWidgets('a recognised line inserts a structured figure', (
      tester,
    ) async {
      final drafts = <FigureDraft>[];
      await _pump(tester, drafts, freeTextEntry: true);

      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(fieldKey), 'neighbors balance & swing');
      await tester.tap(find.byKey(submitKey));
      await tester.pumpAndSettle();

      expect(drafts, hasLength(1));
      final figure = drafts.single.toFigure()!;
      expect(figure.move, 'swing');
      expect(figure.params['who'], 'neighbors');
      expect(figure.params['prefix'], 'balance');
      // No inline beats → no explicit beats key (taxonomy default derives).
      expect(figure.params.containsKey('beats'), isFalse);
      expect(drafts.single.customOrigin, CustomOrigin.userEntered);
    });

    testWidgets('a pasted line break becomes a space, not nothing (#1824)', (
      tester,
    ) async {
      final drafts = <FigureDraft>[];
      await _pump(tester, drafts, freeTextEntry: true);

      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(fieldKey),
        'neighbor balance & swing\r\npartner swing',
      );
      expect(
        tester.widget<TextField>(find.byKey(fieldKey)).controller?.text,
        'neighbor balance & swing partner swing',
      );
      // The field still submits on the keyboard's action; Enter is not a
      // newline in it.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(drafts, hasLength(1));
      expect(
        drafts.single.toFigure()!.params['text'],
        'neighbor balance & swing partner swing',
      );
    });

    testWidgets('keeps input when the callback accepts no figures', (
      tester,
    ) async {
      final drafts = <FigureDraft>[];
      await _pump(tester, drafts, freeTextEntry: true, freeTextAdder: (_) => 0);

      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(fieldKey), 'meanwhile-only shorthand');
      await tester.tap(find.byKey(submitKey));
      await tester.pumpAndSettle();

      expect(drafts, isEmpty);
      expect(
        tester.widget<TextField>(find.byKey(fieldKey)).controller?.text,
        'meanwhile-only shorthand',
      );
    });

    testWidgets('role words from the active dialect parse (Follows chain)', (
      tester,
    ) async {
      final drafts = <FigureDraft>[];
      await _pump(
        tester,
        drafts,
        freeTextEntry: true,
        dialect: Dialect.leadsFollows,
      );

      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(fieldKey), 'Follows chain');
      await tester.tap(find.byKey(submitKey));
      await tester.pumpAndSettle();

      expect(drafts, hasLength(1));
      final figure = drafts.single.toFigure()!;
      expect(figure.move, 'chain');
      expect(figure.params['who'], 'role2s');
    });

    testWidgets('a `;`-compound line inserts multiple rows', (tester) async {
      final drafts = <FigureDraft>[];
      await _pump(tester, drafts, freeTextEntry: true);

      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(fieldKey),
        'circle left 3/4; turn alone',
      );
      await tester.tap(find.byKey(submitKey));
      await tester.pumpAndSettle();

      expect(drafts, hasLength(2));
      expect(drafts[0].toFigure()!.move, 'circle');
      expect(drafts[1].toFigure()!.move, 'turn_alone');
    });

    testWidgets('an unrecognised line inserts an importGap custom with the '
        'inline badge', (tester) async {
      final drafts = <FigureDraft>[];
      await _pump(tester, drafts, freeTextEntry: true);

      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(fieldKey),
        'do a barrel roll into the sunset',
      );
      await tester.tap(find.byKey(submitKey));
      await tester.pumpAndSettle();

      expect(drafts, hasLength(1));
      final figure = drafts.single.toFigure()!;
      expect(figure.move, customMove);
      expect(figure.customOrigin, CustomOrigin.importGap);
      // The collapsed row surfaces the parser-gap marker badge.
      expect(find.byType(ImportGapBadge), findsOneWidget);
    });

    testWidgets('trailing inline beats "… (N)" are captured', (tester) async {
      final drafts = <FigureDraft>[];
      await _pump(tester, drafts, freeTextEntry: true);

      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(fieldKey), 'neighbor swing (12)');
      await tester.tap(find.byKey(submitKey));
      await tester.pumpAndSettle();

      expect(drafts.single.toFigure()!.params['beats'], 12);
    });

    testWidgets('the composer stays open for rapid entry and Done closes it', (
      tester,
    ) async {
      final drafts = <FigureDraft>[];
      await _pump(tester, drafts, freeTextEntry: true);

      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(fieldKey), 'neighbor swing');
      await tester.tap(find.byKey(submitKey));
      await tester.pumpAndSettle();

      // Still composing after a successful insert.
      expect(find.byKey(fieldKey), findsOneWidget);
      expect(drafts, hasLength(1));

      await tester.tap(find.byKey(doneKey));
      await tester.pumpAndSettle();
      expect(find.byKey(fieldKey), findsNothing);
      expect(drafts, hasLength(1));
    });

    testWidgets('Finish adding adds a line still in the box, then closes it '
        '(AUTH-1)', (tester) async {
      final drafts = <FigureDraft>[];
      await _pump(tester, drafts, freeTextEntry: true);

      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(doneKey),
                matching: find.byType(Text),
              ),
            )
            .data,
        'Finish adding',
      );
      await tester.enterText(find.byKey(fieldKey), 'neighbor swing');
      await tester.tap(find.byKey(doneKey));
      await tester.pumpAndSettle();

      expect(find.byKey(fieldKey), findsNothing);
      expect(drafts, hasLength(1));
      expect(drafts.single.toFigure()!.move, 'swing');
    });

    testWidgets('a replacement editor clears the pending flag the one it '
        'replaced left behind', (tester) async {
      final composer = FreeTextComposerController();
      addTearDown(composer.dispose);
      final drafts = <FigureDraft>[];
      Widget host(Key key) => MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: FigureListEditor(
              key: key,
              drafts: drafts,
              taxonomy: contraTaxonomy,
              phraseStructure: PhraseStructure.standard,
              onChanged: () {},
              onAdd: () {},
              onDelete: (_) {},
              freeTextEntry: true,
              onAddFreeText: (figures) => figures.length,
              freeTextComposerController: composer,
            ),
          ),
        ),
      );

      await tester.pumpWidget(host(const ValueKey('first')));
      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(fieldKey), 'neighbor swing');
      await tester.pumpAndSettle();
      expect(composer.hasPendingLine, isTrue);

      // A new key: the replacement attaches before the first is disposed,
      // and the first's detach no longer clears the flag.
      await tester.pumpWidget(host(const ValueKey('second')));
      await tester.pumpAndSettle();
      expect(find.byKey(fieldKey), findsNothing);
      expect(composer.hasPendingLine, isFalse);
    });

    testWidgets('a blank submit closes the composer without inserting', (
      tester,
    ) async {
      final drafts = <FigureDraft>[];
      await _pump(tester, drafts, freeTextEntry: true);

      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(fieldKey), '   ');
      await tester.tap(find.byKey(submitKey));
      await tester.pumpAndSettle();

      expect(find.byKey(fieldKey), findsNothing);
      expect(drafts, isEmpty);
    });

    testWidgets('editing an existing figure still opens the structured '
        'editor', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft.fromFigure(
          Figure(move: 'swing', params: const {'beats': 8}),
        ),
      ];
      await _pump(tester, drafts, freeTextEntry: true);

      // Opening an existing row never shows the composer; it opens the
      // structured move input, whose Enter on unmatched text runs the parser
      // (below).
      await _openFigure(tester, 0);
      expect(find.byKey(const ValueKey('figure-0-move-input')), findsOneWidget);
      expect(find.byKey(fieldKey), findsNothing);
    });

    // Decision D2 on #1177 (Isaac, orchestration session, 2026-10-16) revisits
    // the #419 ruling that a line typed into an existing row is a stated
    // custom: with free text on, Enter on unmatched Move-box text runs the
    // parser and replaces the row.
    Future<void> submitInMoveBox(
      WidgetTester tester,
      int index,
      String line,
    ) async {
      await _openFigure(tester, index);
      await tester.enterText(
        find.byKey(ValueKey('figure-$index-move-input')),
        line,
      );
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    List<FigureDraft> threeRows() => [
      FigureDraft.fromFigure(
        Figure(move: 'stand_still', params: const {'beats': 8}),
      ),
      FigureDraft.fromFigure(
        Figure(move: 'stand_still', params: const {'beats': 8}),
      ),
      FigureDraft.fromFigure(
        Figure(move: 'swing', params: const {'who': 'partners', 'beats': 8}),
      ),
    ];

    testWidgets('Enter on unmatched text in an existing row replaces it with '
        'the parsed figures, in place, collapsed (#1177)', (tester) async {
      final drafts = threeRows();
      final kept = drafts[2];
      await _pump(tester, drafts, freeTextEntry: true);

      await submitInMoveBox(tester, 1, 'circle left 3/4; turn alone');

      expect(drafts.map((d) => d.move), [
        'stand_still',
        'circle',
        'turn_alone',
        'swing',
      ]);
      expect(drafts[3], same(kept));
      // The replacements arrive collapsed, as composer rows do, with focus on
      // the first of them.
      expect(find.byKey(const ValueKey('figure-1-move-input')), findsNothing);
      expect(
        tester.binding.focusManager.primaryFocus?.debugLabel,
        'figure-row-${drafts[1].id}',
      );
    });

    testWidgets('an unrecognized line replaces the row with a badged '
        'parser-gap custom (#1177)', (tester) async {
      final drafts = threeRows();
      await _pump(tester, drafts, freeTextEntry: true);

      await submitInMoveBox(tester, 0, 'do a barrel roll into the sunset');

      expect(drafts, hasLength(3));
      expect(drafts[0].move, customMove);
      expect(drafts[0].customOrigin, CustomOrigin.importGap);
      expect(find.byType(ImportGapBadge), findsOneWidget);
    });

    testWidgets('a replacement the list declines falls back to a stated '
        'custom (#1177)', (tester) async {
      final drafts = threeRows();
      await _pump(
        tester,
        drafts,
        freeTextEntry: true,
        freeTextReplacer: (_, _) => 0,
      );

      await submitInMoveBox(tester, 0, 'circle left 3/4; turn alone');

      expect(drafts, hasLength(3));
      expect(drafts[0].move, customMove);
      expect(drafts[0].params['text'], 'circle left 3/4; turn alone');
      expect(drafts[0].customOrigin, CustomOrigin.userEntered);
    });

    testWidgets('with free text off, unmatched text is still a stated custom '
        '(#419)', (tester) async {
      final drafts = threeRows();
      await _pump(tester, drafts);

      await submitInMoveBox(tester, 0, 'circle left 3/4; turn alone');

      expect(drafts, hasLength(3));
      expect(drafts[0].move, customMove);
      expect(drafts[0].customOrigin, CustomOrigin.userEntered);
    });

    testWidgets('text that matches a move still selects it (#1177)', (
      tester,
    ) async {
      final drafts = threeRows();
      await _pump(tester, drafts, freeTextEntry: true);

      await submitInMoveBox(tester, 0, 'circle');

      expect(drafts, hasLength(3));
      expect(drafts[0].move, 'circle');
    });

    testWidgets('Add appends a blank structured draft when disabled', (
      tester,
    ) async {
      final drafts = <FigureDraft>[];
      await _pump(tester, drafts);

      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();

      expect(find.byKey(fieldKey), findsNothing);
      expect(drafts, hasLength(1));
    });

    testWidgets('turning free-text entry off while composing closes the '
        'composer and restores focus to Add', (tester) async {
      final drafts = <FigureDraft>[];
      await _pump(tester, drafts, freeTextEntry: true);

      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(fieldKey), 'neighbor swing');
      await tester.pump();
      expect(find.byKey(fieldKey), findsOneWidget);

      // Toggle free-text entry OFF (its insertion callback is also removed)
      // while the composer is open — this drives didUpdateWidget's close path.
      await _pump(tester, drafts, freeTextEntry: false);

      // The composer is gone, nothing was inserted, and focus was moved back
      // to the Add button rather than stranded on the removed TextField.
      expect(find.byKey(fieldKey), findsNothing);
      expect(drafts, isEmpty);
      expect(
        tester.binding.focusManager.primaryFocus?.debugLabel,
        'figure-add',
      );
    });

    testWidgets('a structured draft carrying a stray importGap origin does '
        'NOT show the parser-gap badge in the editor', (tester) async {
      // Defensive: a tampered/garbage autosave draft that pairs a real move
      // with an importGap origin must not surface the #398 marker (the badge is
      // gated on the custom move, matching figure_table / perform_card).
      final drafts = <FigureDraft>[
        FigureDraft(
          move: 'swing',
          params: const {'beats': 8, 'who': 'neighbors'},
          customOrigin: CustomOrigin.importGap,
        ),
      ];
      await _pump(tester, drafts, freeTextEntry: true);

      expect(find.byType(ImportGapBadge), findsNothing);
    });
  });

  group('meanwhile authoring (#590/#593)', () {
    testWidgets('facing star side names its who parameter backing up', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft(move: 'facing_star', params: {'who': 'partners'}),
        FigureDraft(move: 'balance', params: {'beats': 16}),
      ];
      await _pump(tester, drafts);
      await _tapMenuItem(tester, 0, 'group-with-next');
      await _openFigure(tester, 0);

      expect(find.text('backing up'), findsOneWidget);
    });

    testWidgets('group with next merges two figures into a meanwhile group '
        'and the shared beats field edits the container beats', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(move: 'swing', params: {'beats': 8, 'who': 'partners'}),
        FigureDraft(
          move: 'allemande',
          params: {'beats': 8, 'who': 'neighbors', 'hand': 'left'},
        ),
        FigureDraft(move: 'balance', params: {'beats': 16}),
      ];
      await _pump(tester, drafts);

      await _tapMenuItem(tester, 0, 'group-with-next');

      expect(drafts, hasLength(2));
      expect(drafts.first.isMeanwhileGroup, isTrue);
      expect(drafts.first.meanwhileSides, hasLength(2));
      expect(drafts.first.meanwhileSides![0].move, 'swing');
      expect(drafts.first.meanwhileSides![1].move, 'allemande');
      expect(find.text('Total: 24 / 64 beats'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('figure-0-label'))).data,
        'A1',
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('figure-1-label'))).data,
        '',
      );

      // Expand the group and edit the single shared beats field.
      await _openFigure(tester, 0);
      await tester.enterText(
        find.byKey(const ValueKey('figure-0-meanwhile-beats')),
        '16',
      );
      await tester.pumpAndSettle();
      expect(drafts.first.beats, 16);
      expect(find.text('Total: 32 / 64 beats'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('figure-1-label'))).data,
        'A2',
      );

      // Round-trips through toFigure() as a genuine Figure.meanwhile.
      final figure = drafts.first.toFigure()!;
      expect(figure.isMeanwhile, isTrue);
      expect(figure.beats, 16);
      expect(figure.subFigures, hasLength(2));
    });

    // October behaviour audit, AUTH-11: a group's count started at 0 and
    // never followed its sides.
    testWidgets('the shared count follows the sides until one is typed', (
      tester,
    ) async {
      final drafts = <FigureDraft>[
        FigureDraft(meanwhileSides: [FigureDraft(), FigureDraft()])
          ..params['beats'] = 0,
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);

      Future<void> pick(int side, String move) async {
        await tester.enterText(
          find.byKey(ValueKey('figure-0-side-$side-move-input')),
          move,
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }

      await pick(1, 'circle');
      expect(drafts.single.beats, 8);
      await pick(0, 'contra corners');
      expect(drafts.single.beats, 16);

      await tester.enterText(
        find.byKey(const ValueKey('figure-0-meanwhile-beats')),
        '12',
      );
      await tester.pumpAndSettle();
      await pick(0, 'swing');
      expect(drafts.single.beats, 12);
    });

    testWidgets('add side appends a 3rd concurrent figure', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(
          meanwhileSides: [
            FigureDraft(move: 'swing', params: {'beats': 8}),
            FigureDraft(move: 'allemande', params: {'beats': 8}),
          ],
        )..params['beats'] = 8,
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);

      await tester.tap(find.byKey(const ValueKey('figure-0-add-side')));
      await tester.pumpAndSettle();

      expect(drafts.single.meanwhileSides, hasLength(3));
      expect(drafts.single.meanwhileSides!.last.move, isNull);
    });

    testWidgets(
      'remove side leaves the group intact when more than 2 sides remain',
      (tester) async {
        final drafts = <FigureDraft>[
          FigureDraft(
            meanwhileSides: [
              FigureDraft(move: 'swing', params: {'beats': 8}),
              FigureDraft(move: 'allemande', params: {'beats': 8}),
              FigureDraft(move: 'balance', params: {'beats': 8}),
            ],
          )..params['beats'] = 8,
        ];
        await _pump(tester, drafts);
        await _openFigure(tester, 0);

        await tester.tap(find.byKey(const ValueKey('figure-0-side-1-remove')));
        await tester.pumpAndSettle();

        expect(drafts.single.isMeanwhileGroup, isTrue);
        expect(drafts.single.meanwhileSides, hasLength(2));
        expect(drafts.single.meanwhileSides![0].move, 'swing');
        expect(drafts.single.meanwhileSides![1].move, 'balance');
      },
    );

    testWidgets(
      'removing a side down to 1 auto-collapses the group to a plain figure',
      (tester) async {
        final drafts = <FigureDraft>[
          FigureDraft(
            meanwhileSides: [
              FigureDraft(move: 'swing', params: {'beats': 8}),
              FigureDraft(move: 'allemande', params: {'beats': 8}),
            ],
          )..params['beats'] = 16,
        ];
        await _pump(tester, drafts);
        await _openFigure(tester, 0);

        await tester.tap(find.byKey(const ValueKey('figure-0-side-1-remove')));
        await tester.pumpAndSettle();

        expect(drafts, hasLength(1));
        expect(drafts.single.isMeanwhileGroup, isFalse);
        expect(drafts.single.move, 'swing');
      },
    );

    testWidgets(
      'removing a side down to 1 still collapses the group in place when '
      'onCollapseMeanwhileGroup is not wired (#679 review)',
      (tester) async {
        final drafts = <FigureDraft>[
          FigureDraft(
            meanwhileSides: [
              FigureDraft(move: 'swing', params: {'beats': 8}),
              FigureDraft(move: 'allemande', params: {'beats': 8}),
            ],
          )..params['beats'] = 16,
        ];
        await _pump(tester, drafts, wireMeanwhile: false);
        await _openFigure(tester, 0);

        await tester.tap(find.byKey(const ValueKey('figure-0-side-1-remove')));
        await tester.pumpAndSettle();

        // No dedicated collapse callback wired — the widget falls back to
        // converting the group draft in place into the remaining side rather
        // than silently no-op-ing on the remove tap.
        expect(drafts, hasLength(1));
        expect(drafts.single.isMeanwhileGroup, isFalse);
        expect(drafts.single.move, 'swing');
        expect(drafts.single.meanwhileSides, isNull);
      },
    );

    testWidgets('cap enforcement: the add-side control disappears at 6 sides '
        'in favor of an inline maximum message', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(
          meanwhileSides: [
            for (var i = 0; i < 6; i++)
              FigureDraft(move: 'swing', params: {'beats': 8}),
          ],
        )..params['beats'] = 8,
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);

      expect(find.byKey(const ValueKey('figure-0-add-side')), findsNothing);
      expect(
        find.byKey(const ValueKey('figure-0-meanwhile-cap')),
        findsOneWidget,
      );

      // Defensive: toFigure() never throws even if state somehow exceeded
      // the cap — the model boundary is a last resort, not the primary guard.
      expect(drafts.single.toFigure()!.subFigures, hasLength(6));
    });

    testWidgets('modifier cap uses ordered-child wording', (tester) async {
      final drafts = <FigureDraft>[
        FigureDraft(
          modifierFigures: [
            for (var i = 0; i < kMaxMeanwhileSides; i++)
              FigureDraft(move: 'swing', params: {'beats': 8}),
          ],
        )..params['beats'] = 8,
      ];
      await _pump(tester, drafts);
      await _openFigure(tester, 0);

      expect(find.byKey(const ValueKey('figure-0-add-side')), findsNothing);
      expect(
        find.byKey(const ValueKey('figure-0-modifier-cap')),
        findsOneWidget,
      );
      expect(
        find.text('Maximum of 6 ordered modifier figures.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'flat-only: a meanwhile side never offers its own "group with next" '
      'affordance',
      (tester) async {
        final drafts = <FigureDraft>[
          FigureDraft(
            meanwhileSides: [
              FigureDraft(move: 'swing', params: {'beats': 8}),
              FigureDraft(move: 'allemande', params: {'beats': 8}),
            ],
          )..params['beats'] = 8,
        ];
        await _pump(tester, drafts);
        await _openFigure(tester, 0);

        // A side has no overflow "⋮" menu at all — the grouping affordance
        // only ever exists on the top-level `_FigureDraftCard` overflow menu.
        expect(
          find.byKey(const ValueKey('figure-0-side-0-group-with-next')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('figure-0-side-1-group-with-next')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'group-with-next is hidden on the last figure and when either row is '
      'already a group',
      (tester) async {
        final drafts = <FigureDraft>[
          FigureDraft(move: 'swing', params: {'beats': 8}),
          FigureDraft(
            meanwhileSides: [
              FigureDraft(move: 'allemande', params: {'beats': 8}),
              FigureDraft(move: 'balance', params: {'beats': 8}),
            ],
          )..params['beats'] = 8,
        ];
        await _pump(tester, drafts);

        // Row 0's next row (1) is already a group: no "group with next".
        await _openMenu(tester, 0);
        expect(
          find.byKey(const ValueKey('figure-0-group-with-next')),
          findsNothing,
        );
        // Close the menu before opening the next one.
        await _openMenu(tester, 0);

        // Row 1 (the group itself) is the last row: no "group with next".
        await _openMenu(tester, 1);
        expect(
          find.byKey(const ValueKey('figure-1-group-with-next')),
          findsNothing,
        );
      },
    );
  });

  // ---------------------------------------------------------------------------
  // Mixer partner-series gating (issue #732)
  // ---------------------------------------------------------------------------
  group('mixer partner-series tokens', () {
    // THE NON-NEGOTIABLE WIDGET TEST.
    //
    // A non-mixer dance whose figure already stores `nextPartners` as `who`
    // must not have that value rewritten when the editor opens.
    //
    // The hazard: FigureParamEditor._dropdown writes back to the draft via
    // addPostFrameCallback when `value ∉ selectable`. If `nextPartners` is
    // filtered out of the offered domain without retaining the stored value,
    // the reconciliation falls to the spec default (`partners` for swing),
    // `current != value` holds, and the write-back fires — silently destroying
    // transcribed choreography.
    //
    // Falsification of the write-back guard: remove `|| token == currentValue`
    // from offerableDancerSets (the naive version a future simplification would
    // produce). Verified: 5 core tests in offerable_dancer_sets_test.dart go red.
    //
    // Falsification of the threading: drop `mixer: widget.mixer` from
    // _buildParams (~line 1914). Verified: "nextPartners offered when mixer is
    // true" goes red (thread cut means `nextPartners` is never offered even in a
    // mixer). The write-back test passes the threading mutation because the
    // dance is non-mixer — `currentValue` retention still prevents write-back
    // at `mixer: false`; the threading matters for the offering, not the guard.
    // Both mutations tested; the test suite catches both hazards.
    testWidgets('stored nextPartners value is preserved on non-mixer dance '
        '(no write-back when value already in offered domain)', (tester) async {
      final draft = FigureDraft(
        move: 'swing',
        params: {'who': 'nextPartners', 'beats': 8},
      );
      await _pump(tester, [draft], mixer: false);
      await _openFigure(tester, 0);
      // Let any postFrameCallback write-backs fire.
      await tester.pumpAndSettle();

      expect(
        draft.params['who'],
        'nextPartners',
        reason:
            'opening the editor on a non-mixer dance must not rewrite a '
            'stored nextPartners value to the spec default',
      );
    });

    testWidgets('nextPartners offered when mixer is true', (tester) async {
      final draft = FigureDraft(move: 'swing', params: {'who': 'partners'});
      await _pump(tester, [draft], mixer: true);
      await _openFigure(tester, 0);
      // Open the who dropdown to see available options.
      await tester.tap(find.byKey(const ValueKey('figure-0-who')));
      await tester.pumpAndSettle();
      // displayToken → _humanize('nextPartners') → 'next partners'
      expect(find.text('next partners'), findsOneWidget);
    });

    testWidgets('nextPartners NOT offered when mixer is false and not stored', (
      tester,
    ) async {
      final draft = FigureDraft(move: 'swing', params: {'who': 'partners'});
      await _pump(tester, [draft], mixer: false);
      await _openFigure(tester, 0);
      await tester.tap(find.byKey(const ValueKey('figure-0-who')));
      await tester.pumpAndSettle();
      // displayToken → _humanize('nextPartners') → 'next partners'
      expect(find.text('next partners'), findsNothing);
    });

    testWidgets('partners (P1) always offered when mixer is false', (
      tester,
    ) async {
      final draft = FigureDraft(move: 'swing', params: {'who': 'role1s'});
      await _pump(tester, [draft], mixer: false);
      await _openFigure(tester, 0);
      await tester.tap(find.byKey(const ValueKey('figure-0-who')));
      await tester.pumpAndSettle();
      expect(find.text('partners'), findsWidgets);
    });
  });

  group('four-face-four relationships (#2907)', () {
    // Mutation caught: dropping `formationShape: widget.formationShape` from
    // the figure card's params (the threading), and the retention of a stored
    // value (the write-back guard), as for the mixer partner series above.
    Future<void> openWho(
      WidgetTester tester,
      FigureDraft draft,
      FormationShape? shape,
    ) async {
      await _pump(tester, [draft], formationShape: shape);
      await _openFigure(tester, 0);
      await tester.tap(find.byKey(const ValueKey('figure-0-who')));
      await tester.pumpAndSettle();
    }

    for (final shape in [
      FormationShape.fourFaceFour,
      FormationShape.threeFaceThree,
    ]) {
      testWidgets('offered in a ${shape.name}', (tester) async {
        await openWho(
          tester,
          FigureDraft(move: 'swing', params: {'who': 'partners'}),
          shape,
        );
        expect(find.text('opposite neighbors'), findsOneWidget);
        expect(find.text('trail buddies'), findsOneWidget);
      });
    }

    for (final shape in [FormationShape.dupleImproper, null]) {
      testWidgets('not offered in ${shape?.name ?? 'no formation'}', (
        tester,
      ) async {
        await openWho(
          tester,
          FigureDraft(move: 'swing', params: {'who': 'partners'}),
          shape,
        );
        expect(find.text('opposite neighbors'), findsNothing);
        expect(find.text('trail buddies'), findsNothing);
        // The v41 tokens that are not tied to a formation are offered.
        expect(find.text('fifth neighbors'), findsOneWidget);
      });
    }

    testWidgets('a stored one is kept in a duple improper', (tester) async {
      final draft = FigureDraft(
        move: 'swing',
        params: {'who': 'trailBuddies', 'beats': 8},
      );
      await _pump(tester, [
        draft,
      ], formationShape: FormationShape.dupleImproper);
      await _openFigure(tester, 0);
      await tester.pumpAndSettle();
      expect(draft.params['who'], 'trailBuddies');
    });
  });

  // #1830: at phone width the Add/Done buttons beside the free-text field left
  // it so narrow that the help below it was cut off with an ellipsis.
  testWidgets('free-text box shows its whole help at phone width', (
    tester,
  ) async {
    await _pump(
      tester,
      <FigureDraft>[],
      freeTextEntry: true,
      surfaceSize: const Size(360, 800),
    );
    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();

    final help = find.textContaining('Enter adds it');
    expect(help, findsOneWidget);
    final paragraph = tester.renderObject<RenderParagraph>(help);
    expect(paragraph.didExceedMaxLines, isFalse);
    // And the field keeps the width of the box: the buttons sit beneath it.
    final field = tester.getRect(
      find.byKey(const ValueKey('figure-free-text-field')),
    );
    final add = tester.getRect(
      find.byKey(const ValueKey('figure-free-text-submit')),
    );
    expect(add.top, greaterThanOrEqualTo(field.bottom));
  });

  // October behaviour audit, AUTH-2, maintainer decision
  // AUTH-2-incomplete-rows = (b): a row Save leaves out says so on the row.
  testWidgets('a group Save leaves out is marked on its row (AUTH-2)', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    FigureDraft swing() =>
        FigureDraft(move: 'swing', params: {'who': 'neighbors', 'beats': 8});
    await _pump(tester, [
      swing(),
      FigureDraft(meanwhileSides: [swing(), FigureDraft()]),
      FigureDraft(),
    ]);
    const marker = 'Not complete, so Save leaves it out.';

    expect(find.byKey(const ValueKey('figure-1-incomplete')), findsOneWidget);
    expect(find.text(marker), findsOneWidget);
    // A complete row, and a blank one that has nothing to lose, are not.
    expect(find.byKey(const ValueKey('figure-0-incomplete')), findsNothing);
    expect(find.byKey(const ValueKey('figure-2-incomplete')), findsNothing);
    // Read out with the row, whose label covers what it shows.
    expect(
      tester.getSemantics(find.byKey(const ValueKey('figure-1-summary'))).label,
      contains(marker),
    );
    handle.dispose();
  });

  // AUTH-1: a group inside a group is drawn by a list of its own, whose Move
  // boxes must still be reached by what settles the enclosing list's.
  testWidgets('closing a row settles a Move box in a group nested inside it '
      '(AUTH-1)', (tester) async {
    final side = FigureDraft(move: 'swing', params: {'beats': 8});
    final nested = FigureDraft(
      meanwhileSides: [
        side,
        FigureDraft(move: 'roll_away', params: {'beats': 8}),
      ],
    )..params['beats'] = 8;
    final modifier = FigureDraft(
      modifierFigures: [
        nested,
        FigureDraft(move: 'orbit', params: {'beats': 8}),
      ],
    )..params['beats'] = 16;

    await _pump(tester, [modifier]);
    await _openFigure(tester, 0);
    await tester.tap(find.byKey(const ValueKey('figure-0-nested-0-0-summary')));
    await tester.pumpAndSettle();
    final box = find.byKey(
      const ValueKey('figure-0-nested-0-0-side-0-move-input'),
    );
    await tester.tap(box);
    await tester.enterText(box, 'star');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    expect(side.move, 'star');
  });
}
