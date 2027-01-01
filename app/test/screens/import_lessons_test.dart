// Imports of the caller's own files with what they have taught the app
// (ADR-015): the lines are read with it, and once the import is done the ones
// that weren't read can be gone through in one list, if the caller wants to.
import 'dart:convert';
import 'dart:typed_data';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/dance_reimport.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/import_work_runner.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/wording_lessons_controller.dart';
import 'package:compendium_app/src/data/wording_lessons_scope.dart';
import 'package:compendium_app/src/screens/explain_line_screen.dart';
import 'package:compendium_app/src/screens/import_lessons.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_app/src/screens/unread_lines_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fmp_fixture_builder.dart';
import '../support/l10n_harness.dart';
import '../support/lessons_editor.dart' show UnkeptLessons;
import '../support/test_repositories.dart';
import '../support/usr_english_question.dart';

final _swing = Figure(
  move: 'swing',
  params: const {'who': 'neighbors', 'beats': 8},
);
final _longLines = Figure(move: 'long_lines', params: const {'beats': 8});

final _ask = find.byKey(const ValueKey('unread-lines-ask'));

Finder _line(String text, {String form = 'contra'}) =>
    find.byKey(ValueKey('unread-line-$form-$text'));

/// A spreadsheet of [dances], each a title and its lines.
Uint8List _sheet(Map<String, List<String>> dances, {String form = 'Contra'}) =>
    utf8.encode(
      [
        'Title,Type,Figures',
        for (final MapEntry(key: title, value: lines) in dances.entries)
          '$title,$form,"${lines.join('\n')}"',
      ].join('\r\n'),
    );

/// A shared file with one dance, of [figures].
String _shared(List<Figure> figures) => encodeArchive(
  CompendiumArchive(
    exportedAt: DateTime.utc(2026),
    dances: [
      Dance(
        id: 'shared',
        title: 'Shared Reel',
        form: DanceForm.contra,
        figures: figures,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    ],
  ),
);

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

/// Opens the import screen over a page, on [kind] with [bytes], and goes to the
/// review of its dances.
Future<CompendiumRepositories> _review(
  WidgetTester tester, {
  ImportSourceKind kind = ImportSourceKind.csv,
  SourceAdapter Function()? adapter,
  required Uint8List bytes,
  Map<String, List<Figure>> lessons = const {},
  Dialect? dialect,
  bool scope = true,
  CompendiumRepositories? repositories,
  Object? keepError,
  bool keepRemarks = false,
  ValueChanged<bool>? onCommitStateChanged,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 3000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final asText = kind == ImportSourceKind.genericJson;
  final repos = repositories ?? openTestRepositories();
  final keeps = ValueNotifier(keepRemarks);
  addTearDown(keeps.dispose);
  final controller = UnkeptLessons(
    repos.wordingLessons,
    keepError,
    keepRemarks: keeps,
  );
  addTearDown(controller.dispose);
  for (final MapEntry(key: text, value: figures) in lessons.entries) {
    await controller.teach(
      text: text,
      figures: figures,
      form: DanceForm.contra,
    );
  }
  final active = ValueNotifier<Dialect>(dialect ?? Dialect.larksRobins);
  addTearDown(active.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(
          notifier: active,
          child: scope
              ? WordingLessonsScope(controller: controller, child: child!)
              : child!,
        ),
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            key: const ValueKey('launch'),
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => ImportReviewScreen(
                  onCommitStateChanged: onCommitStateChanged,
                  sources: [
                    ImportSource(
                      kind: kind,
                      adapterFactory: adapter ?? CsvAdapter.new,
                      bytePicker: asText ? null : () async => bytes,
                    ),
                  ],
                  picker: () async => utf8.decode(bytes),
                ),
              ),
            ),
            child: const Text('import'),
          ),
        ),
      ),
    ),
  );
  await _tap(tester, 'launch');
  await _tap(tester, asText ? 'import-choose-file' : 'import-choose-usr-file');
  await _tap(tester, 'import-continue');
  if (kind == ImportSourceKind.csv) await _tap(tester, 'csv-continue');
  return repos;
}

Future<void> _import(WidgetTester tester) async {
  await _tap(tester, 'import-commit-button');
  await _tap(tester, 'import-done-button');
}

