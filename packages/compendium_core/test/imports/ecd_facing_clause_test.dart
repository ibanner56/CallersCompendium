import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// A `;` clause that is only a facing (`Fall back; face down`) is the end
/// facing of the figure before it, or its note where it can hold none (the
/// maintainer, 25 December 2026): not a `face` figure of its own.
///
/// A line with a number is the Caller's Box's own, from the dance with that
/// number. The others are forms the user guide gives, or guards, and say so.

List<Figure> _typed(String line, DanceForm form) => parseFreeTextFigureEntry(
  line,
  taxonomy: shippedTaxonomies.forForm(form),
  danceForm: form,
);

List<Figure> _callersBox(List<String> lines) => figuresOf(
  CallersBoxAdapter()
      .parse(
        RawRecord(
          source: ProvenanceSource.callersbox,
          externalId: '1',
          payload: jsonEncode({
            'ID': '1',
            'Name': 'Probe',
            'Permission': 'full',
            'phrases': [
              {'name': 'A2', 'figures': lines},
            ],
          }),
          contentType: 'application/json',
          permission: 'full',
        ),
      )
      .dance,
);

List<Figure> _callersCompanion(String line, String type) => figuresOf(
  mapCallersCompanionDance(
    CcDanceRecord(
      name: 'Probe',
      type: type,
      body: [
        CcBodySection(label: 'A1', lines: [line]),
      ],
    ),
  ).dance,
);

