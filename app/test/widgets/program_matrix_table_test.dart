import 'package:compendium_app/src/widgets/program_matrix_table.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/l10n_harness.dart';

void main() {
  final now = DateTime.utc(2026, 7, 13);

  Dance dance(
    String id,
    String title,
    List<Figure> figures, {
    Formation? formation,
  }) => Dance(
    id: id,
    title: title,
    figures: figures,
    createdAt: now,
    updatedAt: now,
    formation: formation ?? const Formation(FormationShape.dupleImproper),
  );

  // Figures carry realistic beats so phrase derivation (A1/A2/B1/B2…) is
  // meaningful: each figure fills one 16-beat phrase, so a dance's figures
  // occupy sequential phrases (figure 0 → A1, figure 1 → A2, …). This mirrors
  // real dances and keeps the same-figure-same-phrase collision check (#582)
  // from firing spuriously just because every beats-less figure would derive
  // to A1.
  Figure move(String id, [int beats = 16]) =>
      testFigure(move: id, params: {'beats': beats});
  Figure swing([String? who, int beats = 16]) =>
      testFigure(move: 'swing', params: {'who': ?who, 'beats': beats});
  Figure hey([String? length, int beats = 16]) =>
      testFigure(move: 'hey', params: {'length': ?length, 'beats': beats});

  Future<void> pump(
    WidgetTester tester, {
    required List<Dance> dances,
    ProgramMatrix? matrix,
    int omittedFreeTextCount = 0,
    Set<String> altDanceIds = const {},
    Set<int>? altRowIndices,
    bool showAlternates = true,
    bool showPhrases = false,
    MatrixCollisionMode collisionMode = MatrixCollisionMode.exactBeats,
    List<int>? rowBlocks,
    List<String> blockLabels = const [],
    Dialect? dialect,
    List<int?>? sections,
    Set<String> hiddenColumns = const {},
    ValueChanged<String>? onHideColumn,
    double width = 1400,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,

        home: Scaffold(
          body: ProgramMatrixTable(
            matrix:
                matrix ??
                buildProgramMatrix(
                  dances,
                  sections: sections,
                  collisionMode: collisionMode,
                ),
            taxonomy: contraTaxonomy,
            dialect: dialect ?? Dialect.canonical,
            omittedFreeTextCount: omittedFreeTextCount,
            altDanceIds: altDanceIds,
            altRowIndices: altRowIndices,
            showAlternates: showAlternates,
            showPhrases: showPhrases,
            rowBlocks: rowBlocks,
            blockLabels: blockLabels,
            hiddenColumns: hiddenColumns,
            onHideColumn: onHideColumn,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders move column headers and dance row headers', (
    tester,
  ) async {
    await pump(
      tester,
      dances: [
        dance('d1', 'Butterfly', [swing(), move('balance')]),
        dance('d2', 'Broken Sixpence', [swing()]),
      ],
    );

    // Row headers (dance titles).
    expect(find.text('Butterfly'), findsOneWidget);
    expect(find.text('Broken Sixpence'), findsOneWidget);
    // Swing is split by role: a partner-swing column (shared) plus the
    // always-present neighbor-swing baseline.
    expect(find.text('partner swing'), findsOneWidget);
    expect(find.text('neighbor swing'), findsOneWidget);
    expect(find.text('balance'), findsOneWidget);
  });

  testWidgets('the hide-column eye is a full-size target at full contrast', (
    tester,
  ) async {
    await pump(
      tester,
      dances: [
        dance('d1', 'A', [swing(), move('balance')]),
      ],
      onHideColumn: (_) {},
    );

    final eye = find.byKey(const ValueKey('program-matrix-hide-column-0'));
    final size = tester.getSize(eye);
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));

    // Not faded at rest: nothing above it is a partly transparent Opacity.
    for (final opacity in tester.widgetList<Opacity>(
      find.ancestor(of: eye, matching: find.byType(Opacity)),
    )) {
      expect(opacity.opacity, 1.0);
    }
    for (final fade in tester.widgetList<FadeTransition>(
      find.ancestor(of: eye, matching: find.byType(FadeTransition)),
    )) {
      expect(fade.opacity.value, 1.0);
    }
    expect(
      IconTheme.of(
        tester.element(find.descendant(of: eye, matching: find.byType(Icon))),
      ).color,
      Theme.of(tester.element(eye)).colorScheme.onSurfaceVariant,
    );
  });

  testWidgets('renders split swing and hey headers present in the program', (
    tester,
  ) async {
    await pump(
      tester,
      dances: [
        dance('d1', 'A', [swing('role1s'), hey('full')]),
      ],
      dialect: Dialect.larksRobins,
    );

    // Baseline swing columns always render...
    expect(find.text('partner swing'), findsOneWidget);
    expect(find.text('neighbor swing'), findsOneWidget);
    // ...the present role split renders (dialect-aware role term)...
    expect(find.text('lark swing'), findsOneWidget);
    // ...and the present hey length renders (full only — no half baseline).
    expect(find.text('full hey'), findsOneWidget);
    expect(find.text('half hey'), findsNothing);
  });

  testWidgets('presence marks use an icon + semantics, not colour alone', (
    tester,
  ) async {
    await pump(
      tester,
      dances: [
        dance('d1', 'A', [swing(), move('balance')]),
        dance('d2', 'B', [move('balance'), swing()]),
      ],
    );

    // Three distinct shapes are in play so no state relies on colour alone:
    // a star for a move's program debut, a flag for a dance's own opening
    // figure (when not also a debut), and a check for any other present move.
    expect(find.byIcon(Icons.star), findsWidgets);
    expect(find.byIcon(Icons.flag_outlined), findsWidgets);
    expect(find.byIcon(Icons.check), findsWidgets);

    // A opens on a partner swing that also debuts here → star, both states.
    expect(
      find.bySemanticsLabel(
        "A, partner swing: present, introduced here, dance's first figure",
      ),
      findsOneWidget,
    );
    // balance debuts in A (mid-dance) → star, "introduced here" only.
    expect(
      find.bySemanticsLabel('A, balance: present, introduced here'),
      findsOneWidget,
    );
    // B opens on balance, but balance already debuted in A → flag only.
    expect(
      find.bySemanticsLabel("B, balance: present, dance's first figure"),
      findsOneWidget,
    );
    // B's partner swing is a plain repeat → check, "present".
    expect(find.bySemanticsLabel('B, partner swing: present'), findsOneWidget);
  });

  testWidgets('phrase mode shows ordered labels and preserves cell semantics', (
    tester,
  ) async {
    await pump(
      tester,
      dances: [
        dance('d1', 'A', [move('balance'), move('balance')]),
      ],
      showPhrases: true,
    );

    expect(find.text('A1, A2'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'A, balance: present, introduced here, dance\'s first figure, '
        'phrase(s): A1, A2',
      ),
      findsOneWidget,
    );
  });

  testWidgets('phrase mode uses labels in compact dance chips', (tester) async {
    await pump(
      tester,
      dances: [
        dance('d1', 'A', [move('balance'), move('balance')]),
      ],
      showPhrases: true,
      width: 360,
    );

    expect(find.text('A1, A2'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'A, formation: Improper, balance: present, introduced here, '
        'dance\'s first figure, phrase(s): A1, A2',
      ),
      findsOneWidget,
    );
  });

  for (final width in [1400.0, 360.0]) {
    testWidgets('phrase mode preserves unlabelled glyphs at $width', (
      tester,
    ) async {
      final matrix = ProgramMatrix(
        columns: const [
          MatrixColumn(moveId: 'balance', kind: MatrixColumnKind.known),
          MatrixColumn(moveId: customMove, kind: MatrixColumnKind.custom),
          MatrixColumn(
            moveId: 'test-compound',
            kind: MatrixColumnKind.compound,
          ),
        ],
        rows: [
          MatrixRow(
            danceId: 'd1',
            title: 'Unlabelled',
            firstMoveId: 'balance',
            presentMoveIds: {'balance', customMove, 'test-compound'},
          ),
        ],
        programDebutRowByMove: {
          'balance': 0,
          customMove: 0,
          'test-compound': 0,
        },
      );
      final labels = [
        for (final column in matrix.columns)
          matrixColumnLabel(column, contraTaxonomy, Dialect.canonical),
      ];
      List<String> cellLabels() => [
        for (final w in tester.widgetList<Semantics>(
          find.byWidgetPredicate(
            (w) =>
                w is Semantics &&
                (w.properties.label?.startsWith('Unlabelled,') ?? false) &&
                (w.properties.label?.contains(': present') ?? false),
          ),
        ))
          w.properties.label!,
      ];
      await pump(tester, dances: [], matrix: matrix, width: width);
      final before = cellLabels();
      expect(before, hasLength(3));
      await pump(
        tester,
        dances: [],
        matrix: matrix,
        showPhrases: true,
        width: width,
      );
      expect(cellLabels(), before);
      for (final label in labels) {
        final cell = find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              (w.properties.label?.startsWith('Unlabelled,') ?? false) &&
              (w.properties.label?.contains(', $label: present') ?? false),
        );
        expect(cell, findsOneWidget);
        expect(
          find.descendant(of: cell, matching: find.byIcon(Icons.star)),
          findsOneWidget,
        );
        expect(
          tester.widget<Semantics>(cell).properties.label,
          isNot(contains('phrase(s):')),
        );
      }
    });

    for (final mode in MatrixCollisionMode.values) {
      testWidgets(
        'phrase cues stay with their cell at $width under ${mode.name}',
        (tester) async {
          final semantics = tester.ensureSemantics();
          try {
            await pump(
              tester,
              dances: [
                dance('d1', 'A', [move('balance'), swing(), move('balance')]),
                dance('d2', 'B', [move('balance'), move('circle')]),
                dance('d3', 'C', [move('circle'), swing()]),
              ],
              altRowIndices: {2},
              sections: [1, 1, 2],
              collisionMode: mode,
              showPhrases: true,
              width: width,
            );
            final compact = width < 600;
            final collision = mode == MatrixCollisionMode.exactBeats
                ? 'shares beats with an adjacent dance'
                : 'repeats in the same phrase as an adjacent dance';
            String who(String title, int section) => compact
                ? '$title (${title == 'C' ? 'alternate dance, ' : ''}'
                      'section ${section == 1 ? '1st' : '2nd'}), formation: Improper'
                : title;
            void check(String label, String phrases, IconData? icon) {
              final cell = find.byWidgetPredicate(
                (w) => w is Semantics && w.properties.label == label,
              );
              expect(cell, findsOneWidget);
              expect(
                find.descendant(of: cell, matching: find.text(phrases)),
                findsOneWidget,
              );
              for (final mark in [
                Icons.report,
                Icons.star,
                Icons.flag_outlined,
                Icons.check,
              ]) {
                expect(
                  find.descendant(of: cell, matching: find.byIcon(mark)),
                  mark == icon ? findsOneWidget : findsNothing,
                );
              }
              final node = tester.getSemantics(cell);
              expect(node.label, label);
              expect(
                node.childrenCount,
                0,
                reason: 'Visible text/icons must not repeat the spoken facts',
              );
            }

            check(
              '${who('A', 1)}, balance: present, $collision, introduced here, '
                  "dance's first figure, phrase(s): A1, B1",
              'A1, B1',
              Icons.report,
            );
            check(
              '${who('A', 1)}, partner swing: present, introduced here, '
                  'phrase(s): A2',
              'A2',
              Icons.star,
            );
            check(
              '${who('C', 2)}, circle: present, '
                  "dance's first figure, phrase(s): A1",
              'A1',
              Icons.flag_outlined,
            );
            check(
              '${who('C', 2)}, partner swing: present, phrase(s): A2',
              'A2',
              null,
            );
            expect(tester.takeException(), isNull);
          } finally {
            semantics.dispose();
          }
        },
      );
    }

    testWidgets('phrase cues retain combined-program qualifiers at $width', (
      tester,
    ) async {
      await pump(
        tester,
        dances: [
          dance('d1', 'A', [move('balance'), move('balance')]),
          dance('d2', 'B', [move('balance')]),
        ],
        rowBlocks: [0, 1],
        blockLabels: ['Friday', 'Saturday'],
        showPhrases: true,
        width: width,
      );
      final compact = width < 600;
      final cell = find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            w.properties.label ==
                '${compact ? 'A, in Friday, formation: Improper' : 'A'}, '
                    'balance: present, shares beats with an adjacent dance, '
                    "introduced here, dance's first figure, phrase(s): A1, A2",
      );
      expect(cell, findsOneWidget);
      expect(
        find.descendant(of: cell, matching: find.text('A1, A2')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: cell, matching: find.byIcon(Icons.report)),
        findsOneWidget,
      );
      expect(find.text('Friday'), findsWidgets);
    });
  }

  testWidgets('debut star and dance-first flag land on the correct columns', (
    tester,
  ) async {
    await pump(
      tester,
      dances: [
        dance('d1', 'A', [swing('neighbors')]),
      ],
    );

    // The legend spells out the meaning of each shape in text.
    expect(find.text('Introduced here'), findsOneWidget);
    expect(find.text("Dance's first figure"), findsOneWidget);
    expect(find.text('Present'), findsOneWidget);
    expect(find.text('Shares beats with an adjacent dance'), findsOneWidget);
    // A opens with a neighbor swing → the neighbor split column is both its
    // program debut and its first figure; the partner baseline is not present.
    expect(
      find.bySemanticsLabel(
        "A, neighbor swing: present, introduced here, dance's first figure",
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('A, partner swing: not present'),
      findsOneWidget,
    );
  });

  testWidgets('header cells are flagged as semantic headers', (tester) async {
    await pump(
      tester,
      dances: [
        dance('d1', 'A', [swing()]),
      ],
    );

    expect(find.bySemanticsLabel('Move: partner swing'), findsOneWidget);
    expect(find.bySemanticsLabel('Dance: A'), findsOneWidget);
  });

  testWidgets('absent cell announces "not present"', (tester) async {
    await pump(
      tester,
      dances: [
        dance('d1', 'A', [swing()]),
        dance('d2', 'B', [move('balance')]),
      ],
    );
    // A has no balance; B has no swing (so the baseline partner-swing column is
    // absent for B).
    expect(find.bySemanticsLabel('A, balance: not present'), findsOneWidget);
    expect(
      find.bySemanticsLabel('B, partner swing: not present'),
      findsOneWidget,
    );
  });

  // #3121 F9 (maintainer: option A): a dance with no structured figures is
  // not transcribed, not "without" every move. Its row is marked, the mark is
  // in the legend, and its cells and row say so to a screen reader.
  group('a row with no structured figures (#3121 F9)', () {
    final dances = [
      dance('d1', 'A', [swing(), move('balance')]),
      dance('d2', 'Notes Only', const []),
    ];

    testWidgets('is marked in every cell and announced distinctly', (
      tester,
    ) async {
      await pump(tester, dances: dances);
      expect(
        find.bySemanticsLabel('Notes Only, balance: no structured figures'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Notes Only, balance: not present'),
        findsNothing,
      );
      expect(
        find.bySemanticsLabel('Dance: Notes Only, no structured figures'),
        findsOneWidget,
      );
      // One dash per move column on that row, and one in the legend.
      final columns = buildProgramMatrix(dances).columns.length;
      expect(
        find.byKey(const ValueKey('matrix-no-figures-mark')),
        findsNWidgets(columns),
      );
      expect(find.text('No structured figures'), findsOneWidget);
      // Positive control: a transcribed dance without a move is still "not
      // present", and its row is not marked.
      await pump(
        tester,
        dances: [
          dance('d1', 'A', [swing()]),
          dance('d2', 'B', [move('balance')]),
        ],
      );
      expect(find.bySemanticsLabel('A, balance: not present'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('matrix-no-figures-mark')),
        findsNothing,
      );
      expect(find.text('No structured figures'), findsNothing);
    });

    testWidgets('is listed in the compact view', (tester) async {
      await pump(tester, dances: dances, width: 400);
      expect(find.text('No structured figures'), findsWidgets);
      expect(
        find.bySemanticsLabel('Dance: Notes Only, no structured figures'),
        findsOneWidget,
      );
    });
  });

  testWidgets('empty matrix (no dances) shows the auto-fill empty state', (
    tester,
  ) async {
    await pump(tester, dances: const []);
    expect(find.text('No structured figures yet'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
  });

  testWidgets('empty matrix still notes omitted free-text slots', (
    tester,
  ) async {
    await pump(tester, dances: const [], omittedFreeTextCount: 3);
    expect(find.text('No structured figures yet'), findsOneWidget);
    expect(find.textContaining('3 free-text slots'), findsOneWidget);
  });

  testWidgets('omitted free-text slots are noted in a caption', (tester) async {
    await pump(
      tester,
      dances: [
        dance('d1', 'A', [swing()]),
      ],
      omittedFreeTextCount: 2,
    );
    expect(find.textContaining('2 free-text slots'), findsOneWidget);
  });

  testWidgets('alt dances are badged in the row header', (tester) async {
    await pump(
      tester,
      dances: [
        dance('d1', 'A', [swing()]),
        dance('d2', 'Alt Dance', [move('balance')]),
      ],
      altDanceIds: {'d2'},
    );
    expect(find.text('ALT'), findsOneWidget);
    expect(find.bySemanticsLabel('Alternate dance: Alt Dance'), findsOneWidget);
  });

  testWidgets('hiding alternates filters only alternate wide rows', (
    tester,
  ) async {
    await pump(
      tester,
      dances: [
        dance('d1', 'Primary', [swing()]),
        dance('d2', 'Alternate', [move('balance')]),
      ],
      altRowIndices: {1},
      showAlternates: false,
    );

    expect(find.text('Primary'), findsOneWidget);
    expect(find.text('Alternate'), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp(r'^Programming matrix: 1 dance by 3 moves')),
      findsOneWidget,
    );
  });

  testWidgets('alternate filtering uses row indexes, not dance ids', (
    tester,
  ) async {
    await pump(
      tester,
      dances: [
        dance('same', 'Primary', [swing()]),
        dance('same', 'Alternate', [swing()]),
      ],
      altDanceIds: {'same'},
      altRowIndices: {1},
      showAlternates: false,
    );

    expect(find.text('Primary'), findsOneWidget);
    expect(find.text('Alternate'), findsNothing);
  });

  testWidgets('column labels honour the active dialect', (tester) async {
    await pump(
      tester,
      dances: [
        dance('d1', 'A', [swing()]),
      ],
      dialect: Dialect(name: 'Test', moves: const {'swing': 'twirl'}),
    );
    expect(find.text('partner twirl'), findsOneWidget);
    expect(find.text('neighbor twirl'), findsOneWidget);
    expect(find.text('partner swing'), findsNothing);
  });

  group('formation column (#663)', () {
    testWidgets('pinned formation column shows each dance\'s formation', (
      tester,
    ) async {
      await pump(
        tester,
        dances: [
          dance('d1', 'A', [
            swing(),
          ], formation: const Formation(FormationShape.becketCw)),
          dance('d2', 'B', [swing()]),
        ],
      );

      // Static header (no tooltip, matching #662's removal).
      expect(find.text('Formation'), findsOneWidget);
      // Per-row formation labels.
      expect(find.text('Becket (CW)'), findsOneWidget);
      expect(find.text('Improper'), findsOneWidget);
      // Each cell carries its own semantics label, independent of the
      // adjacent row header.
      expect(
        find.bySemanticsLabel('A, formation: Becket (CW)'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('B, formation: Improper'), findsOneWidget);
    });

    testWidgets('formation free-text detail is appended to the label', (
      tester,
    ) async {
      await pump(
        tester,
        dances: [
          dance(
            'd1',
            'A',
            [swing()],
            formation: const Formation(
              FormationShape.other,
              detail: 'square set',
            ),
          ),
        ],
      );
      expect(find.textContaining('square set'), findsOneWidget);
    });
  });

  group('column-header tooltip removal (#662)', () {
    testWidgets('column headers have no tooltip — the label is the only text', (
      tester,
    ) async {
      await pump(
        tester,
        dances: [
          dance('d1', 'A', [swing(), move('balance')]),
        ],
      );

      // Scoped to the column-header cells specifically (rather than a
      // tree-wide `find.byType(Tooltip)`, which would also flag any
      // Tooltip legitimately added elsewhere in the matrix later): each
      // header label's own widget subtree has no Tooltip ancestor.
      for (final label in ['partner swing', 'neighbor swing', 'balance']) {
        expect(
          find.ancestor(of: find.text(label), matching: find.byType(Tooltip)),
          findsNothing,
        );
      }
    });

    testWidgets('header semantics label survives tooltip removal', (
      tester,
    ) async {
      await pump(
        tester,
        dances: [
          dance('d1', 'A', [swing()]),
        ],
      );

      // The accessible name was always sourced from the Semantics wrapper
      // above the (now-removed) Tooltip, not the Tooltip itself.
      expect(find.bySemanticsLabel('Move: partner swing'), findsOneWidget);
      expect(find.bySemanticsLabel('Move: neighbor swing'), findsOneWidget);
    });
  });

  group('header-strip scroll cue (#662)', () {
    Future<void> pumpAtWidth(
      WidgetTester tester, {
      required List<Dance> dances,
      required double width,
    }) async {
      await tester.binding.setSurfaceSize(Size(width, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: ProgramMatrixTable(
              matrix: buildProgramMatrix(dances),
              taxonomy: contraTaxonomy,
              dialect: Dialect.canonical,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    const rightCue = ValueKey('program-matrix-header-scroll-right');
    const leftCue = ValueKey('program-matrix-header-scroll-left');

    // Enough distinct moves that the header strip overflows even a
    // reasonably wide (but still tablet-range) surface.
    final manyMoveDances = [
      dance('d1', 'A', [
        swing(),
        move('balance'),
        move('do_si_do'),
        move('circle'),
        move('allemande'),
        move('star'),
        move('promenade'),
        move('right_left_through'),
        move('chain'),
        move('box_the_gnat'),
        move('california_twirl'),
        move('pass_through'),
        move('star_through'),
        move('poussette'),
        move('cross_trails'),
        hey('full'),
      ]),
    ];

    testWidgets('shows only the right cue when overflowing at rest', (
      tester,
    ) async {
      await pumpAtWidth(tester, dances: manyMoveDances, width: 700);

      expect(find.byKey(rightCue), findsOneWidget);
      expect(find.byKey(leftCue), findsNothing);
    });

    testWidgets(
      'right cue disappears and left cue appears once scrolled to the end',
      (tester) async {
        await pumpAtWidth(tester, dances: manyMoveDances, width: 700);

        await tester.drag(
          find.byKey(const ValueKey('program-matrix-body-h-scroll')),
          const Offset(-4000, 0),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(rightCue), findsNothing);
        expect(find.byKey(leftCue), findsOneWidget);
      },
    );

    testWidgets('neither cue shows when the matrix fits without overflow', (
      tester,
    ) async {
      await pumpAtWidth(
        tester,
        dances: [
          dance('d1', 'A', [swing()]),
        ],
        width: 1400,
      );

      expect(find.byKey(rightCue), findsNothing);
      expect(find.byKey(leftCue), findsNothing);
    });
  });

  group('phone-width compact view (< 600dp)', () {
    Future<void> pumpNarrow(
      WidgetTester tester, {
      required List<Dance> dances,
      int omittedFreeTextCount = 0,
      Set<String> altDanceIds = const {},
      Set<int>? altRowIndices,
      bool showAlternates = true,
      Dialect? dialect,
      List<int?>? sections,
      Set<String> hiddenColumns = const {},
    }) async {
      // A 360dp phone: below AppBreakpoints.compact (600), so the
      // wide scrolling grid is replaced by the condensed by-move view.
      await tester.binding.setSurfaceSize(const Size(360, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,

          home: Scaffold(
            body: ProgramMatrixTable(
              matrix: buildProgramMatrix(dances, sections: sections),
              taxonomy: contraTaxonomy,
              dialect: dialect ?? Dialect.canonical,
              omittedFreeTextCount: omittedFreeTextCount,
              altDanceIds: altDanceIds,
              altRowIndices: altRowIndices,
              showAlternates: showAlternates,
              hiddenColumns: hiddenColumns,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('surfaces moves that repeat across the set', (tester) async {
      await pumpNarrow(
        tester,
        dances: [
          dance('d1', 'A', [swing(), move('balance')]),
          dance('d2', 'B', [swing(), move('balance')]),
        ],
      );

      // The core insight is presented directly, grouped by move — no
      // horizontal scrolling needed to see what repeats.
      expect(find.text('Repeated moves'), findsOneWidget);

      // Each repeated move states how many of the set's dances use it...
      expect(
        find.bySemanticsLabel('Move: partner swing, used in 2 of 2 dances'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Move: balance, used in 2 of 2 dances'),
        findsOneWidget,
      );

      // ...and the per-dance table semantics are preserved on each chip. A
      // opens with the swing (its debut + first figure); B opens with it too
      // but the swing already debuted in A, so B carries the dance-first flag.
      // Both dances open with the partner swing at the identical beat span
      // (A1), so that move also collides under the default exact-beat mode
      // (#962; formerly phrase mode, #582).
      expect(
        find.bySemanticsLabel(
          "A, formation: Improper, partner swing: present, shares "
          "beats with an adjacent dance, introduced here, dance's "
          "first figure",
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          "B, formation: Improper, partner swing: present, shares "
          "beats with an adjacent dance, dance's first figure",
        ),
        findsOneWidget,
      );
      // balance debuts in A (mid-dance, phrase A2) and is a plain repeat in B —
      // also at the same beat span in both dances, so it collides too.
      expect(
        find.bySemanticsLabel(
          'A, formation: Improper, balance: present, shares beats '
          'with an adjacent dance, introduced here',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'B, formation: Improper, balance: present, shares beats '
          'with an adjacent dance',
        ),
        findsOneWidget,
      );
    });

    testWidgets('marks the debut of a repeated move with a star', (
      tester,
    ) async {
      await pumpNarrow(
        tester,
        dances: [
          // A opens on the swing (its debut + first figure); B opens on
          // balance, so the shared partner swing is B's second figure — present
          // but neither a debut nor B's first figure.
          dance('d1', 'A', [swing()]),
          dance('d2', 'B', [move('balance'), swing()]),
        ],
      );

      expect(find.text('Repeated moves'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          "A, formation: Improper, partner swing: present, introduced "
          "here, dance's first figure",
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('B, formation: Improper, partner swing: present'),
        findsOneWidget,
      );
      // The program debut is a distinct shape (star), not colour alone.
      expect(find.byIcon(Icons.star), findsWidgets);
    });

    testWidgets('notes when no moves repeat across the dances', (tester) async {
      await pumpNarrow(
        tester,
        dances: [
          dance('d1', 'A', [move('balance')]),
          dance('d2', 'B', [move('allemande')]),
        ],
      );

      expect(find.textContaining('No moves repeat'), findsOneWidget);
      expect(find.text('Repeated moves'), findsNothing);
      // Every move is still listed (nothing dropped) under "Used once".
      expect(find.text('Used once'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Move: balance, used in 1 of 2 dances'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Move: neighbor allemande, used in 1 of 2 dances',
        ),
        findsOneWidget,
      );
    });

    testWidgets('keeps the container table semantics for assistive tech', (
      tester,
    ) async {
      await pumpNarrow(
        tester,
        dances: [
          dance('d1', 'A', [swing()]),
          dance('d2', 'B', [swing()]),
        ],
      );
      // The announced move count reflects what the compact view actually shows
      // (the unused neighbor-swing baseline column is dropped), so the label
      // stays accurate for assistive tech.
      expect(
        find.bySemanticsLabel('Programming matrix: 2 dances by 1 move'),
        findsOneWidget,
      );
    });

    testWidgets('surfaces ALT dances in the chip label and badge', (
      tester,
    ) async {
      await pumpNarrow(
        tester,
        dances: [
          dance('d1', 'A', [swing()]),
          dance('d2', 'Alt Dance', [swing()]),
        ],
        altDanceIds: {'d2'},
      );
      // The alternate-slot distinction (only in the wide row header) is carried
      // into the compact chip's semantics and shown with the alt_route icon. A
      // opens the swing (its debut + first figure); Alt Dance opens it too but
      // after the debut, so it carries only the dance-first flag. Both open the
      // partner swing at the identical beat span (A1), so it also collides
      // under the default exact-beat mode (#962; formerly phrase mode, #582).
      expect(
        find.bySemanticsLabel(
          "Alt Dance (alternate dance), formation: Improper, partner "
          "swing: present, shares beats with an adjacent dance, "
          "dance's first figure",
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          "A, formation: Improper, partner swing: present, shares "
          "beats with an adjacent dance, introduced here, dance's "
          "first figure",
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.alt_route), findsWidgets);
    });

    testWidgets('hiding alternates updates compact move totals', (
      tester,
    ) async {
      await pumpNarrow(
        tester,
        dances: [
          dance('d1', 'Primary', [swing()]),
          dance('d2', 'Alternate', [swing()]),
        ],
        altRowIndices: {1},
        showAlternates: false,
      );

      expect(find.text('Alternate'), findsNothing);
      expect(
        find.bySemanticsLabel('Move: partner swing, used in 1 of 1 dances'),
        findsOneWidget,
      );
    });

    testWidgets(
      'hiding alternates excludes alternate-only moves from compact semantics',
      (tester) async {
        await pumpNarrow(
          tester,
          dances: [
            dance('d1', 'Primary', [swing()]),
            dance('d2', 'Alternate', [move('balance')]),
          ],
          altRowIndices: {1},
          showAlternates: false,
        );

        expect(
          find.bySemanticsLabel('Programming matrix: 1 dance by 1 move'),
          findsOneWidget,
        );
      },
    );

    testWidgets('shows the formation badge only for non-default formations', (
      tester,
    ) async {
      await pumpNarrow(
        tester,
        dances: [
          dance('d1', 'A', [
            swing(),
          ], formation: const Formation(FormationShape.becketCw)),
          dance('d2', 'B', [swing()]),
        ],
      );
      // Visual badge appears only for the atypical (non-duple-improper)
      // formation, keeping the common case's chip compact...
      expect(find.text('Becket (CW)'), findsOneWidget);
      expect(find.text('Improper'), findsNothing);
      // ...but screen readers always hear both dances' formation via the
      // chip's semantics, regardless of the visual shortcut.
      expect(
        find.bySemanticsLabel(
          "A, formation: Becket (CW), partner swing: present, shares "
          "beats with an adjacent dance, introduced here, dance's "
          "first figure",
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          "B, formation: Improper, partner swing: present, shares "
          "beats with an adjacent dance, dance's first figure",
        ),
        findsOneWidget,
      );
    });

    testWidgets('handles dances with no comparable moves', (tester) async {
      // Figure-less dances produce only the unused swing baseline columns, so
      // the compact view has nothing to list — it must say so plainly rather
      // than claim a move list that isn't there.
      await pumpNarrow(
        tester,
        dances: [dance('d1', 'A', const []), dance('d2', 'B', const [])],
      );
      expect(find.textContaining('no moves to compare'), findsOneWidget);
      expect(find.text('Repeated moves'), findsNothing);
      expect(find.text('Used once'), findsNothing);
      expect(
        find.bySemanticsLabel('Programming matrix: 2 dances by 0 moves'),
        findsOneWidget,
      );
    });

    testWidgets('still notes omitted free-text slots', (tester) async {
      await pumpNarrow(
        tester,
        dances: [
          dance('d1', 'A', [swing()]),
          dance('d2', 'B', [swing()]),
        ],
        omittedFreeTextCount: 2,
      );
      expect(find.textContaining('2 free-text slots'), findsOneWidget);
    });

    testWidgets('empty matrix still shows the auto-fill empty state', (
      tester,
    ) async {
      await pumpNarrow(tester, dances: const []);
      expect(find.text('No structured figures yet'), findsOneWidget);
    });
  });

  group('section badge', () {
    testWidgets('wide grid renders numbered badges with icon + text', (
      tester,
    ) async {
      await pump(
        tester,
        dances: [
          dance('d1', 'A', [move('balance')]),
          dance('d2', 'B', [move('balance')]),
        ],
        sections: const [1, 2],
      );

      // Icon + text (never colour alone), per WCAG 1.4.1.
      expect(find.text('1st'), findsOneWidget);
      expect(find.text('2nd'), findsOneWidget);
      expect(find.byIcon(Icons.looks_one_outlined), findsOneWidget);
      expect(find.byIcon(Icons.looks_two_outlined), findsOneWidget);

      // Screen-reader phrasing folds the section into the row header label.
      expect(find.bySemanticsLabel('Dance: A, section 1st'), findsOneWidget);
      expect(find.bySemanticsLabel('Dance: B, section 2nd'), findsOneWidget);
    });

    testWidgets('wide grid renders sections beyond second', (tester) async {
      await pump(
        tester,
        dances: [
          dance('d1', 'A', [move('balance')]),
          dance('d2', 'B', [move('balance')]),
          dance('d3', 'C', [move('balance')]),
          dance('d4', 'D', [move('balance')]),
          dance('d5', 'E', [move('balance')]),
          dance('d6', 'F', [move('balance')]),
        ],
        sections: const [1, 2, 3, 4, 5, 10],
      );

      expect(find.text('3rd'), findsOneWidget);
      expect(find.text('4th'), findsOneWidget);
      expect(find.text('5th'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
      expect(find.byIcon(Icons.looks_3_outlined), findsOneWidget);
      expect(find.byIcon(Icons.looks_4_outlined), findsOneWidget);
      expect(find.bySemanticsLabel('Dance: C, section 3rd'), findsOneWidget);
      expect(find.bySemanticsLabel('Dance: D, section 4th'), findsOneWidget);
      expect(find.bySemanticsLabel('Dance: E, section 5th'), findsOneWidget);
      expect(find.bySemanticsLabel('Dance: F, section 10'), findsOneWidget);
    });

    testWidgets('no badge when the program has no sections', (tester) async {
      await pump(
        tester,
        dances: [
          dance('d1', 'A', [move('balance')]),
          dance('d2', 'B', [move('balance')]),
        ],
      );

      expect(find.text('1st'), findsNothing);
      expect(find.text('2nd'), findsNothing);
      expect(find.bySemanticsLabel('Dance: A'), findsOneWidget);
    });

    testWidgets('compact view carries the section into chip semantics', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(360, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,

          home: Scaffold(
            body: ProgramMatrixTable(
              matrix: buildProgramMatrix(
                [
                  dance('d1', 'A', [swing(), move('balance')]),
                  dance('d2', 'B', [swing(), move('balance')]),
                ],
                sections: const [8, 9],
              ),
              taxonomy: contraTaxonomy,
              dialect: Dialect.canonical,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The dances are in different sections, so a break separates them and
      // the identical partner swing is not flagged as shared (GIG-8).
      expect(
        find.bySemanticsLabel(
          "A (section 8th), formation: Improper, partner swing: "
          "present, introduced here, dance's first figure",
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          "B (section 9th), formation: Improper, partner swing: "
          "present, dance's first figure",
        ),
        findsOneWidget,
      );
    });
  });

  group('same-figure collision glyph (#582; exact-beat default per #962)', () {
    // Steer a move into a phrase by padding the beats ahead of it (default
    // 4x16 structure: A1 0-15, A2 16-31, B1 32-47, B2 48-63). Every scenario
    // below gives the move an IDENTICAL beat span in both dances, so it
    // collides under the default exact-beat-overlap mode too (#962) — these
    // tests exercise the widget's collision-glyph rendering, not which
    // MatrixCollisionMode fired. A dedicated phrase-mode test below pins the
    // other ICU arm ("repeats in the same phrase…") for a case that collides
    // ONLY under MatrixCollisionMode.phrase.
    Figure fig(String id, int beats) => invalidTestFigure(
      move: id,
      params: {'beats': beats},
      reason:
          'callers pass arbitrary move ids, including ones outside the taxonomy, to steer a move into a given phrase',
    );

    testWidgets('flags both cells when a move repeats in the same phrase of an '
        'adjacent dance', (tester) async {
      await pump(
        tester,
        dances: [
          // balance lands in B1 (beat 32) in both dances; the fillers differ so
          // only balance collides.
          dance('d1', 'A', [fig('do_si_do', 32), fig('balance', 16)]),
          dance('d2', 'B', [fig('circle_left', 32), fig('balance', 16)]),
        ],
      );

      expect(find.byIcon(Icons.report), findsWidgets);
      // d1's balance is also its program debut for that move.
      expect(
        find.bySemanticsLabel(
          'A, balance: present, shares beats with an adjacent '
          'dance, introduced here',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'B, balance: present, shares beats with an adjacent '
          'dance',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'flags both cells under phrase mode when a move starts in the same '
      'phrase but does NOT beat-overlap (issue #962)',
      (tester) async {
        // balance spans [32,40) in d1 and [40,48) in d2 — both land in the B1
        // bucket (32-47) but their beat spans never overlap. This is #962's
        // motivating example: the default (exact-beat) mode must NOT flag it,
        // while phrase mode (opt-in) still does.
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              body: ProgramMatrixTable(
                matrix: buildProgramMatrix([
                  dance('d1', 'A', [fig('do_si_do', 32), fig('balance', 8)]),
                  dance('d2', 'B', [fig('do_si_do', 40), fig('balance', 8)]),
                ], collisionMode: MatrixCollisionMode.phrase),
                taxonomy: contraTaxonomy,
                dialect: Dialect.canonical,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.report), findsWidgets);
        expect(
          find.bySemanticsLabel(
            'A, balance: present, repeats in the same phrase as an adjacent '
            'dance, introduced here',
          ),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(
            'B, balance: present, repeats in the same phrase as an adjacent '
            'dance',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('does not flag the same move in a different phrase', (
      tester,
    ) async {
      await pump(
        tester,
        dances: [
          // balance in B1 (beat 32).
          dance('d1', 'A', [fig('do_si_do', 32), fig('balance', 16)]),
          // balance in A2 (beat 16) — a different phrase, so no collision.
          dance('d2', 'B', [fig('circle_left', 16), fig('balance', 16)]),
        ],
      );

      // The only release_alert icon is the legend key — no cell collides.
      expect(
        find.bySemanticsLabel(
          'A, balance: present, shares beats with an adjacent '
          'dance, introduced here',
        ),
        findsNothing,
      );
      expect(
        find.bySemanticsLabel(
          'B, balance: present, shares beats with an adjacent '
          'dance',
        ),
        findsNothing,
      );
      // d1's balance is a mid-dance debut (phrase B1); d2's balance neither
      // opens the dance nor debuts the move — plain "present" in both cases.
      expect(
        find.bySemanticsLabel('A, balance: present, introduced here'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('B, balance: present'), findsOneWidget);
    });

    testWidgets('compact view surfaces the collision on the dance chip', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(360, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: ProgramMatrixTable(
              matrix: buildProgramMatrix([
                dance('d1', 'A', [fig('do_si_do', 32), fig('balance', 16)]),
                dance('d2', 'B', [fig('circle_left', 32), fig('balance', 16)]),
              ]),
              taxonomy: contraTaxonomy,
              dialect: Dialect.canonical,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.report), findsWidgets);
      expect(
        find.bySemanticsLabel(
          'A, formation: Improper, balance: present, shares beats '
          'with an adjacent dance, introduced here',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'B, formation: Improper, balance: present, shares beats '
          'with an adjacent dance',
        ),
        findsOneWidget,
      );
    });
  });

  group('hide columns (#669)', () {
    testWidgets('tapping a column\'s hide glyph reports its id; hiding that id '
        'removes only that column\'s header and cells, leaving the rest '
        'correctly paired', (tester) async {
      String? hiddenId;
      final dances = [
        dance('d1', 'A', [swing(), move('balance')]),
        dance('d2', 'B', [move('balance'), swing()]),
      ];
      await pump(tester, dances: dances, onHideColumn: (id) => hiddenId = id);

      await tester.tap(find.byTooltip('Hide balance column'));
      await tester.pump();
      expect(hiddenId, isNotNull);

      // Re-pump with that id hidden — mirrors how the host screen reacts
      // to `onHideColumn` by adding the reported id to its own state.
      await pump(tester, dances: dances, hiddenColumns: {hiddenId!});

      expect(find.text('balance'), findsNothing);
      expect(
        find.bySemanticsLabel('A, balance: present, introduced here'),
        findsNothing,
      );
      // The other columns are unaffected and still correctly paired with
      // their own data — confirms columns are skipped by identity, not by
      // silently reindexing the remaining ones.
      expect(find.text('partner swing'), findsOneWidget);
      expect(find.text('neighbor swing'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          "A, partner swing: present, introduced here, dance's first figure",
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('B, partner swing: present'),
        findsOneWidget,
      );
    });

    testWidgets(
      'the announced dances-by-moves count drops when a column is hidden',
      (tester) async {
        final dances = [
          dance('d1', 'A', [swing()]),
          dance('d2', 'B', [swing()]),
        ];
        String? hiddenId;
        await pump(tester, dances: dances, onHideColumn: (id) => hiddenId = id);

        // Unlike the compact view, the wide grid counts every column
        // (partner + the always-emitted neighbor baseline), not just present
        // ones. The label's semantics node merges with the pinned Formation
        // header's ("#663) label as a descendant, so match by prefix.
        expect(
          find.bySemanticsLabel(
            RegExp('^Programming matrix: 2 dances by 2 moves'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byTooltip('Hide neighbor swing column'));
        await tester.pump();
        expect(hiddenId, isNotNull);

        await pump(tester, dances: dances, hiddenColumns: {hiddenId!});

        expect(
          find.bySemanticsLabel(
            RegExp('^Programming matrix: 2 dances by 1 move\\b'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'the compact (phone-width) view also respects an externally-supplied '
      'hidden set, though it has no hide UI of its own',
      (tester) async {
        String? hiddenId;
        final dances = [
          dance('d1', 'A', [swing(), move('balance')]),
          dance('d2', 'B', [move('balance')]),
        ];
        // Learn balance's stable column id from the wide view first —
        // the compact view has no per-column hide glyph, but shares the same
        // underlying columns from the same `buildProgramMatrix` call.
        await pump(tester, dances: dances, onHideColumn: (id) => hiddenId = id);
        await tester.tap(find.byTooltip('Hide balance column'));
        await tester.pump();
        expect(hiddenId, isNotNull);

        await tester.binding.setSurfaceSize(const Size(360, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              body: ProgramMatrixTable(
                matrix: buildProgramMatrix(dances),
                taxonomy: contraTaxonomy,
                dialect: Dialect.canonical,
                hiddenColumns: {hiddenId!},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Balance repeats across both dances, so absent the hide it would
        // show as a "repeated move" card — hidden, it shows nowhere.
        expect(find.text('balance'), findsNothing);
        expect(find.text('partner swing'), findsOneWidget);
      },
    );

    testWidgets(
      'the hide glyph is reachable without hovering: it is visible at rest '
      '(not hover-gated) and hit-testable without any pointer hover',
      (tester) async {
        await pump(
          tester,
          dances: [
            dance('d1', 'A', [swing()]),
          ],
          onHideColumn: (_) {},
        );

        final tooltipFinder = find.byTooltip('Hide partner swing column');
        expect(tooltipFinder, findsOneWidget);

        // At rest the glyph is not faded at all: touch users never trigger
        // hover, and a dimmed glyph fell to about 2:1 contrast.
        expect(
          find.ancestor(
            of: tooltipFinder,
            matching: find.byType(AnimatedOpacity),
          ),
          findsNothing,
        );

        // No hover was simulated above, yet the button is still tappable —
        // proving the affordance isn't hover-gated for interaction.
        await tester.tap(tooltipFinder);
        await tester.pump();
      },
    );
  });

  // UX4-3c: the chip's title was unflexed in a Row(min), so a long title ran
  // past the edge of a phone.
  testWidgets('a long dance title ellipsizes in the compact chip (UX4-3c)', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(
      tester,
      width: 360,
      dances: [
        dance('a', 'A Dance With An Extremely Long Title That Cannot Fit', [
          swing(),
        ]),
        dance('b', 'Short', [swing()]),
      ],
    );
    expect(tester.takeException(), isNull);
  });
}