Future<CompendiumRepositories> _reviewUsr(WidgetTester tester) async {
  final repos = await _review(
    tester,
    kind: ImportSourceKind.callersCompanionUsr,
    adapter: CallersCompanionUsrAdapter.new,
    bytes: buildFmp12Fixture([
      FmpFixtureTable(
        index: 1,
        name: 'Dance',
        columnNames: ['zk_Dance_ID', 'Name'],
        rows: [
          MapEntry(10, {1: '4', 2: 'Rory'}),
        ],
      ),
      FmpFixtureTable(
        index: 2,
        name: 'Phrase',
        columnNames: ['zk_Dance_ID', 'PhraseNumber', 'PhraseText'],
        rows: [
          MapEntry(100, {1: '4', 2: 'A1', 3: '(8) zork'}),
        ],
      ),
    ]),
  );
  await answerUsrEnglishQuestion(tester);
  return repos;
}

Future<CompendiumRepositories> _reviewDanceOrganiser(
  WidgetTester tester,
) async {
  final repos = await _review(
    tester,
    kind: ImportSourceKind.danceOrganiser,
    adapter: () => DanceOrganiserAdapter(
      reader: (_) async => DanceOrganiserDatabase(
        dances: [
          {
            'Title': 'Rory',
            'Format': 'Longways duple',
            'Style': 'American',
            'Instructions': r'{\rtf1 A1: Zork the wibble.\par }',
          },
        ],
        events: const [],
      ),
    ),
    bytes: Uint8List.fromList([1, 2, 3]),
  );
  // No row is chosen at first.
  await _tap(tester, 'import-row-0-create');
  return repos;
}

/// Opens the line [line] of the list, and gives [figures] as what it means.
Future<void> _explain(
  WidgetTester tester,
  Finder line,
  List<Figure> figures,
) async {
  await tester.tap(line);
  await tester.pumpAndSettle();
  expect(find.byType(ExplainLineScreen), findsOneWidget);
  tester.state<NavigatorState>(find.byType(Navigator).last).pop<ExplainedLine>((
    figures: figures,
    exactOnly: false,
  ));
  await tester.pumpAndSettle();
}

/// The figures of each dance by its title: its move, or its text.
Future<Map<String, List<Object?>>> _stored(
  CompendiumRepositories repos,
) async => {
  for (final dance in await repos.dances.listAll())
    dance.title: [
      for (final f in (dance.figuresSource as DecodedFigures).figures)
        f.isCustom ? f.params['text'] : f.move,
    ],
};