void main() {
  const partner = {'endFacing': 'facingDancer', 'endFacingWhom': 'partners'};

  test('a facing is the end facing of the figure before it', () {
    for (final (line, move, facing, note) in [
      // 17276
      ('Fall back; face down', 'ecd_fall_back', {'endFacing': 'down'}, null),
      ('Fall back; face partner', 'ecd_fall_back', partner, null), // 16886
      ('Lead up; face partner', 'ecd_lead', partner, null), // 16886
      (
        'Ones cross over; face down', // 11609
        'ecd_cross',
        {'endFacing': 'down'},
        null,
      ),
      (
        'Turn single right; face N2', // 13888
        'ecd_turn_single',
        {'endFacing': 'facingDancer', 'endFacingWhom': 'nextNeighbors'},
        null,
      ),
      (
        'Cloverleaf turn single (MR,WL); face up', // 17235
        'ecd_turn_single',
        {'endFacing': 'up'},
        'MR,WL',
      ),
    ]) {
      for (final (reader, figure) in [
        ('read whole', parseEcdFigureLine(line)!),
        ('read as a row', readEcdLineFigures(line).single),
        ('typed', _typed(line, DanceForm.ecd).single),
      ]) {
        final reason = '$line, $reader';
        expect(figure.move, move, reason: reason);
        expect(figure.params, containsPair('endFacing', facing['endFacing']));
        expect(
          figure.params['endFacingWhom'],
          facing['endFacingWhom'],
          reason: reason,
        );
        expect(figure.note, note, reason: reason);
        // No count on the line, so none on the figure: it takes its move's.
        expect(figure.params.containsKey('beats'), isFalse, reason: reason);
      }
    }
  });

  test('a figure that holds no end facing keeps the words as its note', () {
    for (final (line, move, note) in [
      // 16886
      ('Go forward; face partner', 'ecd_forward_and_back', 'face partner'),
      // 1340
      (
        'Women fall back while men turn alone; face P1',
        meanwhileMove,
        'face P1',
      ),
    ]) {
      for (final figure in [
        parseEcdFigureLine(line)!,
        readEcdLineFigures(line).single,
        _typed(line, DanceForm.ecd).single,
      ]) {
        expect(figure.move, move, reason: line);
        expect(figure.note, note, reason: line);
      }
    }
  });

  test('a figure that states an end facing keeps it', () {
    final figure = foldEcdFacings(
      [
        testFigure(move: 'ecd_fall_back', params: const {'endFacing': 'up'}),
        testFigure(move: 'ecd_face', params: const {'endFacing': 'down'}),
      ],
      ['fall back, face up', 'face down'],
    ).single;
    expect(figure.params['endFacing'], 'up');
    expect(figure.note, 'face down');
  });

  test('a facing that says more than a facing stays a step', () {
    // 12401: its own dancers. 2823: its own aside.
    for (final line in [
      'Ones lead up; all face up',
      'Women cast back; face P2 (form two circles)',
    ]) {
      expect(readEcdLineFigures(line).last.move, 'ecd_face', reason: line);
      expect(_typed(line, DanceForm.ecd).last.move, 'ecd_face', reason: line);
      expect(
        parseEcdFigureLine(line)!.subFigures.last.move,
        'ecd_face',
        reason: line,
      );
    }
    // The user guide's: a count typed on the facing is that step's, as on
    // any `;` clause.
    for (final line in [
      'Fall back; face down (4)',
      'Fall back; face down 4 beats',
    ]) {
      final counted = _typed(line, DanceForm.ecd);
      expect(counted.map((f) => f.move), [
        'ecd_fall_back',
        'ecd_face',
      ], reason: line);
      expect(counted.last.beats, 4, reason: line);
    }
  });

  test('a facing takes the figure just before it', () {
    // 7576
    final figures = readEcdLineFigures(
      'Neighbor California twirl; turn alone; face partner',
    );
    expect(figures.map((f) => f.move), [
      'ecd_california_twirl',
      'ecd_turn_alone',
    ]);
    expect(figures.first.params.containsKey('endFacing'), isFalse);
    expect(figures.last.params['endFacingWhom'], 'partners');
    // Guards, from no known dance. After a sequence there is no one figure to
    // take the facing, and one set off by a full stop is no `;` clause: both
    // lines keep their steps.
    expect(
      parseEcdFigureLine(
        'Partners set and turn single; face up',
      )!.subFigures.map((f) => f.move),
      ['ecd_set', 'ecd_turn_single', 'ecd_face'],
    );
    expect(
      parseEcdFigureLine(
        'Partners set. Face partner.',
      )!.subFigures.map((f) => f.move),
      ['ecd_set', 'ecd_face'],
    );
  });

  test('the line keeps its count, and the figure takes all of it', () {
    // The Caller's Companion reads the line whole, and made a sequence of it.
    for (final type in ['English', 'Contra']) {
      final figure = _callersCompanion('(4) Fall back; face down', type).single;
      expect(figure.move, 'ecd_fall_back', reason: type);
      expect(figure.beats, 4, reason: type);
    }
    expect(parseEcdFigureLine('Fall back; face down', beats: 4)!.beats, 4);
    // Typed with the Caller's Box's own count before it.
    final typed = _typed('(4) Fall back; face down', DanceForm.ecd).single;
    expect(typed.move, 'ecd_fall_back');
    expect(typed.beats, 4);
    // A progression mark on the line is the figure's.
    final marked = readEcdLineFigures(
      'Fall back; face down',
      beats: 4,
      progression: true,
    ).single;
    expect(marked.progression, isTrue);
  });

  test('a contra or square dance borrows the one figure', () {
    for (final form in [DanceForm.contra, DanceForm.square]) {
      final figure = _typed('Fall back; face down', form).single;
      expect(figure.move, 'ecd_fall_back', reason: form.name);
      expect(figure.params['endFacing'], 'down', reason: form.name);
    }
  });

  test("the Caller's Box: a titled block keeps its title", () {
    // 17276. With the face step the block had five figures for four steps,
    // so it lost its title and came in as loose figures.
    final block = _callersBox([
      '(16) Modified petit fours:',
      '     (4) Lead up; face partner',
      '     (4) Fall back; face down',
      '     (4) Go down outside; face partner',
      '     (4) Cloverleaf turn single (MR,WL)',
    ]).single;
    expect(block.params['title'], 'Modified petit fours');
    expect(block.beats, 16);
    expect(block.subFigures.map((f) => f.beats), [4, 4, 4, 4]);
    expect(block.subFigures[1].params['endFacing'], 'down');
  });

  test("a dance card's line gives its count to the one English figure", () {
    List<Figure> card(String line) {
      final text = splitFigureTextLines(line, dropPhraseLabels: true);
      return readFigureTextLine(
        text.lines.single,
        (text, {splitCounts = true}) => _typed(text, DanceForm.contra),
      );
    }

    // As this app writes an English dance's four-beat fall back in 3/4.
    final figure = card('A1  fall back; face down (4 beats)').single;
    expect(figure.move, 'ecd_fall_back');
    expect(figure.beats, 4);
    expect(figure.params['endFacing'], 'down');
    // As the app writes 20172's line. Contra's own reading would make a note of
    // the twos' next step, so the line is still kept as typed.
    const kept =
        'ones allemande right once while Twos box the gnat; fall back '
        '(8 beats)';
    expect(card('A1  $kept').single.params['text'], kept);
  });

  test('a dance stored with the face step exports on one line, as before', () {
    final now = DateTime.utc(2026, 12, 25);
    final text = danceToPlainText(
      Dance(
        id: 'd',
        title: 'Probe',
        form: DanceForm.ecd,
        figures: [
          testFigure(move: 'ecd_fall_back', params: const {'beats': 4}),
          testFigure(
            move: 'ecd_face',
            params: const {'endFacing': 'down', 'beats': 0},
          ),
        ],
        createdAt: now,
        updatedAt: now,
      ),
      dialect: Dialect.canonical,
      authorNames: const [],
      formationLabel: 'Duple minor',
      statusLabel: 'Active',
    );
    expect(text, contains('A1  fall back; face down (2 bars)'));
  });
}
