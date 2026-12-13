import 'package:compendium_app/src/data/aggressive_beats_update_scope.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_app/src/widgets/figure_param_editors.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n_harness.dart';

/// A group's own destination in the dance editor (ECD taxonomy v2, #2875):
/// offered only in an English dance (the maintainer's ruling of 13 December
/// 2026), with a `placeOf`'s dancers and a `custom` one's words beside it.
class _Host extends StatefulWidget {
  const _Host({required this.drafts, required this.taxonomy});

  final List<FigureDraft> drafts;
  final Taxonomy taxonomy;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  final _aggressive = ValueNotifier(false);

  @override
  void dispose() {
    _aggressive.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    localizationsDelegates: testLocalizationsDelegates,
    supportedLocales: testSupportedLocales,
    home: AggressiveBeatsUpdateScope(
      notifier: _aggressive,
      child: Scaffold(
        body: SingleChildScrollView(
          child: FigureListEditor(
            drafts: widget.drafts,
            taxonomy: widget.taxonomy,
            phraseStructure: PhraseStructure.standard,
            onChanged: () => setState(() {}),
            onAdd: () => setState(() => widget.drafts.add(FigureDraft())),
            onDelete: (d) => setState(() => widget.drafts.remove(d)),
          ),
        ),
      ),
    ),
  );
}

Future<void> _pumpOpen(
  WidgetTester tester,
  List<FigureDraft> drafts,
  Taxonomy taxonomy,
) async {
  const size = Size(1200, 2400);
  await tester.binding.setSurfaceSize(size);
  tester.view.physicalSize = size * tester.view.devicePixelRatio;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    return tester.binding.setSurfaceSize(null);
  });
  await tester.pumpWidget(_Host(drafts: drafts, taxonomy: taxonomy));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
  await tester.pumpAndSettle();
}

/// The group's editor for [paramKey], at the top level.
Finder _field(String paramKey) => find.byWidgetPredicate(
  (w) =>
      w is FigureParamEditor &&
      w.keyPrefix == 'figure-0-container' &&
      w.paramKey == paramKey,
);

Future<void> _set(WidgetTester tester, String paramKey, Object? value) async {
  tester.widget<FigureParamEditor>(_field(paramKey)).onChanged(value);
  await tester.pumpAndSettle();
}

FigureDraft _step(String move, Map<String, Object?> params) => FigureDraft(
  move: move,
  params: {'beats': 4, ...params},
  beatsTouched: true,
);

List<FigureDraft> _ecdGroup() => [
  FigureDraft(
    meanwhileSides: [
      _step('ecd_cast', {
        'who': ['ones'],
        'direction': 'down',
      }),
      _step('ecd_lead', {
        'who': ['twos'],
        'where': 'up',
      }),
    ],
  )..params['beats'] = 8,
];

