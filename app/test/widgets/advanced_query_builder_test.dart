import 'package:compendium_app/src/widgets/advanced_query_builder.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
import '../support/screen_size.dart';

// ---------------------------------------------------------------------------
// Minimal host that owns the mutable builder root and calls onChanged to
// rebuild — mirrors the Collection screen's usage.
// ---------------------------------------------------------------------------

class _Host extends StatefulWidget {
  const _Host({
    this.tagsUnavailableFor,
    this.allTagNames = const {},
    required this.root,
    required this.sectionLabels,
    required this.taxonomy,
    required this.dialect,
    required this.tags,
    this.onChanged,
    this.textScale = 1.0,
  });
  final double textScale;
  final String? tagsUnavailableFor;
  final Map<String, String> allTagNames;
  final BuilderGroup root;
  final List<Tag> tags;
  final VoidCallback? onChanged;
  final List<String> sectionLabels;
  final Taxonomy taxonomy;
  final Dialect dialect;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(widget.textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: AdvancedQueryBuilder(
            root: widget.root,
            taxonomy: widget.taxonomy,
            dialect: widget.dialect,
            sectionLabels: widget.sectionLabels,
            tags: widget.tags,
            tagsUnavailableFor: widget.tagsUnavailableFor,
            allTagNames: widget.allTagNames,
            onChanged: () {
              widget.onChanged?.call();
              setState(() {});
            },
          ),
        ),
      ),
    );
  }
}

