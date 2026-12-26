import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../storage/test_database.dart';

String Function() _ids() {
  var n = 0;
  return () => 'id-${n++}';
}

/// A spreadsheet import (#2329): reading, mapping and committing.
void main() {
  late CompendiumDatabase db;
  late DanceRepository dances;
  late ChoreographerRepository choreographers;
  late TagRepository tags;
  late CustomFieldDefRepository fields;
  late ImportPipeline pipeline;
  late CsvImporter importer;
  final now = DateTime.utc(2026, 11, 23);

  setUp(() {
    db = openTestDatabase();
    dances = DanceRepository(db, contraTaxonomy);
    choreographers = ChoreographerRepository(db);
    tags = TagRepository(db);
    fields = CustomFieldDefRepository(db);
    pipeline = ImportPipeline(dances, choreographers);
    importer = CsvImporter(pipeline, tags, fields);
  });
  tearDown(() => db.close());

  const columns = [
    CsvColumnMapping(CsvColumnTarget.title),
    CsvColumnMapping(CsvColumnTarget.authors),
    CsvColumnMapping(CsvColumnTarget.tags),
    CsvColumnMapping(CsvColumnTarget.figures),
    CsvColumnMapping(CsvColumnTarget.callingNotes),
  ];

  CsvImportMapping mapping(
    String separator, {
    List<CsvColumnMapping> cols = columns,
    Map<String, CustomFieldDef> existing = const {},
  }) => CsvImportMapping(
    separator: separator,
    hasHeader: true,
    columns: cols,
    existingFields: existing,
  );

  Future<ImportBatchResult> plan(String text, CsvImportMapping m) =>
      pipeline.plan(
        CsvAdapter(),
        ImportRequest(payload: text, options: {CsvAdapter.mappingOption: m}),
      );

  String sheet(String s) =>
      '\uFEFF'
      'Title${s}Authors${s}Tags${s}Figures${s}Notes\r\n'
      '"Rory O\'More"$s"Pat Shaw & Mary Example"$s"Jig, Favourite"$s'
      '"neighbors balance and swing\npartners swing"$s"Say ""slide"" early"\r\n'
      'Petronella$s$s$s"A1 petronella; partners swing"$s\r\n';

  group('reading', () {
    test('comma, semicolon and tab sheets plan the same dances', () async {
      final planned = <List<Object?>>[];
      for (final s in [',', ';', '\t']) {
        final batch = await plan(sheet(s), mapping(s));
        expect(batch.errors, isEmpty, reason: 'separator ${s.codeUnits}');
        planned.add([
          for (final r in batch.records)
            [
              r.draft.dance.title,
              r.draft.authorNames,
              r.draft.dance.tagIds,
              r.draft.dance.callingNotes,
              (r.draft.dance.figuresSource as DecodedFigures).figures,
            ],
        ]);
      }
      expect(planned[1], planned[0]);
      expect(planned[2], planned[0]);
      final first = planned[0].first as List<Object?>;
      expect(first[0], "Rory O'More");
      expect(first[1], ['Pat Shaw', 'Mary Example']);
      expect(first[2], [
        '${kCsvTagPlaceholderPrefix}Jig',
        '${kCsvTagPlaceholderPrefix}Favourite',
      ]);
      expect(first[3], 'Say "slide" early');
      expect(first[4], hasLength(2));
    });

    test(r'tags and tunes honour \, and \\, and read an old export, or a '
        'hand-typed sheet with no backslash, as they always did', () async {
      const cols = [
        CsvColumnMapping(CsvColumnTarget.title),
        CsvColumnMapping(CsvColumnTarget.tags),
        CsvColumnMapping(CsvColumnTarget.tunes),
      ];
      final batch = await plan(
        'Title,Tags,Tunes\r\n'
        '"Old","Jig, Favourite","Reel, Hornpipe; Strathspey"\r\n'
        r'"New","Hey\, Ho, Back\\slash","Say\, What, C:\temp"'
        '\r\n',
        mapping(',', cols: cols),
      );
      expect(batch.errors, isEmpty);
      final old = batch.records[0].draft.dance;
      expect(old.tagIds, [
        '${kCsvTagPlaceholderPrefix}Jig',
        '${kCsvTagPlaceholderPrefix}Favourite',
      ]);
      expect((old.tunesSource as DecodedTunes).tunes, [
        'Reel',
        'Hornpipe',
        'Strathspey',
      ]);
      final escaped = batch.records[1].draft.dance;
      expect(escaped.tagIds, [
        '${kCsvTagPlaceholderPrefix}Hey, Ho',
        '${kCsvTagPlaceholderPrefix}Back\\slash',
      ]);
      expect((escaped.tunesSource as DecodedTunes).tunes, [
        'Say, What',
        r'C:\temp',
      ]);
    });

    test(r'authors honour \, and \\ in the CSV, and an old export or a '
        'hand-typed cell reads as it always did (#2332)', () async {
      const cols = [
        CsvColumnMapping(CsvColumnTarget.title),
        CsvColumnMapping(CsvColumnTarget.authors),
      ];
      Future<List<String>> authors(String cell) async {
        final batch = await plan(
          'Title,Authors\r\n"T","${cell.replaceAll('"', '""')}"\r\n',
          mapping(',', cols: cols),
        );
        expect(batch.errors, isEmpty);
        return batch.records.single.draft.authorNames;
      }

      expect(await authors(r'Smith\, John, Mary Example'), [
        'Smith, John',
        'Mary Example',
      ]);
      expect(await authors(r'Doe\, Jr., Bob'), ['Doe, Jr.', 'Bob']);
      expect(await authors(r'C:\temp\\x, Ann'), [r'C:\temp\x', 'Ann']);
      // No backslash: today's splitting, suffix protection included.
      expect(await authors('Ann Lee, Bob Ray and Cy Day'), [
        'Ann Lee',
        'Bob Ray',
        'Cy Day',
      ]);
      expect(await authors('Jane Doe, Jr., Bob'), ['Jane Doe, Jr.', 'Bob']);
      // The escape protects the comma only: a word delimiter still splits.
      expect(await authors(r'Smith\, John and Jo'), ['Smith, John', 'Jo']);
    });

    test('a figures cell, a ;-separated cell and per-phrase columns give '
        'the figures the fan-out gives for the same lines', () async {
      const lines = ['neighbors balance and swing', 'partners swing'];
      final expected = [for (final l in lines) ...parseFigureLinesFanOut(l)];
      List<Figure> figuresOf(StructuredDraft d) =>
          (d.dance.figuresSource as DecodedFigures).figures;

      final perLine = await plan(
        'Title,Figures\r\nA,"${lines.join('\n')}"\r\n',
        mapping(
          ',',
          cols: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.figures),
          ],
        ),
      );
      final semicolons = await plan(
        'Title,Figures\r\nA,"${lines.join('; ')}"\r\n',
        mapping(
          ',',
          cols: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.figures),
          ],
        ),
      );
      final phrases = await plan(
        'Title,B1,A1\r\nA,${lines[1]},${lines[0]}\r\n',
        mapping(
          ',',
          cols: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping.phrase('B1'),
            CsvColumnMapping.phrase('A1'),
          ],
        ),
      );
      for (final batch in [perLine, semicolons, phrases]) {
        expect(figuresOf(batch.records.single.draft), expected);
      }
    });

    test("a ';' line's later figure stores 0, sharing the line's count "
        '(issue #2602)', () async {
      final batch = await plan(
        'Title,Figures\r\nA,"(8) Partner swing; cast down\n(8) Circle left"\r\n',
        mapping(
          ',',
          cols: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.figures),
          ],
        ),
      );
      final figures =
          (batch.records.single.draft.dance.figuresSource as DecodedFigures)
              .figures;
      expect(figures.map((f) => f.move), ['swing', 'cast', 'circle']);
      expect([for (final f in figures) f.params['beats']], [8, 0, 8]);
    });

    Future<List<Figure>> figuresFromCell(
      String cell, {
      CsvValueVocabulary vocab = const CsvValueVocabulary(),
    }) async {
      final batch = await plan(
        'Title,Figures\r\nA,"$cell"\r\n',
        CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.figures),
          ],
          vocabulary: vocab,
        ),
      );
      return (batch.records.single.draft.dance.figuresSource as DecodedFigures)
          .figures;
    }

    test(
      "a ';' line whose clauses state their own counts keeps each one",
      () async {
        for (final (cell, beats) in [
          (
            'Partner swing (4 beats); cast down (4 beats)\n(8) Circle left',
            [4, 4, 8],
          ),
          ('(8) Partner swing; (4) cast down\n(8) Circle left', [8, 4, 8]),
          // A count ending the first clause is its own; the next has none.
          ('Partner swing (8 beats); cast down\n(8) Circle left', [8, null, 8]),
        ]) {
          final figures = await figuresFromCell(cell);
          expect(figures.map((f) => f.move), [
            'swing',
            'cast',
            'circle',
          ], reason: cell);
          expect(
            [for (final f in figures) f.params['beats']],
            beats,
            reason: cell,
          );
        }
      },
    );

    test("a per-clause line the fan-out does not read one figure per clause "
        'reads as it did before', () async {
      for (final line in [
        // A clause read as a note.
        'Partner swing (8 beats); face down the hall',
        // A clause it cannot read.
        '(8) Partner swing; (4) cast down; zzzz qqq',
        // A meanwhile.
        '(8) Ladies chain || gents allemande; (8) swing',
      ]) {
        final figures = await figuresFromCell('$line\n(8) Circle left');
        final counted = line.startsWith('(8) ');
        final before = parseFigureLinesFanOut(
          counted ? line.substring(4) : line,
          beats: counted ? 8 : 0,
          laterClausesShareLineCount: true,
        );
        expect(figures.take(figures.length - 1), before, reason: line);
      }
    });

    test('a bracketed spoken amount stays its note, and each count its '
        "clause's", () async {
      final figures = await figuresFromCell(
        '(8) Allemande left (once and a half); (8) swing\n(8) Circle left',
      );
      expect(figures.map((f) => f.move), ['allemande', 'swing', 'circle']);
      expect(figures.first.note, 'once and a half');
      expect([for (final f in figures) f.params['beats']], [8, 8, 8]);
    });

    test(
      'a clause counted in bars is given no count, after a counted one too',
      () async {
        final figures = await figuresFromCell(
          'Circle left (4 beats); swing (2 bars)\n(8) Pass through',
        );
        expect(figures.map((f) => f.move), ['circle', 'swing', 'pass_through']);
        expect(figures[1].note, '2 bars');
        expect([for (final f in figures) f.params['beats']], [4, null, 8]);
        // After the line's own leading count too, rather than sharing it.
        final led = await figuresFromCell(
          '(4) Circle left; swing (2 bars)\n(8) Pass through',
        );
        expect(led[1].note, '2 bars');
        expect([for (final f in led) f.params['beats']], [4, null, 8]);
      },
    );

    test(
      'a per-clause count outside the beats range reads as before',
      () async {
        // As before: the line's leading count is shared, the 9999 is not read.
        final shared = await figuresFromCell(
          '(8) Circle left; (9999) swing\n(8) Pass through',
        );
        expect(shared.map((f) => f.move), ['circle', 'swing', 'pass_through']);
        expect([for (final f in shared) f.params['beats']], [8, 0, 8]);
        // As before: the line ending in an unreadable count is kept as text.
        final kept = await figuresFromCell(
          'Circle left (4 beats); swing (65 beats)\n(8) Pass through',
        );
        expect(kept.first.isCustom, isTrue);
      },
    );

    test("a ';' inside brackets does not split a clause", () async {
      final figures = await figuresFromCell(
        'Allemande left [once; twice] (8 beats); swing (8 beats)\n'
        '(8) Circle left',
      );
      expect(figures.map((f) => f.move), ['allemande', 'swing', 'circle']);
      expect(figures.first.note, 'once; twice');
      expect([for (final f in figures) f.params['beats']], [8, 8, 8]);
    });

    test('a progression mark inside the line is not a clause count', () async {
      // Not this path's: the line reads as it did before, one custom.
      final figures = await figuresFromCell(
        'Partner swing (4 beats) ¶; cast down (4 beats)\n(8) Circle left',
      );
      expect(figures.first.isCustom, isTrue);
    });

    test('a count of 0 is not put on its clause, nor shared', () async {
      final own = await figuresFromCell(
        '(0) Partner swing; (4) cast down\n(8) Circle left',
      );
      expect(own.map((f) => f.move), ['swing', 'cast', 'circle']);
      expect([for (final f in own) f.params['beats']], [null, 4, 8]);
      // A later clause's leading 0 does not make the clauses counted.
      final later = await figuresFromCell(
        'Partner swing; (0) cast down (8 beats)\n(8) Circle left',
      );
      expect(later.first.params['beats'], 8);
    });

    Future<List<Figure>> ecdFigures(String cell, {String meter = ''}) async {
      final batch = await plan(
        'Title,Form,Meter,Figures\r\nA,ecd,$meter,"$cell"\r\n',
        CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.form),
            CsvColumnMapping(CsvColumnTarget.meter),
            CsvColumnMapping(CsvColumnTarget.figures),
          ],
        ),
      );
      return (batch.records.single.draft.dance.figuresSource as DecodedFigures)
          .figures;
    }

    test("an English dance's count in bars is read in beats by the row's "
        'meter', () async {
      const cell =
          'A1  partners swing (2 bars)\n'
          '    then turn\n'
          'neighbors balance (1½ bars) ¶\n'
          'circle left (2 bars); neighbors swing (2 bars)\n'
          'pass through (40 bars)';
      // Beats a bar: 3/4 and 9/8 are 3, 6/8 is 2. A half bar of an odd bar,
      // and 40 bars past the beats range, are not counts.
      for (final (meter, beats) in [
        ('3/4', [6, null, 6, 6, null]),
        ('6/8', [4, 3, 4, 4, null]),
        ('9/8', [6, null, 6, 6, null]),
        // No meter: the sheet holds no phrase structure to count by.
        ('', [null, null, null, null, null]),
      ]) {
        final figures = await ecdFigures(cell, meter: meter);
        expect(
          [for (final f in figures) f.move],
          [
            'ecd_swing',
            'ecd_balance',
            'ecd_circle',
            'ecd_swing',
            'ecd_pass_through',
          ],
          reason: meter,
        );
        expect(
          [for (final f in figures) f.params['beats']],
          beats,
          reason: meter,
        );
        expect(figures.first.note, 'then turn', reason: meter);
        expect(figures[1].progression, isTrue, reason: meter);
      }
    });

    test(
      "a contra row's count in bars is not read, whatever its meter",
      () async {
        final batch = await plan(
          'Title,Meter,Figures\r\nA,2/4,"circle left (2 bars)\n(8) pass through"\r\n',
          CsvImportMapping(
            separator: ',',
            hasHeader: true,
            columns: const [
              CsvColumnMapping(CsvColumnTarget.title),
              CsvColumnMapping(CsvColumnTarget.meter),
              CsvColumnMapping(CsvColumnTarget.figures),
            ],
          ),
        );
        final figures =
            (batch.records.single.draft.dance.figuresSource as DecodedFigures)
                .figures;
        expect(figures.first.params['beats'], isNull);
      },
    );

    test("a mixed-meter English dance's spreadsheet export reads back with "
        'its counts', () async {
      final dance = Dance(
        id: 'd',
        title: 'A',
        form: DanceForm.ecd,
        phraseStructure: '2*8*2 + 2*8*3',
        meter: '3/4',
        figures: [
          for (final (move, params) in [
            ('swing', {'who': 'partners'}),
            ('circle', {'direction': 'left'}),
            ('swing', {'who': 'neighbors'}),
          ])
            testFigure(move: move, params: {...params, 'beats': 12}),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final renderer = FigureRenderer(contraTaxonomy);
      final content = DanceCardContent.build(
        dance,
        dialect: Dialect.canonical,
        authorNames: const [],
        formationLabel: '',
        statusLabel: '',
        renderer: renderer,
      );
      final cell = danceCardFigureLines(
        dance,
        content,
        renderer: renderer,
        mixedMeterInBeats: true,
      ).join('\n');
      expect(cell, isNot(contains('bars')));
      final figures = await ecdFigures(cell, meter: '3/4');
      expect(
        [for (final f in figures) f.params['beats']],
        [12, 12, 12],
        reason: cell,
      );
    });

    test("an English row's figures are read as English figures", () async {
      final figures = await ecdFigures(
        'A1  partners set (2 bars)\n'
        'A2  partners set and turn single (4 bars)',
        meter: '3/4',
      );
      expect(figures.map((f) => f.move), ['ecd_set', 'sequence']);
      expect([for (final f in figures) f.params['beats']], [6, 12]);
    });

    test("an English dance's export reads back with its figures", () async {
      final dance = Dance(
        id: 'd',
        title: 'A',
        form: DanceForm.ecd,
        meter: '3/4',
        figures: [
          parseEcdFigureLine('partners set', beats: 6)!,
          parseEcdFigureLine('turn single', beats: 6)!,
        ],
        createdAt: now,
        updatedAt: now,
      );
      final renderer = FigureRenderer(shippedTaxonomies.anyForm);
      final content = DanceCardContent.build(
        dance,
        dialect: Dialect.canonical,
        authorNames: const [],
        formationLabel: '',
        statusLabel: '',
        renderer: renderer,
      );
      final cell = danceCardFigureLines(
        dance,
        content,
        renderer: renderer,
        mixedMeterInBeats: true,
      ).join('\n');
      final figures = await ecdFigures(cell, meter: '3/4');
      expect(figures.map((f) => f.move), [
        'ecd_set',
        'ecd_turn_single',
      ], reason: cell);
      expect(
        [for (final f in figures) f.params['beats']],
        [6, 6],
        reason: cell,
      );
    });

    test(
      "a named phrase's label alone, as the export writes it, is read off",
      () async {
        final figures = await figuresFromCell(
          'A  partners swing (8 beats)\nB  circle left (8 beats)',
        );
        expect(figures.map((f) => f.move), ['swing', 'circle']);
      },
    );

    test("a Leads/Follows export reads back in the caller's dialect", () async {
      final dance = Dance(
        id: 'd',
        title: 'A',
        figures: [
          testFigure(
            move: 'swing',
            params: const {'who': 'partners', 'beats': 8},
          ),
          testFigure(
            move: 'chain',
            params: const {'who': 'role2s', 'beats': 8},
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final renderer = FigureRenderer(contraTaxonomy);
      final content = DanceCardContent.build(
        dance,
        dialect: Dialect.leadsFollows,
        authorNames: const [],
        formationLabel: '',
        statusLabel: '',
        renderer: renderer,
      );
      final cell = danceCardFigureLines(
        dance,
        content,
        renderer: renderer,
      ).join('\n');
      expect(cell, contains('follows'));
      final batch = await plan(
        'Title,Figures\r\nA,"$cell"\r\n',
        CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.figures),
          ],
          vocabulary: CsvValueVocabulary(
            dialects: DialectsByForm.all(Dialect.leadsFollows),
          ),
        ),
      );
      final figures =
          (batch.records.single.draft.dance.figuresSource as DecodedFigures)
              .figures;
      expect(figures.map((f) => f.move), ['swing', 'chain'], reason: cell);
      expect(figures.last.params['who'], 'role2s');
    });

    test("an English ';' line is read clause by clause, as the editor reads "
        'it', () async {
      final figures = await ecdFigures(
        '(8) partners set; turn single\n'
        '(4) set; turn single (2 bars) ¶\n'
        '(8) circle left',
        meter: '2/2',
      );
      expect(figures.map((f) => f.move), [
        'ecd_set',
        'ecd_turn_single',
        'ecd_set',
        'ecd_turn_single',
        'ecd_circle',
      ]);
      expect([for (final f in figures) f.params['beats']], [8, 0, 4, 4, 8]);
      expect(
        [for (final f in figures) f.progression],
        [false, false, false, true, false],
      );
    });

    test("a one-line cell of a Leads/Follows joined line reads back in the "
        "caller's dialect", () async {
      final batch = await plan(
        'Title,Figures\r\nA,A1  partner swing; follows chain (8 beats)\r\n',
        CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.figures),
          ],
          vocabulary: CsvValueVocabulary(
            dialects: DialectsByForm.all(Dialect.leadsFollows),
          ),
        ),
      );
      final figures =
          (batch.records.single.draft.dance.figuresSource as DecodedFigures)
              .figures;
      expect(figures.map((f) => f.move), ['swing', 'chain']);
      expect([for (final f in figures) f.params['beats']], [8, 0]);
    });

    test("an English ';' line with bar ranges keeps its one reading", () async {
      final figures = await ecdFigures(
        '(1-4) partners set; (5-8) turn single\n(8) circle left',
        meter: '2/2',
      );
      expect(figures.first.isCustom, isTrue);
      expect(figures.first.params['beats'], 16);
    });

    test('a one-line cell that reads in full stays whole, a clause read as '
        'a note', () async {
      final noted = await figuresFromCell(
        'A1  Ladies chain to partner; face down (8 beats)',
      );
      expect(noted.single.move, 'chain');
      expect(noted.single.params['beats'], 8);
      expect(noted.single.note, contains('face down'));
    });

    test(
      "an English dance's joined export line reads back with its stored 0",
      () async {
        final dance = Dance(
          id: 'd',
          title: 'A',
          form: DanceForm.ecd,
          meter: '3/4',
          figures: [
            parseEcdFigureLine('partners set', beats: 6)!,
            testFigure(move: 'ecd_turn_single', params: const {'beats': 0}),
            parseEcdFigureLine('circle left', beats: 6)!,
          ],
          createdAt: now,
          updatedAt: now,
        );
        final renderer = FigureRenderer(shippedTaxonomies.anyForm);
        final content = DanceCardContent.build(
          dance,
          dialect: Dialect.canonical,
          authorNames: const [],
          formationLabel: '',
          statusLabel: '',
          renderer: renderer,
        );
        final cell = danceCardFigureLines(
          dance,
          content,
          renderer: renderer,
          mixedMeterInBeats: true,
        ).join('\n');
        final figures = await ecdFigures(cell, meter: '3/4');
        expect(figures.map((f) => f.move), [
          'ecd_set',
          'ecd_turn_single',
          'ecd_circle',
        ], reason: cell);
        expect(
          [for (final f in figures) f.params['beats']],
          [6, 0, 6],
          reason: cell,
        );
      },
    );

    test("a free-form square's export reads back with its stored 0", () async {
      Future<List<Object?>> roundTrip(List<Figure> figures) async {
        final dance = Dance(
          id: 'd',
          title: 'A',
          form: DanceForm.square,
          formation: const Formation(FormationShape.square),
          squareKind: SquareKind.patter,
          figures: figures,
          createdAt: now,
          updatedAt: now,
        );
        final renderer = FigureRenderer(contraTaxonomy);
        final content = DanceCardContent.build(
          dance,
          dialect: Dialect.canonical,
          authorNames: const [],
          formationLabel: '',
          statusLabel: '',
          renderer: renderer,
        );
        final cell = danceCardFigureLines(
          dance,
          content,
          renderer: renderer,
        ).join('\n').replaceAll('"', '""');
        final batch = await plan(
          'Title,Form,Figures\r\nA,square,"$cell"\r\n',
          CsvImportMapping(
            separator: ',',
            hasHeader: true,
            columns: const [
              CsvColumnMapping(CsvColumnTarget.title),
              CsvColumnMapping(CsvColumnTarget.form),
              CsvColumnMapping(CsvColumnTarget.figures),
            ],
          ),
        );
        return [
          for (final f
              in (batch.records.single.draft.dance.figuresSource
                      as DecodedFigures)
                  .figures)
            f.params['beats'],
        ];
      }

      // Contra figures squares have no counterpart for, which a square
      // dance takes as borrowed figures (ADR-010 §9, the flip); one squares
      // have their own of (a swing, a circle) would come back as text.
      final gnat = testFigure(
        move: 'box_the_gnat',
        params: const {'who': 'partners', 'beats': 8},
      );
      final madRobin = testFigure(
        move: 'mad_robin',
        params: const {'beats': 8},
      );
      expect(
        shippedCounterparts.isShadowed('box_the_gnat', DanceForm.square),
        isFalse,
      );
      expect(
        shippedCounterparts.isShadowed('mad_robin', DanceForm.square),
        isFalse,
      );
      expect(shippedCounterparts.isShadowed('cast', DanceForm.square), isFalse);
      // Among other lines.
      expect(
        await roundTrip([
          gnat,
          testFigure(
            move: 'cast',
            params: const {'direction': 'down', 'beats': 0},
          ),
          madRobin,
        ]),
        [8, 0, 8],
      );
      // Its only line, with a note after it, which puts the cell on two lines.
      expect(
        await roundTrip([
          gnat,
          testFigure(
            move: 'cast',
            params: const {'direction': 'down', 'beats': 0},
            note: 'twirl',
          ),
        ]),
        [8, 0],
      );
    });

    test("a square row's line contra reads into figures squares have their "
        'own of keeps every count its clauses state', () async {
      // `(8) Swing partner; (8) Promenade` stays text in a square dance (a
      // swing and a promenade are squares' own; ADR-010 §9, the maintainer's
      // decision on the flip), and a multi-line cell keeps the line whole:
      // it carries both clauses' counts, so the cell adds up as it did when
      // the line came in as contra figures.
      final batch = await plan(
        'Title,Form,Figures\r\n'
        'A,square,"A1  (8) Swing partner; (8) Promenade\n'
        'A2  (16) California twirl"\r\n',
        CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.form),
            CsvColumnMapping(CsvColumnTarget.figures),
          ],
        ),
      );
      final figures =
          (batch.records.single.draft.dance.figuresSource as DecodedFigures)
              .figures;
      expect(
        [for (final f in figures) (f.move, f.beats)],
        [(customMoveId, 16), ('california_twirl', 16)],
      );
    });

    test('a bare "Becket" formation reads as Becket (CW), with an info note, '
        'as every other importer reads it', () async {
      final batch = await plan(
        'Title,Formation\r\nA,Becket\r\nB,Becket — slow start\r\n',
        CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.formation),
          ],
          vocabulary: const CsvValueVocabulary(
            formations: {
              'becket (cw)': FormationShape.becketCw,
              'becket (ccw)': FormationShape.becketCcw,
              'improper': FormationShape.dupleImproper,
            },
          ),
          defaultForm: DanceForm.contra,
        ),
      );
      final plain = batch.records[0].draft;
      expect(plain.dance.formation.shape, FormationShape.becketCw);
      expect(plain.dance.callingNotes, isNot(contains('Becket')));
      expect(plain.issues.map((i) => (i.severity, i.code)), [
        (ImportIssueSeverity.info, kCsvBecketAssumedClockwise),
      ]);
      // The detail after the separator is still the detail.
      final detailed = batch.records[1].draft;
      expect(detailed.dance.formation.shape, FormationShape.becketCw);
      expect(detailed.dance.formation.detail, 'slow start');
      expect(detailed.issues.map((i) => i.code), [kCsvBecketAssumedClockwise]);
      // An explicit direction is read as written, with no note.
      final explicit = await plan(
        'Title,Formation\r\nA,Becket (CCW)\r\n',
        CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.formation),
          ],
          vocabulary: const CsvValueVocabulary(
            formations: {'becket (ccw)': FormationShape.becketCcw},
          ),
          defaultForm: DanceForm.contra,
        ),
      );
      final ccw = explicit.records.single.draft;
      expect(ccw.dance.formation.shape, FormationShape.becketCcw);
      expect(ccw.issues, isEmpty);
    });

    test('a value kept in the calling notes says which column it was in, '
        'and never carries the value itself', () async {
      final batch = await plan(
        'Title,Formation\r\nA,Zzz unknown shape\r\n',
        CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.formation),
          ],
          vocabulary: const CsvValueVocabulary(),
        ),
      );
      final issue = batch.records.single.draft.issues.single;
      expect(issue.code, kCsvValueKeptInNotes);
      expect(issue.data, {'column': 2});
    });

    test("a row with no type is English on an English formation, else the "
        "caller's choice where it holds the formation, else contra", () async {
      Future<Dance> danceOf(String formation, {DanceForm? defaultForm}) async {
        final batch = await plan(
          'Title,Formation\r\nA,$formation\r\n',
          CsvImportMapping(
            separator: ',',
            hasHeader: true,
            columns: const [
              CsvColumnMapping(CsvColumnTarget.title),
              CsvColumnMapping(CsvColumnTarget.formation),
            ],
            vocabulary: const CsvValueVocabulary(
              formations: {
                'duple minor': FormationShape.dupleMinor,
                'becket (cw)': FormationShape.becketCw,
                'improper': FormationShape.dupleImproper,
                'triple minor': FormationShape.tripleMinor,
                'circle': FormationShape.circle,
              },
              improperFormations: {
                'triple minor, improper': FormationShape.tripleMinor,
              },
            ),
            defaultForm: defaultForm,
          ),
        );
        return batch.records.single.draft.dance;
      }

      // No contra or square is danced in a duple minor, whatever the
      // caller chose.
      expect((await danceOf('Duple minor')).form, DanceForm.ecd);
      expect(
        (await danceOf('Duple minor', defaultForm: DanceForm.contra)).form,
        DanceForm.ecd,
      );
      // English sheets write contra's formations too: the caller's English
      // reads them as English ones.
      final improper = await danceOf('Improper', defaultForm: DanceForm.ecd);
      expect(improper.form, DanceForm.ecd);
      expect(improper.formation.shape, FormationShape.dupleMinor);
      expect(improper.formation.improper, isTrue);
      final becket = await danceOf('Becket (CW)', defaultForm: DanceForm.ecd);
      expect(becket.form, DanceForm.ecd);
      expect(becket.formation.shape, FormationShape.longways);
      expect(becket.formation.detail, 'Becket');
      // With no choice, or one that can't hold the formation, it is a
      // contra: no square is danced in a Becket or improper.
      expect((await danceOf('Becket (CW)')).form, DanceForm.contra);
      expect(
        (await danceOf('Improper', defaultForm: DanceForm.square)).form,
        DanceForm.contra,
      );
      // A square holds a circle, and a row with no formation, but not a
      // triple minor.
      expect(
        (await danceOf('Circle', defaultForm: DanceForm.square)).form,
        DanceForm.square,
      );
      expect(
        (await danceOf('', defaultForm: DanceForm.square)).form,
        DanceForm.square,
      );
      expect(
        (await danceOf('Triple minor', defaultForm: DanceForm.square)).form,
        DanceForm.contra,
      );
      // Only an English dance records improper apart from its shape.
      for (final chosen in [null, DanceForm.contra, DanceForm.square]) {
        final stated = await danceOf(
          '"Triple minor, improper"',
          defaultForm: chosen,
        );
        expect(stated.form, DanceForm.ecd, reason: '$chosen');
        expect(stated.formation.shape, FormationShape.tripleMinor);
        expect(stated.formation.improper, isTrue);
      }
      // A shape both offer takes the caller's choice, else contra.
      expect(
        (await danceOf('Triple minor', defaultForm: DanceForm.ecd)).form,
        DanceForm.ecd,
      );
      expect((await danceOf('Triple minor')).form, DanceForm.contra);
    });

    test('a row that states English keeps a contra formation as written, as '
        "the app's export of an unmigrated English dance writes it", () async {
      final batch = await plan(
        'Title,Type,Formation\r\nA,English,Becket (CW)\r\n',
        CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.form),
            CsvColumnMapping(CsvColumnTarget.formation),
          ],
          vocabulary: const CsvValueVocabulary(
            formations: {'becket (cw)': FormationShape.becketCw},
          ),
        ),
      );
      final dance = batch.records.single.draft.dance;
      expect(dance.form, DanceForm.ecd);
      expect(dance.formation.shape, FormationShape.becketCw);
    });

    test(
      "a Type cell of English, in any letter case, is an English dance",
      () async {
        final batch = await plan(
          'Title,Type\r\nA,english\r\nB,ECD\r\n',
          CsvImportMapping(
            separator: ',',
            hasHeader: true,
            columns: const [
              CsvColumnMapping(CsvColumnTarget.title),
              CsvColumnMapping(CsvColumnTarget.form),
            ],
          ),
        );
        expect(
          [for (final r in batch.records) r.draft.dance.form],
          [DanceForm.ecd, DanceForm.ecd],
        );
      },
    );

    test("an English dance's text card reads back as English, its joined line "
        'with it', () async {
      final dance = Dance(
        id: 'd',
        title: 'A',
        form: DanceForm.ecd,
        meter: '3/4',
        formation: const Formation(FormationShape.tripleMinor),
        figures: [
          parseEcdFigureLine('partners set', beats: 6)!,
          testFigure(move: 'ecd_turn_single', params: const {'beats': 0}),
          parseEcdFigureLine('circle left', beats: 6)!,
        ],
        createdAt: now,
        updatedAt: now,
      );
      final text = danceToPlainText(
        dance,
        dialect: Dialect.canonical,
        authorNames: const [],
        formationLabel: 'Triple minor',
        statusLabel: '',
        fields: DanceShareField.all,
      );
      expect(text, contains('Type: English'));
      final csv = textDocumentToCsv(readTextDocument(text));
      final header = readCsv(csv).first;
      final batch = await plan(
        csv,
        CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: [
            for (final name in header)
              switch (name) {
                kTextDocumentTitleColumn => const CsvColumnMapping(
                  CsvColumnTarget.title,
                ),
                'Type' => const CsvColumnMapping(CsvColumnTarget.form),
                'Meter' => const CsvColumnMapping(CsvColumnTarget.meter),
                kTextDocumentFiguresColumn => const CsvColumnMapping(
                  CsvColumnTarget.figures,
                ),
                _ => CsvColumnMapping.ignore,
              },
          ],
        ),
      );
      final read = batch.records.single.draft.dance;
      expect(read.form, DanceForm.ecd, reason: text);
      expect(read.figuresSource, isA<DecodedFigures>());
      final figures = (read.figuresSource as DecodedFigures).figures;
      expect(figures.map((f) => f.move), [
        'ecd_set',
        'ecd_turn_single',
        'ecd_circle',
      ], reason: text);
    });

    test('a numbered dancer leading a line is not a phrase label', () async {
      for (final (cell, who) in [
        ('N2 swing (8 beats)\n(8) Circle left', 'nextNeighbors'),
        ('A1 N2 swing (8 beats)\n(8) Circle left', 'nextNeighbors'),
        // Written as a label, it is one.
        ('N2: partners swing (8 beats)\n(8) Circle left', 'partners'),
      ]) {
        final figures = await figuresFromCell(cell);
        expect(figures.first.move, 'swing', reason: cell);
        expect(figures.first.params['who'], who, reason: cell);
      }
    });

    test(
      "a single-line cell keeps a bracket's ';' inside its figure",
      () async {
        final figures = await figuresFromCell(
          'Hey (PR;WL;NR;ML) (8 beats); partners swing (8 beats)',
        );
        expect(figures.map((f) => f.move), ['hey', 'swing']);
        expect([for (final f in figures) f.params['beats']], [8, 8]);
      },
    );

    test("this app's export of a ';' line's later clause reads back with "
        'its stored 0 (#2602)', () async {
      final dance = Dance(
        id: 'd',
        title: 'A',
        figures: [
          ...parseFigureLines(
            'Partner swing; cast down',
            beats: 8,
            frontEnd: tcbFigureFrontEnd,
            laterClausesShareLineCount: true,
          ),
          // One stored with no count keeps its default through the trip.
          Figure(move: 'balance', params: const {'who': 'neighbors'}),
          Figure(
            move: 'circle',
            params: const {'direction': 'left', 'beats': 8},
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final renderer = FigureRenderer(contraTaxonomy);
      final content = DanceCardContent.build(
        dance,
        dialect: Dialect.canonical,
        authorNames: const [],
        formationLabel: '',
        statusLabel: '',
        renderer: renderer,
      );
      final cell = danceCardFigureLines(
        dance,
        content,
        renderer: renderer,
      ).join('\n');
      final figures = await figuresFromCell(cell.replaceAll('"', '""'));
      expect(figures.map((f) => f.move), [
        'swing',
        'cast',
        'balance',
        'circle',
      ], reason: cell);
      expect(
        [for (final f in figures) f.params['beats']],
        [8, 0, null, 8],
        reason: cell,
      );
    });

    test('a leading count stays when a count in bars cannot be read', () async {
      // A contra has no bar length.
      final figures = await figuresFromCell(
        '(8) Circle left (2 bars)\n(8) Pass through',
      );
      expect(figures.first.params['beats'], 8);
    });

    test(
      'a numbered dancer written as a label, with two spaces, is one',
      () async {
        final figures = await figuresFromCell(
          'N2  partners swing (8 beats)\n(8) Circle left',
        );
        expect(figures.first.params['who'], 'partners');
      },
    );

    test(
      "a one-line cell with a bracket left open splits at every ';'",
      () async {
        final figures = await figuresFromCell(
          'Circle left (3 places; partners swing (8 beats); pass through',
        );
        expect(figures.map((f) => f.move).skip(1), ['swing', 'pass_through']);
      },
    );

    test("a one-line cell in the export's own form is read whole", () async {
      final figures = await figuresFromCell(
        'A1  partner swing; cast down (8 beats)',
      );
      expect(figures.map((f) => f.move), ['swing', 'cast']);
      expect([for (final f in figures) f.params['beats']], [8, 0]);
    });

    test(
      "a one-line cell of several labelled lines splits at each ';'",
      () async {
        final figures = await figuresFromCell(
          'A1  neighbor balance and swing (16 beats); A2  long lines (8 beats)',
        );
        expect(figures.map((f) => f.move), ['swing', 'long_lines']);
        expect([for (final f in figures) f.params['beats']], [16, 8]);
      },
    );

    test("a one-line cell in the export's form that does not read whole "
        'reads part by part', () async {
      final figures = await figuresFromCell(
        'A1  frobnicate; partner swing (8 beats)',
      );
      expect(figures.map((f) => f.move), ['custom', 'swing']);
      expect(figures.last.params['beats'], 8);
    });

    test('a count in bars on a clause stays its note', () async {
      final figures = await figuresFromCell(
        'Circle left (2 bars); swing (4 beats)\n(8) Pass through',
      );
      expect(figures.map((f) => f.move), ['circle', 'swing', 'pass_through']);
      expect(figures.first.note, '2 bars');
      expect([for (final f in figures) f.params['beats']], [null, 4, 8]);
    });

    test("a later clause's dancer is read with its own count", () async {
      final figures = await figuresFromCell(
        'Circle left (8 beats); N2 swing (8 beats)\n(8) Pass through',
      );
      expect(figures.map((f) => f.move), ['circle', 'swing', 'pass_through']);
      expect(figures[1].params['who'], 'nextNeighbors');
      expect([for (final f in figures) f.params['beats']], [8, 8, 8]);
    });

    test('per-clause counts in any form the sheet reads are kept', () async {
      const vocab = CsvValueVocabulary(beatWords: {'schläge'});
      for (final (cell, beats) in [
        // This sheet's own beat word, spaces in the brackets.
        ('Partner swing (4 Schläge); cast down (4 Schläge)', [4, 4]),
        ('(8) Partner swing; ( 4 ) cast down', [8, 4]),
        // A count leading the line and one ending it are both the clauses'.
        ('(12) Partner swing; cast down (4 beats)', [12, 4]),
      ]) {
        final figures = await figuresFromCell(
          '$cell\n(8) Circle left',
          vocab: vocab,
        );
        expect(figures.map((f) => f.move), [
          'swing',
          'cast',
          'circle',
        ], reason: cell);
        expect(
          [for (final f in figures) f.params['beats']],
          [...beats, 8],
          reason: cell,
        );
      }
    });

    test("one count, leading or ending the line, is the line's", () async {
      for (final cell in [
        'Partner swing; cast down (8 beats)',
        '(8) Partner swing; cast down',
        // A stated 0 does not make the clauses counted one by one.
        '(8) Partner swing; (0) cast down',
      ]) {
        final figures = await figuresFromCell('$cell\n(8) Circle left');
        expect(
          [for (final f in figures) f.params['beats']],
          [8, 0, 8],
          reason: cell,
        );
      }
    });

    test(
      'a progression mark after per-clause counts is the last figure\'s',
      () async {
        final figures = await figuresFromCell(
          '(8) Circle left\nPartner swing (4 beats); cast down (4 beats) ¶',
        );
        expect([for (final f in figures) f.progression], [false, false, true]);
        expect([for (final f in figures) f.params['beats']], [8, 4, 4]);
      },
    );

    test('a per-clause line with a clause it cannot read is read as before, '
        'and its text reads back the same after an export', () async {
      final first = await figuresFromCell(
        'Partner swing (4 beats); zzz qqq (4 beats)\n(8) Circle left',
      );
      expect(first.first.isCustom, isTrue);
      expect(first.first.params['text'], 'Partner swing (4 beats); zzz qqq');
      expect(first.first.params['beats'], 4);
      // The export writes the custom's text with its count after it.
      final again = await figuresFromCell(
        '${first.first.params['text']} (4 beats)\n(8) Circle left',
      );
      expect(again.first.params['text'], first.first.params['text']);
    });

    test('a count after a line is its beats only where the line is one '
        'figure', () async {
      final one = await figuresFromCell('Circle left (8)\n(8) Circle right');
      expect(one.first.params['beats'], 8);
      expect(one.first.note, isNull);
      // A line whose last count is its last figure's keeps it as that one's
      // note, as before.
      final [circle, turn, _] = await figuresFromCell(
        'circle left; turn alone (4)\n(8) Circle right',
      );
      expect(circle.params.containsKey('beats'), isFalse);
      expect(turn.note, '4');
      final [counted, _] = await figuresFromCell(
        'Women set (4), turn single right (4)\n(8) Circle right',
      );
      expect(counted.isSequence, isTrue);
      expect(counted.params['beats'], 8);
    });

    test('a line typed with two counts that disagree comes back from an export '
        'as it was', () async {
      final typed = parseFreeTextFigureEntry('(8) neighbor swing (16)').single;
      expect(typed.isCustom, isTrue);
      final [again, _] = await figuresFromCell(
        'A1  ${typed.params['text']} (${typed.beats} beats) ¶\n'
        'A2  circle left (8 beats)',
      );
      expect(again.isCustom, isTrue);
      expect(again.params['text'], typed.params['text']);
      expect(again.params['beats'], 16);
      expect(again.progression, isTrue);
    });

    test("a meanwhile's count in front is the group's, and one after its last "
        "side is that side's", () async {
      // The line docs/user/authoring.md gives, its counts bare and in beats.
      for (final line in [
        '(16) circle left (4) || neighbor swing (8)',
        '(16) circle left (4 beats) || neighbor swing (8 beats)',
      ]) {
        final [group, _] = await figuresFromCell('$line\n(8) Circle right');
        expect(group.isMeanwhile, isTrue, reason: line);
        expect(group.beats, 16, reason: line);
        expect(group.subFigures.map((f) => f.move), [
          'circle',
          'swing',
        ], reason: line);
        expect(group.subFigures.map((f) => f.params['beats']), [
          4,
          8,
        ], reason: line);
      }
    });

    test(
      'an unreadable line becomes an unrecognized figure with its text',
      () async {
        final batch = await plan(
          'Title,Figures\r\nA,zorbulate the gizmo\r\n',
          mapping(
            ',',
            cols: const [
              CsvColumnMapping(CsvColumnTarget.title),
              CsvColumnMapping(CsvColumnTarget.figures),
            ],
          ),
        );
        final figure =
            (batch.records.single.draft.dance.figuresSource as DecodedFigures)
                .figures
                .single;
        expect(figure.isCustom, isTrue);
        expect(figure.params['text'], 'zorbulate the gizmo');
      },
    );

    test('a value that does not fit its field is kept in the calling notes '
        'with a note, never dropped', () async {
      final count = CustomFieldDef(
        id: 'f-count',
        key: 'count',
        label: 'Count',
        type: CustomFieldType.number,
      );
      final batch = await plan(
        'Title,Formation,Count\r\nA,Hexagonal,many\r\n',
        mapping(
          ',',
          cols: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.formation),
            CsvColumnMapping.customField('f-count'),
          ],
          existing: {count.id: count},
        ),
      );
      final draft = batch.records.single.draft;
      expect(draft.dance.callingNotes, 'Formation: Hexagonal\n\nCount: many');
      expect(
        draft.issues.where((i) => i.code == kCsvValueKeptInNotes),
        hasLength(2),
      );
      expect(draft.dance.customFields, isEmpty);
    });

    test('a row without a title is an error and plans nothing', () async {
      final batch = await plan(
        'Title,Notes\r\n,just notes\r\nB,x\r\n',
        mapping(
          ',',
          cols: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.callingNotes),
          ],
        ),
      );
      expect(batch.records.map((r) => r.draft.dance.title), ['B']);
      expect(batch.errors, hasLength(1));
    });
  });

  group('reading this app\'s own export back', () {
    test(
      'a localized beat count, the progression mark, the formula guard, '
      'an improper formation and a choice in another case read back',
      () async {
        final season = CustomFieldDef(
          id: 'f-season',
          key: 'season',
          label: 'Season',
          type: CustomFieldType.choice,
          choices: ['Winter', 'Summer'],
        );
        final m = CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.form),
            CsvColumnMapping(CsvColumnTarget.formation),
            CsvColumnMapping(CsvColumnTarget.figures),
            CsvColumnMapping.customField('f-season'),
          ],
          vocabulary: const CsvValueVocabulary(
            improperFormations: {'longways improper': FormationShape.longways},
            beatWords: {'schläge'},
          ),
          existingFields: {season.id: season},
        );
        final batch = await plan(
          'Titel,Typ,Formation,Figuren,Season\r\n'
          "'=Odd title,ecd,Longways improper,"
          '"A1  partners swing (16 Schläge) ¶",winter\r\n',
          m,
        );
        final draft = batch.records.single.draft;
        expect(draft.dance.title, '=Odd title');
        expect(draft.dance.formation.shape, FormationShape.longways);
        expect(draft.dance.formation.improper, isTrue);
        final figure =
            (draft.dance.figuresSource as DecodedFigures).figures.single;
        expect(figure.beats, 16);
        expect(figure.progression, isTrue);
        expect(draft.dance.customFields.single.value, 'Winter');
        expect(draft.dance.callingNotes, isEmpty);
      },
    );

    test('an apostrophe before an ordinary word is kept', () {
      expect(unguardCsvFormula("'tis"), "'tis");
      expect(unguardCsvFormula("'=1+1"), '=1+1');
    });
  });

  group('review round 1 (#2329)', () {
    CsvImportMapping m(
      List<CsvColumnMapping> cols, {
      CsvValueVocabulary vocab = const CsvValueVocabulary(),
    }) => CsvImportMapping(
      separator: ',',
      hasHeader: true,
      columns: cols,
      vocabulary: vocab,
    );

    test('a Level column reads a configured level, and keeps an unknown one '
        'in the notes', () async {
      final batch = await plan(
        'Title,Level\r\nA,intermediate\r\nB,Wizard\r\n',
        m(
          const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.level),
          ],
          vocab: const CsvValueVocabulary(levels: {'intermediate': 'lvl-int'}),
        ),
      );
      final a = batch.records[0].draft.dance;
      final b = batch.records[1].draft.dance;
      expect(a.difficultyLevelId, 'lvl-int');
      expect(b.difficultyLevelId, isNull);
      expect(b.callingNotes, 'Level: Wizard');
    });

    test('a trailing bracket that is not a beat or bar count stays in the '
        'figure', () async {
      final batch = await plan(
        'Title,Figures\r\nA,"circle left (3 places)"\r\n',
        m(const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.figures),
        ]),
      );
      final figures =
          (batch.records.single.draft.dance.figuresSource as DecodedFigures)
              .figures;
      expect(figures, parseFigureLinesFanOut('circle left (3 places)'));
    });

    test('a second column for a single-valued field keeps its value in the '
        'notes; two columns for one phrase add up', () async {
      final batch = await plan(
        'Title,Hook,Hook,A1,A1\r\n'
        'A,First hook,Second hook,neighbors balance,neighbors swing\r\n',
        m(const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.hook),
          CsvColumnMapping(CsvColumnTarget.hook),
          CsvColumnMapping.phrase('A1'),
          CsvColumnMapping.phrase('A1'),
        ]),
      );
      final dance = batch.records.single.draft.dance;
      expect(dance.hook, 'First hook');
      expect(dance.callingNotes, 'Hook: Second hook');
      expect((dance.figuresSource as DecodedFigures).figures, [
        ...parseFigureLinesFanOut('neighbors balance'),
        ...parseFigureLinesFanOut('neighbors swing'),
      ]);
    });
  });

  group('review round 2 (#2329)', () {
    CsvImportMapping m(
      List<CsvColumnMapping> cols, {
      CsvValueVocabulary vocab = const CsvValueVocabulary(),
      Map<String, CustomFieldDef> existingFields = const {},
    }) => CsvImportMapping(
      separator: ',',
      hasHeader: true,
      columns: cols,
      vocabulary: vocab,
      existingFields: existingFields,
    );

    test('the export\'s half-bar counts are read off', () async {
      final batch = await plan(
        'Title,Figures\r\nA,"neighbors balance (1½ bars) ¶\nneighbors swing (½ bar)"\r\n',
        m(const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.figures),
        ]),
      );
      expect(
        (batch.records.single.draft.dance.figuresSource as DecodedFigures)
            .figures,
        [
          ...parseFigureLinesFanOut('neighbors balance', progression: true),
          ...parseFigureLinesFanOut('neighbors swing'),
        ],
      );
    });

    test('a first value that does not fit leaves the field to a later '
        'column', () async {
      final batch = await plan(
        'Title,Level,Level\r\nA,Wizard,beginner\r\n',
        m(const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.level),
          CsvColumnMapping(CsvColumnTarget.level),
        ], vocab: const CsvValueVocabulary(levels: {'beginner': 'lvl-b'})),
      );
      final dance = batch.records.single.draft.dance;
      expect(dance.difficultyLevelId, 'lvl-b');
      expect(dance.callingNotes, 'Level: Wizard');
    });

    test('a new field named like an existing one of the same type is that '
        'field; two existing fields stay two', () async {
      final story = CustomFieldDef(
        id: 'f-story',
        key: 'story',
        label: 'Story',
        type: CustomFieldType.text,
      );
      final story2 = CustomFieldDef(
        id: 'f-story-2',
        key: 'story_2',
        label: 'story ',
        type: CustomFieldType.text,
      );
      final batch = await plan(
        'Title,S1,S2,S3,S4\r\nA,one,two,three,four\r\n',
        m(
          const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping.customField('f-story'),
            CsvColumnMapping.customField('f-story-2'),
            CsvColumnMapping.newCustomField('story', CustomFieldType.text),
            CsvColumnMapping.newCustomField('Story', CustomFieldType.number),
          ],
          existingFields: {'f-story': story, 'f-story-2': story2},
        ),
      );
      final dance = batch.records.single.draft.dance;
      expect(dance.customFields.map((v) => (v.fieldId, v.value)), [
        ('f-story', 'one'),
        ('f-story-2', 'two'),
      ]);
      // The number column is another field (another type), but `four` is
      // not a number.
      expect(dance.callingNotes, 'S3: three\n\nS4: four');
    });

    test('two new fields of one name and type are one field', () async {
      final batch = await plan(
        'Title,Story,Story\r\nA,one,two\r\n',
        m(const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping.newCustomField('Story', CustomFieldType.text),
          CsvColumnMapping.newCustomField('story', CustomFieldType.text),
        ]),
      );
      final dance = batch.records.single.draft.dance;
      expect(dance.customFields.map((v) => v.value), ['one']);
      expect(dance.callingNotes, 'Story: two');
    });

    test('a second Title column keeps its value in the notes', () async {
      final batch = await plan(
        'Title,Name\r\nA,Alias\r\n',
        m(const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.title),
        ]),
      );
      final dance = batch.records.single.draft.dance;
      expect(dance.title, 'A');
      expect(dance.callingNotes, 'Name: Alias');
    });
  });

  group('committing', () {
    test('records no provenance, and adds no provenance source', () async {
      final batch = await plan(sheet(','), mapping(','));
      final session = await importer.commit(
        batch,
        mapping: mapping(','),
        now: now,
        newId: _ids(),
      );
      expect(session.session.insertedDanceIds, hasLength(2));
      for (final id in session.session.insertedDanceIds) {
        expect((await dances.getById(id))!.provenance, isNull);
      }
      expect(ProvenanceSource.values.map((s) => s.name), [
        'callersbox',
        'contradb',
        'callersCompanion',
        'manual',
        'json',
        'publishedCollection',
      ], reason: 'no ProvenanceSource value is added for a spreadsheet');
    });

    test('resolves tags by name, creating the missing ones once, and undo '
        'removes what it created', () async {
      final _ = await tags.upsert(Tag(id: 'existing-jig', name: 'jig'));
      final batch = await plan(sheet(','), mapping(','));
      final session = await importer.commit(
        batch,
        mapping: mapping(','),
        now: now,
        newId: _ids(),
      );
      final rory = (await dances.listAll()).firstWhere(
        (d) => d.title == "Rory O'More",
      );
      expect(rory.tagIds, contains('existing-jig'));
      expect(session.createdTagIds, hasLength(1));
      expect((await tags.listAll()).map((t) => t.name).toSet(), {
        'jig',
        'Favourite',
      });

      await importer.undo(session);
      expect(await dances.listAll(), isEmpty);
      expect((await tags.listAll()).map((t) => t.id), ['existing-jig']);
    });

    test('a tag waiting in Recently deleted is reused, and Undo leaves it '
        'alone', () async {
      final _ = await tags.upsert(Tag(id: 't-old', name: 'Jig'));
      await dances.create(
        Dance(
          id: 'keeps-jig',
          title: 'Keeps the tag referenced',
          tagIds: const ['t-old'],
          createdAt: now,
          updatedAt: now,
        ),
      );
      await tags.delete('t-old', at: now);
      expect((await tags.listAll()).map((t) => t.id), isNot(contains('t-old')));

      final batch = await plan(sheet(','), mapping(','));
      final session = await importer.commit(
        batch,
        mapping: mapping(','),
        now: now,
        newId: _ids(),
      );
      expect(session.createdTagIds, isNot(contains('t-old')));
      await importer.undo(session);
      final row = await (db.select(
        db.tags,
      )..where((t) => t.id.equals('t-old'))).getSingleOrNull();
      expect(
        row,
        isNotNull,
        reason: 'Undo must not erase a tag it did not make',
      );
    });

    test('a later commit reuses the field an earlier one made from the same '
        'column', () async {
      const cols = [
        CsvColumnMapping(CsvColumnTarget.title),
        CsvColumnMapping.newCustomField('Season', CustomFieldType.choice),
      ];
      final batch = await plan(
        'Title,Season\r\nA,Winter\r\nB,Summer\r\n',
        mapping(',', cols: cols),
      );
      // Row A alone first (as Import and edit does), then the rest.
      await importer.commit(
        ImportBatchResult(records: [batch.records[0]]),
        mapping: mapping(',', cols: cols),
        now: now,
        newId: _ids(),
      );
      await importer.commit(
        ImportBatchResult(records: [batch.records[1]]),
        mapping: mapping(',', cols: cols),
        now: now,
        newId: () => 'second-${DateTime.now().microsecondsSinceEpoch}',
      );
      final defs = await fields.listAll();
      expect(defs, hasLength(1));
      expect(defs.single.choices!.toSet(), {'Winter', 'Summer'});
    });

    test('two new columns of one name and type, filled on different rows, '
        'make one field', () async {
      const cols = [
        CsvColumnMapping(CsvColumnTarget.title),
        CsvColumnMapping.newCustomField('Story', CustomFieldType.text),
        CsvColumnMapping.newCustomField('story', CustomFieldType.text),
      ];
      final batch = await plan(
        'Title,Story,Story\r\nA,one,\r\nB,,two\r\n',
        mapping(',', cols: cols),
      );
      await importer.commit(
        batch,
        mapping: mapping(',', cols: cols),
        now: now,
        newId: _ids(),
      );
      final defs = await fields.listAll();
      expect(defs, hasLength(1));
      final byTitle = {
        for (final d in await dances.listAll())
          d.title: d.customFields.map((v) => (v.fieldId, v.value)).toList(),
      };
      expect(byTitle, {
        'A': [(defs.single.id, 'one')],
        'B': [(defs.single.id, 'two')],
      });
    });

    test('an existing choice field grown by two new columns keeps every '
        'option', () async {
      final _ = await fields.upsert(
        CustomFieldDef(
          id: 'f-mood',
          key: 'mood',
          label: 'Mood',
          type: CustomFieldType.choice,
          choices: const ['x'],
        ),
      );
      final cols = [
        const CsvColumnMapping(CsvColumnTarget.title),
        const CsvColumnMapping.newCustomField('Mood', CustomFieldType.choice),
        const CsvColumnMapping.newCustomField('Mood', CustomFieldType.choice),
        const CsvColumnMapping.newCustomField('Mood', CustomFieldType.choice),
      ];
      final m = CsvImportMapping(
        separator: ',',
        hasHeader: true,
        columns: cols,
        existingFields: {for (final f in await fields.listAll()) f.id: f},
      );
      final batch = await plan(
        'Title,M1,M2,M3\r\nA,a,,\r\nB,,b,\r\nC,,,c\r\n',
        m,
      );
      final result = await importer.commit(
        batch,
        mapping: m,
        now: now,
        newId: _ids(),
      );
      expect(result.session.records.where((r) => r.error != null), isEmpty);
      final defs = await fields.listAll();
      expect(defs.single.choices, ['x', 'a', 'b', 'c']);
      expect((await dances.listAll()).map((d) => d.title).toSet(), {
        'A',
        'B',
        'C',
      });
    });

    test('three new choice columns of one name make one field with every '
        'option', () async {
      const cols = [
        CsvColumnMapping(CsvColumnTarget.title),
        CsvColumnMapping.newCustomField('Mood', CustomFieldType.choice),
        CsvColumnMapping.newCustomField('Mood', CustomFieldType.choice),
        CsvColumnMapping.newCustomField('Mood', CustomFieldType.choice),
      ];
      final batch = await plan(
        'Title,M1,M2,M3\r\nA,a,,\r\nB,,b,\r\nC,,,c\r\n',
        mapping(',', cols: cols),
      );
      final result = await importer.commit(
        batch,
        mapping: mapping(',', cols: cols),
        now: now,
        newId: _ids(),
      );
      expect(result.session.records.where((r) => r.error != null), isEmpty);
      expect((await fields.listAll()).single.choices, ['a', 'b', 'c']);
    });

    test('a choice value in another Unicode form matches the option the '
        'field has', () async {
      const nfc = 'caf\u00e9';
      const nfd = 'cafe\u0301';
      final _ = await fields.upsert(
        CustomFieldDef(
          id: 'f-mood',
          key: 'mood',
          label: 'Mood',
          type: CustomFieldType.choice,
          choices: const [nfc],
        ),
      );
      const cols = [
        CsvColumnMapping(CsvColumnTarget.title),
        CsvColumnMapping.newCustomField('Mood', CustomFieldType.choice),
      ];
      final m = CsvImportMapping(
        separator: ',',
        hasHeader: true,
        columns: cols,
        existingFields: {for (final f in await fields.listAll()) f.id: f},
      );
      final batch = await plan('Title,Mood\r\nA,$nfd\r\n', m);
      final result = await importer.commit(
        batch,
        mapping: m,
        now: now,
        newId: _ids(),
      );
      expect(result.session.records.where((r) => r.error != null), isEmpty);
      expect((await fields.listAll()).single.choices, [nfc]);
      expect((await dances.listAll()).single.customFields.single.value, nfc);
    });

    test('a new text field keeps a long value whole', () async {
      const cols = [
        CsvColumnMapping(CsvColumnTarget.title),
        CsvColumnMapping.newCustomField('Story', CustomFieldType.text),
      ];
      final long = 'x' * 300;
      final batch = await plan(
        'Title,Story\r\nA,$long\r\n',
        mapping(',', cols: cols),
      );
      await importer.commit(
        batch,
        mapping: mapping(',', cols: cols),
        now: now,
        newId: _ids(),
      );
      final dance = (await dances.listAll()).single;
      expect(dance.customFields.single.value, long);
    });

    test('a new number or choice field is created once and holds typed '
        'values', () async {
      const cols = [
        CsvColumnMapping(CsvColumnTarget.title),
        CsvColumnMapping.newCustomField('Bars', CustomFieldType.number),
        CsvColumnMapping.newCustomField('Season', CustomFieldType.choice),
      ];
      final batch = await plan(
        'Title,Bars,Season\r\nA,32,Winter\r\nB,48,Summer\r\nC,64,Winter\r\n',
        mapping(',', cols: cols),
      );
      final session = await importer.commit(
        batch,
        mapping: mapping(',', cols: cols),
        now: now,
        newId: _ids(),
      );
      final defs = await fields.listAll();
      expect(defs, hasLength(2));
      final bars = defs.firstWhere((d) => d.label == 'Bars');
      final season = defs.firstWhere((d) => d.label == 'Season');
      expect(bars.type, CustomFieldType.number);
      expect(season.choices!.toSet(), {'Winter', 'Summer'});
      final a = (await dances.listAll()).firstWhere((d) => d.title == 'A');
      expect(
        {for (final v in a.customFields) v.fieldId: v.value},
        {bars.id: 32, season.id: 'Winter'},
      );
      await importer.undo(session);
      expect(await fields.listAll(), isEmpty);
    });

    test('a row matching a dance you have by title and author is a possible '
        'match, not new', () async {
      final first = await plan(sheet(','), mapping(','));
      await importer.commit(
        first,
        mapping: mapping(','),
        now: now,
        newId: _ids(),
      );
      final again = await plan(sheet(','), mapping(','));
      final rory = again.records.firstWhere(
        (r) => r.draft.dance.title == "Rory O'More",
      );
      expect(rory.verdict.kind, DedupeKind.ambiguous);
    });
  });
  group('numbers and choices a spreadsheet writes its own way', () {
    const numberCols = [
      CsvColumnMapping(CsvColumnTarget.title),
      CsvColumnMapping.newCustomField('Bars', CustomFieldType.number),
    ];

    Future<List<Object?>> barsOf(String separator, List<String> cells) async {
      final body = [
        for (var i = 0; i < cells.length; i++) 'D$i$separator${cells[i]}',
      ];
      final m = mapping(separator, cols: numberCols);
      final batch = await plan(
        'Title${separator}Bars\r\n${body.join('\r\n')}\r\n',
        m,
      );
      return [
        for (final r in batch.records)
          r.draft.dance.customFields.isEmpty
              ? r.draft.dance.callingNotes
              : r.draft.dance.customFields.single.value,
      ];
    }

    test('in a semicolon sheet a comma is the decimal mark and a dot or '
        'space groups thousands', () async {
      expect(
        await barsOf(';', [
          '3,5',
          '1.000',
          '1.234,5',
          '1 000',
          '1\u00a0000,25',
          '-2,5',
          '7',
          '1.5',
        ]),
        [3.5, 1000, 1234.5, 1000, 1000.25, -2.5, 7, 1.5],
      );
    });

    test(
      'in a semicolon sheet a leading zero is never a thousands group',
      () async {
        expect(await barsOf(';', ['0.500', '0.125', '00.500', '-0.500']), [
          0.5,
          0.125,
          0.5,
          -0.5,
        ]);
      },
    );

    test('in a semicolon sheet a value that is neither style stays in the '
        'notes', () async {
      final got = await barsOf(';', ['1,234.5', '1.2.3', '3,', ',5', 'many']);
      expect(got, [
        'Bars: 1,234.5',
        'Bars: 1.2.3',
        'Bars: 3,',
        'Bars: ,5',
        'Bars: many',
      ]);
    });

    test('in a comma sheet numbers read as before', () async {
      expect(await barsOf(',', ['"3,5"', '1.000', '1.5', '"1,000"']), [
        'Bars: 3,5',
        1.0,
        1.5,
        'Bars: 1,000',
      ]);
    });

    test(
      'an existing number field reads a semicolon sheet the same way',
      () async {
        final count = CustomFieldDef(
          id: 'f-count',
          key: 'count',
          label: 'Count',
          type: CustomFieldType.number,
        );
        final m = mapping(
          ';',
          cols: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping.customField('f-count'),
          ],
          existing: {count.id: count},
        );
        final batch = await plan('Title;Count\r\nA;2,5\r\n', m);
        expect(batch.records.single.draft.dance.customFields.single.value, 2.5);
      },
    );

    const choiceCols = [
      CsvColumnMapping(CsvColumnTarget.title),
      CsvColumnMapping.newCustomField('Mood', CustomFieldType.choice),
    ];

    Future<List<Object?>> commitMoods(List<String> cells) async {
      final m = mapping(',', cols: choiceCols);
      final batch = await plan(
        'Title,Mood\r\n'
        '${[for (var i = 0; i < cells.length; i++) 'D$i,"${cells[i]}"'].join('\r\n')}\r\n',
        m,
      );
      final result = await importer.commit(
        batch,
        mapping: m,
        now: now,
        newId: _ids(),
      );
      expect(result.session.records.where((r) => r.error != null), isEmpty);
      final all = await dances.listAll();
      return [
        for (final t in [for (var i = 0; i < cells.length; i++) 'D$i'])
          all.firstWhere((d) => d.title == t).customFields.firstOrNull?.value,
      ];
    }

    test(
      'a cell of only invisible characters is no option and no value',
      () async {
        final values = await commitMoods(['a', '\u200b', '\u200b\u2060']);
        expect(values, ['a', null, null]);
        expect((await fields.listAll()).single.choices, ['a']);
      },
    );

    test('an invisible-only choice cell fills nothing and is not kept in the '
        'notes, so a later column fills the field', () async {
      const cols = [
        CsvColumnMapping(CsvColumnTarget.title),
        CsvColumnMapping.newCustomField('Mood', CustomFieldType.choice),
        CsvColumnMapping.newCustomField('Mood', CustomFieldType.choice),
      ];
      final batch = await plan(
        'Title,A,B\r\nD,\u200b,calm\r\n',
        mapping(',', cols: cols),
      );
      final dance = batch.records.single.draft.dance;
      expect(dance.callingNotes, '');
      expect(dance.customFields.single.value, 'calm');
    });

    test('an invisible-only cell for an existing choice field is not kept in '
        'the notes', () async {
      final mood = CustomFieldDef(
        id: 'f-mood',
        key: 'mood',
        label: 'Mood',
        type: CustomFieldType.choice,
        choices: const ['calm'],
      );
      final m = mapping(
        ',',
        cols: const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping.customField('f-mood'),
        ],
        existing: {mood.id: mood},
      );
      final batch = await plan('Title,Mood\r\nA,\u200b\r\n', m);
      final draft = batch.records.single.draft;
      expect(draft.dance.callingNotes, '');
      expect(draft.dance.customFields, isEmpty);
      expect(
        draft.issues.where((i) => i.code == kCsvValueKeptInNotes),
        isEmpty,
      );
    });

    test('a column of only invisible characters makes no field', () async {
      final values = await commitMoods(['\u200b']);
      expect(values, [null]);
      expect(await fields.listAll(), isEmpty);
    });

    test(
      'an option is trimmed again after its invisible characters go',
      () async {
        final values = await commitMoods(['a \u200b', 'a']);
        expect(values, ['a', 'a']);
        expect((await fields.listAll()).single.choices, ['a']);
      },
    );

    test('an option NFC made longer is clamped to the choice length', () async {
      final cell = 'x${'\u0344' * 60}';
      expect(normalizeShareableText(cell).length, greaterThan(100));
      final values = await commitMoods([cell]);
      final choice = (await fields.listAll()).single.choices!.single;
      expect(choice.length, lessThanOrEqualTo(kMaxCustomFieldChoiceLength));
      expect(values.single, choice);
    });

    test('a decomposed cell matches the option an existing choice field '
        'has and is written as that option', () async {
      const nfc = 'caf\u00e9';
      const nfd = 'cafe\u0301';
      final mood = CustomFieldDef(
        id: 'f-mood',
        key: 'mood',
        label: 'Mood',
        type: CustomFieldType.choice,
        choices: const [nfc, 'Plain'],
      );
      final m = mapping(
        ',',
        cols: const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping.customField('f-mood'),
        ],
        existing: {mood.id: mood},
      );
      final batch = await plan('Title,Mood\r\nA,$nfd\r\nB, PLAIN \r\n', m);
      expect(
        [
          for (final r in batch.records)
            r.draft.dance.customFields.single.value,
          for (final r in batch.records) r.draft.dance.callingNotes,
        ],
        [nfc, 'Plain', '', ''],
      );
    });
  });

  // Pre-release audit findings E1-04, SEC-04, TESTS-07 and E1-12.
  group('round trip and hardening (pre-release audit)', () {
    CsvImportMapping m(
      List<CsvColumnMapping> cols, {
      CsvValueVocabulary vocab = const CsvValueVocabulary(),
    }) => CsvImportMapping(
      separator: ',',
      hasHeader: true,
      columns: cols,
      vocabulary: vocab,
    );

    List<Figure> figuresOf(ImportRecordPlan plan) =>
        (plan.draft.dance.figuresSource as DecodedFigures).figures;

    test(
      'a formation with a detail reads back as its shape and detail',
      () async {
        final batch = await plan(
          'Title,Form,Formation\r\n'
          'Hole in the Wall,ecd,"Duple minor, improper — first corners cross"\r\n'
          'Becket Reel,contra,Becket — slide left to start\r\n',
          m(
            const [
              CsvColumnMapping(CsvColumnTarget.title),
              CsvColumnMapping(CsvColumnTarget.form),
              CsvColumnMapping(CsvColumnTarget.formation),
            ],
            vocab: const CsvValueVocabulary(
              formations: {'becket': FormationShape.becketCw},
              improperFormations: {
                'duple minor, improper': FormationShape.dupleMinor,
              },
            ),
          ),
        );
        final [ecd, becket] = [for (final r in batch.records) r.draft.dance];
        expect(ecd.formation.shape, FormationShape.dupleMinor);
        expect(ecd.formation.improper, isTrue);
        expect(ecd.formation.detail, 'first corners cross');
        expect(ecd.callingNotes, isEmpty);
        expect(becket.formation.shape, FormationShape.becketCw);
        expect(becket.formation.detail, 'slide left to start');
        expect(becket.callingNotes, isEmpty);
      },
    );

    test('a row with no readable formation gets the first shape its form '
        'offers, whichever column comes first', () async {
      final batch = await plan(
        'Title,Formation,Form\r\n'
        'Hole in the Wall,,ecd\r\n'
        'Texas Star,,square\r\n'
        'Chorus Jig,,contra\r\n'
        'Odd Set,Hexagon,ecd\r\n',
        m(const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.formation),
          CsvColumnMapping(CsvColumnTarget.form),
        ]),
      );
      final got = {
        for (final r in batch.records)
          r.draft.dance.title: r.draft.dance.formation.shape,
      };
      expect(got, {
        'Hole in the Wall': FormationShape.dupleMinor,
        'Texas Star': FormationShape.square,
        'Chorus Jig': FormationShape.dupleImproper,
        'Odd Set': FormationShape.dupleMinor,
      });
      for (final r in batch.records) {
        final d = r.draft.dance;
        expect(
          d.formation.shape,
          offeredFormationShapes(d.form).first,
          reason: d.title,
        );
      }
      expect(batch.records.last.draft.dance.callingNotes, 'Formation: Hexagon');
    });

    test("an indented line under a figure is that figure's note, in a "
        'figures cell and in a phrase column', () async {
      final batch = await plan(
        'Title,Figures,A1\r\n'
        '"Export","A1  neighbors balance and swing (16 beats)\n'
        '    end facing down\n'
        'A2  partners swing (16 beats) ¶",\r\n'
        '"Phrases",,"neighbors balance and swing (16 beats)\n'
        '  end facing down"\r\n',
        m(const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.figures),
          CsvColumnMapping.phrase('A1'),
        ]),
      );
      final exported = figuresOf(batch.records[0]);
      expect([for (final f in exported) f.move], ['swing', 'swing']);
      expect(exported.first.note, 'end facing down');
      expect(exported.last.note, isNull);
      expect(exported.last.progression, isTrue);
      final phrase = figuresOf(batch.records[1]);
      expect([for (final f in phrase) f.move], ['swing']);
      expect(phrase.single.note, 'end facing down');
    });

    test('a figure indented under the first of its phrase is a figure, not '
        'a note', () async {
      // A card's layout: the phrase label only on a phrase's first figure.
      final batch = await plan(
        'Title,Figures\r\n'
        '"Card","A1  neighbors balance and swing\n'
        'A2  ladies chain\n'
        'B1  circle left 3/4\n'
        '    pass through\n'
        'B2  partners swing"\r\n'
        '"Counted","B1  circle left 3/4 (8 beats)\n'
        '    pass through (8 beats)"\r\n',
        m(const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.figures),
        ]),
      );
      final card = figuresOf(batch.records[0]);
      expect(card, hasLength(5));
      expect([for (final f in card) f.note], everyElement(isNull));
      final counted = figuresOf(batch.records[1]);
      expect(counted, hasLength(2));
      expect([for (final f in counted) f.note], everyElement(isNull));
    });

    test('lines all indented alike are each a figure', () async {
      final batch = await plan(
        'Title,Figures\r\n'
        '"Typed","  neighbors balance and swing\n  partners swing"\r\n',
        m(const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.figures),
        ]),
      );
      final figures = figuresOf(batch.records.single);
      expect([for (final f in figures) f.move], ['swing', 'swing']);
      expect([for (final f in figures) f.note], [null, null]);
    });

    test('a figure line longer than typed entry allows is kept as its text '
        'without being parsed', () async {
      // The parser reads this line as a swing at any length, so only a line
      // that never reaches it comes back as text.
      String line(int length) =>
          'partners${' ' * (length - 'partners'.length - 'swing'.length)}'
          'swing';
      final batch = await plan(
        'Title,Figures\r\n'
        'At the cap,${line(maxFreeTextEntryLength)}\r\n'
        'Past the cap,${line(maxFreeTextEntryLength + 1)}\r\n',
        m(const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.figures),
        ]),
      );
      expect(figuresOf(batch.records[0]).single.move, 'swing');
      final kept = figuresOf(batch.records[1]).single;
      expect(kept.isCustom, isTrue);
      expect(kept.params['text'], line(maxFreeTextEntryLength + 1));
      expect(kept.customOrigin, CustomOrigin.importGap);
    });

    test(
      'Progression, Status and Mixer import the value in the cell',
      () async {
        final batch = await plan(
          'Title,Progression,Status,Mixer\r\n'
          'A,none,deprecated,yes\r\n'
          'B,double,broken,no\r\n'
          'C,Triple,draft,Ja\r\n'
          'D,quadruple,variation,Nej\r\n'
          'E,other,Aktiv,x\r\n'
          'F,Einfach,active,0\r\n',
          m(
            const [
              CsvColumnMapping(CsvColumnTarget.title),
              CsvColumnMapping(CsvColumnTarget.progression),
              CsvColumnMapping(CsvColumnTarget.status),
              CsvColumnMapping(CsvColumnTarget.mixer),
            ],
            vocab: const CsvValueVocabulary(
              progressions: {'einfach': Progression.single},
              statuses: {'aktiv': DanceStatus.active},
              yes: {'ja'},
              no: {'nej'},
            ),
          ),
        );
        expect(batch.errors, isEmpty);
        expect(
          [
            for (final r in batch.records)
              (
                r.draft.dance.progression,
                r.draft.dance.status,
                r.draft.dance.mixer,
              ),
          ],
          [
            (Progression.none, DanceStatus.deprecated, true),
            (Progression.double, DanceStatus.broken, false),
            (Progression.triple, DanceStatus.draft, true),
            (Progression.quadruple, DanceStatus.variation, false),
            (Progression.other, DanceStatus.active, true),
            (Progression.single, DanceStatus.active, false),
          ],
        );
        for (final r in batch.records) {
          expect(
            r.draft.dance.callingNotes,
            isEmpty,
            reason: r.draft.dance.title,
          );
        }
      },
    );

    test('a cell that really begins with an apostrophe before a formula '
        'character reads back as written', () {
      for (final value in [
        "'=quoted at start",
        "''=two apostrophes",
        "'''@three",
        "'-dash",
        "'tis",
        "'+1",
        '=SUM(A1:A9)',
        '-3.5',
        "'",
        '',
      ]) {
        expect(unguardCsvFormula(guardCsvFormula(value)), value, reason: value);
      }
    });

    test('a new choice field makes one option of values that differ only by '
        'case, spelled as first met', () async {
      const cols = [
        CsvColumnMapping(CsvColumnTarget.title),
        CsvColumnMapping.newCustomField('Energy', CustomFieldType.choice),
      ];
      final batch = await plan(
        'Title,Energy\r\nA,High\r\nB,high\r\nC, HIGH \r\nD,Low\r\n',
        m(cols),
      );
      await importer.commit(batch, mapping: m(cols), now: now, newId: _ids());
      final field = (await fields.listAll()).single;
      expect(field.choices, ['High', 'Low']);
      expect(
        {
          for (final d in await dances.listAll())
            d.title: d.customFields.single.value,
        },
        {'A': 'High', 'B': 'High', 'C': 'High', 'D': 'Low'},
      );
    });

    test('a new choice column adds no option an existing field of that name '
        'has in another case', () async {
      final _ = await fields.upsert(
        CustomFieldDef(
          id: 'f-energy',
          key: 'energy',
          label: 'Energy',
          type: CustomFieldType.choice,
          choices: const ['High'],
        ),
      );
      const cols = [
        CsvColumnMapping(CsvColumnTarget.title),
        CsvColumnMapping.newCustomField('Energy', CustomFieldType.choice),
      ];
      final batch = await plan('Title,Energy\r\nA,high\r\nB,Low\r\n', m(cols));
      await importer.commit(batch, mapping: m(cols), now: now, newId: _ids());
      expect((await fields.listAll()).single.choices, ['High', 'Low']);
      expect(
        {
          for (final d in await dances.listAll())
            d.title: d.customFields.single.value,
        },
        {'A': 'High', 'B': 'Low'},
      );
    });

    group('the columns the export writes and the import once ignored', () {
      const cols = [
        CsvColumnMapping(CsvColumnTarget.title),
        CsvColumnMapping(CsvColumnTarget.form),
        CsvColumnMapping(CsvColumnTarget.composed),
        CsvColumnMapping(CsvColumnTarget.interpreters),
        CsvColumnMapping(CsvColumnTarget.interpreted),
        CsvColumnMapping(CsvColumnTarget.mixedLevel),
        CsvColumnMapping(CsvColumnTarget.rating),
        CsvColumnMapping(CsvColumnTarget.barnesReference),
      ];
      const header =
          'Title,Form,Composed,Interpreted by,Interpreted in,Mixed level,'
          'Rating,Barnes reference\r\n';

      test('read the value in the cell', () async {
        final batch = await plan(
          '${header}Hole in the Wall,ecd,1698,"Ivan Example, Zoë Müller",'
          '1916-03-14,yes,4,BIII p. 92\r\n'
          'Chorus Jig,contra,1987-03,,,no,1,\r\n',
          m(cols),
        );
        expect(batch.errors, isEmpty);
        final [ecd, contra] = [for (final r in batch.records) r.draft];
        expect(ecd.dance.composedOn, PartialDate(1698));
        expect(ecd.interpreterNames, ['Ivan Example', 'Zoë Müller']);
        expect(ecd.dance.interpretedOn, PartialDate(1916, 3, 14));
        expect(ecd.dance.mixedLevel, isTrue);
        expect(ecd.dance.rating, 4);
        expect(ecd.dance.barnesReference, 'BIII p. 92');
        expect(ecd.dance.callingNotes, isEmpty);
        expect(contra.dance.composedOn, PartialDate(1987, 3));
        expect(contra.interpreterNames, isEmpty);
        expect(contra.dance.interpretedOn, isNull);
        expect(contra.dance.mixedLevel, isFalse);
        expect(contra.dance.rating, 1);
        expect(contra.dance.callingNotes, isEmpty);
      });

      test('keep a value that does not fit in the calling notes', () async {
        final batch = await plan(
          '${header}Odd,ecd,March 1987,,1916-02-30,sometimes,4.5,'
          '${'B' * (kMaxBarnesReferenceLength + 1)}\r\n'
          'Contra,contra,,,,,6,BIII p. 92\r\n',
          m(cols),
        );
        final [odd, contra] = [for (final r in batch.records) r.draft.dance];
        expect(
          (odd.composedOn, odd.interpretedOn, odd.mixedLevel, odd.rating),
          (null, null, false, null),
        );
        expect(odd.barnesReference, isEmpty);
        expect(odd.callingNotes.split('\n\n'), [
          'Composed: March 1987',
          'Interpreted in: 1916-02-30',
          'Mixed level: sometimes',
          'Rating: 4.5',
          'Barnes reference: ${'B' * (kMaxBarnesReferenceLength + 1)}',
        ]);
        // A contra has no Barnes reference to keep it in.
        expect(contra.rating, isNull);
        expect(contra.callingNotes.split('\n\n'), [
          'Rating: 6',
          'Barnes reference: BIII p. 92',
        ]);
      });

      group('a Tempo column (#2969)', () {
        const tempoCols = [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.form),
          CsvColumnMapping(CsvColumnTarget.tempo),
        ];

        test('an English dance takes a whole number from 30 to 300', () async {
          final batch = await plan(
            'Title,Form,Tempo\r\nA,ecd,112\r\nB,ecd, 30 \r\nC,ecd,300\r\n',
            m(tempoCols),
          );
          expect(
            [for (final r in batch.records) r.draft.dance.tempo],
            [112, 30, 300],
          );
          for (final r in batch.records) {
            expect(r.draft.dance.callingNotes, isEmpty);
          }
        });

        test('anything else, or another form\'s, is kept in the calling '
            'notes', () async {
          final batch = await plan(
            'Title,Form,Tempo\r\n'
            'Slow,ecd,29\r\n'
            'Fast,ecd,301\r\n'
            'Words,ecd,about 112\r\n'
            'Decimal,ecd,112.5\r\n'
            'Contra,contra,112\r\n',
            m(tempoCols),
          );
          final cells = ['29', '301', 'about 112', '112.5', '112'];
          for (final (i, cell) in cells.indexed) {
            final r = batch.records[i];
            expect(r.draft.dance.tempo, isNull, reason: cell);
            expect(r.draft.dance.callingNotes, 'Tempo: $cell', reason: cell);
          }
        });

        test('waits for a Type column after it', () async {
          final batch = await plan(
            'Title,Tempo,Form\r\nA,112,ecd\r\n',
            m(const [
              CsvColumnMapping(CsvColumnTarget.title),
              CsvColumnMapping(CsvColumnTarget.tempo),
              CsvColumnMapping(CsvColumnTarget.form),
            ]),
          );
          final dance = batch.records.single.draft.dance;
          expect(dance.tempo, 112);
          expect(dance.callingNotes, isEmpty);
        });
      });

      group('a Beats per bar column (#2970)', () {
        const cols = [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.form),
          CsvColumnMapping(CsvColumnTarget.meter),
          CsvColumnMapping(CsvColumnTarget.beatsPerBar),
          CsvColumnMapping(CsvColumnTarget.figures),
        ];

        test(
          'an English dance takes a whole number from 1 to 12, and its '
          'bars and phrases are counted by it rather than by the meter',
          () async {
            final batch = await plan(
              'Title,Form,Meter,Beats per bar,Figures\r\n'
              'A,ecd,4/4,2,Partners set and turn single (4 bars)\r\n'
              'B,ecd,4/4,,Partners set and turn single (4 bars)\r\n'
              'C,ecd,, 12 ,Partners set and turn single (1 bar)\r\n'
              'D,ecd,,3,Partners set and turn single (4 bars)\r\n',
              m(cols),
            );
            final dances = [for (final r in batch.records) r.draft.dance];
            expect([for (final d in dances) d.beatsPerBar], [2, null, 12, 3]);
            // The phrases are counted in the stated bars too, as an import
            // writes them for a stated meter (`ecdPhraseStructureFor`): two
            // beats a bar is the standard structure. Row B, with no count,
            // keeps the standard structure, as a meter-only row always has.
            expect(
              [for (final d in dances) d.phraseStructure.raw],
              ['', '', '4*8*12', '4*8*3'],
            );
            expect(
              (dances[3].figuresSource as DecodedFigures).figures.single.beats,
              12,
            );
            // Counted in 2, four bars are 8 beats; by the 4/4 meter, 16.
            expect(
              (dances[0].figuresSource as DecodedFigures).figures.single.beats,
              8,
            );
            expect(
              (dances[1].figuresSource as DecodedFigures).figures.single.beats,
              16,
            );
            expect(
              (dances[2].figuresSource as DecodedFigures).figures.single.beats,
              12,
            );
            for (final d in dances) {
              expect(d.callingNotes, isEmpty);
            }
          },
        );

        test('a typed bar range is counted by it too', () async {
          final batch = await plan(
            'Title,Form,Meter,Beats per bar,Figures\r\n'
            'A,ecd,4/4,2,1-4 partners set and turn single\r\n',
            m(cols),
          );
          final dance = batch.records.single.draft.dance;
          expect(
            (dance.figuresSource as DecodedFigures).figures.first.beats,
            8,
          );
        });

        test('anything else, or another form\'s, is kept in the calling '
            'notes', () async {
          final batch = await plan(
            'Title,Form,Meter,Beats per bar,Figures\r\n'
            'Zero,ecd,,0,\r\n'
            'Big,ecd,,13,\r\n'
            'Words,ecd,,in 2,\r\n'
            'Contra,contra,,2,\r\n',
            m(cols),
          );
          final cells = ['0', '13', 'in 2', '2'];
          for (final (i, cell) in cells.indexed) {
            final r = batch.records[i];
            expect(r.draft.dance.beatsPerBar, isNull, reason: cell);
            expect(
              r.draft.dance.callingNotes,
              'Beats per bar: $cell',
              reason: cell,
            );
          }
        });
      });

      test('a Barnes reference waits for a Type column after it', () async {
        final batch = await plan(
          'Title,Barnes reference,Form\r\nA,BIII p. 92,ecd\r\n',
          m(const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.barnesReference),
            CsvColumnMapping(CsvColumnTarget.form),
          ]),
        );
        final dance = batch.records.single.draft.dance;
        expect(dance.barnesReference, 'BIII p. 92');
        expect(dance.callingNotes, isEmpty);
      });

      test(
        'interpreters are matched to your authors, or added, at commit',
        () async {
          final batch = await plan(
            '${header}Hole in the Wall,ecd,,"Ivan Example, Zoë Müller",,,,\r\n',
            m(cols),
          );
          await importer.commit(
            batch,
            mapping: m(cols),
            now: now,
            newId: _ids(),
          );
          final dance = (await dances.listAll()).single;
          final people = {
            for (final c in await choreographers.listAll()) c.id: c.name,
          };
          expect(
            [for (final id in dance.interpreterIds) people[id]],
            ['Ivan Example', 'Zoë Müller'],
          );
        },
      );
    });
  });
}
