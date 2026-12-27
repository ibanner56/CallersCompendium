import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// A Caller's Box line of several `;` steps that contra's grammar leaves unread
/// (`Ones lead down through twos; separate; cast up to place`) is one sequence of
/// them. The maintainer's ruling, 26 December 2026: "Import as one sequence".
///
/// Each line is the source's own wording, quoted with a dance id that writes it,
/// unless marked "Not corpus wording".
List<Figure> _import(List<String> lines) => figuresOf(
  CallersBoxAdapter()
      .parse(
        RawRecord(
          source: ProvenanceSource.callersbox,
          externalId: '9019',
          permission: 'full',
          payload: jsonEncode({
            'ID': '9019',
            'Name': 'Steps',
            'Permission': 'full',
            'phrases': [
              {'name': 'A1', 'figures': lines},
            ],
          }),
        ),
      )
      .dance,
);

List<Figure> _recheck(List<Figure> figures, {Taxonomy? taxonomy}) =>
    reparseImportGapFigures(
      figures,
      taxonomy: taxonomy ?? contraTaxonomy,
      source: ProvenanceSource.callersbox,
      formation: FormationShape.dupleImproper,
    ).figures;

/// What the import kept a line as before it read one of steps.
Figure _text(String text, int beats) =>
    customFigure(text, beats: beats, origin: CustomOrigin.importGap);

String _words(Figure f) => [
  FigureRenderer(
    shippedTaxonomies.anyForm,
  ).renderSummary(f, Dialect.larksRobins),
  if (f.note case final note?) '[$note]',
].join(' ');

