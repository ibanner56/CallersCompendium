// The dance editor's "Add figures from text" sheet (#2326): several figure
// lines at once, each read as the Move box reads a typed line.
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/settings_keys.dart';
import 'package:compendium_app/src/data/shorthand_mappings_controller.dart';
import 'package:compendium_app/src/data/shorthand_mappings_scope.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_app/src/theme/app_spacing.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'figures_support.dart';
import 'support/announcements.dart';
import 'support/figure_lines.dart';
import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

final _now = DateTime.utc(2026, 1, 1);

/// Lines a caller might paste: a shorthand of their own (typed in another
/// case), a figure named in the active dialect, and ordinary figure lines.
const _lines = [
  'NS',
  '(8) long lines forward and back',
  '(8) follows chain',
  '(8) half hey',
  '(16) partner balance and swing',
  'circle left 3/4; turn alone',
];

Future<CompendiumRepositories> _repos({
  required bool freeText,
  DanceForm form = DanceForm.contra,
  String phraseStructure = '',
  List<Figure> figures = const [],
}) async {
  final repos = openTestRepositories();
  await repos.settings.set(kFreeTextEntryKey, freeText);
  await repos.dances.create(
    Dance(
      id: 'd1',
      title: 'Test',
      form: form,
      phraseStructure: phraseStructure,
      figures: figures,
      createdAt: _now,
      updatedAt: _now,
    ),
  );
  return repos;
}

Future<void> _pumpEditor(
  WidgetTester tester,
  CompendiumRepositories repos, {
  bool withShorthand = true,
}) async {
  await tester.binding.setSurfaceSize(const Size(1200, 3600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final dialect = ValueNotifier<Dialect>(Dialect.leadsFollows);
  addTearDown(dialect.dispose);
  final shorthands = ShorthandMappingsController(repos.settings);
  addTearDown(shorthands.dispose);
  if (withShorthand) {
    await shorthands.upsert(
      ShorthandMapping(
        token: 'ns',
        figures: [
          Figure(
            move: 'swing',
            params: const {'who': 'neighbors', 'beats': 16},
          ),
        ],
      ),
    );
  }
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(
          notifier: dialect,
          child: ShorthandMappingsScope(controller: shorthands, child: child!),
        ),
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
}

Future<void> _openAddMenu(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const ValueKey('figure-add')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('figure-add')));
  await tester.pumpAndSettle();
}

Future<void> _openSheet(WidgetTester tester) async {
  await _openAddMenu(tester);
  await tester.tap(find.byKey(const ValueKey('figure-add-from-text')));
  await tester.pumpAndSettle();
}

Future<void> _enterSheetText(WidgetTester tester, String text) async {
  await tester.enterText(
    find.byKey(const ValueKey('figure-text-sheet-field')),
    text,
  );
  await tester.pumpAndSettle();
}

Future<void> _tapAdd(WidgetTester tester) async {
  await tester.ensureVisible(
    find.byKey(const ValueKey('figure-text-sheet-add')),
  );
  await tester.tap(find.byKey(const ValueKey('figure-text-sheet-add')));
  await tester.pumpAndSettle();
}

Future<List<Figure>> _saveAndRead(
  WidgetTester tester,
  CompendiumRepositories repos,
) async {
  await tester.tap(find.byKey(const ValueKey('save-dance')));
  await tester.pumpAndSettle();
  return figuresOf((await repos.dances.getById('d1'))!);
}

/// The figures typing [lines] one at a time into the Move box with Free-text
/// entry on gives.
Future<List<Figure>> _typedOneByOne(
  WidgetTester tester,
  List<String> lines, {
  DanceForm form = DanceForm.contra,
}) async {
  final repos = await _repos(freeText: true, form: form);
  await _pumpEditor(tester, repos);
  await _openAddMenu(tester);
  await tester.tap(find.byKey(const ValueKey('figure-add-figure')));
  await tester.pumpAndSettle();
  for (final line in lines) {
    await tester.enterText(
      find.byKey(const ValueKey('figure-free-text-field')),
      line,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('figure-free-text-submit')),
    );
    await tester.tap(find.byKey(const ValueKey('figure-free-text-submit')));
    await tester.pumpAndSettle();
  }
  final figures = await _saveAndRead(tester, repos);
  await tester.pumpWidget(const SizedBox());
  return figures;
}

