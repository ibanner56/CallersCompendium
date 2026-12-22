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
/// circle left all the way, [rounds] times over. Nobody swings, so each
/// dancer keeps the side of their partner they started on.
Map<String, Object?> _circleDance(String shape, {int rounds = 1}) => {
  'title': 'Slide and circle',
  'form': 'contra',
  'formation': {'shape': shape},
  'progression': const ['single', 'double', 'triple'][rounds - 1],
  'figures': [
    for (var round = 0; round < rounds; round++) ...[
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

/// Whether every couple of [formation] standing in a side line is crossed,
/// the robin on the lark's left as the two face in: on the west line the
/// robin is the one further up the set, on the east line the lark.
bool _everyLineCoupleCrossed(Formation formation) {
  for (final id in formation.dancers.keys) {
    if (id.role != Role.lark) continue;
    final lark = formation.stateOf(id);
    final robin = formation.stateOf(DancerId(id.coupleIndex, Role.robin));
    if (lark.waitingOut) continue;
    if (lark.col != robin.col) return false;
    final robinAbove = robin.row < lark.row;
    if (robinAbove != (lark.col == Position.westColumn)) return false;
  }
  return true;
}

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

  for (final rounds in [1, 2, 3]) {
    test('a dance in which nobody swings, progressing $rounds time(s), '
        'compiles exactly from the Indecent Becket start: every couple in a '
        'line ends crossed, as it began', () {
      for (final shape in ['indecent_becket_cw', 'indecent_becket_ccw']) {
        final dance =
            (parseDance(_circleDance(shape, rounds: rounds))
                    as Ok<Dance, DanceParseError>)
                .value;
        final result = compile(dance);
        expect(result, isA<Compiled>(), reason: '$shape x$rounds: $result');
        result as Compiled;
        // No near miss, no retry and no end effect: the end is the oracle's,
        // cell for cell and number for number.
        expect(result.warnings, isEmpty, reason: '$shape x$rounds');
        final expected = ProgressionCriterion(
          count: rounds,
        ).expected(dance.instantiate());
        expect(
          result.finalFormation.toRolesNotation(),
          expected.toRolesNotation(),
          reason: '$shape x$rounds',
        );
        expect(
          _everyLineCoupleCrossed(result.finalFormation),
          isTrue,
          reason: '$shape x$rounds: ${result.finalFormation}',
        );
        // The plain Becket dances the same figures to the same cells, each
        // couple the other way round.
        final plain = compile(
          (parseDance(
                    _circleDance(
                      shape.replaceFirst('indecent_', ''),
                      rounds: rounds,
                    ),
                  )
                  as Ok<Dance, DanceParseError>)
              .value,
        );
        expect(plain, isA<Compiled>(), reason: 'plain $shape x$rounds');
        final swapped = (plain as Compiled).finalFormation;
        for (final id in swapped.dancers.keys) {
          final partner = DancerId(
            id.coupleIndex,
            id.role == Role.lark ? Role.robin : Role.lark,
          );
          expect(
            result.finalFormation.stateOf(id).position,
            swapped.stateOf(partner).position,
            reason: '$shape x$rounds $id',
          );
          expect(
            result.finalFormation.stateOf(id).number,
            swapped.stateOf(id).number,
            reason: '$shape x$rounds $id',
          );
        }
      }
    });
  }

  test('a couple that waited out a round comes back into its new line '
      'crossed', () {
    for (final (plain, indecent) in _pairs) {
      for (final count in [2, 3]) {
        final end = ProgressionCriterion(
          count: count,
        ).expected(startingFormation(indecent, handsFour: count + 1));
        expect(
          _everyLineCoupleCrossed(end),
          isTrue,
          reason: '${indecent.label} x$count: $end',
        );
        final plainEnd = ProgressionCriterion(
          count: count,
        ).expected(startingFormation(plain, handsFour: count + 1));
        for (final id in end.dancers.keys) {
          final partner = DancerId(
            id.coupleIndex,
            id.role == Role.lark ? Role.robin : Role.lark,
          );
          expect(
            end.stateOf(id).position,
            plainEnd.stateOf(partner).position,
            reason: '${indecent.label} x$count $id',
          );
          expect(
            end.stateOf(id).number,
            plainEnd.stateOf(id).number,
            reason: '${indecent.label} x$count $id',
          );
        }
      }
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

  test('a couple waiting out at an end that swings on a distance swing is '
      'left crossed, as the change-over left it', () {
    for (final (_, indecent) in _pairs) {
      final waiting = const ProgressionCriterion().expected(
        startingFormation(indecent, handsFour: 3),
      );
      final after =
          (const Swing(who: WhoSet.prevNeighbors).perform(waiting)
                  as Ok<Formation, OpError>)
              .value;
      for (final (row, facing) in [
        (0, Facing.down),
        (waiting.lastRow, Facing.up),
      ]) {
        final ids = waiting.dancersInRow(row).toList();
        expect(ids, hasLength(2), reason: '${indecent.label} row $row');
        final normal = normalizeAlongHall(row: row, facing: facing);
        for (final id in ids) {
          expect(waiting.stateOf(id).waitingOut, isTrue, reason: '$id');
          expect(
            after.stateOf(id).position,
            id.role == Role.lark ? normal.robin : normal.lark,
            reason: '${indecent.label} $id',
          );
          expect(after.stateOf(id).facing, facing, reason: '$id');
        }
      }
    }
  });

  test('a weave that sends a couple out at an end leaves it crossed there, '
      'where the plain Becket leaves it normalized', () {
    for (final (plain, indecent) in _pairs) {
      for (final (type, crossed) in [(plain, false), (indecent, true)]) {
        final start = startingFormation(type, handsFour: 2);
        // Couples A and B across from each other in the top two rows, so the
        // weave leaves B alone in the top row.
        DancerState at(DancerId id, int col) => start
            .stateOf(id)
            .copyWith(
              position: Position(id.coupleIndex == 0 ? 0 : 1, col),
              facing: col == 0 ? Facing.acrossEast : Facing.acrossWest,
            );
        const la = DancerId(0, Role.lark), ra = DancerId(0, Role.robin);
        const lb = DancerId(1, Role.lark), rb = DancerId(1, Role.robin);
        final across = start.withUpdates({
          la: at(la, 0),
          ra: at(ra, kColumnCount - 1),
          rb: at(rb, 0),
          lb: at(lb, kColumnCount - 1),
        });
        final woven = withWeavesSendingOut(
          () =>
              (const ZigZag().perform(across) as Ok<Formation, OpError>).value,
        );
        expect(woven.dancersInRow(0).toSet(), {lb, rb}, reason: type.label);
        final normal = normalizeAlongHall(row: 0, facing: Facing.down);
        for (final id in [lb, rb]) {
          expect(woven.stateOf(id).waitingOut, isTrue, reason: '$id');
          expect(woven.stateOf(id).facing, Facing.down, reason: '$id');
          expect(
            woven.stateOf(id).position,
            (id.role == Role.lark) != crossed ? normal.lark : normal.robin,
            reason: '${type.label} $id',
          );
        }
      }
    }
  });

  test('a record naming the formation is read unwarned', () {
    final parsed = parseDance(_circleDance('indecent_becket_ccw'));
    final dance = (parsed as Ok<Dance, DanceParseError>).value;
    expect(dance.formation, FormationType.indecentBecketCcw);
    expect(dance.warnings, isEmpty);
  });
}