void main() {
  group('a line of steps is one sequence', () {
    for (final (id, line, words) in const [
      (
        '985',
        '(8) Ones lead down through twos; separate; cast up to place',
        'ones lead down through twos, separate, and ones cast up to place',
      ),
      (
        '1203',
        '(8) Ones lead up through twos; separate; cast down one place',
        'ones lead up through twos, separate, and ones cast down 1 place',
      ),
      (
        '16839',
        '(8) Twos lead up through ones; separate; cast down to place [with N3]',
        'twos lead up through ones, separate, and twos cast down to place '
            '(with N3)',
      ),
      (
        '76',
        '(4) Twos arch; ones pull by right [with shadow]',
        'twos arch and ones pull by right (with shadow)',
      ),
      (
        '5892',
        '(8) Women go forward; clap; fall back',
        'robins forward, clap, and robins fall back',
      ),
      (
        '6547',
        '(8) Ones two-hand turn 3/4; fall back to second place',
        'ones two hand turn ¾ and ones fall back, to second place',
      ),
      // The line does not say who changes places.
      (
        '17511',
        '(16) Partner swing (in center); change places',
        'partner swing (in center) and change places',
      ),
      (
        '15539',
        '(4) Men arch; pass through across (PR)',
        'larks arch and partner pass through across',
      ),
      // It came in as an English lead and a cross of 0 beats.
      (
        '1035',
        '(8) Ones lead down (past N1;N2); cross over',
        'ones down the hall (past N1;N2) and ones cross',
      ),
      // Which way the dancers face goes with the step before it.
      (
        '10795',
        '(8) Ones lead down through twos; separate; cast up to place; face up',
        'ones lead down through twos, separate, and ones cast up to place '
            '(face up)',
      ),
      // English alone reads the line. It came in as a face and a clap of 0 beats.
      (
        '18837',
        '(4) Face neighbor; clap (own knees; own knees; own knees; self; self; '
            'self)',
        'face neighbor and clap (own knees; own knees; own knees; self; self; '
            'self)',
      ),
    ]) {
      test('dance $id: $line', () {
        final figure = _import([line]).single;
        expect(figure.isSequence, isTrue);
        expect(_words(figure), words);
      });
    }

    test('its first step holds the line\'s beats, so the steps add up to them '
        '(agent\'s call)', () {
      // Dance 985. A contra sequence is the sum of its steps (ADR-006 §5.5).
      final figure = _import([
        '(8) Ones lead down through twos; separate; cast up to place',
      ]).single;
      expect(figure.beats, 8);
      expect([for (final step in figure.subFigures) step.beats], [8, 0, 0]);
    });
  });

  group('a side of steps is one sequence', () {
    for (final (id, line, words) in const [
      (
        '7217',
        '(8) Men cast right; orbit clockwise 1/2 || Women turn single right',
        'larks cast right and orbit clockwise ½ while robins turn single right',
      ),
      // English's step too, on import and Re-check.
      (
        '5544',
        '(2) Ones fall back; ones cast down || Twos move up',
        'ones fall back and ones cast down while twos shift up',
      ),
    ]) {
      test('dance $id: $line', () {
        final figure = _import([line]).single;
        expect(figure.isMeanwhile, isTrue);
        expect(figure.subFigures.first.isSequence, isTrue);
        expect(_words(figure), words);
      });
    }

    test('dance 18263: steps the import joins across lines are one figure', () {
      Figure lead(String line) => _import([line]).single.subFigures.last;
      final side = lead(
        '(8) Threes go down outside (past twos) || Ones lead up (past twos); '
        'turn alone',
      );
      final threes = lead(
        '(8) Ones go down outside (past twos) || Threes lead up (past twos); '
        'turn alone',
      );
      for (final (figure, who) in [(side, 'ones'), (threes, 'threes')]) {
        expect(figure.move, 'up_the_hall');
        expect(figure.params['who'], who);
        expect(figure.params['ender'], 'turnAlone');
        expect(figure.note, 'past twos');
      }
      // The one figure holds a line's beats, where it has any.
      const steps = 'Ones lead up (past twos); turn alone';
      Figure? read(int beats) =>
          readTcbSteps(steps, beats: beats, danceForm: DanceForm.contra);
      expect(read(8)!.beats, 8);
      expect(read(0), side);
    });
  });

  group('stays one line of text (agent\'s call)', () {
    for (final (id, why, line) in const [
      (
        '6565',
        'a facing that is a figure of its own',
        '(8) Middle couple face up; ladies chain to neighbor',
      ),
      (
        '5915',
        'a walk that leaves its dancers in the note',
        '(4) Men turn single right; walk forward to neighbor',
      ),
      (
        '5284',
        'a step that does not read',
        '(4) Neighbor heel; toe; step-close-step out (away from partner)',
      ),
    ]) {
      test('dance $id: $why', () {
        final figure = _import([line]).single;
        expect(figure.isCustom, isTrue);
        expect(figure.beats, greaterThan(0));
      });
    }

    test('dance 10701: a step that forms the wave the next line balances', () {
      final figures = _import([
        '(4) Ones cast off; go forward; form long wave in center',
        '(4) Ones balance long wave in center (1R)',
      ]);
      expect(figures.first.isCustom, isTrue);
    });

    test('dance 2322: a side that forms the waves the next line balances', () {
      final figures = _import([
        '(8) Men do-si-do || Women orbit clockwise 1/2; form long wave',
        '(4) Balance long wave (NR, women face in)',
      ]);
      expect(figures.first.subFigures.last.isCustom, isTrue);
      expect(figures.last.move, 'form_long_waves');
    });

    test('more steps than a sequence holds', () {
      // Not corpus wording.
      final clauses = List.filled(kMaxSequenceFigures + 1, 'Ones turn alone');
      expect(
        readTcbSteps(clauses.join('; '), beats: 8, danceForm: DanceForm.contra),
        isNull,
      );
    });
  });

  test('two groups named together are not carried on as the first of them', () {
    // Not corpus wording. Dance 8143's `Twos and threes turn alone; …` names two.
    final steps = _import(['(8) Ones and twos lead down; turn alone']);
    expect(steps.single.isSequence, isTrue);
    expect(steps.single.subFigures.last.move, 'turn_alone');
    expect(steps.single.subFigures.last.params['who'], isNot('ones'));
  });

  test(
    'a line English reads as a sequence and another figure still imports',
    () {
      // Not corpus wording. A sequence can't hold the first of them.
      final figures = _import([
        '(8) Twos arch, ones lead up to place; turn single',
      ]);
      expect(figures.first.isSequence, isTrue);
      expect(figures.last.move, 'ecd_turn_single');
    },
  );

  group('`turn right` turns the dancers, not each other by the hand', () {
    for (final (id, line) in const [
      ('15495', '(4) Partner lead down; turn right'),
      ('18122', '(4) Turn left (in place)'),
    ]) {
      test('dance $id: $line', () {
        final figures = _import([line]);
        expect(figures.single.isCustom, isTrue);
        expect(_recheck(figures), same(figures));
      });
    }
  });

  group('Re-check of a Caller\'s Box dance reads a stored line the same', () {
    for (final (id, text, beats) in const [
      ('985', 'Ones lead down through twos; separate; cast up to place', 8),
      ('1035', 'Ones lead down (past N1;N2); cross over', 8),
      (
        '18837',
        'Face neighbor; clap (own knees; own knees; own knees; self; self; self)',
        4,
      ),
    ]) {
      test('dance $id', () {
        final read = _import(['($beats) $text']);
        expect(read.single.isSequence, isTrue);
        expect(_recheck([_text(text, beats)]), read);
      });
    }

    test(
      'dance 3950: but not in a dance whose Type is now a square, which has a '
      'circle of its own',
      () {
        final stored = [_text('[Ones and twos] Circle left 1; fall back', 8)];
        expect(_recheck(stored).single.isSequence, isTrue);
        expect(
          shippedCounterparts.isShadowed('circle', DanceForm.square),
          isTrue,
        );
        expect(
          _recheck(
            stored,
            taxonomy: shippedTaxonomies.forForm(DanceForm.square),
          ),
          same(stored),
        );
      },
    );

    test('dance 5544: a side', () {
      final read = _import([
        '(2) Ones fall back; ones cast down || Twos move up',
      ]);
      final [side, other] = read.single.subFigures;
      expect(side.isSequence, isTrue);
      final stored = Figure.meanwhile(
        beats: 2,
        figures: [_text('Ones fall back; ones cast down', 0), other],
      );
      expect(_recheck([stored]), read);
    });

    test('dance 9705: not a side in a titled figure, which the import leaves as '
        'text', () {
      final read = _import([
        '(16) Petit fours:',
        '     (4) Ones fall back from partner; turn alone || Twos meet; turn alone',
        '     (4) Ones go up outside; turn alone || Twos lead down; turn alone',
        '     (4) Ones meet; turn alone || Twos fall back from partner; turn alone',
        '     (4) Ones lead down || Twos go up outside',
      ]);
      expect(read.single.isSequence, isTrue);
      expect(_recheck(read), same(read));
    });
  });
}