/// The figures pasting [text] into the sheet and choosing Add figures gives.
Future<List<Figure>> _pasted(
  WidgetTester tester,
  String text, {
  required bool freeText,
  DanceForm form = DanceForm.contra,
}) async {
  final repos = await _repos(freeText: freeText, form: form);
  await _pumpEditor(tester, repos);
  await _openSheet(tester);
  await _enterSheetText(tester, text);
  await _tapAdd(tester);
  final figures = await _saveAndRead(tester, repos);
  await tester.pumpWidget(const SizedBox());
  return figures;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('pasting six lines adds their figures, each as typing that line '
      'in the Move box adds it', (tester) async {
    final typed = await _typedOneByOne(tester, _lines);
    // One figure a line, and two for the `;` line.
    expect(typed, hasLength(7));
    // The shorthand and the dialect's name were read, not kept as text.
    expect(typed.first.move, 'swing');
    expect(typed.first.params['who'], 'neighbors');
    expect(typed.where((f) => f.isCustom), isEmpty);

    final pasted = await _pasted(tester, _lines.join('\n'), freeText: true);
    expect(pasted, typed);
  });

  // #2505: all typed entry counts as new entry, so a typed pass must state
  // who and where before the dance saves, as one picked from the move
  // picker must.
  group('a typed pass counts as new entry (#2505)', () {
    Future<void> expectNeedsValuesAndSaveRefused(
      WidgetTester tester,
      CompendiumRepositories repos,
    ) async {
      // The added row shows collapsed, as its summary.
      expect(
        find.byKey(const ValueKey('figure-0-summary-needs-values')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('save-needs-figure-values')),
        findsOneWidget,
      );
      expect(figuresOf((await repos.dances.getById('d1'))!), isEmpty);
    }

    testWidgets('typed in the Move box with Free-text entry on', (
      tester,
    ) async {
      final repos = await _repos(freeText: true);
      await _pumpEditor(tester, repos);
      await _openAddMenu(tester);
      await tester.tap(find.byKey(const ValueKey('figure-add-figure')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('figure-free-text-field')),
        'pass through',
      );
      await tester.tap(find.byKey(const ValueKey('figure-free-text-submit')));
      await tester.pumpAndSettle();

      await expectNeedsValuesAndSaveRefused(tester, repos);
    });

    testWidgets('added through Add figures from text', (tester) async {
      final repos = await _repos(freeText: false);
      await _pumpEditor(tester, repos);
      await _openSheet(tester);
      await _enterSheetText(tester, 'pass through');
      await _tapAdd(tester);

      await expectNeedsValuesAndSaveRefused(tester, repos);
    });
  });

  testWidgets("a pasted line of the app's own card reads as the card meant "
      'it (#2602)', (tester) async {
    final figures = await _pasted(
      tester,
      'A1  partner swing; cast down (8 beats)\n'
      'A1  circle left 3 places (8 beats) ¶',
      freeText: false,
    );
    expect(figures.map((f) => f.move), ['swing', 'cast', 'circle']);
    expect([for (final f in figures) f.params['beats']], [8, 0, 8]);
    expect(figures.last.progression, isTrue);
  });

  // The maintainer, 27 December 2026, of facing lines in the imports: "Align on
  // a single import behavior".
  group('a line that only says which way the dancers face', () {
    // Dances 14651 and 19455, in The Caller's Box's words.
    const lines = [
      '(4) In a line of four, go up the hall (M2-W2-W1-M1)',
      '(2) Face partner',
      '(7) Neighbor promenade counterclockwise around the major set',
      '(0) Face neighbor',
    ];

    testWidgets('is part of the figure above it', (tester) async {
      final repos = await _repos(freeText: false);
      await _pumpEditor(tester, repos);
      await _openSheet(tester);
      await _enterSheetText(tester, lines.join('\n'));
      Finder inLine(int i, String text) => find.descendant(
        of: find.byKey(ValueKey('figure-text-sheet-line-$i')),
        matching: find.textContaining(text),
      );
      expect(inLine(0, '1 figure'), findsOneWidget);
      expect(inLine(1, 'Added to the figure above'), findsOneWidget);
      expect(inLine(2, '1 figure'), findsOneWidget);
      expect(inLine(3, 'Added to the figure above'), findsOneWidget);

      await _tapAdd(tester);
      final figures = await _saveAndRead(tester, repos);
      expect(figures.map((f) => f.move), ['up_the_hall', 'promenade']);
      expect(figures.first.params['ender'], 'face');
      expect(figures.first.beats, 6);
      expect(figures.last.beats, 7);
      expect(figures.last.note, contains('face neighbor'));
    });

    testWidgets('is text with no figure above it, where typed in the Move box '
        "it is English's face", (tester) async {
      final pasted = await _pasted(tester, 'Face down', freeText: false);
      expect(pasted.single.isCustom, isTrue);
      expect(pasted.single.params['text'], 'Face down');
      final typed = await _typedOneByOne(tester, ['Face down']);
      expect(typed.single.move, 'ecd_face');
    });

    // Each figure of [text], pasted: its move, its count, its words, and its
    // marks.
    Future<List<Object?>> pastedAs(WidgetTester tester, String text) async => [
      for (final f in await _pasted(tester, text, freeText: false))
        (
          f.move,
          f.beats,
          f.isCustom ? f.params['text'] : f.note,
          f.progression ? 'progresses' : f.phraseLabel,
          f.isUncounted,
        ),
    ];

    testWidgets('left as text takes the count it states, or none', (
      tester,
    ) async {
      // Dance 1431, under a line the app can't read, dance 18327, which it
      // opens, and dance 11761 as this app exports it, with a note under it.
      for (final (text, facing) in [
        (
          '(6) In a line of three, go up the hall (W1-M1-W2)\n'
              '(0) Face partner',
          'Face partner',
        ),
        (
          '(0) Men face down || Women face up',
          'role1s face down || role2s face up',
        ),
        (
          'A1  everyone balance wave of three (4 beats)\n'
              '    twos+threes face in',
          'twos+threes face in',
        ),
      ]) {
        expect((await pastedAs(tester, text)).last, (
          customMove,
          0,
          facing,
          null,
          false,
        ), reason: text);
      }
      // Dance 11274's, whose count only a hall walk would take.
      expect(await pastedAs(tester, '(8) Neighbor swing\n(2) Face partner'), [
        ('swing', 8, null, null, false),
        (customMove, 2, 'Face partner', null, false),
      ]);
    });

    // Lines as this app exports them.
    testWidgets('loses no mark, label or note of its own', (tester) async {
      expect(
        await pastedAs(
          tester,
          'A1  neighbor swing (8 beats)\nA1  face partner (0 beats) ¶',
        ),
        [
          ('swing', 8, null, null, false),
          (customMove, 0, 'face partner', 'progresses', false),
        ],
      );
      expect(
        await pastedAs(
          tester,
          'A1  neighbor swing (8 beats)\n[Tag]  face partner (0 beats)',
        ),
        [
          ('swing', 8, null, null, false),
          (customMove, 0, 'face partner', 'Tag', false),
        ],
      );
      expect(
        await pastedAs(
          tester,
          'A1  neighbor swing (8 beats)\nA1  face partner (0 beats, not counted)',
        ),
        [
          ('swing', 8, null, null, false),
          (customMove, 0, 'face partner', null, true),
        ],
      );
      // The figure it joins keeps its own.
      expect(
        await pastedAs(
          tester,
          'A1  neighbor swing (8 beats)\n'
          '[Tag]  neighbor promenade counterclockwise (8 beats, not counted)\n'
          'A1  face partner (0 beats, not counted)',
        ),
        [
          ('swing', 8, null, null, false),
          ('promenade', 8, 'face partner', 'Tag', true),
        ],
      );
    });

    testWidgets('does not join across a heading', (tester) async {
      expect(
        await pastedAs(tester, 'Neighbor swing\n— Part 2 —\nFace partner'),
        [
          ('swing', 8, null, null, false),
          (customMove, 0, 'Part 2', null, false),
          (customMove, 0, 'Face partner', null, false),
        ],
      );
    });

    testWidgets("adds a hall walk's count before the lines after it are placed", (
      tester,
    ) async {
      // The label says where A2 starts, so it is needed only where the lines
      // before it do not fill A1.
      expect(
        await pastedAs(
          tester,
          'neighbor swing (8 beats)\nIn a line of four, go up the hall (6 beats)\n'
          'Face partner (2 beats)\n[A2]  partner swing (16 beats)',
        ),
        [
          ('swing', 8, null, null, false),
          ('up_the_hall', 8, null, null, false),
          ('swing', 16, null, null, false),
        ],
      );
    });

    testWidgets('has no count of none in the note it becomes', (tester) async {
      // Dance 19455's line, with its count on either side.
      for (final line in ['(0) Face neighbor', 'Face neighbor (0 beats)']) {
        expect(
          await pastedAs(
            tester,
            '(7) Neighbor promenade counterclockwise around the major set\n$line',
          ),
          [
            (
              'promenade',
              7,
              'around the major set; face neighbor',
              null,
              false,
            ),
          ],
          reason: line,
        );
      }
    });

    testWidgets("reads the caller's role words", (tester) async {
      expect(
        await pastedAs(
          tester,
          'Neighbor promenade counterclockwise\nLeads face down',
        ),
        [('promenade', 8, 'role1s face down', null, false)],
      );
    });

    testWidgets('is no line with a figure on its other side', (tester) async {
      // Dance 4492's B1.
      final figures = await _pasted(
        tester,
        '(6) [All six] Circle left 1/2\n'
        '(2) Ones fall back || [Twos and threes] face neighbor',
        freeText: false,
      );
      expect(figures.map((f) => f.move), ['circle', 'meanwhile']);
      expect(figures.last.subFigures.map((f) => f.move), [
        'ecd_fall_back',
        'custom',
      ]);
    });

    testWidgets('is a line of its own in a square dance, as it was', (
      tester,
    ) async {
      final figures = await _pasted(
        tester,
        'Star through\nFace partner',
        freeText: false,
        form: DanceForm.square,
      );
      expect(figures.map((f) => f.move), ['star_through', 'custom']);
    });

    testWidgets("is a figure in an English dance, as it was", (tester) async {
      final figures = await _pasted(
        tester,
        'Partners set\nFace down',
        freeText: false,
        form: DanceForm.ecd,
      );
      expect(figures.map((f) => f.move), ['ecd_set', 'ecd_face']);
    });
  });

  testWidgets('it works the same with Free-text entry off', (tester) async {
    final typed = await _typedOneByOne(tester, _lines);
    final pasted = await _pasted(tester, _lines.join('\n'), freeText: false);
    expect(pasted, typed);
  });

  testWidgets('a contra line with a leading A1..C2 label reads as the line '
      'without it', (tester) async {
    final bare = await _pasted(tester, _lines.join('\n'), freeText: false);
    final labelled = await _pasted(
      tester,
      [
        'A1 ${_lines[0]}',
        'a1: ${_lines[1]}',
        'A2',
        'A2 ${_lines[2]}',
        'B1. ${_lines[3]}',
        'B2) ${_lines[4]}',
        'B2 ${_lines[5]}',
      ].join('\r\n'),
      freeText: false,
    );
    expect(labelled, bare);
  });

  testWidgets('a square line with a leading A1..C2 label reads as the line '
      'without it, as contra\'s does (pre-release audit finding B-07)', (
    tester,
  ) async {
    const lines = ['Heads forward and back (8)', 'Swing corners (16)'];
    final bare = await _pasted(
      tester,
      lines.join('\n'),
      freeText: false,
      form: DanceForm.square,
    );
    final labelled = await _pasted(
      tester,
      ['A1  ${lines[0]}', 'B1: ${lines[1]}'].join('\n'),
      freeText: false,
      form: DanceForm.square,
    );
    expect(labelled, bare);
    expect(labelled, hasLength(2));
  });

  testWidgets('a square\'s sheet says a leading label is left out', (
    tester,
  ) async {
    final repos = await _repos(freeText: false, form: DanceForm.square);
    await _pumpEditor(tester, repos);
    await _openSheet(tester);
    expect(
      find.textContaining(
        'A phrase label such as A1 at the start of a line '
        'is left out',
      ),
      findsOneWidget,
    );
  });

  testWidgets('an English "A1 1-8 lead up" reads as it does when typed', (
    tester,
  ) async {
    const line = 'A1 1-8 lead up';
    final typed = await _typedOneByOne(tester, [line], form: DanceForm.ecd);
    final pasted = await _pasted(
      tester,
      line,
      freeText: false,
      form: DanceForm.ecd,
    );
    expect(pasted, typed);
    expect(pasted.single.isCustom, isFalse);
  });

  testWidgets('the preview counts figures and marks unrecognized lines', (
    tester,
  ) async {
    final repos = await _repos(freeText: false);
    await _pumpEditor(tester, repos);
    await _openSheet(tester);
    expect(find.text('No figures to add yet'), findsOneWidget);
    await _enterSheetText(
      tester,
      '(16) partner balance and swing\nzorbulate the frobnicator',
    );
    final first = find.byKey(const ValueKey('figure-text-sheet-line-0'));
    final second = find.byKey(const ValueKey('figure-text-sheet-line-1'));
    expect(
      find.descendant(of: first, matching: find.textContaining('figure')),
      findsWidgets,
    );
    expect(
      find.descendant(
        of: first,
        matching: find.textContaining('Not recognized'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: second,
        matching: find.text('Not recognized: added as an unrecognized figure'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('figure-text-sheet-unrecognized')),
      findsOneWidget,
    );
    await _tapAdd(tester);
    final figures = await _saveAndRead(tester, repos);
    // The unrecognized line is kept as a figure carrying its text.
    expect(figures.last.isCustom, isTrue);
    expect(figures.last.customOrigin, CustomOrigin.importGap);
  });

  testWidgets('cancelling inserts nothing and leaves the dance unchanged', (
    tester,
  ) async {
    final existing = [
      Figure(move: 'swing', params: const {'beats': 16}),
    ];
    final repos = await _repos(freeText: false, figures: existing);
    await _pumpEditor(tester, repos);
    await _openSheet(tester);
    await _enterSheetText(tester, _lines.join('\n'));
    await tester.tap(find.byKey(const ValueKey('figure-text-sheet-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-text-sheet-field')), findsNothing);
    // Nothing was added: the list still holds only the existing row.
    expect(find.byKey(const ValueKey('figure-0-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-1-summary')), findsNothing);
    expect(await _saveAndRead(tester, repos), existing);
  });

  group('typed text is kept (pre-release audit finding F-02)', () {
    const field = ValueKey('figure-text-sheet-field');

    String sheetText(WidgetTester tester) =>
        tester.widget<TextField>(find.byKey(field)).controller!.text;

    testWidgets('a tap above the sheet asks first, and Keep editing keeps '
        'every line', (tester) async {
      final repos = await _repos(freeText: false);
      await _pumpEditor(tester, repos);
      await _openSheet(tester);
      await _enterSheetText(tester, _lines.join('\n'));
      await tester.tapAt(const Offset(600, 4));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('discard-confirm')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('discard-cancel')));
      await tester.pumpAndSettle();
      expect(sheetText(tester), _lines.join('\n'));
    });

    testWidgets('Back asks first, and Discard closes it adding nothing', (
      tester,
    ) async {
      final existing = [
        Figure(move: 'swing', params: const {'beats': 16}),
      ];
      final repos = await _repos(freeText: false, figures: existing);
      await _pumpEditor(tester, repos);
      await _openSheet(tester);
      await _enterSheetText(tester, _lines.join('\n'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(field), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('discard-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(field), findsNothing);
      expect(await _saveAndRead(tester, repos), existing);
    });

    testWidgets('Escape asks first too', (tester) async {
      final repos = await _repos(freeText: false);
      await _pumpEditor(tester, repos);
      await _openSheet(tester);
      await _enterSheetText(tester, _lines.join('\n'));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('discard-confirm')), findsOneWidget);
      expect(find.byKey(field), findsOneWidget);
    });

    testWidgets('a swipe down does not close it', (tester) async {
      final repos = await _repos(freeText: false);
      await _pumpEditor(tester, repos);
      await _openSheet(tester);
      await _enterSheetText(tester, _lines.join('\n'));
      // From the button row, which is outside the sheet's scrolling body.
      await tester.drag(
        find.byKey(const ValueKey('figure-text-sheet-cancel')),
        const Offset(0, 1500),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(field), findsOneWidget);
      expect(sheetText(tester), _lines.join('\n'));
    });

    testWidgets('without a drag handle, the title keeps its space below the '
        "sheet's top edge", (tester) async {
      final repos = await _repos(freeText: false);
      await _pumpEditor(tester, repos);
      await _openSheet(tester);
      final sheetTop = tester.getTopLeft(find.byType(BottomSheet)).dy;
      final titleTop = tester
          .getTopLeft(
            find.descendant(
              of: find.byType(BottomSheet),
              matching: find.text('Add figures from text'),
            ),
          )
          .dy;
      expect(titleTop - sheetTop, greaterThanOrEqualTo(AppSpacing.lg));
    });

    testWidgets('an empty sheet still closes on a tap above it', (
      tester,
    ) async {
      final repos = await _repos(freeText: false);
      await _pumpEditor(tester, repos);
      await _openSheet(tester);
      await tester.tapAt(const Offset(600, 4));
      await tester.pumpAndSettle();
      expect(find.byKey(field), findsNothing);
      expect(find.byKey(const ValueKey('discard-confirm')), findsNothing);
    });
  });

  testWidgets('headings, comments and diagrams are read as an export writes '
      'them (ADR-014)', (tester) async {
    final announcements = recordAnnouncements();
    final repos = await _repos(freeText: false);
    await _pumpEditor(tester, repos);
    await _openSheet(tester);
    // "ns" is a shorthand of the user's own, and "robins" a word for a role
    // that the active dialect calls "follows".
    await _enterSheetText(
      tester,
      ['— ns —', '» the robins rest', '┌', '│ leads  ns', '└', 'ns'].join('\n'),
    );
    Finder inLine(int line, String text) => find.descendant(
      of: find.byKey(ValueKey('figure-text-sheet-line-$line')),
      matching: find.textContaining(text),
    );
    expect(inLine(0, 'Heading'), findsOneWidget);
    expect(inLine(0, 'ns'), findsOneWidget);
    expect(inLine(1, 'Comment'), findsOneWidget);
    expect(inLine(2, 'Diagram'), findsOneWidget);
    // With no caption, the picture itself says which diagram it is.
    expect(inLine(2, 'leads  ns'), findsOneWidget);
    expect(inLine(3, '1 figure'), findsOneWidget);
    // Shown in the words typed, and as something the app could read.
    expect(inLine(1, 'the robins rest'), findsOneWidget);
    expect(find.byIcon(Icons.help_outline), findsNothing);
    // Only the swing is counted as a figure.
    expect(find.text('1 figure to add'), findsOneWidget);
    expect(
      find.text('3 headings, comments and diagrams to add'),
      findsOneWidget,
    );
    await _tapAdd(tester);
    expect(
      announcements,
      contains('Added 1 figure. Added 3 headings, comments and diagrams.'),
    );
    expect(find.text('the follows rest'), findsOneWidget);
    expect(await _saveAndRead(tester, repos), [
      headingLine('ns'),
      commentLine('the role2s rest'),
      diagramLine('leads  ns'),
      Figure(move: 'swing', params: const {'who': 'neighbors', 'beats': 16}),
    ]);
  });

  testWidgets("a step's own label and a step left out of the count are read as "
      'an export writes them (ADR-014 §5 and §6)', (tester) async {
    final repos = await _repos(freeText: false);
    await _pumpEditor(tester, repos);
    await _openSheet(tester);
    await _enterSheetText(
      tester,
      [
        'A1  partner swing (16 beats)',
        '[Tag]  circle left 3 places (8 beats, not counted)',
        '[Tag]  neighbor swing (8 beats, not counted)',
        'A2  partner swing (16 beats)',
      ].join('\n'),
    );
    Finder inLine(int line, String text) => find.descendant(
      of: find.byKey(ValueKey('figure-text-sheet-line-$line')),
      matching: find.textContaining(text),
    );
    expect(inLine(1, 'Tag'), findsOneWidget);
    expect(inLine(1, 'not counted'), findsOneWidget);
    expect(inLine(3, 'not counted'), findsNothing);
    await _tapAdd(tester);
    expect(
      [
        for (final figure in await _saveAndRead(tester, repos))
          (figure.move, figure.isUncounted, figure.phraseLabel),
      ],
      [
        ('swing', false, null),
        ('circle', true, 'Tag'),
        ('swing', true, null),
        ('swing', false, null),
      ],
    );
  });

  testWidgets("a bar range counts from the step's own place in the tune", (
    tester,
  ) async {
    // Bars of 3 beats in A, and of 2 in B.
    final repos = await _repos(
      freeText: false,
      form: DanceForm.ecd,
      phraseStructure: 'A:2*4*3 + B:1*8*2',
    );
    await _pumpEditor(tester, repos);
    await _openSheet(tester);
    await _enterSheetText(
      tester,
      [
        '1-4 lead up',
        '[B]  1-4 set (4 bars)',
        // After four bars of B, not at its start.
        '[B]  5-8 lead up (4 bars)',
        // Over again from the start of B, though the count is past its end.
        '1-4 set (4 bars, not counted)',
        '[A1]  1-4 lead up (4 bars)',
        // A phrase of 3 beats a bar, and then the one after it.
        '[A2+B]  1-4 set (4 bars)',
        '[A2+B]  5-8 lead up (4 bars)',
      ].join('\n'),
    );
    await _tapAdd(tester);
    expect(
      [
        for (final figure in await _saveAndRead(tester, repos))
          (figure.beats, figure.isUncounted, figure.phraseLabel),
      ],
      [
        (12, false, null),
        (8, false, 'B'),
        (8, false, null),
        (8, true, null),
        (12, false, null),
        (12, false, 'A2+B'),
        (8, false, null),
      ],
    );
  });

  testWidgets('a line kept as text counts as it is saved, for its own label and '
      'for the lines after it', (tester) async {
    for (final (structure, text, figures) in [
      (
        '4*8*2',
        '1-8 lead up\n[A1]  nobody reads this (4 bars)',
        [('ecd_lead', 16, null), (customMove, 8, 'A1')],
      ),
      // The set starts B, where four bars are 8 beats.
      (
        'A:2*4*3 + B:1*8*2',
        '1-4 lead up\n5-7 lead up\nnobody reads this\n1-4 set',
        [
          ('ecd_lead', 12, null),
          ('ecd_lead', 9, null),
          (customMove, 8, null),
          ('ecd_set', 8, null),
        ],
      ),
      // Too long from the start of A, where the label puts it, if not from the
      // end of it.
      (
        'A:1*8*4 + B:1*8*2',
        '1-8 lead up\n[A]  1-23 circle left (4 bars)',
        [('ecd_lead', 32, null), (customMove, 8, 'A')],
      ),
    ]) {
      final repos = await _repos(
        freeText: false,
        form: DanceForm.ecd,
        phraseStructure: structure,
      );
      await _pumpEditor(tester, repos);
      await _openSheet(tester);
      await _enterSheetText(tester, text);
      await _tapAdd(tester);
      expect([
        for (final figure in await _saveAndRead(tester, repos))
          (figure.move, figure.beats, figure.phraseLabel),
      ], figures);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a contra line written with a label gives it to its first figure '
      'only', (tester) async {
    final repos = await _repos(freeText: false);
    await _pumpEditor(tester, repos);
    await _openSheet(tester);
    // The second figure is past the end of B1. The label would take it back to
    // the start, and so the figure after it, which has no label to undo that.
    await _enterSheetText(
      tester,
      '[B1]  circle left 3 places; partner swing (32 beats)\n'
      'do si do (8 beats)',
    );
    await _tapAdd(tester);
    final figures = await _saveAndRead(tester, repos);
    expect(
      [for (final f in figures) (f.beats, f.phraseLabel)],
      [(32, 'B1'), (0, null), (8, null)],
    );
  });

  testWidgets('an English line gives its steps its phrase label where the app '
      'would show another (ADR-014 §6)', (tester) async {
    const text =
        'A1\nhonor partner (16 beats)\nB1: honor corner (16 beats)\n'
        'honor partner (16 beats)\nhonor corner (16 beats)\n'
        '— Slower —\nhonor partner (16 beats)\n'
        'C1 cast off (16 beats)';
    for (final (form, labels) in [
      (DanceForm.ecd, [null, 'B1', 'B1', 'B1', null, null, null]),
      (DanceForm.contra, List.filled(7, null)),
    ]) {
      final repos = await _repos(freeText: false, form: form);
      await _pumpEditor(tester, repos);
      await _openSheet(tester);
      await _enterSheetText(tester, text);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('figure-text-sheet-line-1')),
          matching: find.textContaining('B1'),
        ),
        form == DanceForm.ecd ? findsOneWidget : findsNothing,
      );
      await _tapAdd(tester);
      final figures = await _saveAndRead(tester, repos);
      expect([for (final f in figures) f.phraseLabel], labels, reason: '$form');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('text with a heading and no figure can be added', (tester) async {
    final announcements = recordAnnouncements();
    final repos = await _repos(freeText: false);
    await _pumpEditor(tester, repos);
    await _openSheet(tester);
    await _enterSheetText(tester, '— Part 2 —');
    expect(find.text('No figures to add yet'), findsNothing);
    expect(find.text('1 heading, comment or diagram to add'), findsOneWidget);
    await _tapAdd(tester);
    expect(announcements, contains('Added 1 heading, comment or diagram.'));
    expect(await _saveAndRead(tester, repos), [headingLine('Part 2')]);
  });

  testWidgets('one Undo takes out every figure the sheet added', (
    tester,
  ) async {
    final existing = [
      Figure(move: 'swing', params: const {'beats': 16}),
    ];
    final repos = await _repos(freeText: false, figures: existing);
    await _pumpEditor(tester, repos);
    await _openSheet(tester);
    await _enterSheetText(tester, _lines.join('\n'));
    await _tapAdd(tester);
    expect(find.byKey(const ValueKey('figure-5-summary')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('undo-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-1-summary')), findsNothing);
  });

  testWidgets('after Add figures, focus is on the last added row and the '
      'count is announced', (tester) async {
    final announcements = recordAnnouncements();
    final repos = await _repos(
      freeText: false,
      figures: [
        Figure(move: 'swing', params: const {'beats': 16}),
      ],
    );
    await _pumpEditor(tester, repos);
    await _openSheet(tester);
    await _enterSheetText(tester, _lines.join('\n'));
    await _tapAdd(tester);
    expect(find.byKey(const ValueKey('figure-7-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-8-summary')), findsNothing);

    final focused = FocusManager.instance.primaryFocus?.context;
    expect(focused, isNotNull);
    bool holdsFocus(String key) {
      var found = false;
      tester.element(find.byKey(ValueKey(key))).visitAncestorElements((e) {
        if (e == focused) found = true;
        return !found;
      });
      return found;
    }

    expect(holdsFocus('figure-7-summary'), isTrue);
    expect(holdsFocus('figure-6-summary'), isFalse);
    expect(announcements, contains('Added 7 figures.'));
  });

  group('input over a cap is refused and inserts nothing', () {
    Future<void> expectRefused(
      WidgetTester tester,
      String text,
      String message,
    ) async {
      final repos = await _repos(freeText: false);
      await _pumpEditor(tester, repos);
      await _openSheet(tester);
      await _enterSheetText(tester, text);
      expect(find.textContaining(message), findsOneWidget);
      final add = tester.widget<FilledButton>(
        find.byKey(const ValueKey('figure-text-sheet-add')),
      );
      expect(add.onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('figure-text-sheet-add')));
      await tester.pumpAndSettle();
      // Still open, and the dance has no figures.
      expect(
        find.byKey(const ValueKey('figure-text-sheet-field')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('figure-text-sheet-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('figure-0-summary')), findsNothing);
    }

    testWidgets('too many lines', (tester) async {
      await expectRefused(
        tester,
        List.filled(maxFigureTextLines + 1, 'swing').join('\n'),
        'more than $maxFigureTextLines lines',
      );
    });

    testWidgets('a line too long to read as one figure line', (tester) async {
      await expectRefused(
        tester,
        'swing\n${'x' * (maxFreeTextEntryLength + 1)}',
        'longer than',
      );
    });

    testWidgets('too much text', (tester) async {
      await expectRefused(
        tester,
        'swing\n' * (maxFigureTextLength ~/ 6 + 1),
        'characters',
      );
    });
  });
}
