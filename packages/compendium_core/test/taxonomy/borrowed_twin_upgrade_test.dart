import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// ADR-010 §4.6: the silent upgrade of a borrowed figure to the twin in the
/// dance's own form that maps it fully, and the fingerprint of the twin
/// tables that gates the pass over a collection.
///
/// Other sessions edit the contra and ECD taxonomies and the twin tables, so
/// each test first checks what it relies on of them (its positive control):
/// that the twin it expects maps the figure fully, or that none does.
void main() {
  final counterparts = shippedCounterparts;

  Dance dance(DanceForm form, List<Figure> figures) => Dance(
    id: 'd1',
    title: 'Test',
    form: form,
    figures: figures,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );

  List<Figure> figuresOf(Dance d) => switch (d.figuresSource) {
    DecodedFigures(:final figures) => figures,
    UnreadableFigures() => fail('figures unreadable'),
  };

  final circle = Figure(
    move: 'circle',
    params: const {'direction': 'left', 'places': 3, 'beats': 8},
    note: 'gently',
    progression: true,
  );
  final madRobin = Figure(move: 'mad_robin', params: const {'beats': 8});

  test('controls: the shipped twins this file relies on', () {
    expect(counterparts.fullTwin(circle, DanceForm.ecd)?.move, 'ecd_circle');
    expect(counterparts.isShadowed('mad_robin', DanceForm.ecd), isTrue);
    expect(counterparts.fullTwin(madRobin, DanceForm.ecd), isNull);
  });

  test('a contra figure in an English dance becomes its full twin, keeping '
      'beats, note and progression', () {
    final result = upgradeBorrowedTwins(dance(DanceForm.ecd, [circle]));
    expect(result.changed, isTrue);
    expect(result.upgraded, 1);
    final upgraded = figuresOf(result.dance).single;
    expect(upgraded.move, 'ecd_circle');
    expect(upgraded.params['beats'], 8);
    expect(upgraded.params['direction'], 'left');
    expect(upgraded.params['places'], 3);
    expect(upgraded.note, 'gently');
    expect(upgraded.progression, isTrue);
    // Everything but the figures is the dance as it was.
    expect(result.dance.form, DanceForm.ecd);
    expect(result.dance.updatedAt, DateTime.utc(2026));
    expect(result.dance.title, 'Test');
  });

  test('a figure no twin maps fully stays as it is (case 3)', () {
    final input = dance(DanceForm.ecd, [madRobin]);
    final result = upgradeBorrowedTwins(input);
    expect(result.changed, isFalse);
    expect(identical(result.dance, input), isTrue);
  });

  test("a figure of the dance's own form is never changed, nor the form of a "
      'dance stored as contra', () {
    // The contra circle is the contra dance's own: nothing changes, though an
    // English dance would upgrade it.
    final input = dance(DanceForm.contra, [circle]);
    final result = upgradeBorrowedTwins(input);
    expect(result.changed, isFalse);
    expect(identical(result.dance, input), isTrue);
    // ECD's circle in an English dance is its own figure.
    final own = Figure(move: 'ecd_circle', params: const {'beats': 8});
    expect(upgradeBorrowedTwins(dance(DanceForm.ecd, [own])).changed, isFalse);
  });

  test('borrowed figures inside containers are upgraded, others kept', () {
    final swing = Figure(move: 'swing', params: const {'beats': 8});
    expect(counterparts.fullTwin(swing, DanceForm.ecd)?.move, 'ecd_swing');
    final input = dance(DanceForm.ecd, [
      Figure.sequence(figures: [circle, madRobin], beats: 16),
      Figure.meanwhile(
        figures: [
          swing,
          Figure(move: 'ecd_set', params: const {'beats': 8}),
        ],
        beats: 8,
      ),
    ]);
    final result = upgradeBorrowedTwins(input);
    expect(result.upgraded, 2);
    final [sequence, meanwhile] = figuresOf(result.dance);
    expect(sequence.move, sequenceMove);
    expect(sequence.subFigures.map((f) => f.move), ['ecd_circle', 'mad_robin']);
    expect(sequence.params['beats'], 16);
    expect(meanwhile.move, meanwhileMove);
    expect(meanwhile.subFigures.map((f) => f.move), ['ecd_swing', 'ecd_set']);
  });

  test('a square dance borrows, but no shipped twin table maps into it, so '
      'nothing in it is upgraded (ADR-010 §9, the flip)', () {
    final input = dance(DanceForm.square, [circle]);
    expect(counterparts.borrowingForms, contains(DanceForm.square));
    expect(counterparts.isBorrowed('circle', DanceForm.square), isTrue);
    final result = upgradeBorrowedTwins(input);
    expect(result.changed, isFalse);
    expect(identical(result.dance, input), isTrue);
    // With a table mapping contra's swing onto a square call, which the
    // shipped tables do not have, the swing is upgraded silently, as between
    // contra and English (the maintainer, #2903 comment 7691973473,
    // decision 4, "Silent upgrade").
    final swing = Figure(move: 'swing', params: const {'beats': 8});
    final withSquareTable = FigureCounterparts(
      twinTables: const [
        contraToEcdTwins,
        ecdToContraTwins,
        FigureTwinTable(
          from: DanceForm.contra,
          to: DanceForm.square,
          twins: {
            'swing': FigureTwin('sq_swing', {'beats'}),
          },
        ),
      ],
    );
    // Control: the table maps it fully.
    expect(withSquareTable.fullTwin(swing, DanceForm.square)?.move, 'sq_swing');
    final upgraded = upgradeBorrowedTwins(
      dance(DanceForm.square, [swing]),
      counterparts: withSquareTable,
    );
    expect(upgraded.upgraded, 1);
    expect(figuresOf(upgraded.dance).single.move, 'sq_swing');
    expect(
      upgradeBorrowedTwins(dance(DanceForm.square, [swing])).changed,
      isFalse,
    );
  });

  test('the upgrade is idempotent', () {
    final once = upgradeBorrowedTwins(
      dance(DanceForm.ecd, [
        circle,
        Figure.sequence(figures: [circle, madRobin], beats: 16),
      ]),
    );
    expect(once.upgraded, 2);
    final twice = upgradeBorrowedTwins(once.dance);
    expect(twice.changed, isFalse);
    expect(identical(twice.dance, once.dance), isTrue);
  });

  // The maintainer's decision, 13 December 2026: "Counterparts traveling into
  // ECD should respect the meter of the dance in which they're used." A
  // contra figure that states no count keeps its usual count's length in
  // bars (two beats each), counted in the English dance's beats per bar.
  group(
    "a count left unstated keeps its bars in the English dance's meter",
    () {
      final passThrough = Figure(move: 'pass_through', params: const {});
      final bareCircle = Figure(move: 'circle', params: const {'places': 4});

      Dance english(
        List<Figure> figures, {
        String meter = '',
        String phraseStructure = '',
        int? beatsPerBar,
      }) => Dance(
        id: 'd1',
        title: 'Test',
        form: DanceForm.ecd,
        meter: meter,
        phraseStructure: phraseStructure,
        beatsPerBar: beatsPerBar,
        figures: figures,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );

      Object? upgradedBeats(Dance d, {int at = 0}) {
        final figure = figuresOf(upgradeBorrowedTwins(d).dance)[at];
        return figure.params.containsKey('beats')
            ? figure.params['beats']
            : 'unstated';
      }

      test('controls: the usual counts and twins these rely on', () {
        final contra = shippedTaxonomies.forForm(DanceForm.contra);
        final ecd = shippedTaxonomies.forForm(DanceForm.ecd);
        expect(contra.effectiveParams(passThrough)['beats'], 2);
        expect(contra.effectiveParams(bareCircle)['beats'], 8);
        expect(
          ecd.effectiveParams(Figure(move: 'ecd_pass_through'))['beats'],
          4,
        );
        expect(ecd.effectiveParams(Figure(move: 'ecd_circle'))['beats'], 8);
        expect(
          counterparts.fullTwin(passThrough, DanceForm.ecd)?.move,
          'ecd_pass_through',
        );
        expect(
          counterparts.fullTwin(bareCircle, DanceForm.ecd)?.move,
          'ecd_circle',
        );
        expect(contraBeatsPerBar, 2);
      });

      test('in 3/4 a pass through, one bar, is 3 beats; a circle, four bars, '
          '12', () {
        final d = english([passThrough, bareCircle], meter: '3/4');
        expect(upgradedBeats(d), 3);
        expect(upgradedBeats(d, at: 1), 12);
        expect(
          figuresOf(upgradeBorrowedTwins(d).dance)[0].move,
          'ecd_pass_through',
        );
      });

      test('in 2/2 or 6/8, two beats a bar, the counts are as in contra; one '
          "the twin's usual count holds is not stored", () {
        for (final meter in ['2/2', '6/8']) {
          final d = english([passThrough, bareCircle], meter: meter);
          expect(upgradedBeats(d), 2, reason: meter);
          expect(upgradedBeats(d, at: 1), 'unstated', reason: meter);
        }
      });

      test('a stated beats per bar outranks the meter, as the bars are '
          'counted', () {
        final d = english([passThrough], meter: '4/4', beatsPerBar: 3);
        expect(upgradedBeats(d), 3);
        expect(
          upgradedBeats(english([passThrough], meter: '4/4')),
          'unstated',
          reason:
              "in 4/4 the bar is 4 beats, the twin's usual count, so none is "
              'stored',
        );
      });

      test('with no meter stated, the bar is the phrases\' one beats per bar: '
          '2 in the standard structure, 3 in 4*8*3', () {
        expect(upgradedBeats(english([passThrough])), 2);
        expect(
          upgradedBeats(english([passThrough], phraseStructure: '4*8*3')),
          3,
        );
      });

      test('phrases that differ in beats per bar have no one bar: the count '
          'is kept as it danced', () {
        final d = english([passThrough], phraseStructure: '2*8*3 + 2*8*2');
        expect(d.phraseStructure.hasMixedMeter, isTrue, reason: 'control');
        expect(upgradedBeats(d), 2);
      });

      test("a stated count is the dance's own beats already, and is carried "
          'as it is', () {
        final stated = Figure(move: 'pass_through', params: const {'beats': 2});
        expect(upgradedBeats(english([stated], meter: '3/4')), 2);
      });

      test("a meanwhile's side keeps its bars too, and the one-figure rule "
          "agrees with the dance's", () {
        final d = english([
          Figure.meanwhile(
            figures: [
              bareCircle,
              Figure(move: 'ecd_set', params: const {'beats': 12}),
            ],
            beats: 12,
          ),
        ], meter: '3/4');
        final meanwhile = figuresOf(upgradeBorrowedTwins(d).dance).single;
        expect(meanwhile.subFigures.map((f) => f.params['beats']), [12, 12]);
        expect(meanwhile.subFigures.first.move, 'ecd_circle');
        expect(danceBeatsPerBarForTwins(d), 3);
        expect(
          upgradeBorrowedTwinFigure(passThrough, DanceForm.ecd, beatsPerBar: 3),
          figuresOf(
            upgradeBorrowedTwins(english([passThrough], meter: '3/4')).dance,
          ).single,
        );
      });

      test('a length that is no whole number of the bar stays borrowed, '
          'not rounded', () {
        // No shipped contra source of a twin has an odd count, so stand-in
        // taxonomies give one: 3 beats, a bar and a half of contra, is 4.5
        // beats in 3/4.
        final registry = TaxonomyRegistry(
          base: Taxonomy(
            version: 1,
            form: DanceForm.contra,
            moves: const [
              MoveDef(
                id: 'odd_step',
                displayName: 'odd step',
                renderTemplate: '{move}',
                params: {'beats': ParamSpec(ParamKind.beats, defaultValue: 3)},
              ),
            ],
          ),
          forms: [
            Taxonomy(
              version: 1,
              form: DanceForm.ecd,
              moves: const [
                MoveDef(
                  id: 'ecd_odd_step',
                  displayName: 'odd step',
                  renderTemplate: '{move}',
                  params: {
                    'beats': ParamSpec(ParamKind.beats, defaultValue: 4),
                  },
                ),
              ],
            ),
          ],
        );
        const table = FigureTwinTable(
          from: DanceForm.contra,
          to: DanceForm.ecd,
          twins: {
            'odd_step': FigureTwin('ecd_odd_step', {'beats'}),
          },
        );
        // invalid-fixture: a stand-in move of the stand-in taxonomies above
        final odd = Figure(move: 'odd_step', params: const {});
        expect(
          twinOf(
            odd,
            table,
            registry: registry,
            beatsPerBar: 2,
          )?.params['beats'],
          3,
          reason: 'control: in a bar of two the twin exists',
        );
        expect(
          twinOf(
            odd,
            table,
            registry: registry,
            beatsPerBar: 4,
          )?.params['beats'],
          6,
          reason: 'control: 3 * 4 / 2',
        );
        expect(twinOf(odd, table, registry: registry, beatsPerBar: 3), isNull);
      });

      test("a meanwhile inside an English sequence: the sequence's own step "
          'shares the span, but the side keeps its bars', () {
        final d = english([
          Figure.sequence(
            figures: [
              Figure.meanwhile(
                figures: [
                  bareCircle,
                  Figure(move: 'ecd_set', params: const {'beats': 12}),
                ],
                beats: 12,
              ),
              Figure(move: 'ecd_set', params: const {'beats': 12}),
            ],
            beats: 24,
          ),
        ], meter: '3/4');
        final sequence = figuresOf(upgradeBorrowedTwins(d).dance).single;
        final meanwhile = sequence.subFigures.first;
        expect(meanwhile.subFigures.first.move, 'ecd_circle');
        expect(meanwhile.subFigures.first.params['beats'], 12);
      });

      // An English sequence states one span, and a step with no count of its
      // own takes a share of it (ADR-006 §5.5): giving such a step its home
      // usual count would overstate the sequence and raise a span warning the
      // user never caused (ADR-010 §9 step 5).
      group('a step of an English sequence that states no count', () {
        final bareSwing = Figure(move: 'swing', params: const {});

        test('controls: the swing these rely on', () {
          expect(
            shippedTaxonomies
                .forForm(DanceForm.contra)
                .effectiveParams(bareSwing)['beats'],
            8,
          );
          expect(
            counterparts.fullTwin(bareSwing, DanceForm.ecd)?.move,
            'ecd_swing',
          );
        });

        for (final meter in ['3/4', '']) {
          test('keeps stating none, so its span holds (meter "$meter")', () {
            final d = english([
              Figure.sequence(figures: [bareCircle, bareSwing], beats: 12),
            ], meter: meter);
            final result = upgradeBorrowedTwins(d);
            expect(result.upgraded, 2);
            final sequence = figuresOf(result.dance).single;
            expect(sequence.subFigures.map((f) => f.move), [
              'ecd_circle',
              'ecd_swing',
            ]);
            for (final step in sequence.subFigures) {
              expect(
                step.params.containsKey('beats'),
                isFalse,
                reason: step.move,
              );
            }
            expect(sequence.params['beats'], 12);
            expect(sequenceSpanIssue(sequence, DanceForm.ecd), isNull);
          });
        }

        test("even where its twin's usual count differs from its own", () {
          // A pass through's usual count is 2 beats, ECD's 4.
          final d = english([
            Figure.sequence(figures: [passThrough, bareCircle], beats: 12),
          ], meter: '3/4');
          final sequence = figuresOf(upgradeBorrowedTwins(d).dance).single;
          expect(sequence.subFigures.map((f) => f.move), [
            'ecd_pass_through',
            'ecd_circle',
          ]);
          expect(
            sequence.subFigures.map((f) => f.params.containsKey('beats')),
            [false, false],
          );
          expect(sequenceSpanIssue(sequence, DanceForm.ecd), isNull);
        });

        test('a step that states a count carries it as it is', () {
          final stated = Figure(
            move: 'pass_through',
            params: const {'beats': 2},
          );
          final d = english([
            Figure.sequence(figures: [stated, bareCircle], beats: 12),
          ], meter: '3/4');
          final sequence = figuresOf(upgradeBorrowedTwins(d).dance).single;
          expect(sequence.subFigures.map((f) => f.params['beats']), [2, null]);
          expect(sequenceSpanIssue(sequence, DanceForm.ecd), isNull);
        });

        test('the one-figure rule, and so a stored body, agrees with the '
            "dance's", () {
          final sequence = Figure.sequence(
            figures: [bareCircle, bareSwing],
            beats: 12,
          );
          final d = english([sequence], meter: '3/4');
          final upgraded = figuresOf(upgradeBorrowedTwins(d).dance).single;
          expect(
            upgradeBorrowedTwinFigure(
              sequence,
              DanceForm.ecd,
              beatsPerBar: danceBeatsPerBarForTwins(d),
            ),
            upgraded,
          );
          final stored = danceFiguresJsonAsStored({
            'form': 'ecd',
            'meter': '3/4',
            'figures': [figureToJson(sequence)],
          });
          expect(stored, [figureToJson(upgraded)]);
        });

        test('a contra sequence counts its steps: a step gets its count '
            'there', () {
          final ecdPass = Figure(move: 'ecd_pass_through', params: const {});
          final d = Dance(
            id: 'd1',
            title: 'Test',
            form: DanceForm.contra,
            figures: [
              Figure.sequence(figures: [ecdPass, bareSwing], beats: 12),
            ],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          );
          // The shipped tables map nothing into contra yet.
          final intoContra = FigureCounterparts(
            twinTables: const [
              contraToEcdTwins,
              FigureTwinTable(
                from: DanceForm.ecd,
                to: DanceForm.contra,
                twins: {
                  'ecd_pass_through': FigureTwin('pass_through', {'beats'}),
                },
              ),
            ],
          );
          final sequence = figuresOf(
            upgradeBorrowedTwins(d, counterparts: intoContra).dance,
          ).single;
          expect(sequence.subFigures.first.move, 'pass_through');
          expect(sequence.subFigures.first.params['beats'], 4);
        });
      });

      test('fullTwin given no bar keeps the count as it danced', () {
        expect(
          counterparts.fullTwin(passThrough, DanceForm.ecd)?.params['beats'],
          2,
        );
      });
    },
  );

  group('twinTablesFingerprint', () {
    test('the shipped fingerprint is the shipped tables\', stable and '
        'independent of table order', () {
      final tables = shippedCounterparts.twinTables.toList();
      expect(shippedTwinTablesFingerprint, twinTablesFingerprint(tables));
      expect(
        twinTablesFingerprint(tables.reversed),
        shippedTwinTablesFingerprint,
      );
      expect(shippedTwinTablesFingerprint, matches(RegExp(r'^[0-9a-f]{64}$')));
    });

    test('squares joining borrowing leaves it as it was: the shipped tables '
        "are contra's and English's alone (ADR-010 §9, the flip)", () {
      // Compared with the fingerprint of the tables, not a pinned value,
      // since other changes edit the tables: what this guards is that making
      // squares a borrowing form adds no twin table, so the pass over the
      // collection does not run again for it (decision 4 of #2903 comment
      // 7691973473 leaves square twin tables for later).
      expect(
        shippedTwinTablesFingerprint,
        twinTablesFingerprint(const [contraToEcdTwins, ecdToContraTwins]),
      );
      expect(
        shippedTwinTablesFingerprint,
        twinTablesFingerprint(
          FigureCounterparts(
            borrowingForms: {DanceForm.contra, DanceForm.ecd},
          ).twinTables,
        ),
      );
      for (final table in shippedCounterparts.twinTables) {
        expect([table.from, table.to], isNot(contains(DanceForm.square)));
      }
    });

    test('is not the fingerprint version 1 of the upgrade stored, '
        'so the pass over the collection runs again for the meter rule', () {
      // The shipped fingerprint at ffda2a86c (ADR-010 step 5, algorithm
      // version 1). A table changed since changes it too; what this guards
      // is that this build's never equals it.
      expect(
        shippedTwinTablesFingerprint,
        isNot(
          'a9a97549906c7737ff2c46894799b43f691b7b139238bff351e4ca02704ac837',
        ),
      );
    });

    test("hashes the upgrade's algorithm version, which is past version 1 "
        'of the upgrade, so the pass reruns even where no table changed', () {
      // One fixed table, so a change to the shipped tables cannot make this
      // pass: its fingerprint with the algorithm at version 1 (computed at
      // 59cdb7dd9 with `_upgradeAlgorithmVersion` set back to 1).
      const fixed = [
        FigureTwinTable(
          from: DanceForm.contra,
          to: DanceForm.ecd,
          twins: {
            'circle': FigureTwin('ecd_circle', {'beats'}),
          },
        ),
      ];
      expect(borrowedTwinUpgradeAlgorithmVersion, greaterThanOrEqualTo(2));
      expect(
        twinTablesFingerprint(fixed),
        isNot(
          '26c77bcd84182c17a297ecd75e60dd46e589f624760717b1a76a0353d64f4b48',
        ),
      );
    });

    test('changes when a twin entry is added, removed or changed', () {
      final base = contraToEcdTwins;
      expect(base.twins['circle']?.id, 'ecd_circle');
      FigureTwinTable withTwins(Map<String, FigureTwin> twins) =>
          FigureTwinTable(
            from: base.from,
            to: base.to,
            twins: twins,
            noOpValues: base.noOpValues,
            unstatedValues: base.unstatedValues,
          );
      final same = twinTablesFingerprint([
        withTwins({...base.twins}),
        ecdToContraTwins,
      ]);
      expect(same, shippedTwinTablesFingerprint);

      final removed = twinTablesFingerprint([
        withTwins({...base.twins}..remove('circle')),
        ecdToContraTwins,
      ]);
      // One param fewer carried by the circle's twin.
      final changed = twinTablesFingerprint([
        withTwins({
          ...base.twins,
          'circle': const FigureTwin('ecd_circle', {
            'direction',
            'places',
            'beats',
          }),
        }),
        ecdToContraTwins,
      ]);
      // An ECD-to-contra entry, as copying a figure into a taxonomy adds.
      final added = twinTablesFingerprint([
        base,
        const FigureTwinTable(
          from: DanceForm.ecd,
          to: DanceForm.contra,
          twins: {
            'ecd_circle': FigureTwin('circle', {'beats'}),
          },
        ),
      ]);
      final all = {shippedTwinTablesFingerprint, removed, changed, added};
      expect(all, hasLength(4));
    });

    test('changes when any one field it hashes changes', () {
      final base = contraToEcdTwins;
      final circleTwin = base.twins['circle']!;
      // Control: the circle's twin states, fills, declines and keeps nothing,
      // so each variant below adds a value where there was none.
      expect(circleTwin.stated, isEmpty);
      expect(circleTwin.fill, isNull);
      expect(circleTwin.declines, isEmpty);
      expect(circleTwin.keeps, isEmpty);
      String withCircle(FigureTwin twin) => twinTablesFingerprint([
        FigureTwinTable(
          from: base.from,
          to: base.to,
          twins: {...base.twins, 'circle': twin},
          noOpValues: base.noOpValues,
          unstatedValues: base.unstatedValues,
        ),
        ecdToContraTwins,
      ]);
      String withTable({
        Map<String, Object>? noOpValues,
        Map<String, Object>? unstatedValues,
      }) => twinTablesFingerprint([
        FigureTwinTable(
          from: base.from,
          to: base.to,
          twins: base.twins,
          noOpValues: noOpValues ?? base.noOpValues,
          unstatedValues: unstatedValues ?? base.unstatedValues,
        ),
        ecdToContraTwins,
      ]);
      final variants = <String, String>{
        'id': withCircle(FigureTwin('ecd_star', circleTwin.carried)),
        'carried': withCircle(
          FigureTwin(circleTwin.id, {...circleTwin.carried, 'hand'}),
        ),
        'stated': withCircle(
          FigureTwin(
            circleTwin.id,
            circleTwin.carried,
            stated: const {'direction': 'left'},
          ),
        ),
        'fill': withCircle(
          FigureTwin(
            circleTwin.id,
            circleTwin.carried,
            fill: const {'direction': 'left'},
          ),
        ),
        'declines': withCircle(
          FigureTwin(
            circleTwin.id,
            circleTwin.carried,
            declines: const {'singleFile': true},
          ),
        ),
        'keeps': withCircle(
          FigureTwin(circleTwin.id, circleTwin.carried, keeps: const {'beats'}),
        ),
        'noOpValues': withTable(
          noOpValues: {...base.noOpValues, 'hand': 'none'},
        ),
        'unstatedValues': withTable(
          unstatedValues: {...base.unstatedValues, 'hand': 'none'},
        ),
        // A table's forms: the same entries as an ECD-to-contra table.
        'forms': twinTablesFingerprint([
          FigureTwinTable(
            from: base.to,
            to: base.from,
            twins: base.twins,
            noOpValues: base.noOpValues,
            unstatedValues: base.unstatedValues,
          ),
          ecdToContraTwins,
        ]),
      };
      for (final MapEntry(key: field, value: fingerprint) in variants.entries) {
        expect(fingerprint, isNot(shippedTwinTablesFingerprint), reason: field);
      }
      expect(variants.values.toSet(), hasLength(variants.length));
    });
  });
}
