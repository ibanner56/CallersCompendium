import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/color_schemes.dart';
import 'package:compendium_app/src/widgets/figure_line_view.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../figures_support.dart';
import '../support/announcements.dart';
import '../support/figure_lines.dart';
import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';
import '../support/test_repositories.dart';

/// Headings, comments and diagrams in the dance editor's figure list
/// (ADR-014 §3 and §7): their rows, their editors, the Add menu, and what is saved.
Future<CompendiumRepositories> _open(
  WidgetTester tester,
  Dance dance, {
  Size size = const Size(1200, 3600),
  double textScale = 1,
  Dialect? dialect,
}) async {
  await loadBundledFonts(tester);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  final repos = openTestRepositories();
  await repos.dances.create(dance);
  final active = ValueNotifier<Dialect>(dialect ?? Dialect.larksRobins);
  addTearDown(active.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      theme: AppTheme.fromScheme(AppColorSchemes.light),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(notifier: active, child: child!),
        ),
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            key: const ValueKey('open-editor'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<String>(
                builder: (_) => DanceEditorScreen(danceId: dance.id),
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

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

Future<void> _addLine(WidgetTester tester, FigureLineKind kind) async {
  await _tap(tester, 'figure-add');
  await _tap(tester, 'figure-add-${kind.name}');
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(_key(key), text);
  await tester.pumpAndSettle();
}

Future<List<Figure>> _save(
  WidgetTester tester,
  CompendiumRepositories repos,
  Dance dance,
) async {
  await tester.tap(_key('save-dance'));
  await tester.pumpAndSettle();
  return figuresOf((await repos.dances.getById(dance.id))!);
}

Future<void> _choose(WidgetTester tester, int row, String action) async {
  await _tap(tester, 'figure-$row-menu');
  await _tap(tester, 'figure-$row-$action');
}

/// The words of the row at [index], as a screen reader hears them.
String _heard(WidgetTester tester, int index) =>
    tester.getSemantics(_key('figure-$index-summary')).label;

/// The phrase label shown beside each row, or null for none.
List<String?> _labels(WidgetTester tester, int rows) => [
  for (var i = 0; i < rows; i++)
    switch (_key('figure-$i-label').evaluate()) {
      final found when found.isEmpty => null,
      final found => switch ((found.single.widget as Text).data) {
        '' => null,
        final label => label,
      },
    },
];

void main() {
  Dance blank() => paperLantern().copyWith(figures: [leadStep(24)]);

  group('adding', () {
    for (final (kind, field, said, words) in [
      (
        FigureLineKind.heading,
        'figure-1-text',
        'Added a heading.',
        '(empty heading)',
      ),
      (
        FigureLineKind.comment,
        'figure-1-text',
        'Added a comment.',
        '(empty comment)',
      ),
      (
        FigureLineKind.diagram,
        'figure-1-drawing',
        'Added a diagram.',
        '(empty diagram)',
      ),
    ]) {
      testWidgets(
        'a ${kind.name} from the Add menu opens ready to type, and is '
        'saved as one',
        (tester) async {
          final announcements = recordAnnouncements();
          final repos = await _open(tester, blank());
          await _addLine(tester, kind);
          expect(announcements, contains(said));
          expect(find.text(words), findsOneWidget);
          // Focused, so the first key typed is part of the line.
          expect(
            tester
                .widget<EditableText>(
                  find.descendant(
                    of: _key(field),
                    matching: find.byType(EditableText),
                  ),
                )
                .focusNode
                .hasFocus,
            isTrue,
          );
          // A picture's first space is part of it.
          final typed = kind == FigureLineKind.diagram
              ? ' W1  M2\n M1  W2'
              : 'Part 2\nmore softly';
          await _type(tester, field, typed);
          final figures = await _save(tester, repos, blank());
          expect(figures, [
            leadStep(24),
            kind == FigureLineKind.diagram
                ? diagramLine(typed)
                : figureLineOf(kind, text: typed),
          ]);
          expect(figures.last.countedBeats, 0);
        },
      );
    }

    testWidgets('a line left blank is not saved, and changes no count', (
      tester,
    ) async {
      final repos = await _open(tester, blank());
      for (final kind in FigureLineKind.values) {
        await _addLine(tester, kind);
      }
      expect(find.textContaining('incomplete'), findsNothing);
      expect(await _save(tester, repos, blank()), [leadStep(24)]);
    });

    testWidgets('undo takes an added line away', (tester) async {
      await _open(tester, blank());
      await _addLine(tester, FigureLineKind.heading);
      expect(_key('figure-1-summary'), findsOneWidget);
      await tester.tap(_key('undo-button'));
      await tester.pumpAndSettle();
      expect(_key('figure-1-summary'), findsNothing);
    });

    testWidgets('a list that is no dance\'s own offers none of them', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: FigureListEditor(
              drafts: [FigureDraft()],
              taxonomy: contraTaxonomy,
              phraseStructure: PhraseStructure.standard,
              onChanged: () {},
              onAdd: () {},
              onAddSequence: () async => null,
              onDelete: (_) {},
            ),
          ),
        ),
      );
      await _tap(tester, 'figure-add');
      expect(_key('figure-add-sequence'), findsOneWidget);
      for (final kind in FigureLineKind.values) {
        expect(_key('figure-add-${kind.name}'), findsNothing);
      }
    });
  });

  group('making one of a free-text row', () {
    Dance imported() => paperLantern().copyWith(
      figures: [
        leadStep(),
        customFigure(
          'All home',
          beats: 12,
          origin: CustomOrigin.importGap,
        ).copyWith(
          note: 'smile',
          walkthroughOverride: 'Wave to them.',
          progression: true,
        ),
        setStep(24),
      ],
    );

    for (final (kind, said) in [
      (FigureLineKind.heading, 'Made this a heading.'),
      (FigureLineKind.comment, 'Made this a comment.'),
    ]) {
      testWidgets('a ${kind.name} keeps its words, note and walkthrough '
          'step', (tester) async {
        final announcements = recordAnnouncements();
        final repos = await _open(tester, imported());
        final before = figuresOf(imported());
        await _choose(tester, 1, 'make-${kind.name}');
        expect(announcements, contains(said));
        // It isn't one that can be made one again, or carry the progression.
        await _tap(tester, 'figure-1-menu');
        for (final gone in [
          'make-heading',
          'make-comment',
          'toggle-progression',
        ]) {
          expect(_key('figure-1-$gone'), findsNothing);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        final made = figureLineOf(
          kind,
          text: 'All home',
        ).copyWith(note: 'smile; Wave to them.');
        expect(await _save(tester, repos, imported()), [
          before[0],
          made,
          before[2],
        ]);
        expect(made.customOrigin, CustomOrigin.userEntered);
      });
    }

    testWidgets('undo brings the row back', (tester) async {
      final repos = await _open(tester, imported());
      await _choose(tester, 1, 'make-heading');
      expect(_labels(tester, 3)[1], isNull);
      await tester.tap(_key('undo-button'));
      await tester.pumpAndSettle();
      expect(await _save(tester, repos, imported()), figuresOf(imported()));
    });

    testWidgets('is offered for free text alone', (tester) async {
      final own = customFigure('Chorus');
      await _open(
        tester,
        paperLantern().copyWith(
          figures: [
            leadStep(),
            // A use of one of the user's own figures.
            own.copyWith(
              params: {
                ...own.params,
                userFigureRefKey: 'mine',
                userFigureArgsKey: const <String, Object?>{},
                userFigureCheckKey: userFigureTextCheck('Chorus'),
              },
            ),
          ],
        ),
      );
      for (final row in [0, 1]) {
        await _tap(tester, 'figure-$row-menu');
        expect(_key('figure-$row-duplicate'), findsOneWidget);
        expect(_key('figure-$row-make-heading'), findsNothing);
        expect(_key('figure-$row-make-comment'), findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
    });
  });

  group('rows', () {
    testWidgets('have no count or phrase label, and a heading brings the label '
        'back for the step under it', (tester) async {
      await _open(tester, paperLantern());
      expect(_labels(tester, 8), [
        null, // Part 1
        'A1',
        null, // the comment
        null, // the rest of A1
        'A2',
        null, // Part 2
        null, // the diagram
        'A2',
      ]);
      expect(find.text('4 bars'), findsNWidgets(4));
      expect(find.textContaining(RegExp('^0 ')), findsNothing);
      expect(find.byType(FigureLineView), findsNWidgets(4));
    });

    testWidgets("a step's own label, and a passage left out of the count, "
        'label the rows as they do the dance page (ADR-014 §6)', (
      tester,
    ) async {
      final dance = paperLantern().copyWith(
        figures: [
          leadStep(24),
          leadStep().withStepMarks(uncounted: true, phraseLabel: '2nd A1'),
          setStep().withStepMarks(uncounted: true),
          headingLine('Part 2'),
          setStep(),
          leadStep(),
        ],
      );
      final repos = await _open(tester, dance);
      expect(_labels(tester, 6), [
        'A1',
        '2nd A1',
        null, // the same passage, still under its label
        null, // Part 2
        'A2', // the count goes on as if the passage weren't there
        null,
      ]);
      expect(find.textContaining('16 bars'), findsOneWidget);
      expect(find.textContaining('24 bars'), findsNothing);
      expect(await _save(tester, repos, dance), figuresOf(dance));
    });

    testWidgets('are named by what they are, and figures are numbered without '
        'them', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(
        tester,
        paperLantern().copyWith(
          figures: [...figuresOf(paperLantern()), diagramLine('a b')],
        ),
      );
      expect(_heard(tester, 0), 'Heading: Part 1. Row 1 of 9.');
      expect(_heard(tester, 1), contains('Figure 1 of 4'));
      expect(
        _heard(tester, 2),
        'Comment: Everyone is home.\nthe larks rest. Row 3 of 9.',
      );
      expect(_heard(tester, 3), contains('Figure 2 of 4'));
      expect(_heard(tester, 5), 'Heading: Part 2, note: slower. Row 6 of 9.');
      expect(_heard(tester, 6), 'Diagram: Where the lines stand. Row 7 of 9.');
      expect(_heard(tester, 7), contains('Figure 4 of 4'));
      expect(_heard(tester, 8), 'Diagram: a b. Row 9 of 9.');
      semantics.dispose();
    });

    testWidgets('open, move, copy and delete, each said by its kind', (
      tester,
    ) async {
      final announcements = recordAnnouncements();
      final repos = await _open(tester, paperLantern());
      final [part1, lead, comment, set, lead2, part2, diagram, last] =
          figuresOf(paperLantern());

      await _tap(tester, 'figure-0-summary');
      expect(announcements.last, 'Editing heading, Part 1.');
      await _tap(tester, 'figure-0-summary');
      expect(announcements.last, 'Collapsed heading.');
      await _tap(tester, 'figure-3-summary');
      expect(announcements.last, startsWith('Editing figure 2'));
      await _tap(tester, 'figure-3-summary');

      await _choose(tester, 2, 'duplicate');
      expect(announcements.last, 'Duplicated comment.');
      await _choose(tester, 0, 'delete');
      expect(announcements.last, 'Deleted heading. Undo available.');
      await _choose(tester, 5, 'move-down');

      expect(await _save(tester, repos, paperLantern()), [
        lead,
        comment,
        comment,
        set,
        lead2,
        diagram,
        part2,
        last,
      ]);
      expect(part1.lineText, 'Part 1');
    });

    testWidgets('leave a new figure its own number', (tester) async {
      final announcements = recordAnnouncements();
      await _open(tester, paperLantern());
      // Eight rows, of which four are figures.
      await _tap(tester, 'figure-add');
      await _tap(tester, 'figure-add-figure');
      expect(announcements.last, 'Added figure 5. Choose a move.');
    });

    testWidgets('are pasted as what they are', (tester) async {
      final announcements = recordAnnouncements();
      final repos = await _open(tester, paperLantern());
      final [part1, ...rest] = figuresOf(paperLantern());
      await _choose(tester, 0, 'cut');
      await _tap(tester, 'paste-end');
      expect(announcements.last, 'Moved to position 8 of 8.');
      // The control: a figure's own words.
      await _choose(tester, 0, 'cut');
      await _tap(tester, 'paste-end');
      expect(announcements.last, 'Figure pasted at position 8.');
      expect(await _save(tester, repos, paperLantern()), [
        ...rest.skip(1),
        part1,
        rest.first,
      ]);
    });

    testWidgets('a line with no words is opened by its kind alone', (
      tester,
    ) async {
      final announcements = recordAnnouncements();
      await _open(
        tester,
        paperLantern().copyWith(figures: [diagramLine('x o')]),
      );
      await _tap(tester, 'figure-0-summary');
      expect(announcements.last, 'Editing diagram.');
    });

    testWidgets('offer no progression and no grouping', (tester) async {
      await _open(tester, paperLantern());
      await _tap(tester, 'figure-2-menu');
      expect(_key('figure-2-delete'), findsOneWidget);
      for (final action in [
        'toggle-progression',
        'group-with-next',
        'group-with-next-sequence',
        'group-with-next-modifier',
      ]) {
        expect(_key('figure-2-$action'), findsNothing, reason: action);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      // A step in the same list has the first of them.
      await _tap(tester, 'figure-3-menu');
      expect(_key('figure-3-toggle-progression'), findsOneWidget);
    });
  });

  group('left out of the count (ADR-014 §5)', () {
    // Twice through the tune, with a second ending under a comment and a tag
    // under a heading of its own.
    Dance twoEndings() => paperLantern().copyWith(
      figures: [
        headingLine('Part 1'),
        leadStep(24),
        setStep(24),
        commentLine('The second time, end with:'),
        setStep(),
        diagramLine(samplePicture),
        leadStep().withStepMarks(uncounted: false, phraseLabel: 'Tag'),
        headingLine('Part 2'),
        leadStep(24),
        commentLine('Slower'),
        setStep(24),
      ],
    );

    String total(WidgetTester tester) =>
        (_key('figure-beats-total').evaluate().single.widget as Text).data!;

    /// Which rows say that they aren't counted.
    List<int> marked(WidgetTester tester) => [
      for (var i = 0; i < 11; i++)
        if (_key('figure-$i-not-counted').evaluate().isNotEmpty) i,
    ];

    testWidgets("a comment's figures in one action, to the next heading or "
        'comment', (tester) async {
      final said = recordAnnouncements();
      final repos = await _open(tester, twoEndings());
      expect(total(tester), '40 bars, 8 bars more than twice through the tune');
      await _tap(tester, 'figure-3-menu');
      expect(find.text('Leave the figures below out of the count'), findsOne);
      await _tap(tester, 'figure-3-set-uncounted');
      expect(said, contains('Left 2 figures out of the count.'));
      expect(marked(tester), [4, 6]);
      expect(total(tester), '32 bars, twice through the tune; 8 not counted');
      // The passage has the phrase's label again, and so has what follows it.
      expect(_labels(tester, 11), [
        null, // Part 1
        'A1',
        'A2',
        null, // The second time, end with:
        'A2',
        null, // the diagram
        'Tag',
        null, // Part 2
        'A1',
        null, // Slower
        'A2',
      ]);

      final before = figuresOf(twoEndings());
      expect(await _save(tester, repos, twoEndings()), [
        for (final (i, figure) in before.indexed)
          i == 4 || i == 6
              ? figure.withStepMarks(
                  uncounted: true,
                  phraseLabel: figure.phraseLabel,
                )
              : figure,
      ]);
    });

    testWidgets('one comment after another marks its own figures', (
      tester,
    ) async {
      await _open(
        tester,
        paperLantern().copyWith(
          figures: [
            leadStep(24),
            commentLine('The second time:'),
            setStep(),
            commentLine('The third time:'),
            setStep(),
          ],
        ),
      );
      await _choose(tester, 1, 'set-uncounted');
      expect(marked(tester), [2]);
      await _choose(tester, 3, 'set-uncounted');
      expect(marked(tester), [2, 4]);
    });

    testWidgets("a heading's, past the comments in it, and Undo counts them "
        'again', (tester) async {
      final repos = await _open(tester, twoEndings());
      await _choose(tester, 7, 'set-uncounted');
      expect(marked(tester), [8, 10]);
      await tester.tap(_key('undo-button'));
      await tester.pumpAndSettle();
      expect(marked(tester), isEmpty);
      expect(await _save(tester, repos, twoEndings()), figuresOf(twoEndings()));
    });

    testWidgets('and counted again from the same place', (tester) async {
      final said = recordAnnouncements();
      await _open(tester, twoEndings());
      // Marking the rest of a passage half marked comes first.
      await _tap(tester, 'figure-4-menu');
      expect(find.text('Leave this figure out of the count'), findsOne);
      await _tap(tester, 'figure-4-set-uncounted');
      expect(said, contains('Left 1 figure out of the count.'));
      expect(marked(tester), [4]);
      await _choose(tester, 3, 'set-uncounted');
      expect(marked(tester), [4, 6]);
      expect(said.last, 'Left 1 figure out of the count.');

      await _tap(tester, 'figure-3-menu');
      expect(find.text('Count the figures below again'), findsOne);
      await _tap(tester, 'figure-3-set-uncounted');
      expect(marked(tester), isEmpty);
      expect(said.last, 'Counted 2 figures again.');

      await _choose(tester, 4, 'set-uncounted');
      await _tap(tester, 'figure-4-menu');
      expect(find.text('Count this figure again'), findsOne);
      await _tap(tester, 'figure-4-set-uncounted');
      expect(marked(tester), isEmpty);
      expect(said.last, 'Counted 1 figure again.');
    });

    testWidgets('says how many figures, without the empty rows', (
      tester,
    ) async {
      final said = recordAnnouncements();
      await _open(
        tester,
        paperLantern().copyWith(
          figures: [leadStep(24), commentLine('The second time:'), setStep()],
        ),
      );
      await _tap(tester, 'figure-add');
      await _tap(tester, 'figure-add-figure');
      expect(_key('figure-3-menu'), findsOneWidget);
      await _choose(tester, 1, 'set-uncounted');
      // The empty row is left out too, for the figure it becomes.
      expect(marked(tester), containsAll([2]));
      expect(said.last, 'Left 1 figure out of the count.');

      // Another empty row leaves nothing more to mark.
      await _tap(tester, 'figure-add');
      await _tap(tester, 'figure-add-figure');
      expect(_key('figure-4-menu'), findsOneWidget);
      await _tap(tester, 'figure-1-menu');
      expect(find.text('Count the figures below again'), findsOneWidget);
      await _tap(tester, 'figure-1-set-uncounted');
      expect(marked(tester), isEmpty);
      expect(said.last, 'Counted 1 figure again.');
    });

    testWidgets('from the keyboard, with the focus back on the row', (
      tester,
    ) async {
      await _open(tester, twoEndings());
      final menu = find.descendant(
        of: _key('figure-3-menu'),
        matching: find.byIcon(Icons.more_vert),
      );
      await tester.ensureVisible(menu);
      Focus.of(tester.element(menu)).requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      final item = _key('figure-3-set-uncounted');
      expect(item, findsOneWidget);
      bool onItem() => tester
          .elementList(find.descendant(of: item, matching: find.byType(Text)))
          .any((element) => Focus.of(element).hasPrimaryFocus);
      for (var i = 0; i < 12 && !onItem(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
      }
      expect(onItem(), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(marked(tester), [4, 6]);
      // Enter opens the row that has the focus.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_key('figure-3-text'), findsOneWidget);
    });

    testWidgets('is said by a screen reader as part of the row', (
      tester,
    ) async {
      await _open(
        tester,
        paperLantern().copyWith(
          figures: [leadStep(24), leadStep(24).withStepMarks(uncounted: true)],
        ),
      );
      expect(_heard(tester, 0), isNot(contains('ounted')));
      expect(_heard(tester, 1), contains('Not counted.'));
      expect(find.text('not counted'), findsOneWidget);
    });

    testWidgets('is not offered where there is nothing to leave out', (
      tester,
    ) async {
      await _open(
        tester,
        paperLantern().copyWith(
          figures: [
            leadStep(24),
            headingLine('Part 2'),
            headingLine('Part 3'),
            diagramLine(samplePicture),
            leadStep(24),
            commentLine('All home'),
          ],
        ),
      );
      for (final (row, offered) in [
        (0, true),
        (1, false), // Part 3 follows it at once
        (2, true),
        (3, false), // a diagram is about no passage
        (5, false), // nothing below it
      ]) {
        await _tap(tester, 'figure-$row-menu');
        expect(_key('figure-$row-delete'), findsOneWidget);
        expect(
          _key('figure-$row-set-uncounted'),
          offered ? findsOneWidget : findsNothing,
          reason: 'row $row',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('keeps a figure from being grouped with one that is counted', (
      tester,
    ) async {
      await _open(
        tester,
        paperLantern().copyWith(
          figures: [
            leadStep(),
            leadStep().withStepMarks(uncounted: true),
            leadStep().withStepMarks(uncounted: true),
          ],
        ),
      );
      for (final (row, offered) in [(0, findsNothing), (1, findsOneWidget)]) {
        await _tap(tester, 'figure-$row-menu');
        for (final action in [
          'group-with-next',
          'group-with-next-sequence',
          'group-with-next-modifier',
        ]) {
          expect(_key('figure-$row-$action'), offered, reason: '$row $action');
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('and its label, taken off a group made from its move, stay off '
        'its figures', (tester) async {
      final repos = await _open(
        tester,
        paperLantern().copyWith(
          figures: [
            leadStep(24),
            leadStep().withStepMarks(uncounted: true, phraseLabel: 'Tag'),
          ],
        ),
      );
      await _tap(tester, 'figure-1-summary');
      await _type(tester, 'figure-1-move-input', 'modifier');
      await _tap(tester, 'figure-1-move-option-$modifierMove');
      await _type(tester, 'figure-1-phrase-label', '');
      await _choose(tester, 1, 'set-uncounted');
      await _choose(tester, 1, 'ungroup-container');
      expect(marked(tester), isEmpty);
      expect((await _save(tester, repos, paperLantern())).take(2), [
        leadStep(24),
        leadStep(),
      ]);
    });

    testWidgets('a total with no heading says it too, in bars or in beats', (
      tester,
    ) async {
      final tag = setStep().withStepMarks(uncounted: true);
      await _open(
        tester,
        paperLantern().copyWith(figures: [leadStep(24), leadStep(24), tag]),
      );
      expect(total(tester), endsWith('; 4 not counted'));
      expect(_key('figure-beats-warning'), findsNothing);
    });

    testWidgets("a free-form square's total does", (tester) async {
      await _open(
        tester,
        paperLantern().copyWith(
          form: DanceForm.square,
          freeForm: true,
          figures: [
            testFigure(move: 'circle', params: const {'beats': 16}),
            testFigure(
              move: 'circle',
              params: const {'beats': 8},
            ).withStepMarks(uncounted: true),
          ],
        ),
      );
      expect(total(tester), contains('16'));
      expect(total(tester), endsWith('; 8 not counted'));
    });

    testWidgets('fits a phone at twice the text size', (tester) async {
      await _open(
        tester,
        twoEndings(),
        size: const Size(360, 12000),
        textScale: 2,
      );
      await _choose(tester, 3, 'set-uncounted');
      await _tap(tester, 'figure-4-summary');
      expect(marked(tester), [4, 6]);
      expect(tester.takeException(), isNull);
    });
  });

  group("a figure's own phrase label (ADR-014 §6)", () {
    Dance plain() => paperLantern().copyWith(
      figures: [leadStep(24), leadStep(24), setStep(24)],
    );

    testWidgets('is typed in the open row, shown and saved', (tester) async {
      final repos = await _open(tester, plain());
      await _tap(tester, 'figure-1-summary');
      expect(find.text('Phrase label'), findsOneWidget);
      await _type(tester, 'figure-1-phrase-label', ' A3 ');
      // The tune has two phrases, and A3 takes no time of its own.
      expect(_labels(tester, 3), ['A1', 'A3', 'A1']);
      expect(await _save(tester, repos, plain()), [
        leadStep(24),
        leadStep(24).withStepMarks(uncounted: false, phraseLabel: 'A3'),
        setStep(24),
      ]);
    });

    testWidgets('is taken away by emptying it, and brought back by Undo', (
      tester,
    ) async {
      final dance = plain().copyWith(
        figures: [
          leadStep(24),
          leadStep(24).withStepMarks(uncounted: false, phraseLabel: 'A3'),
        ],
      );
      final repos = await _open(tester, dance);
      await _tap(tester, 'figure-1-summary');
      String typed() => tester
          .widget<EditableText>(
            find.descendant(
              of: _key('figure-1-phrase-label'),
              matching: find.byType(EditableText),
            ),
          )
          .controller
          .text;
      expect(typed(), 'A3');
      await _type(tester, 'figure-1-phrase-label', '');
      await tester.pump(const Duration(seconds: 2));
      expect(_labels(tester, 2), ['A1', 'A2']);
      await tester.tap(_key('undo-button'));
      await tester.pumpAndSettle();
      expect(_labels(tester, 2), ['A1', 'A3']);
      expect(typed(), 'A3');
      expect(await _save(tester, repos, dance), figuresOf(dance));
    });

    testWidgets('that is too long for its column is on a line of its own above '
        'the figure', (tester) async {
      await _open(
        tester,
        plain().copyWith(
          figures: [
            leadStep(
              24,
            ).withStepMarks(uncounted: false, phraseLabel: 'Introduction'),
            leadStep(24),
          ],
        ),
      );
      expect(_labels(tester, 2), ['Introduction', 'A2']);
      Rect label(int i) => tester.getRect(_key('figure-$i-label'));
      expect(label(0).height, label(1).height);
      final words = find.descendant(
        of: _key('figure-0-summary'),
        matching: find.textContaining('lead'),
      );
      expect(label(0).bottom, lessThanOrEqualTo(tester.getRect(words).top));
      // The control: one that fits is beside the figure.
      expect(label(1).left, lessThan(label(0).left));
    });

    testWidgets('is one line, as long as is stored', (tester) async {
      final repos = await _open(tester, plain());
      await _tap(tester, 'figure-1-summary');
      final long = 'Tag ' * 20;
      await _type(tester, 'figure-1-phrase-label', long);
      final saved = await _save(tester, repos, plain());
      expect(saved[1].phraseLabel, long.substring(0, 50).trim());
    });

    testWidgets('is a field of a group too, and not of what is in it', (
      tester,
    ) async {
      final dance = paperLantern().copyWith(
        figures: [
          Figure.sequence(
            figures: [
              Figure.meanwhile(figures: [leadStep(), setStep()], beats: 12),
              setStep(),
            ],
            beats: 24,
          ),
          headingLine('Part 2'),
        ],
      );
      final repos = await _open(tester, dance);
      await _tap(tester, 'figure-0-summary');
      expect(find.text('Phrase label'), findsOneWidget);
      await _type(tester, 'figure-0-phrase-label', 'A1 again');
      expect(_labels(tester, 1), ['A1 again']);
      await _tap(tester, 'figure-1-summary');
      // The heading's own editor.
      expect(_key('figure-1-text'), findsOneWidget);
      expect(find.text('Phrase label'), findsNothing);
      expect(
        (await _save(tester, repos, dance)).first,
        figuresOf(
          dance,
        ).first.withStepMarks(uncounted: false, phraseLabel: 'A1 again'),
      );
    });

    testWidgets('is not offered in a free-form dance, which shows none', (
      tester,
    ) async {
      await _open(
        tester,
        plain().copyWith(
          form: DanceForm.square,
          freeForm: true,
          figures: [
            testFigure(move: 'circle', params: const {'beats': 16}),
          ],
        ),
      );
      await _tap(tester, 'figure-0-summary');
      expect(_key('figure-0-move'), findsOneWidget);
      expect(find.text('Phrase label'), findsNothing);
    });
  });

  group('editing', () {
    testWidgets(
      'a heading has its words and a note, and nothing of a figure\'s',
      (tester) async {
        final repos = await _open(tester, paperLantern());
        await _tap(tester, 'figure-0-summary');
        expect(_key('figure-0-move-input'), findsNothing);
        expect(_key('figure-0-beats'), findsNothing);
        expect(find.text('Heading'), findsOneWidget);
        await _type(tester, 'figure-0-text', 'Part 1\nfirst time');
        final saved = await _save(tester, repos, paperLantern());
        expect(saved.first, headingLine('Part 1\nfirst time'));
        expect(saved.skip(1), figuresOf(paperLantern()).skip(1));
      },
    );

    testWidgets('role words are typed and shown in the reader\'s terms and '
        'saved in the app\'s, but never in a picture', (tester) async {
      final repos = await _open(
        tester,
        paperLantern(),
        dialect: Dialect.leadsFollows,
      );
      expect(find.textContaining('the leads rest'), findsOneWidget);
      await _tap(tester, 'figure-2-summary');
      await _type(tester, 'figure-2-text', 'the follows rest');
      await _tap(tester, 'figure-6-summary');
      await _type(tester, 'figure-6-text', 'leads up');
      await _type(tester, 'figure-6-drawing', ' leads  follows ');
      final saved = await _save(tester, repos, paperLantern());
      expect(saved[2], commentLine('the role2s rest'));
      expect(saved[6], diagramLine(' leads  follows ', caption: 'role1s up'));
    });

    testWidgets('a diagram with no caption opens with an empty caption field', (
      tester,
    ) async {
      final dance = paperLantern().copyWith(figures: [diagramLine('x o')]);
      final repos = await _open(tester, dance);
      await _tap(tester, 'figure-0-summary');
      final caption = tester.widget<TextField>(_key('figure-0-text'));
      expect(caption.controller!.text, isEmpty);
      // Nor can it be turned into a step or a group.
      expect(_key('figure-0-move-input'), findsNothing);
      await _type(tester, 'figure-0-drawing', 'o x');
      expect(await _save(tester, repos, dance), [diagramLine('o x')]);
    });

    testWidgets('clearing a caption leaves a picture alone, and clearing the '
        'picture a caption alone', (tester) async {
      final repos = await _open(tester, paperLantern());
      await _tap(tester, 'figure-6-summary');
      await _type(tester, 'figure-6-text', '');
      expect(find.text('Diagram'), findsNothing);
      expect(
        (await _save(tester, repos, paperLantern()))[6],
        diagramLine(samplePicture),
      );
      await tester.tap(_key('open-editor'));
      await tester.pumpAndSettle();
      await _tap(tester, 'figure-6-summary');
      await _type(tester, 'figure-6-drawing', '');
      await _type(tester, 'figure-6-text', 'All in lines');
      expect(
        (await _save(tester, repos, paperLantern()))[6],
        figureLineOf(FigureLineKind.diagram, text: 'All in lines'),
      );
    });

    testWidgets('typed a character at a time, a caption that starts with the '
        'word stored for none, and a picture down to its spaces, stay as '
        'typed', (tester) async {
      final repos = await _open(tester, paperLantern());
      await _tap(tester, 'figure-6-summary');
      String shown(String key) =>
          tester.widget<TextField>(_key(key)).controller!.text;
      const caption = 'Diagram of the hey';
      for (var i = 0; i <= caption.length; i++) {
        final typed = caption.substring(0, i);
        await _type(tester, 'figure-6-text', typed);
        expect(shown('figure-6-text'), typed);
      }
      for (final typed in ['    x', '    ', '    o']) {
        await _type(tester, 'figure-6-drawing', typed);
        expect(shown('figure-6-drawing'), typed);
      }
      final saved = await _save(tester, repos, paperLantern());
      expect(saved[6], diagramLine('    o', caption: caption));
    });

    testWidgets('a picture of spaces alone, and the word stored for no '
        'caption, are saved as none', (tester) async {
      final repos = await _open(tester, paperLantern());
      await _tap(tester, 'figure-6-summary');
      await _type(tester, 'figure-6-drawing', '    ');
      expect(
        (await _save(tester, repos, paperLantern()))[6],
        figureLineOf(
          FigureLineKind.diagram,
          text: figuresOf(paperLantern())[6].lineText,
        ),
      );
    });

    testWidgets('a picture is typed in the font it is shown in, unwrapped and '
        'uncorrected', (tester) async {
      await _open(tester, paperLantern(), size: const Size(390, 3600));
      await _tap(tester, 'figure-6-summary');
      final field = tester.widget<TextField>(_key('figure-6-drawing'));
      expect(field.style!.fontFamily, 'DejaVuSansMono');
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      expect(field.smartDashesType, SmartDashesType.disabled);
      expect(field.smartQuotesType, SmartQuotesType.disabled);
      final before = tester.getSize(_key('figure-6-drawing')).width;
      await _type(tester, 'figure-6-drawing', 'x' * 120);
      final state = tester.state<EditableTextState>(
        find.descendant(
          of: _key('figure-6-drawing'),
          matching: find.byType(EditableText),
        ),
      );
      // One row still, in a field that grew to hold it.
      final boxes = state.renderEditable.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 120),
      );
      expect(boxes.map((box) => box.top).toSet(), hasLength(1));
      expect(
        tester.getSize(_key('figure-6-drawing')).width,
        greaterThan(before),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a picture stops at the length Device Sync can send', (
      tester,
    ) async {
      final repos = await _open(tester, paperLantern());
      await _tap(tester, 'figure-6-summary');
      await _type(tester, 'figure-6-drawing', 'x' * kMaxDrawingLength);
      await _type(tester, 'figure-6-drawing', 'x' * (kMaxDrawingLength + 5));
      final saved = await _save(tester, repos, paperLantern());
      expect(saved[6].drawing, 'x' * kMaxDrawingLength);
    });

    testWidgets('a note is added as a figure\'s is', (tester) async {
      final repos = await _open(tester, paperLantern());
      await _tap(tester, 'figure-0-summary');
      await _tap(tester, 'figure-0-add-note');
      await _type(tester, 'figure-0-note', 'gently');
      expect(
        (await _save(tester, repos, paperLantern())).first,
        headingLine('Part 1', note: 'gently'),
      );
    });

    testWidgets('fits a phone at twice the text size', (tester) async {
      await _open(
        tester,
        paperLantern(),
        size: const Size(360, 5200),
        textScale: 2,
      );
      for (final row in [0, 2, 6]) {
        await _tap(tester, 'figure-$row-summary');
        expect(tester.takeException(), isNull, reason: 'row $row');
      }
    });
  });
}
