import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// A balance's line shows its stated hand (#2810): "neighbor balance right
/// hand". The hand is display-only: `balance.hand` is not in the move's
/// `renderTemplate`, so the canonical text, which is persisted and is the
/// dedupe key, stays as it was.
void main() {
  final renderer = FigureRenderer(contraTaxonomy);

  Figure balance(Map<String, Object?> params) =>
      testFigure(move: 'balance', params: params);

  group('display shows the stated hand', () {
    final cases = {
      {'who': 'neighbors', 'hand': 'right'}: 'neighbor balance right hand',
      {'who': 'partners', 'hand': 'left'}: 'partner balance left hand',
      {'who': 'neighbors'}: 'neighbor balance',
      {'who': 'neighbors', 'hand': ParamVocab.unspecified}: 'neighbor balance',
    };
    for (final MapEntry(key: params, value: line) in cases.entries) {
      test('$params', () {
        final figure = balance(params);
        expect(renderer.render(figure, Dialect.canonical), line);
        expect(renderer.renderVerbose(figure, Dialect.canonical), line);
        expect(renderer.renderSummary(figure, Dialect.canonical), line);
      });
    }

    test('in a preset dialect, with its role words', () {
      final larks = Dialect.presets.firstWhere((d) => d.name == 'Larks/Robins');
      expect(
        renderer.render(balance({'who': 'role2s', 'hand': 'left'}), larks),
        'robins balance left hand',
      );
    });
  });

  group('canonical text is unchanged', () {
    for (final hand in ['right', 'left', ParamVocab.unspecified]) {
      test(hand, () {
        expect(
          renderer.renderCanonical(balance({'who': 'neighbors', 'hand': hand})),
          'neighbors balance',
        );
      });
    }
  });

  group('a dialect can word the hand', () {
    test('the editor seeds and lists the hand slot', () {
      expect(
        renderer.moveWordingTemplate('balance'),
        '{who} {move}[ {hand} hand][ {formation}]',
      );
      expect(renderer.moveWordingSlots('balance'), {
        'who',
        'move',
        'hand',
        // Taxonomy v41 (#2809): the shape the whole set balances in.
        'formation',
      });
    });

    test('a wording phrases the bare side its own way', () {
      final dialect = Dialect(
        name: 'Hands',
        moveWordings: const {'balance': '{who} {move}[ with {hand} hands]'},
      );
      expect(
        renderer.render(balance({'who': 'partners', 'hand': 'right'}), dialect),
        'partner balance with right hands',
      );
      expect(
        renderer.render(balance({'who': 'partners'}), dialect),
        'partner balance',
      );
    });
  });

  group('the displayed line reads back', () {
    for (final hand in ['right', 'left']) {
      test(hand, () {
        final figure = balance({'who': 'neighbors', 'hand': hand});
        final read = parseFreeTextFigureEntry(
          renderer.render(figure, Dialect.canonical),
        );
        expect(read, hasLength(1));
        expect(read.single.move, 'balance');
        expect(read.single.params['hand'], hand);
      });
    }

    test('a hyphenated hand after the move', () {
      final read = parseFreeTextFigureEntry('partner balance left-hand');
      expect(read.single.move, 'balance');
      expect(read.single.params['hand'], 'left');
    });

    test('a hand stated twice is not read as a balance', () {
      final read = parseFreeTextFigureEntry('right hand balance left hand');
      expect(read.single.move, isNot('balance'));
    });

    test('a bare side after the move is not read as a hand', () {
      final read = parseFreeTextFigureEntry('neighbor balance right');
      expect(read.single.params['hand'], isNull);
    });
  });
}
