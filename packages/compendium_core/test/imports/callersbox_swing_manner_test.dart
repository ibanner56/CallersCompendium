import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// A Caller's Box swing whose line says how it is done or where it leaves the
/// dancers: the swing, with those words as its note (the maintainer, 25 December
/// 2026). Every line is corpus wording, with the number of a dance it is in.
void main() {
  List<Figure> callersBoxImport(List<String> lines) =>
      (CallersBoxAdapter()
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
                  .dance
                  .figuresSource
              as DecodedFigures)
          .figures;

  group('a swing with a manner', () {
    for (final (id, line, params, note) in const [
      (10711, '(8) Women swing cross-armed', {'who': 'role2s'}, 'cross-armed'),
      (
        18162,
        '(8) Partner swing counterclockwise',
        {'who': 'partners'},
        'counterclockwise',
      ),
      (
        13515,
        '(8) Partner swing counterclockwise (in center)',
        {'who': 'partners'},
        'counterclockwise; in center',
      ),
      (
        2074,
        '(8) Women swing, trading places',
        {'who': 'role2s'},
        'trading places',
      ),
      (
        17489,
        '(16) Ones swing, shifting down to bottom',
        {'who': 'ones'},
        'shifting down to bottom',
      ),
      (
        17611,
        '(9-16) Twos swing, shifting up; face down',
        {'who': 'twos', 'endFacing': 'down'},
        'shifting up',
      ),
      (
        379,
        '(8) Women swing; finish next to partner',
        {'who': 'role2s'},
        'finish next to partner',
      ),
      (
        4111,
        '(16) Partner swing counterclockwise; finish with woman on left',
        {'who': 'partners'},
        'counterclockwise; finish with role2 on left',
      ),
    ]) {
      test('dance $id: "$line"', () {
        final swing = callersBoxImport([line]).single;
        expect(swing.move, 'swing');
        expect({...swing.params}..remove('beats'), params);
        expect(swing.note, note);
      });
    }

    test('on a side of a meanwhile', () {
      // Dance 1555.
      final pair = callersBoxImport([
        '(12) Ones swing, shifting down || Threes cast up (past ones)',
      ]).single;
      expect(pair.subFigures.map((f) => f.move), ['swing', 'cast']);
      expect(pair.subFigures.first.note, 'shifting down');
    });

    test('takes the balance before it, and says a shared note once', () {
      // Dance 2358.
      final swing = callersBoxImport([
        '(4) N3 women balance',
        '(12) N3 women swing; finish next to partner',
      ]).single;
      expect(swing.move, 'swing');
      expect(swing.params['prefix'], 'balance');
      expect(swing.params['beats'], 16);
      expect(swing.note, 'with N3; finish next to partner');
    });
  });

  group('a swing stays one line of text', () {
    for (final (id, line) in const [
      // The wave would be a step of its own with no beats.
      (372, '(8) Neighbor swing cross-armed; form wave of four'),
      // More than a manner.
      (
        17522,
        '(16) Partner swing cross-armed, going counterclockwise 1 & 1/2 around '
            'neighbor',
      ),
      (16834, '(8) Partner swing (in center); finish indecent'),
      (10281, '(16) Basket swing; return to place'),
    ]) {
      test('dance $id: "$line"', () {
        expect(callersBoxImport([line]).single.isCustom, isTrue);
      });
    }
  });
}