Future<void> _pump(
  WidgetTester tester, {
  required BuilderGroup root,
  List<String> sectionLabels = const [],
  // Comfortably above ResponsiveAutocomplete's compact width/height
  // breakpoints (600/480) so the "has figure" move field's wide inline
  // overlay renders by default, matching every test written before that
  // field existed. Pass a narrow/short size (e.g. Size(360, 720)) to
  // exercise the sheet path instead.
  Size screenSize = const Size(900, 1600),
  // Defaults to the real taxonomy, which is what every test here wants.
  // Overridden by the facet param tests below, which want a controlled minimal
  // spec rather than whatever the live taxonomy happens to declare — they pin
  // how a kind + `choices` shape is presented, not which moves use it.
  Taxonomy? taxonomy,
  // Defaults to the app's own default dialect. Overridden by the labelling
  // tests, which assert the facet honours the user's role terminology.
  Dialect? dialect,
  // Empty by default: most tests here are about figures, and an empty list is
  // the state in which "Has tag" is not offered.
  List<Tag> tags = const [],
  VoidCallback? onChanged,
  double textScale = 1.0,
  String? tagsUnavailableFor,
  Map<String, String> allTagNames = const {},
}) async {
  await setScreenSize(tester, screenSize);
  await tester.pumpWidget(
    _Host(
      root: root,
      sectionLabels: sectionLabels,
      taxonomy: taxonomy ?? contraTaxonomy,
      dialect: dialect ?? Dialect.larksRobins,
      tags: tags,
      tagsUnavailableFor: tagsUnavailableFor,
      allTagNames: allTagNames,
      onChanged: onChanged,
      textScale: textScale,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  // -------------------------------------------------------------------------
  // "Has tag" row (#1412)
  // -------------------------------------------------------------------------

  group('a chosen figure of another form keeps its form\'s name', () {
    // As the suggestion that set it read (ADR-006): in a search over every
    // dance, contra's and ECD's "hand cast" and "circle" are told apart.
    for (final (move, label) in [
      ('ecd_hand_cast', 'hand cast · English (ECD)'),
      ('ecd_circle', 'circle · English (ECD)'),
      ('hand_cast', 'hand cast'),
      ('circle', 'circle'),
    ]) {
      testWidgets('$move reads "$label"', (tester) async {
        await _pump(
          tester,
          root: BuilderGroup(children: [BuilderFigure(move: move)]),
          taxonomy: shippedTaxonomies.anyForm,
          dialect: Dialect.canonical,
        );
        expect(find.text(label), findsOneWidget);
      });
    }
  });

  group('pass by and pass through (taxonomy v40)', () {
    // Mutation caught: offering the pass type on either, where `through` is
    // never stored and `by` is a pass by, so the leaf could never match.
    testWidgets('offers no pass type to narrow either by', (tester) async {
      for (final move in ['pass_through', 'pass_by']) {
        await _pump(
          tester,
          root: BuilderGroup(children: [BuilderFigure(move: move)]),
        );
        expect(find.text('Any pass type'), findsNothing, reason: move);
      }
      // Positive control: a pair param that is stored is still offered.
      await _pump(
        tester,
        root: BuilderGroup(children: [BuilderFigure(move: 'forward_and_back')]),
      );
      expect(find.text('Any formation'), findsOneWidget);
    });
  });

  group('a flag is searched yes or no (#2736)', () {
    // Mutation caught: no dropdown for a flag (the panel before this), or one
    // that stores anything but a bool.
    testWidgets('a roll away offers Any, Yes and No for its half sashay', (
      tester,
    ) async {
      var changes = 0;
      final figure = BuilderFigure(move: 'roll_away');
      await _pump(
        tester,
        root: BuilderGroup(children: [figure]),
        onChanged: () => changes++,
      );
      final key = ValueKey('param-${figure.id}-halfSashay');
      final dropdown = tester.widget<AppDropdownField<bool?>>(find.byKey(key));
      expect([for (final e in dropdown.entries) e.value], [null, true, false]);

      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No').last);
      await tester.pumpAndSettle();
      expect(figure.params['halfSashay'], isFalse);
      expect(changes, 1);

      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Any ').last);
      await tester.pumpAndSettle();
      expect(figure.params.containsKey('halfSashay'), isFalse);
    });

    // Mutation caught: an offered flag also listed as one no dropdown offers,
    // so a reopened search shows its dropdown and a notice besides.
    testWidgets('a stored bool reopens in its dropdown, with no notice', (
      tester,
    ) async {
      final figure = BuilderFigure(
        move: 'roll_away',
        params: {'halfSashay': false},
      );
      await _pump(tester, root: BuilderGroup(children: [figure]));
      final dropdown = tester.widget<AppDropdownField<bool?>>(
        find.byKey(ValueKey('param-${figure.id}-halfSashay')),
      );
      expect(dropdown.initialValue, isFalse);
      expect(find.byType(InputChip), findsNothing);
    });

    testWidgets('a stored flag that is not a bool is kept with a notice', (
      tester,
    ) async {
      final figure = BuilderFigure(
        move: 'roll_away',
        params: {'halfSashay': 'yes'},
      );
      await _pump(tester, root: BuilderGroup(children: [figure]));
      expect(
        find.byKey(ValueKey('param-${figure.id}-halfSashay')),
        findsNothing,
      );
      expect(find.byType(InputChip), findsOneWidget);
      expect(figure.params['halfSashay'], 'yes');
    });
  });

  group('long lines, listed as a move (taxonomy v39)', () {
    testWidgets('offers no formation to narrow it by', (tester) async {
      await _pump(
        tester,
        root: BuilderGroup(children: [BuilderFigure(move: 'long_lines')]),
      );
      expect(find.text('Any formation'), findsNothing);
    });

    testWidgets('picking long lines sets the row to long lines', (
      tester,
    ) async {
      final figure = BuilderFigure(move: 'swing');
      await _pump(tester, root: BuilderGroup(children: [figure]));

      final fieldKey = ValueKey('has-figure-${figure.id}-input');
      await tester.enterText(find.byKey(fieldKey), 'long lines');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(ValueKey('has-figure-${figure.id}-option-long_lines')),
      );
      await tester.pumpAndSettle();

      expect(figure.move, 'long_lines');
    });

    testWidgets('forward and back offers every formation but long lines', (
      tester,
    ) async {
      // A forward and back in long lines is stored as long lines, which a
      // forward and back leaf (matching the stored id) can never find.
      final figure = BuilderFigure(move: 'forward_and_back');
      await _pump(tester, root: BuilderGroup(children: [figure]));
      expect(find.text('Any formation'), findsOneWidget);
      final dropdown = tester.widget<AppDropdownField<String?>>(
        find.byKey(ValueKey('param-${figure.id}-formation')),
      );
      final values = [for (final item in dropdown.entries) item.value];
      expect(values, [
        null,
        for (final formation in forwardAndBackFormations)
          if (formation != 'longLines') formation,
      ]);
    });
  });

  group('"Has tag" row', () {
    final tags = [
      Tag(id: 't1', name: 'Smooth'),
      Tag(id: 't2', name: 'Energetic'),
    ];

    Future<void> openAddMenu(WidgetTester tester, BuilderGroup root) async {
      await tester.tap(find.byKey(ValueKey('add-menu-${root.id}')));
      await tester.pumpAndSettle();
    }

    testWidgets('the Add menu offers "Has tag" and adds an unpicked row', (
      tester,
    ) async {
      final root = BuilderGroup();
      await _pump(tester, root: root, tags: tags);

      await openAddMenu(tester, root);
      await tester.tap(find.text('Has tag'));
      await tester.pumpAndSettle();

      final row = root.children.single as BuilderTag;
      expect(row.tagId, isNull);
      expect(row.toFilter(), isNull, reason: 'an unpicked row is skipped');
      expect(find.byKey(ValueKey('tag-${row.id}')), findsOneWidget);
      expect(find.text('Choose a tag'), findsOneWidget);
    });

    testWidgets('a source with no tags: "Has tag" is greyed out and names it', (
      tester,
    ) async {
      final root = BuilderGroup();
      await _pump(
        tester,
        root: root,
        tags: tags,
        tagsUnavailableFor: 'ContraDB',
      );

      await openAddMenu(tester, root);

      expect(find.text('Has tag'), findsNothing);
      final entry = find.byKey(ValueKey('add-tag-unavailable-${root.id}'));
      expect(entry, findsOneWidget);
      expect(
        find.descendant(
          of: entry,
          matching: find.text('Has tag (not available on ContraDB)'),
        ),
        findsOneWidget,
      );
      expect(tester.widget<PopupMenuItem<String>>(entry).enabled, isFalse);

      await tester.tap(entry, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(root.children, isEmpty, reason: 'a disabled entry adds nothing');
    });

    testWidgets('greyed out even when the collection has no tags', (
      tester,
    ) async {
      final root = BuilderGroup();
      await _pump(tester, root: root, tagsUnavailableFor: 'ContraDB');
      await openAddMenu(tester, root);
      expect(
        find.byKey(ValueKey('add-tag-unavailable-${root.id}')),
        findsOneWidget,
      );
    });

    testWidgets('the Add menu does not offer "Has tag" with no tags', (
      tester,
    ) async {
      final root = BuilderGroup();
      await _pump(tester, root: root);

      await openAddMenu(tester, root);

      expect(find.text('Has figure'), findsOneWidget);
      expect(find.text('Has tag'), findsNothing);
    });

    testWidgets('picking a tag sets the model and fires onChanged', (
      tester,
    ) async {
      final row = BuilderTag();
      final root = BuilderGroup(children: [row]);
      var changes = 0;
      await _pump(tester, root: root, tags: tags, onChanged: () => changes++);

      await tester.tap(find.byKey(ValueKey('tag-${row.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Energetic').last);
      await tester.pumpAndSettle();

      expect(row.tagId, 't2');
      expect(changes, 1);
      expect((root.toFilter() as TagFilter).tagId, 't2');
    });

    testWidgets('two tag rows in an All group AND their tags', (tester) async {
      final a = BuilderTag(tagId: 't1');
      final b = BuilderTag();
      final root = BuilderGroup(children: [a, b]);
      await _pump(tester, root: root, tags: tags);

      await tester.tap(find.byKey(ValueKey('tag-${b.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Energetic').last);
      await tester.pumpAndSettle();

      final filter = root.toFilter();
      expect(filter, isA<AndFilter>());
      expect(
        [
          for (final c in (filter as AndFilter).children)
            (c as TagFilter).tagId,
        ],
        ['t1', 't2'],
      );
    });

    testWidgets('the remove button drops the row and fires onChanged', (
      tester,
    ) async {
      final row = BuilderTag(tagId: 't1');
      final root = BuilderGroup(children: [row]);
      var changes = 0;
      await _pump(tester, root: root, tags: tags, onChanged: () => changes++);

      await tester.tap(find.byKey(ValueKey('remove-${row.id}')));
      await tester.pumpAndSettle();

      expect(root.children, isEmpty);
      expect(changes, 1);
    });

    testWidgets('changed by #2325: a tag that is gone is kept and shown as '
        'missing, not cleared', (tester) async {
      // It used to be cleared from the model a frame later, which widened
      // the search with no sign. Now the row keeps asking for it, says so,
      // and the user removes the row or picks another tag.
      final row = BuilderTag(tagId: 'gone');
      final root = BuilderGroup(children: [row]);
      var changes = 0;
      await _pump(tester, root: root, tags: tags, onChanged: () => changes++);

      expect(tester.takeException(), isNull);
      expect(row.tagId, 'gone');
      expect((root.toFilter() as TagFilter?)?.tagId, 'gone');
      expect(changes, 0, reason: 'nothing changed the search behind its back');
      expect(
        find.descendant(
          of: find.byKey(ValueKey('tag-${row.id}')),
          matching: find.text('Not in your library'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(ValueKey('remove-${row.id}')));
      await tester.pumpAndSettle();
      expect(root.children, isEmpty);
      expect(changes, 1);
    });

    testWidgets('added by #2325: a loaded tag no dance carries yet keeps its '
        'name, and another tag can be picked over it', (tester) async {
      final row = BuilderTag(tagId: 'family');
      final root = BuilderGroup(children: [row]);
      await _pump(
        tester,
        root: root,
        tags: tags,
        allTagNames: const {'family': 'family'},
      );
      expect(row.tagId, 'family');
      expect(
        find.descendant(
          of: find.byKey(ValueKey('tag-${row.id}')),
          matching: find.text('family'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(ValueKey('tag-${row.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Energetic').last);
      await tester.pumpAndSettle();
      expect(row.tagId, 't2');
    });
  });

  // -------------------------------------------------------------------------
  // _ThenRow basic rendering
  // -------------------------------------------------------------------------

  group('"Any figure" on a figure row', () {
    testWidgets('the chip makes the row ask for any figure, and hides the '
        'move field and section', (tester) async {
      final row = BuilderFigure(move: 'swing', section: 'A1');
      final root = BuilderGroup(children: [row]);
      var changes = 0;
      await _pump(
        tester,
        root: root,
        sectionLabels: const ['A1'],
        onChanged: () => changes++,
      );
      expect(find.byKey(ValueKey('move-${row.id}')), findsOneWidget);

      await tester.tap(find.byKey(ValueKey('any-figure-${row.id}')));
      await tester.pumpAndSettle();

      expect(row.isAnyFigure, isTrue);
      expect(row.move, isNull, reason: 'the old move is dropped');
      expect(row.section, isNull);
      expect(changes, 1);
      expect(find.byKey(ValueKey('move-${row.id}')), findsNothing);
      expect(
        tester
            .widget<FilterChip>(find.byKey(ValueKey('any-figure-${row.id}')))
            .selected,
        isTrue,
      );
      expect((root.toFilter()! as FigureFilter).query, same(anyFigure));
    });

    testWidgets('tapping the chip again brings the move field back', (
      tester,
    ) async {
      final row = BuilderFigure(isAnyFigure: true);
      final root = BuilderGroup(children: [row]);
      await _pump(tester, root: root);
      expect(find.byKey(ValueKey('move-${row.id}')), findsNothing);

      await tester.tap(find.byKey(ValueKey('any-figure-${row.id}')));
      await tester.pumpAndSettle();

      expect(row.isAnyFigure, isFalse);
      expect(find.byKey(ValueKey('move-${row.id}')), findsOneWidget);
      expect(root.toFilter(), isNull, reason: 'no move chosen yet');
    });

    testWidgets('each side of a then has the chip', (tester) async {
      final root = BuilderGroup(children: [BuilderThen()]);
      await _pump(tester, root: root);
      expect(find.text('Any figure'), findsNWidgets(2));
    });
  });

  group('_ThenRow basic rendering', () {
    testWidgets('renders First / then / Later labels', (tester) async {
      final root = BuilderGroup(children: [BuilderThen()]);
      await _pump(tester, root: root);

      expect(find.text('First'), findsOneWidget);
      expect(find.text('then'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
    });

    testWidgets('each side shows "Group figures" button by default', (
      tester,
    ) async {
      final root = BuilderGroup(children: [BuilderThen()]);
      await _pump(tester, root: root);

      expect(find.text('Group figures'), findsNWidgets(2));
    });
  });

  // -------------------------------------------------------------------------
  // Grouping a then operand
  // -------------------------------------------------------------------------

  group('grouping a then operand', () {
    testWidgets('tapping "Group figures" on First side shows group editor', (
      tester,
    ) async {
      final thenNode = BuilderThen();
      final root = BuilderGroup(children: [thenNode]);
      await _pump(tester, root: root);

      // Tap the first "Group figures" button (the "First" side)
      final groupButtons = find.text('Group figures');
      await tester.tap(groupButtons.first);
      await tester.pumpAndSettle();

      // Group editor shows kind dropdown ("Any of") and "Add figure" button
      expect(find.text('of these figures'), findsOneWidget);
      expect(find.text('Add figure'), findsOneWidget);
      // The original figure is now inside the group — "Group figures" on that
      // side is gone; the other side (Later) still has it.
      expect(find.text('Group figures'), findsOneWidget);
    });

    testWidgets(
      'after grouping, fold produces ThenFilter with FigureOr-able before',
      (tester) async {
        final thenNode = BuilderThen(
          before: BuilderFigure(move: 'swing'),
          after: BuilderFigure(move: 'chain'),
        );
        final root = BuilderGroup(children: [thenNode]);
        await _pump(tester, root: root);

        // Tap the first "Group figures" (First side)
        await tester.tap(find.text('Group figures').first);
        await tester.pumpAndSettle();

        // The before side is now a BuilderFigureGroup wrapping 'swing'
        expect(thenNode.before, isA<BuilderFigureGroup>());
        final group = thenNode.before as BuilderFigureGroup;
        expect(group.children, hasLength(1));
        expect(group.children.single, isA<BuilderFigure>());

        // Fold still produces a valid ThenFilter because the group has one leaf
        final f = thenNode.toFilter();
        expect(f, isA<ThenFilter>());
        final tf = f as ThenFilter;
        // Single-child group unwraps → FigureLeaf (not FigureOr)
        expect(tf.before, isA<FigureLeaf>());
        expect((tf.before as FigureLeaf).move, 'swing');
      },
    );

    testWidgets('"Add figure" adds a second leaf to the group', (tester) async {
      final thenNode = BuilderThen(
        before: BuilderFigure(move: 'swing'),
        after: BuilderFigure(move: 'chain'),
      );
      final root = BuilderGroup(children: [thenNode]);
      await _pump(tester, root: root);

      await tester.tap(find.text('Group figures').first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add figure'));
      await tester.pumpAndSettle();

      final group = thenNode.before as BuilderFigureGroup;
      expect(group.children, hasLength(2));
    });
  });

  // -------------------------------------------------------------------------
  // Flattening back to single figure
  // -------------------------------------------------------------------------

  group('flatten group back to single figure', () {
    testWidgets('"Single figure" button appears only for a single-leaf group', (
      tester,
    ) async {
      final thenNode = BuilderThen(
        before: BuilderFigureGroup(
          kind: GroupKind.any,
          children: [BuilderFigure(move: 'swing')],
        ),
        after: BuilderFigure(move: 'chain'),
      );
      final root = BuilderGroup(children: [thenNode]);
      await _pump(tester, root: root);

      expect(find.text('Single figure'), findsOneWidget);
    });

    testWidgets('"Single figure" is absent for a multi-leaf group', (
      tester,
    ) async {
      final thenNode = BuilderThen(
        before: BuilderFigureGroup(
          kind: GroupKind.any,
          children: [
            BuilderFigure(move: 'swing'),
            BuilderFigure(move: 'balance'),
          ],
        ),
        after: BuilderFigure(move: 'chain'),
      );
      final root = BuilderGroup(children: [thenNode]);
      await _pump(tester, root: root);

      expect(find.text('Single figure'), findsNothing);
    });

    testWidgets('tapping "Single figure" reverts to a BuilderFigure', (
      tester,
    ) async {
      final figure = BuilderFigure(move: 'swing');
      final thenNode = BuilderThen(
        before: BuilderFigureGroup(kind: GroupKind.any, children: [figure]),
        after: BuilderFigure(move: 'chain'),
      );
      final root = BuilderGroup(children: [thenNode]);
      await _pump(tester, root: root);

      await tester.tap(find.text('Single figure'));
      await tester.pumpAndSettle();

      expect(thenNode.before, isA<BuilderFigure>());
      expect(thenNode.before, same(figure));
      // Group figures button returns
      expect(find.text('Group figures'), findsNWidgets(2));
    });
  });

  // -------------------------------------------------------------------------
  // Kind dropdown in the group editor
  // -------------------------------------------------------------------------

  group('group kind dropdown', () {
    testWidgets('kind dropdown shows All of / Any of / None of', (
      tester,
    ) async {
      final thenNode = BuilderThen(
        before: BuilderFigureGroup(kind: GroupKind.any, children: []),
        after: BuilderFigure(move: 'chain'),
      );
      final root = BuilderGroup(children: [thenNode]);
      await _pump(tester, root: root);

      // Open the kind dropdown
      final dropdown = find.byKey(
        ValueKey(
          'fig-group-kind-${(thenNode.before as BuilderFigureGroup).id}',
        ),
      );
      await tester.tap(dropdown);
      await tester.pumpAndSettle();

      expect(find.text('All of'), findsWidgets);
      expect(find.text('Any of'), findsWidgets);
      expect(find.text('None of'), findsWidgets);
    });

    testWidgets('changing kind to "all of" updates the model', (tester) async {
      final group = BuilderFigureGroup(kind: GroupKind.any, children: []);
      final thenNode = BuilderThen(
        before: group,
        after: BuilderFigure(move: 'chain'),
      );
      final root = BuilderGroup(children: [thenNode]);
      await _pump(tester, root: root);

      final dropdown = find.byKey(ValueKey('fig-group-kind-${group.id}'));
      await tester.tap(dropdown);
      await tester.pumpAndSettle();

      await tester.tap(find.text('All of').last);
      await tester.pumpAndSettle();

      expect(group.kind, GroupKind.all);
    });
  });

  // -------------------------------------------------------------------------
  // Remove a figure leaf inside a group
  // -------------------------------------------------------------------------

  group('removing a figure from a group', () {
    testWidgets('close button on a leaf removes it from the group', (
      tester,
    ) async {
      final leaf = BuilderFigure(move: 'swing');
      final group = BuilderFigureGroup(
        kind: GroupKind.any,
        children: [
          leaf,
          BuilderFigure(move: 'balance'),
        ],
      );
      final thenNode = BuilderThen(
        before: group,
        after: BuilderFigure(move: 'chain'),
      );
      final root = BuilderGroup(children: [thenNode]);
      await _pump(tester, root: root);

      await tester.tap(find.byKey(ValueKey('remove-fig-${leaf.id}')));
      await tester.pumpAndSettle();

      expect(group.children, hasLength(1));
      expect(group.children.single, isA<BuilderFigure>());
    });
  });

  // -------------------------------------------------------------------------
  // Narrow-mode "has figure" move field (issue #716): MoveTypeAheadField's
  // migration to ResponsiveAutocomplete, plus its new fieldKey capability.
  // -------------------------------------------------------------------------

  group('narrow-mode "has figure" move field (#716)', () {
    testWidgets(
      'on a narrow/short screen, picking a move from the keyboard-safe sheet '
      'updates the figure and closes the sheet, with the option fully '
      'visible above a simulated keyboard inset',
      (tester) async {
        final figure = BuilderFigure(move: 'swing');
        final thenNode = BuilderThen(
          before: figure,
          after: BuilderFigure(move: 'balance'),
        );
        final root = BuilderGroup(children: [thenNode]);
        await _pump(tester, root: root, screenSize: const Size(360, 720));

        final fieldKey = ValueKey('has-figure-${figure.id}-input');
        await tester.tap(find.byKey(fieldKey), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);

        // Simulate a software keyboard inset, as issue #716 describes.
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();

        await tester.enterText(find.byKey(fieldKey), 'chain');
        await tester.pumpAndSettle();

        final optionKey = ValueKey('has-figure-${figure.id}-option-chain');
        final option = find.byKey(optionKey);
        expect(option, findsOneWidget);
        final optionRect = tester.getRect(option);
        final screenHeight =
            tester.view.physicalSize.height / tester.view.devicePixelRatio;
        expect(optionRect.bottom, lessThanOrEqualTo(screenHeight - 300));

        await tester.tap(option);
        await tester.pumpAndSettle();

        expect(figure.move, 'chain');
        // Picking always closes the sheet (owner's Q1 decision, uniform
        // across all seven call sites).
        expect(find.byType(BottomSheet), findsNothing);
      },
    );

    testWidgets(
      'the wide layout is unaffected: no sheet opens and the inline overlay '
      'still filters/selects as before',
      (tester) async {
        final figure = BuilderFigure(move: 'swing');
        final thenNode = BuilderThen(
          before: figure,
          after: BuilderFigure(move: 'balance'),
        );
        final root = BuilderGroup(children: [thenNode]);
        await _pump(tester, root: root);

        final fieldKey = ValueKey('has-figure-${figure.id}-input');
        await tester.enterText(find.byKey(fieldKey), 'chain');
        await tester.pumpAndSettle();

        expect(find.byType(BottomSheet), findsNothing);
        final optionKey = ValueKey('has-figure-${figure.id}-option-chain');
        expect(find.byKey(optionKey), findsOneWidget);

        await tester.tap(find.byKey(optionKey));
        await tester.pumpAndSettle();

        expect(figure.move, 'chain');
      },
    );
  });

  _paramChoiceTests();
}

// ---------------------------------------------------------------------------
// The "has figure" param dropdowns: domain, and how it is presented
//
// `figureParamChoices` (compendium_core, `figure_param_domain.dart`) is the third
// consumer of the `ParamSpec.kind` + `ParamSpec.choices` contract, after the
// figure param editor and `ParamSpec.validate` (both taught the same rule by
// issue #726 / PR #736). It hardcoded the vocabulary for five kinds, so a spec
// that NARROWED its kind's domain got a search dropdown offering the values it
// had just excluded — a filter for a value the param cannot hold.
//
// Issue #741 then separated DOMAIN from SELECTABLE. `figureParamChoices` and
// `ParamSpec.validate` still report and accept the full domain, sentinel
// included — that contract is untouched — but the facet renders only the
// values a caller can meaningfully search for. The sentinel is dropped,
// because it sits directly below "Any <param>", reads like a synonym of it,
// and filters for the near-inverse set.
//
// These tests drive a synthetic single-move taxonomy so the spec under test is
// a controlled minimal one, rather than whatever the live taxonomy happens to
// declare today — the point is to pin how a given kind + `choices` shape is
// PRESENTED, which a real move would couple to unrelated taxonomy churn. Unit
// coverage of the pure functions is in `test/search/facet_param_choices_test.dart`
// and `test/search/facet_param_labels_test.dart`; the tests below exist because
// those functions are pure, so only a widget test proves a declared domain
// actually reaches the dropdown and round-trips into `BuilderFigure.params`.
//
// Every test here is prefixed with the role it plays:
//
//   `changed by #741:`  — a case whose behaviour the fix altered. Goes RED
//                         against the pre-fix widget.
//   `guards unchanged:` — behaviour the fix must leave exactly alone. Passes
//                         either way BY DESIGN; that is the point of it.
//
// The prefix is deliberately per-test rather than a tally in this header. The
// header used to enumerate ("the three tests below … two of them fail without
// the fix; the third …"), which pinned three separate counts to a list that
// grows. It was written for two tests, corrected to three, and would have been
// wrong again here — a count that gets corrected rather than removed is the
// same defect with its counter reset. A prefix is a question every new test has
// to answer, so it cannot silently fall out of date.
// ---------------------------------------------------------------------------

Taxonomy _taxonomyWithHandParam({required List<String>? choices}) => Taxonomy(
  version: 1,
  form: DanceForm.contra,
  moves: [
    MoveDef(
      id: 'wave',
      displayName: 'Wave',
      renderTemplate: '{move} {hand}',
      params: {
        'hand': ParamSpec(
          ParamKind.handedness,
          defaultValue: 'right',
          choices: choices,
        ),
      },
    ),
  ],
);

void _paramChoiceTests() {
  group('has-figure param dropdowns honour spec.choices', () {
    testWidgets('changed by #741: a sentinel in choices is NOT offered', (
      tester,
    ) async {
      // INVERTED from PR #746, which asserted the sentinel was offered and
      // round-tripped. The owner has since ruled it must never be selectable:
      // "As a user I don't want to see 'unspecified' as a drop-down option in
      // the search […] it's meaningless to a user in basically every scenario."
      //
      // The two adjacent options are near-inverses. "Any hand" declines to
      // filter and matches every wave; the sentinel filters FOR waves whose
      // source stated no hand, a drastically smaller set. Both read as "I'm not
      // specifying", with nothing to signal that one of them narrows.
      final figure = BuilderFigure(move: 'wave');
      final root = BuilderGroup(
        children: [BuilderThen(before: figure, after: BuilderFigure())],
      );
      await _pump(
        tester,
        root: root,
        taxonomy: _taxonomyWithHandParam(
          choices: const [...ParamVocab.sides, ParamVocab.unspecified],
        ),
      );

      await tester.tap(find.byKey(ValueKey('param-${figure.id}-hand')));
      await tester.pumpAndSettle();
      expect(find.text(ParamVocab.unspecified), findsNothing);
      // Nor under its human label — the point is that the concept is absent
      // here, not that the wording changed.
      expect(find.text('not stated'), findsNothing);
      // The rest of the domain is unaffected: this removes one option, it does
      // not disable the dropdown.
      expect(find.text('left'), findsWidgets);
      expect(find.text('right'), findsWidgets);
    });

    testWidgets(
      'guards unchanged: the sentinel stays in the DOMAIN the facet is handed',
      (tester) async {
        // Guards the boundary of the fix. `figureParamChoices` and
        // `ParamSpec.validate` are two of the three consumers of one domain
        // contract (#726 / #746) and must keep reporting/accepting the sentinel;
        // only the presentation edge filters it. Asserting this here, next to the
        // widget test above, is what stops a future "simplification" from
        // deleting the sentinel out of the domain and breaking the editor's
        // unstated state along with it.
        const spec = ParamSpec(
          ParamKind.handedness,
          defaultValue: 'right',
          choices: [...ParamVocab.sides, ParamVocab.unspecified],
        );
        expect(figureParamChoices(spec), contains(ParamVocab.unspecified));
        expect(spec.validate(ParamVocab.unspecified), isTrue);
        expect(
          figureParamSelectableChoices(figureParamChoices(spec)!),
          isNot(contains(ParamVocab.unspecified)),
        );
      },
    );

    testWidgets(
      'changed by #741: a param whose whole domain is the sentinel renders nothing',
      (tester) async {
        // Nothing left to pick, so the dropdown could only ever offer "Any hand"
        // — which is not a filter. An inert control is worse than no control.
        final figure = BuilderFigure(move: 'wave');
        final root = BuilderGroup(
          children: [BuilderThen(before: figure, after: BuilderFigure())],
        );
        await _pump(
          tester,
          root: root,
          taxonomy: _taxonomyWithHandParam(
            choices: const [ParamVocab.unspecified],
          ),
        );

        expect(find.byKey(ValueKey('param-${figure.id}-hand')), findsNothing);
      },
    );

    testWidgets(
      'guards unchanged: a narrowed domain does not offer the excluded value',
      (tester) async {
        final figure = BuilderFigure(move: 'wave');
        final root = BuilderGroup(
          children: [BuilderThen(before: figure, after: BuilderFigure())],
        );
        await _pump(
          tester,
          root: root,
          taxonomy: _taxonomyWithHandParam(choices: const ['right']),
        );

        await tester.tap(find.byKey(ValueKey('param-${figure.id}-hand')));
        await tester.pumpAndSettle();
        // `left` is in `ParamVocab.sides` but NOT in this param's domain, and
        // `ParamSpec.validate` rejects it — offering it would build a filter no
        // valid figure can match.
        expect(find.text('left'), findsNothing);
        expect(find.text('right'), findsWidgets);
      },
    );

    testWidgets(
      'guards unchanged: a spec without choices keeps the full fixed vocabulary',
      (tester) async {
        final figure = BuilderFigure(move: 'wave');
        final root = BuilderGroup(
          children: [BuilderThen(before: figure, after: BuilderFigure())],
        );
        await _pump(
          tester,
          root: root,
          taxonomy: _taxonomyWithHandParam(choices: null),
        );

        await tester.tap(find.byKey(ValueKey('param-${figure.id}-hand')));
        await tester.pumpAndSettle();
        expect(find.text('left'), findsWidgets);
        expect(find.text('right'), findsWidgets);
        // A real value still round-trips into the model as the canonical token.
        await tester.tap(find.text('left').last);
        await tester.pumpAndSettle();
        expect(figure.params['hand'], 'left');
      },
    );

    testWidgets(
      'changed by #2325: an out-of-domain stored value is kept, and shown '
      'with a notice the user can remove',
      (tester) async {
        // #741 made the DISPLAY never coerce such a value to "Any hand" while
        // `_cleanParams` still forwarded it into the compiled `FigureLeaf` (a
        // filter the user could neither see nor clear), and solved it by
        // removing the value from the MODEL after a frame. Once a saved
        // search can be opened, that removal is a silent drop: the panel
        // would run a broader search than the one the saved-search resolver
        // hands every other feature. So the value is kept, the compiled
        // query and the screen agree, and the user removes it explicitly.
        final figure = BuilderFigure(move: 'wave');
        figure.params['hand'] = ParamVocab.unspecified;
        final root = BuilderGroup(
          children: [BuilderThen(before: figure, after: BuilderFigure())],
        );
        var changes = 0;
        await _pump(
          tester,
          root: root,
          taxonomy: _taxonomyWithHandParam(
            choices: const [...ParamVocab.sides, ParamVocab.unspecified],
          ),
          onChanged: () => changes++,
        );

        expect(figure.params['hand'], ParamVocab.unspecified);
        expect(
          (figure.toFigureQuery() as FigureLeaf?)?.params,
          containsPair('hand', ParamVocab.unspecified),
        );
        expect(
          changes,
          0,
          reason: 'nothing changed the search behind its back',
        );
        // No dropdown reads "Any hand" over it; a notice names it instead.
        expect(find.byKey(ValueKey('param-${figure.id}-hand')), findsNothing);
        final notice = find.byKey(ValueKey('param-notice-${figure.id}-hand'));
        expect(notice, findsOneWidget);
        expect(
          find.descendant(
            of: notice,
            matching: find.textContaining('(not offered)'),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.descendant(of: notice, matching: find.byIcon(Icons.close)),
        );
        await tester.pumpAndSettle();
        expect(figure.params.containsKey('hand'), isFalse);
        expect(changes, 1);
      },
    );

    testWidgets(
      'added by #2325: a stored value of a param with nothing to pick is shown, '
      'not left applied behind an empty control',
      (tester) async {
        // The dropdown is left out when only the sentinel is in the domain.
        // That early return used to come before any check of the stored
        // value, so a stored sentinel filtered with no control at all.
        final figure = BuilderFigure(move: 'wave');
        figure.params['hand'] = ParamVocab.unspecified;
        final root = BuilderGroup(
          children: [BuilderThen(before: figure, after: BuilderFigure())],
        );
        await _pump(
          tester,
          root: root,
          taxonomy: _taxonomyWithHandParam(
            choices: const [ParamVocab.unspecified],
          ),
        );
        expect(figure.params['hand'], ParamVocab.unspecified);
        expect(
          find.byKey(ValueKey('param-notice-${figure.id}-hand')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'added by #2325: a stored param the move does not declare is kept and '
      'shown, not left applied with no control',
      (tester) async {
        // With no dropdown at all for the key, nothing used to show it while
        // the compiled leaf still carried it.
        final figure = BuilderFigure(move: 'wave');
        figure.params['spin'] = 'cw';
        final root = BuilderGroup(
          children: [BuilderThen(before: figure, after: BuilderFigure())],
        );
        await _pump(
          tester,
          root: root,
          taxonomy: _taxonomyWithHandParam(choices: null),
        );
        expect(figure.params['spin'], 'cw');
        expect(
          find.byKey(ValueKey('param-notice-${figure.id}-spin')),
          findsOneWidget,
        );
        // The declared param keeps its ordinary dropdown.
        expect(find.byKey(ValueKey('param-${figure.id}-hand')), findsOneWidget);
      },
    );
  });

  // -------------------------------------------------------------------------
  // Humanized, dialect-aware labels (issue #741)
  //
  // The facet used to render `Text(choice)` and interpolate the raw param key,
  // so it showed `role1s` and "Any meetTarget" while `FigureParamEditor` showed
  // "larks" and "meet target" for the very same spec. Both surfaces now go
  // through `figureParamChoiceLabel` / `figureParamKeyLabel`, so they cannot
  // drift again.
  // -------------------------------------------------------------------------
  group('has-figure param dropdowns are humanized and dialect-aware', () {
    testWidgets('facing star names its who parameter backing up', (
      tester,
    ) async {
      final figure = BuilderFigure(move: 'facing_star');
      await _pump(
        tester,
        root: BuilderGroup(
          children: [BuilderThen(before: figure, after: BuilderFigure())],
        ),
      );
      expect(find.text('Any backing up'), findsOneWidget);
      expect(find.text('Any backing up'), findsOneWidget);
    });

    /// A "hey"-shaped move: one dancerSet param carrying the sentinel, exactly
    /// like the shipped `hey.meetTarget`.
    Taxonomy taxonomyWithMeetTarget() => Taxonomy(
      version: 1,
      form: DanceForm.contra,
      moves: [
        MoveDef(
          id: 'hey',
          displayName: 'Hey',
          renderTemplate: '{move} {meetTarget}',
          params: {
            'meetTarget': ParamSpec(
              ParamKind.dancerSet,
              defaultValue: ParamVocab.unspecified,
              choices: const [
                'role1s',
                'role2s',
                // Multi-word on purpose: `neighbors` humanizes to itself, so an
                // assertion on it would pass with or without the fix.
                'prevNeighbors',
                ParamVocab.unspecified,
              ],
            ),
          },
        ),
      ],
    );

    Future<BuilderFigure> pumpHey(WidgetTester tester, Dialect dialect) async {
      final figure = BuilderFigure(move: 'hey');
      await _pump(
        tester,
        root: BuilderGroup(
          children: [BuilderThen(before: figure, after: BuilderFigure())],
        ),
        taxonomy: taxonomyWithMeetTarget(),
        dialect: dialect,
      );
      await tester.tap(find.byKey(ValueKey('param-${figure.id}-meetTarget')));
      await tester.pumpAndSettle();
      return figure;
    }

    testWidgets(
      'changed by #741: role tokens read in the larks/robins dialect',
      (tester) async {
        final figure = await pumpHey(tester, Dialect.larksRobins);
        expect(find.text('larks'), findsWidgets);
        expect(find.text('robins'), findsWidgets);
        // The raw canonical token is what the facet used to show.
        expect(find.text('role1s'), findsNothing);

        await tester.tap(find.text('larks').last);
        await tester.pumpAndSettle();
        // Display-only: storage stays canonical, so the compiled filter matches
        // regardless of which dialect the searcher happens to be using.
        expect(figure.params['meetTarget'], 'role1s');
      },
    );

    testWidgets(
      'changed by #741: the same tokens read in a gents/ladies dialect',
      (tester) async {
        // Gendered terms ship as a CUSTOM dialect, not a preset, so build one —
        // which also exercises the custom-dialect path rather than only presets.
        final gentsLadies = Dialect(
          name: 'Gents/Ladies',
          roles: const {
            'role1': RoleTerm('gent'),
            'role2': RoleTerm('lady', plural: 'ladies'),
          },
        );
        final figure = await pumpHey(tester, gentsLadies);
        expect(find.text('gents'), findsWidgets);
        expect(find.text('ladies'), findsWidgets);
        // The crux of the bug: two callers with different role terminology were
        // both shown `role1s`. Neither sees the other's word now.
        expect(find.text('larks'), findsNothing);
        expect(find.text('role1s'), findsNothing);

        await tester.tap(find.text('gents').last);
        await tester.pumpAndSettle();
        expect(figure.params['meetTarget'], 'role1s');
      },
    );

    testWidgets(
      'changed by #741: non-role dancer tokens are humanized, not left raw',
      (tester) async {
        await pumpHey(tester, Dialect.larksRobins);
        // Deliberately a MULTI-WORD token. `neighbors` would be a vacuous choice:
        // it humanizes to itself, so the assertion would pass against the old
        // `Text(choice)` too and could never fail.
        expect(find.text('prevNeighbors'), findsNothing);
        expect(find.text('prev neighbors'), findsWidgets);
      },
    );

    testWidgets(
      'changed by #741: the "Any" option names the param in human terms',
      (tester) async {
        await pumpHey(tester, Dialect.larksRobins);
        // "Any meetTarget" leaked an internal identifier into the UI. Since
        // #3120 (F29) the hey's meeting param is worded as a caller says it.
        expect(find.text('Any meetTarget'), findsNothing);
        expect(find.text('Any until meeting'), findsWidgets);
      },
    );

    testWidgets('a hey\'s ricochet filters name the dancers once the row\'s '
        'passes settle them (#3199)', (tester) async {
      final settled = BuilderFigure(move: 'hey')..params['pass1'] = 'role1s';
      final open = BuilderFigure(move: 'hey');
      await _pump(
        tester,
        root: BuilderGroup(
          children: [BuilderThen(before: settled, after: open)],
        ),
        dialect: Dialect.larksRobins,
      );
      Finder any(BuilderFigure figure, String dancers) => find.descendant(
        of: find.byKey(ValueKey('param-${figure.id}-rico1')),
        matching: find.text('Any $dancers, 1st time'),
      );
      expect(any(settled, 'larks ricochet'), findsOneWidget);
      expect(any(open, 'first pair ricochets'), findsOneWidget);
    });

    testWidgets('changed by #741: structural vocabulary is humanized too', (
      tester,
    ) async {
      // `direction` is not dialect vocabulary, so it takes the humanizer
      // branch — the same one the dance editor uses for these tokens.
      final figure = BuilderFigure(move: 'slide');
      await _pump(
        tester,
        root: BuilderGroup(
          children: [BuilderThen(before: figure, after: BuilderFigure())],
        ),
        taxonomy: Taxonomy(
          version: 1,
          form: DanceForm.contra,
          moves: [
            MoveDef(
              id: 'slide',
              displayName: 'Slide',
              renderTemplate: '{move} {dir}',
              params: {
                'dir': ParamSpec(
                  ParamKind.direction,
                  defaultValue: 'along',
                  choices: const ['along', 'rightDiagonal'],
                ),
              },
            ),
          ],
        ),
      );
      await tester.tap(find.byKey(ValueKey('param-${figure.id}-dir')));
      await tester.pumpAndSettle();
      expect(find.text('rightDiagonal'), findsNothing);
      expect(find.text('right diagonal'), findsWidgets);
    });
  });

  // UX4-3b: the group headers were a Row with an unflexed label, so at large
  // text the label pushed the row past the edge of a phone.
  group('group headers fit a phone at large text (UX4-3b)', () {
    testWidgets('condition group header at 360px, 2x text', (tester) async {
      final inner = BuilderGroup();
      final root = BuilderGroup(children: [inner]);
      await _pump(
        tester,
        root: root,
        screenSize: const Size(360, 900),
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byKey(ValueKey('remove-${inner.id}'))).right,
        lessThanOrEqualTo(360),
      );
    });

    testWidgets('figure group header at 360px, 2x text', (tester) async {
      final group = BuilderFigureGroup(
        kind: GroupKind.any,
        children: [BuilderFigure(move: 'swing')],
      );
      await _pump(
        tester,
        root: BuilderGroup(
          children: [BuilderThen(before: group, after: BuilderFigure())],
        ),
        screenSize: const Size(360, 900),
        textScale: 2.0,
      );
      // The leaf rows' own section dropdown overflows at 2x on a phone; that
      // is outside UX4-3b (group headers) and is tracked as a follow-up, so
      // only the header's controls are asserted here.
      while (tester.takeException() != null) {}
      for (final key in ['fig-group-kind-${group.id}', 'flatten-${group.id}']) {
        expect(
          tester.getRect(find.byKey(ValueKey(key))).right,
          lessThanOrEqualTo(360),
          reason: key,
        );
      }
    });
  });

  // U6: a leaf row's section dropdown was as wide as its longest label, so a
  // long section name pushed the row past the edge of a phone at large text.
  group('a leaf row fits a phone at large text (U6)', () {
    const longLabel =
        'An unusually long section label that a caller might type in';

    testWidgets('the section dropdown stays inside 360px at 2x text', (
      tester,
    ) async {
      final figure = BuilderFigure(move: 'swing', section: longLabel);
      await _pump(
        tester,
        root: BuilderGroup(children: [figure]),
        sectionLabels: const [longLabel, 'A'],
        screenSize: const Size(360, 900),
        textScale: 2.0,
      );

      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byKey(ValueKey('section-${figure.id}'))).right,
        lessThanOrEqualTo(360),
      );
    });

    testWidgets('the section dropdown keeps showing the chosen section', (
      tester,
    ) async {
      final figure = BuilderFigure(move: 'swing', section: 'A');
      await _pump(
        tester,
        root: BuilderGroup(children: [figure]),
        sectionLabels: const ['A', 'B'],
      );

      expect(
        find.descendant(
          of: find.byKey(ValueKey('section-${figure.id}')),
          matching: find.text('A'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a section no dance has still shows as the row\'s phrase '
        '(#2325)', (tester) async {
      // A saved search can name a phrase the collection no longer has; the
      // row still narrows the search by it, so it must not read as blank.
      final figure = BuilderFigure(move: 'swing', section: 'C1');
      await _pump(
        tester,
        root: BuilderGroup(children: [figure]),
        sectionLabels: const ['A', 'B'],
      );
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: find.byKey(ValueKey('section-${figure.id}')),
          matching: find.text('C1'),
        ),
        findsOneWidget,
      );
      expect(figure.section, 'C1');
    });
  });
}
