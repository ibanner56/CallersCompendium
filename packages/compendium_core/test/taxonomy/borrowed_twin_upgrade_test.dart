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

  test('a square dance is never upgraded (ADR-010 §4.8)', () {
    final input = dance(DanceForm.square, [circle]);
    expect(counterparts.isBorrowed('circle', DanceForm.square), isTrue);
    final result = upgradeBorrowedTwins(input);
    expect(result.changed, isFalse);
    expect(identical(result.dance, input), isTrue);
    // Not even with a table mapping contra's swing onto a square call, which
    // the shipped tables do not have: squares do not borrow yet.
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
    expect(
      upgradeBorrowedTwins(
        dance(DanceForm.square, [swing]),
        counterparts: withSquareTable,
      ).changed,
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