void main() {
  final ecd = shippedTaxonomies.forForm(DanceForm.ecd);

  testWidgets('an English group takes a destination, shown after its line', (
    tester,
  ) async {
    final drafts = _ecdGroup();
    await _pumpOpen(tester, drafts, ecd);
    // Opening the editor stores nothing.
    expect(drafts.single.params.containsKey('destination'), isFalse);
    expect(_field('destination'), findsOneWidget);
    expect(_field(ecdDestinationOfParam), findsNothing);
    expect(_field(ecdDestinationTextParam), findsNothing);

    await _set(tester, 'destination', 'allImproper');
    final figure = drafts.single.toFigure()!;
    expect(containerDestinationOf(figure), 'allImproper');
    expect(
      FigureRenderer(ecd).render(figure, Dialect.canonical),
      'ones cast down while twos lead up, ending improper',
    );

    // Unstated again: nothing stored.
    await _set(tester, 'destination', ParamVocab.unspecified);
    expect(drafts.single.params.containsKey('destination'), isFalse);
  });

  testWidgets("placeOf's dancers and custom's words follow their value", (
    tester,
  ) async {
    final drafts = _ecdGroup();
    await _pumpOpen(tester, drafts, ecd);

    await _set(tester, 'destination', 'placeOf');
    expect(_field(ecdDestinationOfParam), findsOneWidget);
    await _set(tester, ecdDestinationOfParam, 'firstCorners');
    expect(drafts.single.params[ecdDestinationOfParam], 'firstCorners');

    await _set(tester, 'destination', 'custom');
    expect(_field(ecdDestinationOfParam), findsNothing);
    expect(drafts.single.params.containsKey(ecdDestinationOfParam), isFalse);
    expect(_field(ecdDestinationTextParam), findsOneWidget);
    await _set(tester, ecdDestinationTextParam, 'the middle of the set');
    expect(
      FigureRenderer(ecd).render(drafts.single.toFigure()!, Dialect.canonical),
      endsWith(', to the middle of the set'),
    );

    await _set(tester, 'destination', 'square');
    expect(drafts.single.params.containsKey(ecdDestinationTextParam), isFalse);
  });

  testWidgets('a contra group offers none', (tester) async {
    final drafts = [
      FigureDraft(
        meanwhileSides: [
          _step('allemande', {'who': 'role1s', 'hand': 'right'}),
          _step('orbit', {'who': 'role2s'}),
        ],
      )..params['beats'] = 8,
    ];
    await _pumpOpen(tester, drafts, contraTaxonomy);
    // The group's title field shows the group editor is open.
    expect(
      find.byKey(const ValueKey('figure-0-container-title')),
      findsOneWidget,
    );
    expect(_field('destination'), findsNothing);
  });

  testWidgets('a contra group that stores one shows it, so it can clear it', (
    tester,
  ) async {
    final drafts = [
      FigureDraft(
          meanwhileSides: [
            _step('allemande', {'who': 'role1s', 'hand': 'right'}),
            _step('orbit', {'who': 'role2s'}),
          ],
        )
        ..params['beats'] = 8
        ..params['destination'] = 'allImproper',
    ];
    await _pumpOpen(tester, drafts, contraTaxonomy);
    expect(_field('destination'), findsOneWidget);
    await _set(tester, 'destination', ParamVocab.unspecified);
    expect(drafts.single.params.containsKey('destination'), isFalse);
    expect(_field('destination'), findsNothing);
  });

  testWidgets('a value no choice offers is kept when the group is opened', (
    tester,
  ) async {
    final drafts = _ecdGroup()..single.params['destination'] = 'nowhereYet';
    await _pumpOpen(tester, drafts, ecd);
    expect(_field('destination'), findsOneWidget);
    expect(drafts.single.params['destination'], 'nowhereYet');
  });
  group('taking a group apart keeps where it ended', () {
    FigureDraft group() =>
        FigureDraft(
            meanwhileSides: [
              _step('ecd_cast', {
                'who': ['ones'],
                'direction': 'down',
              }),
              _step('ecd_lead', {
                'who': ['twos'],
                'where': 'up',
              }),
            ],
          )
          ..params['beats'] = 4
          ..params['destination'] = 'allImproper';

    List<FigureDraft> nestedIn() => [
      FigureDraft(
        sequenceFigures: [
          _step('ecd_set', {
            'who': ['ones'],
          }),
          group(),
        ],
      ),
    ];

    FigureListEditor nestedEditor(WidgetTester tester) =>
        tester.widget<FigureListEditor>(
          find.byWidgetPredicate(
            (w) => w is FigureListEditor && w.keyPrefix == 'figure-0-nested-1',
          ),
        );

    testWidgets('a host with no collapse of its own: the side left takes it', (
      tester,
    ) async {
      final drafts = [group()];
      await _pumpOpen(tester, drafts, ecd);
      await tester.tap(find.byKey(const ValueKey('figure-0-side-0-remove')));
      await tester.pumpAndSettle();
      final figure = drafts.single.toFigure()!;
      expect(figure.move, 'ecd_lead');
      expect(figure.params['destination'], 'allImproper');
    });

    testWidgets('ungrouping a nested group: its last step takes it', (
      tester,
    ) async {
      final drafts = nestedIn();
      await _pumpOpen(tester, drafts, ecd);
      final nested = drafts.single.containerChildren![1];
      nestedEditor(tester).onUngroupContainer!(nested);
      await tester.pumpAndSettle();
      final steps = drafts.single.toFigure()!.subFigures;
      expect(steps.map((f) => f.move), ['ecd_set', 'ecd_cast', 'ecd_lead']);
      expect(steps.last.params['destination'], 'allImproper');
    });

    testWidgets('collapsing a nested group: the side left takes it', (
      tester,
    ) async {
      final drafts = nestedIn();
      await _pumpOpen(tester, drafts, ecd);
      final nested = drafts.single.containerChildren![1];
      nestedEditor(tester).onCollapseMeanwhileGroup!(
        nested,
        nested.containerChildren!.first,
      );
      await tester.pumpAndSettle();
      final steps = drafts.single.toFigure()!.subFigures;
      expect(steps.map((f) => f.move), ['ecd_set', 'ecd_cast']);
      expect(steps.last.params['destination'], 'allImproper');
    });
  });
}
