import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

void main() {
  group('dolphin_hey (user-ruled 2026-12-05)', () {
    test('a full dolphin hey leaves everyone where they stood', () {
      final start = parseRolesNotation([
        'R1-A . . . L1-A',
        'L2-B . . . R2-B',
      ], type: FormationType.dupleImproper);
      final result = const DolphinHey().apply(start);
      expect(result, isA<Ok<Formation, OpError>>(), reason: '$result');
      expect((result as Ok<Formation, OpError>).value, start);
    });

    test('a record naming it parses to the no-op', () {
      final parsed = parseDance({
        'title': 'T',
        'formation': {'shape': 'dupleImproper'},
        'progression': 'single',
        'figures': [
          {
            'schemaVersion': 1,
            'move': 'dolphin_hey',
            'params': {'who': 'ones', 'whom': 'onesRole1', 'shoulder': 'right'},
          },
        ],
      });
      expect(parsed, isA<Ok<Dance, DanceParseError>>(), reason: '$parsed');
      final dance = (parsed as Ok<Dance, DanceParseError>).value;
      expect(dance.figures.single.operation, const DolphinHey());
    });
  });
}