void main() {
  // Under fake time a worker isolate's reply never arrives; build in place.
  setUp(() => importWorkRunner = runImportWorkInline);
  tearDown(() => importWorkRunner = runImportWorkOnWorker);

  testWidgets('a file is read with the lessons, and nothing is asked when '
      'every line is read', (tester) async {
    final repos = await _review(
      tester,
      bytes: _sheet({
        'Rory': ['(16) Zork the wibble', '(8) neighbors swing'],
      }),
      lessons: {
        'zork the wibble': [_swing, _longLines],
      },
    );
    await _import(tester);
    expect(_ask, findsNothing);
    expect(await _stored(repos), {
      'Rory': ['swing', 'long_lines', 'swing'],
    });
    expect(await repos.wordingLessons.lastUsed(), hasLength(1));
  });

  testWidgets('once it is done the app asks, and what the caller answers goes '
      'for the dances that came in', (tester) async {
    final repos = openTestRepositories();
    final at = DateTime.utc(2026);
    await repos.dances.create(
      Dance(
        id: 'old',
        title: 'An older one',
        form: DanceForm.contra,
        figures: [customFigure('zork', origin: CustomOrigin.importGap)],
        createdAt: at,
        updatedAt: at,
      ),
    );
    await _review(
      tester,
      repositories: repos,
      bytes: _sheet({
        'Rory': ['blit', 'zork', '(8) neighbors swing'],
        'Anna': ['Zork', '(16) wibble the lines', 'zork'],
        'Kim': ['(8) neighbors swing'],
      }),
    );
    // Not before the import is done.
    expect(_ask, findsNothing);
    await _tap(tester, 'import-commit-button');
    expect(_ask, findsNothing);
    await _tap(tester, 'import-done-button');
    expect(find.byType(ImportReviewScreen), findsNothing);
    expect(find.text('3 lines weren\'t recognized'), findsOneWidget);

    await _tap(tester, 'unread-lines-review');
    expect(
      tester
          .widgetList<ListTile>(
            find.descendant(
              of: find.byType(UnreadLinesScreen),
              matching: find.byType(ListTile),
            ),
          )
          .map((tile) => (tile.title! as Text).data),
      ['zork', 'blit', 'wibble the lines (16)'],
    );
    await _explain(tester, _line('zork'), [_swing]);
    await _explain(tester, _line('wibble the lines (16)'), [_longLines]);
    // The dances are read again when the caller leaves the list.
    expect((await _stored(repos))['Rory'], ['blit', 'zork', 'swing']);
    await _tap(tester, 'unread-lines-done');
    expect(await _stored(repos), {
      'An older one': ['zork'],
      'Rory': ['blit', 'swing', 'swing'],
      'Anna': ['swing', 'long_lines', 'swing'],
      'Kim': ['swing'],
    });
    // A rule isn't used by the line it was made for.
    expect(await repos.wordingLessons.lastUsed(), isEmpty);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(
      find.text('Upgraded unrecognized figures in 2 dances.'),
      findsOneWidget,
    );
    expect(await repos.wordingLessons.list(), hasLength(2));
  });

  testWidgets('asks about the sides of a line that is text in part', (
    tester,
  ) async {
    final repos = await _review(
      tester,
      bytes: _sheet({
        'Rory': ['(8) neighbors swing while larks zork'],
        'Anna': ['larks zork'],
      }),
    );
    await _import(tester);
    await _tap(tester, 'unread-lines-review');
    await tester.tap(_line('role1s zork'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ExplainLineScreen>(find.byType(ExplainLineScreen)).isSide,
      isTrue,
    );
    tester
        .state<NavigatorState>(find.byType(Navigator).last)
        .pop<ExplainedLine>((figures: [_longLines], exactOnly: false));
    await tester.pumpAndSettle();
    final dances = {
      for (final dance in await repos.dances.listAll()) dance.title: dance,
    };
    List<Figure> figures(String title) =>
        (dances[title]!.figuresSource as DecodedFigures).figures;
    expect(figures('Anna').single.move, 'long_lines');
    expect(figures('Rory').single.subFigures.map((side) => side.move), [
      'swing',
      'long_lines',
    ]);
  });

  testWidgets('Not now leaves the lines as text and teaches nothing', (
    tester,
  ) async {
    final repos = await _review(
      tester,
      bytes: _sheet({
        'Rory': ['zork'],
      }),
    );
    await _import(tester);
    await _tap(tester, 'unread-lines-not-now');
    expect(find.byType(UnreadLinesScreen), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(await _stored(repos), {
      'Rory': ['zork'],
    });
    expect(await repos.wordingLessons.list(), isEmpty);
  });

  testWidgets('an import that is undone asks nothing', (tester) async {
    await _review(
      tester,
      bytes: _sheet({
        'Rory': ['zork'],
      }),
    );
    await _tap(tester, 'import-commit-button');
    await _tap(tester, 'import-undo-button');
    expect(_ask, findsNothing);
    // The review is still there, to try again once the message has gone.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _import(tester);
    expect(_ask, findsOneWidget);
  });

  testWidgets('one that is undone uses no rule', (tester) async {
    final repos = await _review(
      tester,
      bytes: _sheet({
        'Rory': ['zork the wibble'],
      }),
      lessons: {
        'zork the wibble': [_swing],
      },
    );
    await _tap(tester, 'import-commit-button');
    await _tap(tester, 'import-undo-button');
    expect(await repos.wordingLessons.lastUsed(), isEmpty);
  });

  testWidgets('nor does a row that is left out', (tester) async {
    final repos = await _review(
      tester,
      bytes: _sheet({
        'Rory': ['zork the wibble'],
        'Anna': ['zonk'],
      }),
      lessons: {
        'zork the wibble': [_swing],
        'zonk': [_longLines],
      },
    );
    await _tap(tester, 'import-row-0-skip');
    await _import(tester);
    expect(await _stored(repos), {
      'Anna': ['long_lines'],
    });
    final lessons = await repos.wordingLessons.list();
    expect((await repos.wordingLessons.lastUsed()).keys, [
      for (final stored in lessons)
        if (stored.taught?.lesson.text == 'zonk') stored.id,
    ]);
  });

  testWidgets('one imported to be edited uses its rule', (tester) async {
    final repos = await _review(
      tester,
      bytes: _sheet({
        'Rory': ['zork the wibble'],
      }),
      lessons: {
        'zork the wibble': [_swing],
      },
    );
    await _tap(tester, 'import-row-0-edit');
    expect(await _stored(repos), {
      'Rory': ['swing'],
    });
    expect(await repos.wordingLessons.lastUsed(), hasLength(1));
  });

  testWidgets('a row that is left out is not asked about', (tester) async {
    await _review(
      tester,
      bytes: _sheet({
        'Rory': ['zork'],
        'Anna': ['blit'],
      }),
    );
    await _tap(tester, 'import-row-0-skip');
    await _import(tester);
    await _tap(tester, 'unread-lines-review');
    expect(_line('zork'), findsNothing);
    expect(_line('blit'), findsOneWidget);
  });

  testWidgets('a line is asked about, and read, in the words of the caller\'s '
      'dialect', (tester) async {
    final repos = await _review(
      tester,
      dialect: Dialect.leadsFollows,
      bytes: _sheet({
        'Rory': ['follows zork'],
      }),
    );
    await _import(tester);
    await _tap(tester, 'unread-lines-review');
    expect(find.text('follows zork'), findsOneWidget);
    await _explain(tester, _line('role2s zork'), [_swing]);
    expect(await _stored(repos), {
      'Rory': ['swing'],
    });
    expect(
      (await repos.wordingLessons.list()).single.taught?.lesson.text,
      'role2s zork',
    );
  });

  testWidgets('dances of two forms are read with the lessons of their own', (
    tester,
  ) async {
    final repos = await _review(
      tester,
      bytes: utf8.encode(
        'Title,Type,Figures\r\nRory,Contra,zork\r\nAnna,English,zork\r\n',
      ),
    );
    await _import(tester);
    await _tap(tester, 'unread-lines-review');
    await _explain(tester, _line('zork', form: 'ecd'), [
      Figure(move: 'ecd_set', params: const {'beats': 4}),
    ]);
    expect(_line('zork'), findsOneWidget);
    await _tap(tester, 'unread-lines-done');
    expect(await _stored(repos), {
      'Rory': ['zork'],
      'Anna': ['ecd_set'],
    });
  });

  testWidgets('an answer that the app has no room to remember still goes for '
      'these dances', (tester) async {
    final repos = await _review(
      tester,
      keepError: const WordingLessonLimitReached(),
      bytes: _sheet({
        'Rory': ['robins half hey right', 'larks full hey left'],
      }),
    );
    await _import(tester);
    await _tap(tester, 'unread-lines-review');
    await _explain(tester, _line('role2s half hey right'), [
      testFigure(
        move: 'hey',
        params: {
          ...contraTaxonomy.effectiveParams(Figure(move: 'hey')),
          'pass1': 'role2s',
          'length': 'half',
          'shoulder': 'right',
        },
      ),
    ]);
    expect(await repos.wordingLessons.list(), isEmpty);
    expect(await _stored(repos), {
      'Rory': ['hey', 'hey'],
    });
  });

  testWidgets('a dance that takes the place of one from a published source is '
      'changed too', (tester) async {
    final repos = openTestRepositories();
    final at = DateTime.utc(2026);
    await repos.dances.create(
      Dance(
        id: 'd1',
        title: 'Rory',
        form: DanceForm.contra,
        figures: [_longLines],
        provenance: Provenance(
          source: ProvenanceSource.callersbox,
          externalId: '1',
          importedAt: at,
        ),
        createdAt: at,
        updatedAt: at,
      ),
    );
    await _review(
      tester,
      repositories: repos,
      bytes: _sheet({
        'Rory': ['zork'],
      }),
    );
    await _tap(tester, 'import-row-0-link-d1');
    await _import(tester);
    expect(
      (await repos.dances.getById('d1'))!.provenance!.source,
      ProvenanceSource.callersbox,
    );
    await _tap(tester, 'unread-lines-review');
    await _explain(tester, _line('zork'), [_swing]);
    expect(await _stored(repos), {
      'Rory': ['swing'],
    });
  });

  testWidgets('the import is over when the app asks about its lines', (
    tester,
  ) async {
    final importing = <bool>[];
    await _review(
      tester,
      onCommitStateChanged: importing.add,
      bytes: _sheet({
        'Rory': ['zork'],
      }),
    );
    await _import(tester);
    expect(_ask, findsOneWidget);
    expect(importing, [true, false]);
    await _tap(tester, 'unread-lines-not-now');
    expect(importing, [true, false]);
  });

  testWidgets('words in brackets are kept as a note with no lesson to read '
      'the line', (tester) async {
    for (final keepRemarks in [false, true]) {
      final repos = await _review(
        tester,
        keepRemarks: keepRemarks,
        bytes: _sheet({
          'Rory': ['hey for four (slowly)'],
        }),
      );
      await _import(tester);
      expect(_ask, keepRemarks ? findsNothing : findsOneWidget);
      if (!keepRemarks) await _tap(tester, 'unread-lines-not-now');
      expect(await _stored(repos), {
        'Rory': [keepRemarks ? 'hey' : 'hey for four (slowly)'],
      });
    }
  });

  testWidgets('a line that only says which way to face is not asked about', (
    tester,
  ) async {
    await _review(
      tester,
      bytes: _sheet({
        'Rory': ['zork', 'face neighbor'],
      }),
    );
    await _import(tester);
    expect(find.text("1 line wasn't recognized"), findsOneWidget);
  });

  for (final isKept in [true, false]) {
    testWidgets(
      'a failure to change the dances is said, ${isKept ? 'and that '
                'the answers are saved' : 'with no claim of saved answers'}',
      (tester) async {
        final repos = openTestRepositories();
        await _review(
          tester,
          repositories: repos,
          keepError: isKept ? null : const WordingLessonLimitReached(),
          bytes: _sheet({
            'Rory': ['zork'],
          }),
        );
        await _import(tester);
        await _tap(tester, 'unread-lines-review');
        await repos.db.customStatement(
          'CREATE TRIGGER refuse BEFORE UPDATE ON dances '
          "BEGIN SELECT RAISE(ABORT, 'refused'); END",
        );
        await _explain(tester, _line('zork'), [_swing]);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Your choices were saved'),
          isKept ? findsOneWidget : findsNothing,
        );
        expect(
          find.textContaining('Couldn\'t upgrade the figures'),
          isKept ? findsNothing : findsOneWidget,
        );
        expect(find.textContaining('Upgraded'), findsNothing);
        expect(await _stored(repos), {
          'Rory': ['zork'],
        });
        // Still failing, it can be tried again; and then it goes in the dance,
        // kept or not.
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(find.text('Try again'), findsOneWidget);
        await repos.db.customStatement('DROP TRIGGER refuse');
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Upgraded'), findsOneWidget);
        expect(await _stored(repos), {
          'Rory': ['swing'],
        });
      },
    );
  }

  testWidgets("a Caller's Companion library is asked about", (tester) async {
    final repos = await _reviewUsr(tester);
    await _import(tester);
    await _tap(tester, 'unread-lines-review');
    await _explain(tester, _line('zork (8)'), [_swing]);
    expect(await _stored(repos), {
      'Rory': ['swing'],
    });
  });

  testWidgets('so is a Dance Organiser database', (tester) async {
    final repos = await _reviewDanceOrganiser(tester);
    await _import(tester);
    await _tap(tester, 'unread-lines-review');
    await _explain(tester, _line('Zork the wibble'), [_swing]);
    expect(await _stored(repos), {
      'Rory': ['swing'],
    });
  });

  testWidgets('neither is when the import is undone', (tester) async {
    for (final review in [_reviewUsr, _reviewDanceOrganiser]) {
      await review(tester);
      await _tap(tester, 'import-commit-button');
      await _tap(tester, 'import-undo-button');
      expect(_ask, findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a shared dance is read with the lessons, and not asked about', (
    tester,
  ) async {
    Figure gap(String text) =>
        customFigure(text, origin: CustomOrigin.importGap);
    final repos = await _review(
      tester,
      kind: ImportSourceKind.genericJson,
      adapter: GenericJsonAdapter.new,
      bytes: utf8.encode(_shared([gap('zork'), gap('blit')])),
      lessons: {
        'zork': [_swing],
      },
    );
    await _import(tester);
    expect(_ask, findsNothing);
    expect(await _stored(repos), {
      'Shared Reel': ['swing', 'blit'],
    });
  });

  testWidgets('without the lessons in the tree nothing is asked', (
    tester,
  ) async {
    await _review(
      tester,
      scope: false,
      bytes: _sheet({
        'Rory': ['zork'],
      }),
    );
    await _import(tester);
    expect(_ask, findsNothing);
  });

  testWidgets('one dance taken again from a file is read with the lessons', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final controller = WordingLessonsController(repos.wordingLessons);
    addTearDown(controller.dispose);
    late BuildContext context;
    await tester.pumpWidget(
      WordingLessonsScope(
        controller: controller,
        child: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(lessonsReparserOf(context), isNull);
    await controller.teach(
      text: 'zork',
      figures: [_swing],
      form: DanceForm.contra,
    );
    final plan = await planSingleDanceJson(
      repos,
      _shared([customFigure('zork', origin: CustomOrigin.importGap)]),
      reparse: lessonsReparserOf(context),
    );
    expect((plan.draft.dance.figuresSource as DecodedFigures).figures, [
      _swing,
    ]);
  });
}
