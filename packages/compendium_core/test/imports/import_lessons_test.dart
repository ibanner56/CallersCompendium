import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figure_lines_support.dart' show headingLine;
import '../storage/test_database.dart';

/// Imports read with what the caller has taught the app (ADR-015).
void main() {
  Figure gap(String text, {int beats = 0}) =>
      customFigure(text, beats: beats, origin: CustomOrigin.importGap);

  LearnedWordings taught(DanceForm form, Map<String, List<Figure>> lines) =>
      LearnedWordings([
        for (final MapEntry(:key, :value) in lines.entries)
          WordingLesson(id: key, text: key, figures: value),
      ], taxonomy: shippedTaxonomies.forForm(form));

  /// Reads with [lessons], each those of a form, and nothing else.
  FigureReparser reading(Map<DanceForm, LearnedWordings> lessons) =>
      reparseImportGapFiguresIn(
        DialectsByForm.defaults,
        lessonsFor: (form) => lessons[form] ?? taught(form, const {}),
        justImported: true,
      );

  StructuredDraft draftOf(
    String figures, {
    String form = 'contra',
    ProvenanceSource source = ProvenanceSource.manual,
  }) => csvRowToDraft(
    ['Winter Reel', form, figures],
    CsvImportMapping(
      separator: ',',
      hasHeader: true,
      columns: const [
        CsvColumnMapping(CsvColumnTarget.title),
        CsvColumnMapping(CsvColumnTarget.form),
        CsvColumnMapping(CsvColumnTarget.figures),
      ],
    ),
    raw: RawRecord(source: source, payload: ''),
  );

  List<Figure> stored(Dance dance) =>
      (dance.figuresSource as DecodedFigures).figures;

  final swing = Figure(
    move: 'swing',
    params: const {'who': 'neighbors', 'beats': 8},
  );
  final longLines = Figure(move: 'long_lines', params: const {'beats': 8});

  group('the line to ask about', () {
    test('is the text of one that was not read, with its count', () {
      expect(unreadLineOf(gap(' zork the wibble ')), 'zork the wibble');
      expect(
        unreadLineOf(gap('zork the wibble', beats: 16)),
        'zork the wibble (16)',
      );
      // As free-text entry keeps some lines.
      expect(unreadLineOf(gap('zork (16)', beats: 16)), 'zork (16)');
      expect(unreadLineOf(gap('(16) zork (8)', beats: 16)), '(16) zork (8)');
      // An import takes the first count off a line with several.
      expect(
        unreadLineOf(gap('zork the wibble (12) swing', beats: 8)),
        '(8) zork the wibble (12) swing',
      );
      expect(unreadLineOf(gap('zork (8)', beats: 16)), '(16) zork (8)');
    });

    test('is none for anything else', () {
      expect(unreadLineOf(swing), isNull);
      // One the caller chose to write.
      expect(unreadLineOf(customFigure('zork the wibble')), isNull);
      // A heading, and one that reads as a heading.
      expect(unreadLineOf(headingLine('Part 2')), isNull);
      final heading = headingLine('Zork');
      expect(
        unreadLineOf(heading.copyWith(customOrigin: CustomOrigin.importGap)),
        isNull,
      );
      expect(unreadLineOf(gap('Part 2')), isNull);
      expect(unreadLineOf(gap('Part 2', beats: 16)), 'Part 2 (16)');
      expect(unreadLineOf(gap('  ')), isNull);
    });

    test('is a line that the lesson for it reads', () {
      for (final figure in [
        gap('zork; blit', beats: 16),
        gap('zork; blit'),
        gap('zork (8) blit', beats: 16),
        gap('zork (8)', beats: 16),
      ]) {
        final line = unreadLineOf(figure)!;
        final read = reading({
          DanceForm.contra: taught(DanceForm.contra, {
            line: [swing, longLines],
          }),
        })([figure], phraseStructure: PhraseStructure.standard);
        expect(read.figures, [swing, longLines], reason: line);
      }
    });

    test('is read with the beats that the caller gave that line', () {
      List<int> beats(
        Map<String, List<Figure>> lines, {
        String line = 'zork',
        bool now = true,
      }) {
        final read = reparseImportGapFigures(
          [gap(line, beats: 6)],
          taxonomy: contraTaxonomy,
          lessons: taught(DanceForm.contra, lines),
          justImported: now,
        );
        return [
          for (final figure in read.figures)
            if (!figure.isCustom) figure.beats,
        ];
      }

      expect(
        beats({
          'zork (6)': [swing],
        }),
        [8],
      );
      // They said nothing of the line with that count.
      expect(
        beats({
          'zork': [swing],
        }),
        [6],
      );
      expect(
        beats({
          'zork': [swing, longLines],
        }),
        isEmpty,
      );
      // Nor of a line that only ends with it.
      expect(
        beats({
          'zork': [swing],
          'blit': [longLines],
        }, line: 'zork (8); blit'),
        isEmpty,
      );
      // Re-check goes through dances they aren't looking at.
      expect(
        beats({
          'zork (6)': [swing],
        }, now: false),
        isEmpty,
      );
      expect(
        beats({
          'zork': [swing],
        }, now: false),
        [6],
      );
    });
  });

  group('a draft', () {
    test('is read with the lessons of its form', () {
      final draft = draftOf('zork the wibble\nneighbors swing');
      expect(draft.quality.customFigures, 1);
      final read = draft.reparsedBy(
        reading({
          DanceForm.contra: taught(DanceForm.contra, {
            'zork the wibble': [swing, longLines],
          }),
        }),
      );
      expect(stored(read.dance).map((f) => f.move), [
        'swing',
        'long_lines',
        'swing',
      ]);
      expect(
        read.quality,
        const ParseQuality(totalFigures: 3, customFigures: 0),
      );
      final others = draft.reparsedBy(
        reading({
          DanceForm.ecd: taught(DanceForm.ecd, {
            'zork the wibble': [
              Figure(move: 'ecd_set', params: const {'beats': 4}),
            ],
          }),
        }),
      );
      expect(others, same(draft));
    });

    test('is read with nothing but the lessons', () {
      // As a file of an earlier version of the app has a line that this one
      // reads.
      final draft = StructuredDraft(
        dance: Dance(
          id: 'd1',
          title: 'Winter Reel',
          form: DanceForm.contra,
          figures: [gap('neighbors swing'), gap('zork the wibble')],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
        raw: const RawRecord(source: ProvenanceSource.json, payload: ''),
      );
      final lessons = {
        DanceForm.contra: taught(DanceForm.contra, {
          'zork the wibble': [swing],
        }),
      };
      expect(stored(draft.reparsedBy(reading(lessons)).dance), [
        gap('neighbors swing'),
        swing,
      ]);
      // The control: Re-check reads it.
      final used = <String>[];
      final all = reparseImportGapFiguresIn(
        DialectsByForm.defaults,
        lessonsFor: (form) => lessons[form]!,
        onLearned: (reading) => used.addAll(reading.lessonIds),
      );
      expect(stored(draft.reparsedBy(all).dance).map((f) => f.move), [
        'swing',
        'swing',
      ]);
      // It says which lesson read a line, and the other line needed none.
      expect(used, ['zork the wibble']);
    });

    test('keeps what else it has, and says what the dance is', () {
      final now = DateTime.utc(2026);
      final draft = StructuredDraft(
        dance: Dance(
          id: 'd1',
          title: 'Winter Reel',
          form: DanceForm.ecd,
          figures: [gap('zork the wibble')],
          formation: const Formation(FormationShape.becketCw),
          meter: '3/2',
          beatsPerBar: 3,
          phraseStructure: '3*8*3',
          createdAt: now,
          updatedAt: now,
        ),
        raw: const RawRecord(
          source: ProvenanceSource.json,
          externalId: 'contradb:457',
          payload: '',
        ),
        issues: const [
          ImportIssue(
            severity: ImportIssueSeverity.info,
            code: 'note',
            message: 'A note',
          ),
        ],
        authorNames: const ['Robin Lark'],
        interpreterNames: const ['Lark Robin'],
        difficultyLevelLabel: 'Easy',
        difficultyLevelIdIsCanonical: true,
      );
      final read = draft.reparsedBy((
        figures, {
        taxonomy,
        meter,
        phraseStructure,
        beatsPerBar,
        source,
        externalId,
        formation,
      }) {
        expect(figures, [gap('zork the wibble')]);
        expect(taxonomy!.form, DanceForm.ecd);
        expect(meter, '3/2');
        expect(phraseStructure, draft.dance.phraseStructure);
        expect(beatsPerBar, 3);
        expect(source, ProvenanceSource.json);
        expect(externalId, 'contradb:457');
        expect(formation, FormationShape.becketCw);
        return FigureReparseOutcome(figures: [swing], upgradedCount: 1);
      });
      expect(stored(read.dance), [swing]);
      expect(read.dance, draft.dance.copyWith(figures: [swing]));
      expect(read.raw, draft.raw);
      expect(read.issues, draft.issues);
      expect(read.authorNames, ['Robin Lark']);
      expect(read.interpreterNames, ['Lark Robin']);
      expect(read.difficultyLevelLabel, 'Easy');
      expect(read.difficultyLevelIdIsCanonical, isTrue);
    });

    test('keeps the labels its source gives, and what may not count', () {
      final draft = draftOf(
        'A1\nzork (16 beats)\nlead up (16 beats)\n'
        '— Last time —\n'
        'A1\nzork (16 beats)',
        form: 'english',
      );
      expect(draft.repeatedPassages.single.start, 3);
      final read = draft
          .leavingOut({0})
          .reparsedBy(
            reading({
              DanceForm.ecd: taught(DanceForm.ecd, {
                'zork (16)': [
                  for (final _ in [1, 2])
                    Figure(move: 'ecd_set', params: const {'beats': 8}),
                ],
              }),
            }),
          );
      expect(
        [
          for (final f in stored(read.dance))
            f.isStep ? (f.move, f.phraseLabel) : null,
        ],
        [
          ('ecd_set', null),
          ('ecd_set', null),
          ('ecd_lead', 'A1'),
          null,
          ('ecd_set', 'A1'),
          ('ecd_set', null),
        ],
      );
      // Both of the steps that the line became.
      expect(
        (read.repeatedPassages.single.start, read.repeatedPassages.single.end),
        (4, 6),
      );
      expect(stored(read.dance).any((f) => f.isUncounted), isFalse);
      final out = read.leavingOut({0});
      expect(stored(out.dance).map((f) => f.isUncounted), [
        false,
        false,
        false,
        false,
        true,
        true,
      ]);
    });
  });

  group('the pipeline', () {
    late CompendiumDatabase db;
    late ImportPipeline pipeline;

    setUp(() {
      db = openTestDatabase();
      pipeline = ImportPipeline(
        DanceRepository(db, contraTaxonomy),
        ChoreographerRepository(db),
      );
    });

    tearDown(() => db.close());

    Future<List<Figure>> planned(
      ProvenanceSource source, {
      FigureReparser? reparse,
    }) async {
      final batch = await pipeline.plan(
        _OneDance(source, gap('zork the wibble')),
        const ImportRequest(),
        reparse: reparse,
      );
      expect(batch.errors, isEmpty);
      return stored(batch.records.single.draft.dance);
    }

    test('reads a file of the caller\'s own with the lessons, and no published '
        'source', () async {
      final reparse = reading({
        DanceForm.contra: taught(DanceForm.contra, {
          'zork the wibble': [swing],
        }),
      });
      for (final source in ProvenanceSource.values) {
        final own = switch (source) {
          ProvenanceSource.callersbox ||
          ProvenanceSource.contradb ||
          ProvenanceSource.publishedCollection => false,
          _ => true,
        };
        expect(hasCallersOwnLines(source), own);
        expect(await planned(source, reparse: reparse), [
          own ? swing : gap('zork the wibble'),
        ], reason: source.name);
      }
      expect(await planned(ProvenanceSource.manual), [gap('zork the wibble')]);
    });
  });
}

/// A source with one dance, of one figure.
class _OneDance implements SourceAdapter {
  _OneDance(this.source, this.figure);

  @override
  final ProvenanceSource source;
  final Figure figure;

  @override
  Future<List<DiscoveredRecord>> discover(ImportRequest request) async => [
    DiscoveredRecord(source: source, externalId: '1'),
  ];

  @override
  Future<RawRecord> fetch(DiscoveredRecord record) async =>
      RawRecord(source: source, externalId: '1', payload: '');

  @override
  StructuredDraft parse(RawRecord raw) => StructuredDraft(
    dance: Dance(
      id: 'd1',
      title: 'Winter Reel',
      form: DanceForm.contra,
      figures: [figure],
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    ),
    raw: raw,
  );
}
