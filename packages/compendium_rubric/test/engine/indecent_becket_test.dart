// An Indecent Becket: the Becket start with each couple's lark and robin in
// each other's places (Hudson, 2026-12-22, on Caller's Box records whose
// formation detail reads "Indecent becket": read it strictly). It travels,
// numbers and groups as its plain Becket does; a couple waiting out at an end
// stands crossed too (agent's call).
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

const _pairs = [
  (FormationType.becketCw, FormationType.indecentBecketCw),
  (FormationType.becketCcw, FormationType.indecentBecketCcw),
];

/// A Becket dance that ends where it began but for the progression: slide
/// along the set the way the formation progresses (the progression), then
/// circle left all the way. Nobody swings, so each dancer keeps the side of
/// their partner they started on.
Map<String, Object?> _circleDance(String shape) => {
  'title': 'Circle and pass through',
  'form': 'contra',
  'formation': {'shape': shape},
  'progression': 'single',
  'figures': [
    {
      'move': 'slide_along_set',
      'params': {'slide': shape.endsWith('ccw') ? 'right' : 'left'},
      'progression': true,
    },
    {
      'move': 'circle',
      'params': {'direction': 'left', 'places': 4},
    },
  ],
};

/// [_circleDance] ending in a partner swing, which leaves every couple
/// normalized, the robin on the lark's right.
Map<String, Object?> _swingDance(String shape) => {
  ..._circleDance(shape),
  'figures': [
    ...(_circleDance(shape)['figures']! as List<Object?>),
    {
      'move': 'swing',
      'params': {'who': 'partners'},
    },
  ],
};

CompileResult _compile(Map<String, Object?> record) =>
    compile((parseDance(record) as Ok<Dance, DanceParseError>).value);

void main() {
  test('an Indecent Becket is a Becket: couples share a column', () {
    for (final (_, indecent) in _pairs) {
      expect(indecent.couplesShareColumn, isTrue, reason: indecent.label);
      expect(indecent.startsCrossed, isTrue, reason: indecent.label);
    }
    for (final type in FormationType.values) {
      if (_pairs.any((pair) => pair.$2 == type)) continue;
      expect(type.startsCrossed, isFalse, reason: type.label);
    }
  });

  test('it progresses the way its plain Becket does', () {
    expect(FormationType.indecentBecketCw.progressesClockwise, isTrue);
    expect(FormationType.indecentBecketCcw.progressesClockwise, isFalse);
    for (final (plain, indecent) in _pairs) {
      expect(
        indecent.progressesClockwise,
        plain.progressesClockwise,
        reason: indecent.label,
      );
      expect(indecent.topEndNumber, plain.topEndNumber, reason: indecent.label);
      expect(
        indecent.bottomEndNumber,
        plain.bottomEndNumber,
        reason: indecent.label,
      );
      final plainStart = startingFormation(plain, handsFour: 2);
      final indecentStart = startingFormation(indecent, handsFour: 2);
      for (final id in plainStart.dancers.keys) {
        expect(
          travelDirection(indecentStart, id),
          travelDirection(plainStart, id),
          reason: '${indecent.label} $id',
        );
      }
    }
    // The two senses are mirrors, as the plain Beckets are.
    final cw = startingFormation(FormationType.indecentBecketCw, handsFour: 2);
    final ccw = startingFormation(
      FormationType.indecentBecketCcw,
      handsFour: 2,
    );
    for (final id in cw.dancers.keys) {
      expect(travelDirection(cw, id), -travelDirection(ccw, id), reason: '$id');
    }
  });

  test('a couple changing over at either end stands crossed, the robin on '
      'the lark\'s left', () {
    for (final (plain, indecent) in _pairs) {
      final end = const ProgressionCriterion().expected(
        startingFormation(indecent, handsFour: 2),
      );
      final plainEnd = const ProgressionCriterion().expected(
        startingFormation(plain, handsFour: 2),
      );
      for (final (row, facing) in [
        (0, Facing.down),
        (end.rowCount - 1, Facing.up),
      ]) {
        final ids = end.dancersInRow(row).toList();
        expect(ids, hasLength(2), reason: '${indecent.label} row $row');
        expect(
          ids.map((id) => id.coupleIndex).toSet(),
          hasLength(1),
          reason: '${indecent.label} row $row holds one couple',
        );
        final normal = normalizeAlongHall(row: row, facing: facing);
        for (final id in ids) {
          final state = end.stateOf(id);
          expect(state.waitingOut, isTrue, reason: '$id');
          expect(state.facing, facing, reason: '$id');
          expect(
            state.position,
            id.role == Role.lark ? normal.robin : normal.lark,
            reason: '${indecent.label} $id',
          );
          // The same couple, with the same number, as the plain Becket sends
          // out there.
          expect(
            state.number,
            plainEnd.stateOf(id).number,
            reason: '${indecent.label} $id',
          );
          expect(plainEnd.stateOf(id).position.row, row, reason: '$id');
        }
      }
    }
  });

  test('a dance in which nobody swings compiles from the Indecent Becket '
      'start: each couple ends crossed, as it began', () {
    for (final shape in ['indecent_becket_cw', 'indecent_becket_ccw']) {
      final result = _compile(_circleDance(shape));
      expect(result, isA<Compiled>(), reason: '$shape: $result');
    }
  });

  test('a dance ending in a partner swing does not: the swing leaves each '
      'couple normalized, which is not how an Indecent Becket begins', () {
    for (final (plain, indecent) in [
      ('becket_cw', 'indecent_becket_cw'),
      ('becket_ccw', 'indecent_becket_ccw'),
    ]) {
      expect(_compile(_swingDance(plain)), isA<Compiled>(), reason: plain);
      expect(
        _compile(_swingDance(indecent)),
        isA<Mismatch>(),
        reason: indecent,
      );
    }
  });

  test('a record naming the formation is read unwarned', () {
    final parsed = parseDance(_circleDance('indecent_becket_ccw'));
    final dance = (parsed as Ok<Dance, DanceParseError>).value;
    expect(dance.formation, FormationType.indecentBecketCcw);
    expect(dance.warnings, isEmpty);
  });
}
