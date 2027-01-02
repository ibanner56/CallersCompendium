import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import 'package:compendium_core/testing.dart';

import '../storage/fixtures.dart';

/// An import-gap custom figure carrying [text] as its stored (scrubbed) source
/// line — exactly how #398 leaves an unparseable line at import time.
Figure importGap(String text, {int beats = 0, bool progression = false}) =>
    customFigure(
      text,
      beats: beats,
      progression: progression,
      origin: CustomOrigin.importGap,
    );

/// The dance the Caller's Box import makes of [lines], each `(beats) text`.
Dance callersBoxDance(List<String> lines) => CallersBoxAdapter()
    .parse(
      RawRecord(
        source: ProvenanceSource.callersbox,
        externalId: '1',
        permission: 'full',
        payload: jsonEncode({
          'ID': '1',
          'Name': 'Test',
          'Permission': 'full',
          'phrases': [
            {'name': 'A1', 'figures': lines},
          ],
        }),
      ),
    )
    .dance;

List<Figure> callersBoxImport(List<String> lines) =>
    (callersBoxDance(lines).figuresSource as DecodedFigures).figures;

FigureReparseOutcome recheckCallersBox(List<Figure> figures) =>
    reparseImportGapFigures(
      figures,
      taxonomy: contraTaxonomy,
      source: ProvenanceSource.callersbox,
      formation: FormationShape.dupleImproper,
      phraseStructure: PhraseStructure.standard,
    );

/// What a caller taught by explaining each of [lines].
LearnedWordings taught(Map<String, List<Figure>> lines) => LearnedWordings([
  for (final MapEntry(:key, :value) in lines.entries)
    WordingLesson(id: key, text: key, figures: value),
], taxonomy: contraTaxonomy);

Figure swing(String who, {int beats = 8}) =>
    testFigure(move: 'swing', params: {'who': who, 'beats': beats});

void main() {
  group("the caller's lessons", () {
    final halfHey = Figure(
      move: 'hey',
      params: const {
        'pass1': 'role2s',
        'length': 'half',
        'shoulder': 'right',
        'beats': 8,
      },
    );
    final lessons = taught({
      'robins half hey right': [halfHey],
      'zork': [swing('partners')],
      'blat (16)': [swing('partners', beats: 16)],
      'zork and wibble': [
        swing('neighbors'),
        Figure(move: 'long_lines', params: const {'beats': 8}),
      ],
    });
    FigureReparseOutcome recheck(
      List<Figure> figures, {
      LearnedWordings? lessons,
      ProvenanceSource? source,
      DialectsByForm? dialects,
    }) => reparseImportGapFigures(
      figures,
      taxonomy: contraTaxonomy,
      phraseStructure: PhraseStructure.standard,
      lessons: lessons,
      source: source,
      dialects: dialects,
    );
    List<String> moves(FigureReparseOutcome outcome) => [
      for (final figure in outcome.figures) figure.move,
    ];

    test('read the line they explain, and one like it', () {
      final stored = [importGap('zork'), importGap('larks full hey left')];
      expect(recheck(stored).changed, isFalse);

      final read = recheck(stored, lessons: lessons);
      expect(read.upgradedCount, 2);
      expect(read.figures.first, swing('partners'));
      final hey = read.figures.last;
      expect(hey.move, 'hey');
      expect(hey.params['pass1'], 'role1s');
      expect(hey.params['length'], 'full');
      expect(hey.params['shoulder'], 'left');
      expect(recheck(read.figures, lessons: lessons).changed, isFalse);
    });

    test('read a side that is still text, and keep what is beside it', () {
      Figure meanwhile(int beats) => Figure.meanwhile(
        figures: [
          importGap('robins half hey right', beats: beats).copyWith(
            note: 'smoothly',
            walkthroughOverride: 'Pass right.',
            progression: true,
          ),
          swing('role1s'),
          importGap('wibble'),
        ],
        beats: 8,
        note: 'all at once',
        progression: true,
      ).withStepMarks(uncounted: true, phraseLabel: 'A2');
      final stored = meanwhile(8);
      expect(recheck([stored]).changed, isFalse);
      // A side has the group's count in a saved dance, and none just imported.
      for (final (justImported, :beats) in [
        (false, beats: 8),
        (true, beats: 0),
      ]) {
        final stored = meanwhile(beats);
        final outcome = reparseImportGapFigures(
          [stored],
          taxonomy: contraTaxonomy,
          phraseStructure: PhraseStructure.standard,
          lessons: lessons,
          justImported: justImported,
        );
        expect(outcome.upgradedCount, 1);
        expect(outcome.lessonIds, {'robins half hey right'});
        final read = outcome.figures.single;
        expect(
          read,
          stored.copyWith(
            params: {
              ...stored.params,
              'figures': [
                halfHey.copyWith(
                  params: {
                    for (final MapEntry(:key, :value) in halfHey.params.entries)
                      if (key != 'beats' || beats > 0) key: value,
                  },
                  note: 'smoothly',
                  walkthroughOverride: 'Pass right.',
                  progression: true,
                ),
                ...stored.subFigures.skip(1),
              ],
            },
          ),
        );
        expect(recheck([read], lessons: lessons).changed, isFalse);
      }
      // Not in a dance whose words are another's.
      expect(
        recheck(
          [stored],
          lessons: lessons,
          source: ProvenanceSource.contradb,
        ).changed,
        isFalse,
      );
    });

    test('read a side of a line that the app divides now, in one go', () {
      final outcome = recheck(
        [importGap('larks zork while robins swing', beats: 8)],
        lessons: taught({
          'larks zork': [swing('role1s')],
        }),
      );
      expect(outcome.upgradedCount, 1);
      final read = outcome.figures.single;
      expect(read.beats, 8);
      expect(
        [for (final side in read.subFigures) side.move],
        ['swing', 'swing'],
      );
      expect(outcome.lessonIds, {'larks zork'});
    });

    test('make a line kept as text a figure and its modifier', () {
      final outcome = recheck(
        [importGap('long lines while larks zork', beats: 8)],
        lessons: taught({
          'larks zork': [
            Figure(move: 'roll_away', params: const {'who': 'role1s'}),
          ],
        }),
      );
      expect(outcome.figures.single.isModifier, isTrue);
      expect(outcome.figures.single.beats, 8);
    });

    test('correct a side of a line kept as text, beside one not read', () {
      final lessons = taught({
        'robins allemande left': [
          Figure(
            move: 'allemande',
            params: const {'who': 'role2s', 'hand': 'right', 'travel': 1.0},
          ),
        ],
      });
      final outcome = recheck([
        importGap('larks wibble while robins allemande left', beats: 8),
      ], lessons: lessons);
      final group = outcome.figures.single;
      expect(group.isMeanwhile, isTrue);
      expect(group.beats, 8);
      expect(group.subFigures.first.isCustom, isTrue);
      expect(group.subFigures.last.params['hand'], 'right');
      expect(outcome.lessonIds, isNotEmpty);
      expect(recheck(outcome.figures, lessons: lessons).upgradedCount, 0);
    });

    test('keep a side that the caller corrected, and the rest is read', () {
      final stored = Figure.meanwhile(
        figures: [
          importGap('robins start half hey right, larks ricochet', beats: 8),
          importGap('robins swing', beats: 8),
        ],
        beats: 8,
      );
      expect(recheck([stored]).upgradedCount, 2);
      // A swing can't have the ricochet, so what the first means is open.
      final outcome = recheck(
        [stored],
        lessons: taught({
          'robins start half hey right': [swing('role2s')],
        }),
      );
      expect(outcome.upgradedCount, 1);
      expect(
        [for (final side in outcome.figures.single.subFigures) side.move],
        [customMove, 'swing'],
      );
    });

    test('read a side only where its figures fit the phrase', () {
      final stored = Figure.meanwhile(
        figures: [importGap('zork and wibble', beats: 0), swing('role1s')],
        beats: 0,
      );
      final long = taught({
        'zork and wibble': [swing('neighbors'), swing('partners', beats: 16)],
      });
      List<String> sides(LearnedWordings lessons) => [
        for (final side in recheck([
          stored,
        ], lessons: lessons).figures.single.subFigures)
          side.move,
      ];
      expect(sides(lessons), [sequenceMove, 'swing']);
      expect(sides(long), [customMove, 'swing']);
    });

    test('make one line several figures, which share what it had', () {
      final outcome = recheck([
        swing('partners'),
        importGap('zork and wibble')
            .copyWith(
              note: 'smoothly',
              walkthroughOverride: 'Find your neighbor.',
              progression: true,
            )
            .withStepMarks(uncounted: true, phraseLabel: 'A2'),
        importGap('zork and nothing'),
      ], lessons: lessons);
      expect(moves(outcome), ['swing', 'swing', 'long_lines', customMove]);
      expect(outcome.upgradedCount, 1);
      final [before, first, second, _] = outcome.figures;
      expect(before, swing('partners'));
      expect(
        [
          for (final figure in [first, second])
            (
              figure.note,
              figure.walkthroughOverride,
              figure.progression,
              figure.isUncounted,
              figure.phraseLabel,
            ),
        ],
        [
          ('smoothly', 'Find your neighbor.', false, true, 'A2'),
          (null, null, true, true, null),
        ],
      );
    });

    test('read a line only with the beats that it has', () {
      List<int>? beats(String text, int beats) {
        final outcome = recheck([
          importGap(text, beats: beats),
        ], lessons: lessons);
        return outcome.changed
            ? [for (final figure in outcome.figures) figure.beats]
            : null;
      }

      expect(beats('zork', 8), [8]);
      expect(beats('zork (8)', 8), [8]);
      expect(beats('zork and wibble', 16), [8, 8]);
      expect(beats('zork and wibble', 8), null);
      expect(beats('zork (8)', 6), null);
      // An import takes the count off the line, where the lesson has it.
      expect(beats('blat', 16), [16]);
      expect(beats('blat', 6), [6]);
    });

    test('are not for a dance from a published source', () {
      bool changes(ProvenanceSource? source) => recheck(
        [importGap('zork')],
        lessons: lessons,
        source: source,
      ).changed;
      expect(
        [
          for (final source in ProvenanceSource.values)
            if (changes(source)) source,
        ],
        unorderedEquals([
          ProvenanceSource.manual,
          ProvenanceSource.json,
          ProvenanceSource.callersCompanion,
        ]),
      );
      expect(changes(null), isTrue);
    });

    test('have the app\'s own readings of each line in its own dance', () {
      // So few that they are forgotten and read again too.
      final readings = OwnReadings(limit: 20);
      final byBars = BarTiming.byPhrase(
        PhraseStructure.parse('A:2*4*3 + B:1*8*2'),
      );
      const lines = [
        '1-4 partners set and turn single',
        'circle left 3/4',
        'follows allemande left 1 1/2',
      ];
      final different = <String>{};
      for (var again = 0; again < 2; again++) {
        for (final line in lines) {
          for (final form in [DanceForm.contra, DanceForm.ecd]) {
            for (final meter in [null, '3/2', '6/8']) {
              for (final (timing, startBeat) in [
                (null, 0),
                (byBars, 0),
                (byBars, 20),
              ]) {
                for (final dialect in [null, Dialect.leadsFollows]) {
                  final own = parseFreeTextFigureEntry(
                    line,
                    taxonomy: shippedTaxonomies.forForm(form),
                    danceForm: form,
                    dialect: dialect,
                    meter: meter,
                    timing: timing,
                    startBeat: startBeat,
                  );
                  different.add('$line $own');
                  expect(
                    readings.of(
                      line,
                      taxonomy: shippedTaxonomies.forForm(form),
                      dialect: dialect,
                      meter: meter,
                      timing: timing,
                      startBeat: startBeat,
                      counterparts: null,
                    ),
                    own,
                    reason: '$line $form $meter $startBeat $dialect',
                  );
                }
              }
            }
          }
        }
      }
      expect(different.length, greaterThan(lines.length * 2));
    });

    test('are not for one that came from there in an app file', () {
      final read = reparseImportGapFiguresIn(
        DialectsByForm.all(Dialect.canonical),
        lessonsFor: (_) => lessons,
      );
      Dance from(ProvenanceSource source, [String? externalId = '457']) =>
          sampleDance(id: 'own').copyWith(
            provenance: Provenance(
              source: source,
              externalId: externalId,
              importedAt: DateTime.utc(2026),
            ),
          );
      bool changes(Dance dance) => read(
        [importGap('zork')],
        source: ProvenanceSource.json,
        externalId: GenericJsonAdapter.externalIdFor(dance),
      ).changed;
      expect(
        [
          for (final source in ProvenanceSource.values)
            if (changes(from(source))) source,
        ],
        unorderedEquals([
          ProvenanceSource.manual,
          ProvenanceSource.json,
          ProvenanceSource.callersCompanion,
        ]),
      );
      // Passed on by another caller, with the id it had for them.
      expect(changes(from(ProvenanceSource.json, 'contradb:457')), isFalse);
      expect(changes(from(ProvenanceSource.json, null)), isTrue);
    });

    test('read a line in the role words of the dialect', () {
      final stored = [importGap('leads full hey left')];
      expect(recheck(stored, lessons: lessons).changed, isFalse);
      final read = recheck(
        stored,
        lessons: lessons,
        dialects: DialectsByForm.all(Dialect.leadsFollows),
      ).figures.single;
      expect((read.move, read.params['pass1']), ('hey', 'role1s'));
      // Taught while those words were not the caller's.
      expect(
        moves(
          recheck(
            [importGap('leads zork')],
            lessons: taught({
              'leads zork': [swing('partners')],
            }),
            dialects: DialectsByForm.all(Dialect.leadsFollows),
          ),
        ),
        ['swing'],
      );
    });

    test('split no line that they have nothing to say of', () {
      final outcome = recheck([
        importGap('partner swing; circle left'),
      ], lessons: lessons);
      expect(outcome.changed, isFalse);
    });

    test('do not make a line a sequence longer than its phrase', () {
      List<String> sequence({required int beats}) => moves(
        recheck(
          [importGap('blit')],
          lessons: taught({
            'blit': [
              Figure.sequence(
                figures: [swing('partners'), swing('neighbors')],
                beats: beats,
              ),
            ],
          }),
        ),
      );
      expect(sequence(beats: 16), [sequenceMove]);
      expect(sequence(beats: 24), [customMove]);
    });

    test('come before what the app reads a line as, where they correct it', () {
      final stored = [importGap('partner swing')];
      expect(recheck(stored).figures.single.params['who'], 'partners');
      expect(
        recheck(
          stored,
          lessons: taught({
            'partner swing': [swing('neighbors')],
          }),
        ).figures.single.params['who'],
        'neighbors',
      );
      // Others don't change it.
      expect(
        recheck(stored, lessons: lessons).figures.single.params['who'],
        'partners',
      );
    });

    test('leave a line that they are in doubt about', () {
      expect(
        recheck([importGap('robins hey right')], lessons: lessons).changed,
        isFalse,
      );
      // Nor do they change one that they leave as text.
      final stored = [importGap('blit')];
      expect(
        recheck(stored, lessons: taught({'blit': stored})).changed,
        isFalse,
      );
    });

    test('are only for a line or a side that could not be read', () {
      final stored = [
        customFigure('zork', origin: CustomOrigin.userEntered),
        Figure.meanwhile(
          figures: [
            customFigure('zork', origin: CustomOrigin.userEntered),
            swing('neighbors'),
          ],
          beats: 8,
        ),
        // Nor for a step of a sequence.
        Figure.sequence(
          figures: [importGap('zork'), swing('neighbors')],
          beats: 16,
        ),
        figureAsLine(importGap('zork'), FigureLineKind.heading),
      ];
      final outcome = recheck(stored, lessons: lessons);
      expect(outcome.figures, same(stored));
    });

    test('give a line with its bars the beats those have in the dance', () {
      final set = Figure(move: 'ecd_set', params: const {'beats': 4});
      final lessons = LearnedWordings([
        WordingLesson(id: '1', text: '1-4 zork', figures: [set, set]),
      ], taxonomy: ecdTaxonomy);
      List<(String, int)> inMeter(String meter, int beats) => [
        for (final figure in reparseImportGapFigures(
          [importGap('1-4 zork', beats: beats)],
          taxonomy: ecdTaxonomy,
          meter: meter,
          lessons: lessons,
        ).figures)
          (figure.move, figure.beats),
      ];
      expect(inMeter('2/2', 8), [('ecd_set', 4), ('ecd_set', 4)]);
      expect(inMeter('3/2', 12), [('ecd_set', 6), ('ecd_set', 6)]);
    });

    test('need not be there for remarks that the caller keeps', () {
      final stored = [importGap('hey for four (to N2)')];
      FigureReparseOutcome read({required bool keepRemarks}) => recheck(
        stored,
        lessons: LearnedWordings(
          const [],
          taxonomy: contraTaxonomy,
          keepRemarks: keepRemarks,
        ),
      );
      expect(read(keepRemarks: false).changed, isFalse);
      final figure = read(keepRemarks: true).figures.single;
      expect((figure.move, figure.note), ('hey', 'to N2'));
    });

    test('leave no figure without its share of the beats the line had', () {
      List<(String, int)> read(String line, int beats) => [
        for (final figure in recheck(
          [importGap(line, beats: beats)],
          lessons: LearnedWordings(
            [
              WordingLesson(
                id: '1',
                text: 'zork',
                figures: [swing('partners')],
              ),
            ],
            taxonomy: contraTaxonomy,
            keepRemarks: true,
          ),
        ).figures)
          (figure.move, figure.beats),
      ];
      expect(read('hey for four (to N2)', 16), [('hey', 16)]);
      expect(read('zork; partner swing', 16), [('swing', 8), ('swing', 8)]);
      // It says none where the line had none.
      expect(read('hey for four (to N2)', 0), [('hey', 0)]);
    });

    test("are those of the dance's form", () {
      final asked = <DanceForm>[];
      final reparse = reparseImportGapFiguresIn(
        DialectsByForm.defaults,
        lessonsFor: (form) {
          asked.add(form);
          return lessons;
        },
      );
      expect(moves(reparse([importGap('zork')], taxonomy: contraTaxonomy)), [
        'swing',
      ]);
      reparse([importGap('zork')], taxonomy: ecdTaxonomy);
      expect(asked, [DanceForm.contra, DanceForm.ecd]);
    });
  });

  group("stored text in the caller's dialect", () {
    // Dance 2659's line as this app exports it in Leads/Follows. A sheet
    // imported by an older version kept both sides as text.
    final stored = [
      Figure.meanwhile(
        figures: [
          importGap('leads allemande left twice (1 & 7/8)'),
          importGap('follows orbit clockwise once'),
        ],
        beats: 6,
      ),
    ];
    List<Figure> recheck(List<Figure> figures, DialectsByForm? dialects) =>
        reparseImportGapFigures(
          figures,
          taxonomy: contraTaxonomy,
          dialects: dialects,
        ).figures;

    test('is read with its role words, on a side and on a line', () {
      final leadsFollows = DialectsByForm.all(Dialect.leadsFollows);
      final read = recheck(stored, leadsFollows).single;
      expect(read.beats, 6);
      expect(
        [for (final side in read.subFigures) (side.move, side.params['who'])],
        [('allemande', 'role1s'), ('orbit', 'role2s')],
      );
      final line = recheck([
        importGap('leads allemande left twice (1 & 7/8)'),
      ], leadsFollows).single;
      expect(line, read.subFigures.first);
      final whole = recheck([
        importGap(
          'leads allemande left twice (1 & 7/8) while follows orbit clockwise '
          'once',
          beats: 6,
        ),
      ], leadsFollows).single;
      expect(whole, read);
    });

    test('is read with its role words where a contra figure is borrowed', () {
      List<Figure> inSquare(DialectsByForm? dialects) =>
          reparseImportGapFigures(
            [importGap('follows orbit clockwise once')],
            taxonomy: shippedTaxonomies.forForm(DanceForm.square),
            dialects: dialects,
          ).figures;
      // Contra's grammar is asked first and needs the dialect; English's reads
      // the words as they are.
      expect(inSquare(null).single.move, 'ecd_orbit');
      expect(
        inSquare(DialectsByForm.all(Dialect.leadsFollows)).single.move,
        'orbit',
      );
    });

    test('does not make two figures of the halves of one', () {
      // Dances 13264, 10 and 10082 as this app exports them in Leads/Follows. A
      // sheet imported by an older version split each at the figure's own
      // `while`.
      for (final halves in [
        [
          importGap(
            'Spin the top - partner allemande right ½ and leads allemande left '
            '¾',
          ),
          importGap('follows orbit clockwise ¼'),
        ],
        [
          importGap('follows dance out'),
          importGap(
            'leads dance in to a long wave in the center - balance the wave',
          ),
        ],
        [
          Figure(
            move: 'box_circulate',
            params: const {'balance': true},
            note: '- leads cross',
          ),
          importGap('follows loop left'),
        ],
      ]) {
        final split = [Figure.meanwhile(figures: halves, beats: 8)];
        expect(
          recheck(split, DialectsByForm.all(Dialect.leadsFollows)),
          same(split),
        );
        // Control: the last half reads on its own.
        expect(
          recheck([
            halves.last,
          ], DialectsByForm.all(Dialect.leadsFollows)).single.isCustom,
          isFalse,
        );
      }
    });

    test('is read on a first side with a dash that is a figure', () {
      // Dance 12331: a long wave beside words, not a titled sequence.
      final read = recheck([
        Figure.meanwhile(
          figures: [
            importGap(
              'follows dance in to a long wave in the center - balance the wave',
            ),
            importGap('leads stand behind partner'),
          ],
          beats: 1,
        ),
      ], DialectsByForm.all(Dialect.leadsFollows)).single;
      expect(
        [for (final side in read.subFigures) side.move],
        ['form_a_long_wave', 'custom'],
      );
    });

    test("is read in the dialect of the dance's own form", () {
      // Controls: with no dialect, and in another's words, nothing reads.
      expect(recheck(stored, null), same(stored));
      expect(recheck(stored, DialectsByForm.defaults), same(stored));
      expect(
        recheck(stored, DialectsByForm({DanceForm.ecd: Dialect.leadsFollows})),
        same(stored),
      );
      expect(
        recheck(
          stored,
          DialectsByForm({DanceForm.contra: Dialect.leadsFollows}),
        ),
        isNot(stored),
      );
    });

    test("is a square call by the dialect's own name for it", () {
      // Set for squares alone: the dance's own form picks the dialect.
      final dialects = DialectsByForm({
        DanceForm.square: Dialect(
          name: 'Custom',
          moves: const {'sq_sweep_a_quarter': 'quarter sweep'},
        ),
      });
      List<Figure> inSquare(DialectsByForm? dialects) =>
          reparseImportGapFigures(
            [importGap('quarter sweep')],
            taxonomy: shippedTaxonomies.forForm(DanceForm.square),
            dialects: dialects,
          ).figures;
      expect(inSquare(null).single.isCustom, isTrue);
      expect(inSquare(dialects).single.move, 'sq_sweep_a_quarter');
    });
  });

  group("a Caller's Box dance is re-checked as its import reads it", () {
    // Lines of the Caller's Box, with the number of a dance each is in. Each
    // has words the import keeps as text and another reader makes a figure of.
    for (final (id, lines) in const [
      (16834, ['(8) Partner swing (in center); finish indecent']),
      (8152, ['(10) Ladies chain to neighbor N2 with power turn']),
      (4367, ['(4) Twos arch, ones dive and cross over']),
      (1520, ['(4) Balance diagonal wave of four (1CCL,1R)']),
      (19081, ['(1) Turn alone; form cloverleaf']),
      // The slide reads and the walk doesn't.
      (
        12330,
        [
          '(4) Women balance long wave in center (N1WL)',
          '(4) Women slide right (past W) || Men walk forward; form '
              'interlocking long waves',
        ],
      ),
      // A side of two steps, which on a line of its own is two figures.
      (
        317,
        [
          '(2) Women allemande left 1/4 || Men cast clockwise; form wave of four',
        ],
      ),
    ]) {
      test('nothing is found right after the import of dance $id', () {
        final imported = callersBoxImport(lines);
        expect(
          imported.expand((f) => [f, ...f.subFigures]).any((f) => f.isCustom),
          isTrue,
        );
        final outcome = recheckCallersBox(imported);
        expect(outcome.upgradedCount, 0);
        expect(outcome.figures, same(imported));
      });
    }

    test('a line is read by what the line before it has just become', () {
      // Dance 11689, both lines as an early version kept them.
      const lines = [
        'Women walk forward; form long wave in center',
        'Women balance long wave in center || Men shift left',
      ];
      final read = recheckCallersBox([
        importGap(lines.first, beats: 2),
        importGap(lines.last, beats: 4),
      ]).figures;
      expect(
        read,
        callersBoxImport(['(2) ${lines.first}', '(4) ${lines.last}']),
      );
    });

    test('a stored side is read by the figure before its meanwhile', () {
      // Dance 14634's line, as versions that split it kept both sides as text.
      const line =
          'Men balance long wave in center || Women balance wave of two';
      final stored = Figure.meanwhile(
        figures: [for (final side in line.split(' || ')) importGap(side)],
        beats: 4,
      );
      final read = recheckCallersBox([stored]).figures.single;
      final imported = callersBoxImport(['(4) $line']).single;
      expect(
        [for (final side in read.subFigures) (side.move, side.params['who'])],
        [
          for (final side in imported.subFigures)
            (side.move, side.params['who']),
        ],
      );
      expect(read.subFigures.any((f) => !f.isCustom), isTrue);
    });

    test('a balance stays text before the slide it is one figure with', () {
      // Dance 4571, as every release up to 1.0 stored it: the import makes the two
      // lines one Rory O'More.
      final stored = [
        importGap('Balance wave of four (PR,?L)', beats: 4),
        Figure(
          move: 'slide_along_set',
          params: const {'slide': 'right', 'beats': 4},
          note: 'past P',
        ),
      ];
      expect(recheckCallersBox(stored).upgradedCount, 0);
      // With no slide after it, it is a balance (dance 352).
      final alone = importGap('Balance wave of four (PL,?R)', beats: 4);
      expect(recheckCallersBox([alone]).figures.single.move, 'balance');
    });

    // What an earlier version left as text, and today's import reads.
    for (final (id, lines) in const [
      (3977, ['(4) Ones allemande left 5/8']),
      (17523, ['(2) Ones arch, twos dive (all backwards)']),
      (8143, ['(0) Turn alone (all)']),
      (
        10158,
        [
          '(6) Women allemande left 1 // Men allemande right 1 || Women star '
              'left 3/4 // Men star right 3/4',
        ],
      ),
      // Read in the import's pass over the whole dance.
      (244, ['(4) Men slide right (past M) || Women slide left (past W)']),
      (5493, ['(4) Ones balance wave of two (1R)']),
      (
        14634,
        ['(4) Men balance long wave in center || Women balance wave of two'],
      ),
      // A second balance of a wave, and one the wave before it doesn't take.
      (
        3455,
        [
          '(4) Balance wave of four (SRNL,1R)',
          '(4) Balance wave of four (SRNL,1R)',
        ],
      ),
      (
        15233,
        [
          '(4) Balance long wave (ones face in)',
          '(4) Balance long wave (ones face in)',
        ],
      ),
      (
        16971,
        [
          '(4) Ones walk forward; form long wave in center',
          '(4) Balance long wave (1R)',
        ],
      ),
      // A balance of a wave the line before it formed.
      (
        11689,
        [
          '(2) Women walk forward; form long wave in center',
          '(4) Women balance long wave in center || Men shift left',
        ],
      ),
    ]) {
      test(
        'the last line of dance $id becomes what the import makes of it',
        () {
          final imported = callersBoxImport(lines);
          final last = lines.last.substring(4);
          final outcome = recheckCallersBox([
            ...imported.take(imported.length - 1),
            importGap(last, beats: imported.last.beats),
          ]);
          final read = outcome.figures.last;
          expect(read.isCustom, isFalse);
          expect(read.move, imported.last.move);
          expect(read.params, imported.last.params);
          expect(read.note, imported.last.note);
        },
      );
    }

    test('words in brackets the import leaves out are kept as a note', () {
      // Dances 10488 and 1482.
      final chain = recheckCallersBox([
        importGap(
          'Grand ladies chain two places to corner (W1 to M3, W2 to M2, W3 to '
          'M1)',
          beats: 8,
        ),
      ]).figures.single;
      expect(chain.move, 'grand_chain');
      expect(chain.note, 'to corner; W1 to M3, W2 to M2, W3 to M1');
      final sides = recheckCallersBox([
        importGap(
          '[Ones and threes] Neighbor balance (RH) || Twos balance (RH)',
          beats: 4,
        ),
      ]).figures.single.subFigures;
      expect(sides.map((f) => f.params['hand']), ['right', 'right']);
      expect(sides.map((f) => f.note), ['Ones and threes', null]);
    });

    test('a balance the import joins to the wave before it stays text', () {
      // Dance 442.
      const balance = 'Balance wave of four (NR,WL)';
      final wave = callersBoxImport(['(4) Pass the ocean']);
      expect(
        callersBoxImport(['(4) Pass the ocean', '(4) $balance']),
        hasLength(1),
      );
      final stored = [...wave, importGap(balance, beats: 4)];
      expect(recheckCallersBox(stored).figures, same(stored));
    });

    test('a line the import makes two figures of stays text', () {
      // Dance 11456.
      const line = 'Ones arch, twos dive; ones turn alone';
      expect(callersBoxImport(['(2) $line']), hasLength(2));
      final stored = [importGap(line, beats: 2)];
      expect(recheckCallersBox(stored).figures, same(stored));
    });
  });

  group('reparseImportGapFigures', () {
    test('upgrades an import-gap custom whose text now parses structured', () {
      final result = reparseImportGapFigures([importGap('Neighbor swing')]);

      expect(result.upgradedCount, 1);
      final f = result.figures.single;
      expect(f.isCustom, isFalse);
      expect(f.move, 'swing');
    });

    test('upgrades an import-gap "Left-hand star" (#1908)', () {
      final result = reparseImportGapFigures([
        importGap('Left-hand star', beats: 8),
      ]);

      expect(result.upgradedCount, 1);
      final f = result.figures.single;
      expect(f.move, 'star');
      expect(f.params, {'hand': 'left', 'beats': 8});
    });

    test('preserves beats and progression when upgrading', () {
      final result = reparseImportGapFigures([
        importGap('Neighbor swing', beats: 12, progression: true),
      ]);

      final f = result.figures.single;
      expect(f.move, 'swing');
      expect(f.params['beats'], 12);
      expect(f.progression, isTrue);
    });

    test('leaves an import-gap custom that still will not parse unchanged', () {
      final original = importGap('hey for four');
      final result = reparseImportGapFigures([original]);

      expect(result.upgradedCount, 0);
      expect(result.figures.single, same(original));
      expect(result.figures.single.customOrigin, CustomOrigin.importGap);
    });

    test('carries an authored walkthroughOverride onto the upgraded leaf', () {
      // A custom figure can carry a per-figure walkthrough snippet (the editor
      // persists one for customs; a wordingOverride it never does, #1394).
      // Upgrading the figure must not silently discard that authored text.
      final original = importGap(
        'Neighbor swing',
        beats: 8,
      ).copyWith(walkthroughOverride: 'my walkthrough', note: 'orig note');
      final result = reparseImportGapFigures([original]);

      expect(result.upgradedCount, 1);
      final f = result.figures.single;
      expect(f.move, 'swing');
      expect(f.walkthroughOverride, 'my walkthrough');
      expect(f.note, 'orig note');
    });

    test('never touches a user-entered custom, even if its text parses', () {
      final userCustom = customFigure('Neighbor swing');
      final result = reparseImportGapFigures([userCustom]);

      expect(result.upgradedCount, 0);
      expect(result.figures.single, same(userCustom));
      expect(result.figures.single.isCustom, isTrue);
    });

    test('never touches an already-structured figure', () {
      final structured = Figure(
        move: 'swing',
        params: const {'who': 'partners', 'beats': 8},
      );
      final result = reparseImportGapFigures([structured]);

      expect(result.upgradedCount, 0);
      expect(result.figures.single, same(structured));
    });

    test('returns the input list unchanged when nothing upgrades', () {
      final input = [importGap('hey for four'), customFigure('Neighbor swing')];
      final result = reparseImportGapFigures(input);

      expect(result.changed, isFalse);
      expect(result.figures, same(input));
    });

    test('upgrades only the qualifying figures in a mixed list', () {
      final structured = Figure(move: 'circle', params: const {'beats': 8});
      final input = [
        structured,
        importGap('Neighbor swing'), // upgrades
        importGap('hey for four'), // stays custom
        customFigure('Neighbor swing'), // user-entered, untouched
      ];

      final result = reparseImportGapFigures(input);

      expect(result.upgradedCount, 1);
      expect(result.figures[0], same(structured));
      expect(result.figures[1].move, 'swing');
      expect(result.figures[1].isCustom, isFalse);
      expect(result.figures[2].isCustom, isTrue);
      expect(result.figures[2].customOrigin, CustomOrigin.importGap);
      expect(result.figures[3].isCustom, isTrue);
      expect(result.figures[3].customOrigin, CustomOrigin.userEntered);
    });

    test('is idempotent — a second run changes nothing further', () {
      final first = reparseImportGapFigures([
        importGap('Neighbor swing'),
        importGap('hey for four'),
      ]);
      expect(first.upgradedCount, 1);

      final second = reparseImportGapFigures(first.figures);
      expect(second.upgradedCount, 0);
      expect(second.figures, same(first.figures));
    });

    group('untrusted stored text guards (parse-never-fails)', () {
      test('non-String text is left as import-gap without throwing', () {
        // A hand-built custom figure with a non-String text param — treat as
        // malformed stored data and leave it alone.
        final figure = invalidTestFigure(
          move: customMove,
          params: const {'text': 42},
          customOrigin: CustomOrigin.importGap,
          reason:
              'malformed stored data: a non-String text param must be left alone rather than throwing',
        );

        final result = reparseImportGapFigures([figure]);
        expect(result.upgradedCount, 0);
        expect(result.figures.single, same(figure));
      });

      test('empty/whitespace text is left unchanged', () {
        final figure = testFigure(
          move: customMove,
          params: const {'text': '   '},
          customOrigin: CustomOrigin.importGap,
        );

        final result = reparseImportGapFigures([figure]);
        expect(result.upgradedCount, 0);
        expect(result.figures.single, same(figure));
      });

      test(
        'oversized text is skipped (no unbounded work) without throwing',
        () {
          final huge = 'Neighbor swing ${'x' * (maxReparseTextLength + 1)}';
          final figure = testFigure(
            move: customMove,
            params: {'text': huge},
            customOrigin: CustomOrigin.importGap,
          );

          final result = reparseImportGapFigures([figure]);
          expect(result.upgradedCount, 0);
          expect(result.figures.single, same(figure));
        },
      );

      test('oversized RAW text is rejected before trimming', () {
        // A huge raw string that would trim down to a small parseable line must
        // still be rejected on its RAW length — we never do the multi-MB
        // trim/copy just to discover it is short after whitespace removal.
        final huge = '${' ' * (maxReparseTextLength + 1)}Neighbor swing ';
        final figure = testFigure(
          move: customMove,
          params: {'text': huge},
          customOrigin: CustomOrigin.importGap,
        );

        final result = reparseImportGapFigures([figure]);
        expect(result.upgradedCount, 0);
        expect(result.figures.single, same(figure));
      });
    });

    group('note handling on upgrade', () {
      test('merges a distinct original note with the recognizer note', () {
        final figure = testFigure(
          move: customMove,
          params: const {'text': 'Ladies chain to neighbor'},
          note: 'scoop them up',
          customOrigin: CustomOrigin.importGap,
        );

        final result = reparseImportGapFigures([figure]);
        expect(result.upgradedCount, 1);
        final f = result.figures.single;
        expect(f.move, 'chain');
        // Both notes retained (original first), so neither is dropped.
        expect(f.note, 'scoop them up; to neighbor');
      });

      test('keeps the original note when the recognizer adds none', () {
        final figure = testFigure(
          move: customMove,
          params: const {'text': 'Neighbor swing'},
          note: 'big smiles',
          customOrigin: CustomOrigin.importGap,
        );

        final result = reparseImportGapFigures([figure]);
        expect(result.figures.single.move, 'swing');
        expect(result.figures.single.note, 'big smiles');
      });

      test('keeps the recognizer note when the original had none', () {
        final result = reparseImportGapFigures([
          importGap('Ladies chain to neighbor'),
        ]);
        expect(result.figures.single.note, 'to neighbor');
      });

      test('does not duplicate an identical note', () {
        final figure = testFigure(
          move: customMove,
          params: const {'text': 'Ladies chain to neighbor'},
          note: 'to neighbor',
          customOrigin: CustomOrigin.importGap,
        );

        final result = reparseImportGapFigures([figure]);
        expect(result.figures.single.note, 'to neighbor');
      });
    });

    test('empty figure list is a no-op', () {
      final result = reparseImportGapFigures(const []);
      expect(result.upgradedCount, 0);
      expect(result.figures, isEmpty);
    });

    group('fan-out across source front-ends', () {
      test('upgrades an import-gap custom whose text is a CallersBox/TCB hey '
          'pass-list (the fan-out reaches the TCB front-end)', () {
        final result = reparseImportGapFigures([
          importGap('hey 1/2 (ml;pr)', beats: 8),
        ]);
        expect(result.upgradedCount, 1);
        final f = result.figures.single;
        expect(f.isCustom, isFalse);
        expect(f.move, 'hey');
        expect(f.params['beats'], 8);
      });

      test('the hey upgrade is idempotent (a second run changes nothing)', () {
        final first = reparseImportGapFigures([importGap('hey 1/2 (ml;pr)')]);
        final second = reparseImportGapFigures(first.figures);
        expect(second.upgradedCount, 0);
        expect(identical(second.figures, first.figures), isTrue);
      });

      test('upgrades an old TCB `||` whole-custom to a meanwhile container '
          '(#591/#572)', () {
        // Before #591, an import-gap custom stored the WHOLE `||` line
        // verbatim (parse-never-fails, but simultaneity wasn't modeled).
        // The reparse-upgrade mechanism now fans it into the same
        // meanwhile container a fresh import produces, without the user
        // deleting/re-importing.
        final result = reparseImportGapFigures([
          importGap('Balance || swing', beats: 6),
        ]);
        expect(result.upgradedCount, 1);
        final f = result.figures.single;
        expect(f.isCustom, isFalse);
        expect(f.isMeanwhile, isTrue);
        expect(f.params['beats'], 6);
        expect(f.subFigures.map((s) => s.move), ['balance', 'swing']);
      });

      test('upgrades an old ContraDB `while` whole-custom to a single '
          'structured `form_a_long_wave` (issue #945 defect B supersedes '
          'the #591/#572 meanwhile treatment for this out-branch shape)', () {
        final result = reparseImportGapFigures([
          importGap(
            'gentlespoons dance out while ladles dance in to a long wave '
            'in the center - balance the wave',
            beats: 8,
          ),
        ]);
        expect(result.upgradedCount, 1);
        final f = result.figures.single;
        expect(f.isCustom, isFalse);
        expect(f.isMeanwhile, isFalse);
        expect(f.move, 'form_a_long_wave');
        expect(f.params['who'], 'role2s');
        expect(f.params['in'], isTrue);
        expect(f.params['out'], isTrue);
        expect(f.params['balance'], isTrue);
        expect(f.params['beats'], 8);
      });

      test('a line no side of which reads stays the one line it is', () {
        for (final line in [
          // Caller's Box 11951, 17498 and 6591.
          '"Tag the line": as couples, trade while facing down; '
              'individually, turn alone',
          'Bouquet waltz: Partners basket swing while rings orbit '
              'counterclockwise 1/2; face next',
          'Stomp; stomp; stomp while falling back from partner',
          // 10383, as a build with no meanwhile stored its `||` line.
          'Left-hand side turn as couples || Right-hand side turn alone',
        ]) {
          final original = importGap(line, beats: 4);
          final result = reparseImportGapFigures([original]);
          expect(result.upgradedCount, 0, reason: line);
          expect(result.figures.single, same(original), reason: line);
        }
        // 317: one side reads, so the line is still two.
        final split = reparseImportGapFigures([
          importGap(
            'Partner right shoulder round 1 & 3/4, while falling back from '
            'center',
            beats: 12,
          ),
        ]).figures.single;
        expect(split.isMeanwhile, isTrue);
        expect(split.subFigures.map((s) => s.move), [
          'shoulder_round',
          'custom',
        ]);
      });

      test('a `||` line that still degrades entirely to custom (7+ sides) '
          'stays import-gap, unchanged (idempotent safety net)', () {
        final line = List.filled(7, 'Circle left').join(' || ');
        final original = importGap(line, beats: 8);
        final result = reparseImportGapFigures([original]);
        expect(result.upgradedCount, 0);
        expect(result.figures.single, same(original));
      });

      test('the `||` meanwhile upgrade is idempotent (a second run changes '
          'nothing)', () {
        final first = reparseImportGapFigures([
          importGap('Balance || swing', beats: 6),
        ]);
        expect(first.upgradedCount, 1);
        final second = reparseImportGapFigures(first.figures);
        expect(second.upgradedCount, 0);
        expect(identical(second.figures, first.figures), isTrue);
      });
    });

    // --- meanwhile recursion ---
    // Before this fix, reparseImportGapFigures iterated the top-level list
    // only. _tryUpgrade bails on `!figure.isCustom`; a meanwhile container is
    // never isCustom, so any custom figures nested inside a meanwhile were
    // permanently invisible to reparse — upgradedCount would be 0 for any
    // meanwhile input regardless of its sides.
    group('meanwhile recursion', () {
      test('upgrades an import-gap custom side inside an existing meanwhile '
          'container', () {
        // "Neighbor swing" structures; "give and take" does not.
        final container = Figure.meanwhile(
          figures: [
            importGap('Neighbor swing', beats: 8),
            importGap('give and take', beats: 8),
          ],
          beats: 16,
        );
        final result = reparseImportGapFigures([container]);

        expect(result.upgradedCount, 1);
        final rebuilt = result.figures.single;
        expect(rebuilt.isMeanwhile, isTrue);
        expect(rebuilt.subFigures[0].move, 'swing');
        expect(rebuilt.subFigures[1].isCustom, isTrue);
      });

      // Mutation falsification: the naive "simplification" would replace copyWith
      // with a Figure.meanwhile(...) rebuild. That loses walkthroughOverride and
      // other container fields, AND loses the beats guarantee — use container
      // beats:10 / side beats:6 so a sum-of-sides rebuild yields 12 ≠ 10.
      // If this test breaks, confirm the fix is copyWith, not Figure.meanwhile.
      test('preserves container beats when rebuilding — container beats are '
          'the authoritative section total, not the sum of sides', () {
        final container = Figure.meanwhile(
          figures: [
            importGap('Neighbor swing', beats: 6),
            importGap('give and take', beats: 6),
          ],
          beats: 10,
        );
        final result = reparseImportGapFigures([container]);

        expect(result.upgradedCount, 1);
        expect(result.figures.single.beats, 10);
      });

      test('no-op when no side structures — input list identity preserved', () {
        final container = Figure.meanwhile(
          figures: [
            importGap('give and take', beats: 8),
            importGap('secret figure', beats: 8),
          ],
          beats: 16,
        );
        final input = [container];
        final result = reparseImportGapFigures(input);

        expect(result.changed, isFalse);
        expect(result.upgradedCount, 0);
        expect(identical(result.figures, input), isTrue);
      });

      test('idempotent — second run finds nothing further to upgrade', () {
        final container = Figure.meanwhile(
          figures: [
            importGap('Neighbor swing', beats: 8),
            importGap('give and take', beats: 8),
          ],
          beats: 16,
        );
        final first = reparseImportGapFigures([container]);
        expect(first.upgradedCount, 1);

        final second = reparseImportGapFigures(first.figures);
        expect(second.upgradedCount, 0);
        expect(identical(second.figures, first.figures), isTrue);
      });

      test('counts each upgraded side, not each container', () {
        // Both sides of this meanwhile structure; upgradedCount should be 2.
        final container = Figure.meanwhile(
          figures: [
            importGap('Neighbor swing', beats: 8),
            importGap('Circle left 3/4', beats: 8),
          ],
          beats: 16,
        );
        final result = reparseImportGapFigures([container]);

        expect(result.upgradedCount, 2);
      });

      // The most important mutation to guard: swapping copyWith back to a
      // Figure.meanwhile(...) rebuild would silently drop walkthroughOverride
      // (and customOrigin, assumedSubject, schemaVersion). This test catches it.
      test(
        'preserves walkthroughOverride on the container after a side upgrades',
        () {
          final container = Figure.meanwhile(
            figures: [
              importGap('Neighbor swing', beats: 8),
              importGap('give and take', beats: 8),
            ],
            beats: 16,
          ).copyWith(walkthroughOverride: 'caller note');
          final result = reparseImportGapFigures([container]);

          expect(result.upgradedCount, 1);
          expect(result.figures.single.walkthroughOverride, 'caller note');
        },
      );

      test('recurses through a modifier container', () {
        final container = Figure.modifier(
          figures: [
            importGap('Neighbor swing', beats: 8),
            importGap('Circle left 3/4', beats: 8),
          ],
          beats: 16,
        );

        final result = reparseImportGapFigures([container]);

        expect(result.upgradedCount, 2);
        expect(result.figures.single.isModifier, isTrue);
        expect(result.figures.single.subFigures[0].move, 'swing');
        expect(result.figures.single.subFigures[1].move, 'circle');
      });

      test('recurses through a modifier containing a meanwhile', () {
        final nested = Figure.meanwhile(
          figures: [
            importGap('Neighbor swing', beats: 8),
            importGap('give and take', beats: 8),
          ],
          beats: 8,
        );
        final container = Figure.modifier(
          figures: [nested, importGap('Circle left 3/4', beats: 8)],
          beats: 16,
        );

        final result = reparseImportGapFigures([container]);

        expect(result.upgradedCount, 2);
        final rebuilt = result.figures.single;
        expect(rebuilt.isModifier, isTrue);
        expect(rebuilt.subFigures[0].isMeanwhile, isTrue);
        expect(rebuilt.subFigures[0].subFigures[0].move, 'swing');
        expect(rebuilt.subFigures[1].move, 'circle');
      });

      test(
        'recurses through alternating meanwhile and modifier containers',
        () {
          final nested = Figure.modifier(
            figures: [
              importGap('Neighbor swing', beats: 8),
              importGap('give and take', beats: 8),
            ],
            beats: 8,
          );
          final container = Figure.meanwhile(
            figures: [nested, importGap('Circle left 3/4', beats: 8)],
            beats: 16,
          );

          final result = reparseImportGapFigures([container]);

          expect(result.upgradedCount, 2);
          final rebuilt = result.figures.single;
          expect(rebuilt.isMeanwhile, isTrue);
          expect(rebuilt.subFigures[0].isModifier, isTrue);
          expect(rebuilt.subFigures[0].subFigures[0].move, 'swing');
          expect(rebuilt.subFigures[1].move, 'circle');
        },
      );

      test(
        'keeps sibling upgrades when a nested structural reparse exceeds depth',
        () {
          final nested = Figure.modifier(
            figures: [
              importGap('Neighbor swing', beats: 8),
              importGap('Balance || swing', beats: 8),
            ],
            beats: 8,
          );
          final container = Figure.meanwhile(
            figures: [nested, importGap('Circle left 3/4', beats: 8)],
            beats: 16,
          );

          final result = reparseImportGapFigures([container]);

          expect(result.upgradedCount, 2);
          final rebuilt = result.figures.single;
          final rebuiltNested = rebuilt.subFigures.first;
          expect(rebuilt.isMeanwhile, isTrue);
          expect(rebuiltNested.isModifier, isTrue);
          expect(rebuiltNested.subFigures.first.move, 'swing');
          expect(rebuiltNested.subFigures.last.isCustom, isTrue);
          expect(rebuilt.subFigures.last.move, 'circle');
        },
      );

      // A custom side whose stored text re-parses to a meanwhile is declined
      // (left as-is). Same-kind nesting violates the container invariant;
      // flattening would corrupt section beat totals. The structural-child
      // legality check catches this; removing it causes a nested meanwhile to
      // appear in the output, and this test goes red.
      test('declines a side whose re-parse yields a meanwhile — '
          'leaves it as custom rather than nesting or flattening', () {
        // "Balance || swing" re-parses to a meanwhile via the ||/while fan-out.
        final container = Figure.meanwhile(
          figures: [
            importGap('Balance || swing', beats: 8),
            importGap('give and take', beats: 8),
          ],
          beats: 16,
        );
        final result = reparseImportGapFigures([container]);

        // The side that would nest stays custom; no upgrade is counted.
        expect(result.changed, isFalse);
        expect(result.upgradedCount, 0);
        // Confirm flatness: the container's sides are not meantimes.
        expect(
          result.figures.single.subFigures.any((s) => s.isMeanwhile),
          isFalse,
        );
      });
    });
  });
}
