import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import '../figures_support.dart';

/// The Caller's Box's interlocking long waves and side-stated diagonal waves
/// of four, read as the wave figures they are (maintainer ruling,
/// 2026-12-09): `Balance interlocking long waves …` is `form_a_long_wave`
/// with `in`, no `out` and a balance; `Balance right|left diagonal wave of
/// four (…)` is `form_short_waves` with that `axis`.
///
/// Wordings are verbatim corpus lines (cb-dances), roles as TCB writes them.
Future<List<Figure>> _figuresFor(
  List<String> lines, {
  List<String> before = const [],
}) async {
  final payload = jsonEncode({
    'ID': '42',
    'Name': 'Test Dance',
    'Permission': 'full',
    'phrases': [
      if (before.isNotEmpty) {'name': 'A1', 'figures': before},
      {'name': before.isEmpty ? 'A1' : 'A2', 'figures': lines},
    ],
  });
  final adapter = CallersBoxAdapter();
  final discovered = await adapter.discover(ImportRequest(payload: payload));
  final raw = await adapter.fetch(discovered.single);
  return figuresOf(adapter.parse(raw).dance);
}

int _totalBeats(List<Figure> figures) => figures.fold(0, (a, f) => a + f.beats);

void _expectInterlocking(Figure f, {String? note}) {
  expect(f.move, 'form_a_long_wave');
  expect(f.params['who'], 'everyone');
  expect(f.params['in'], isTrue);
  expect(f.params['out'], isFalse);
  expect(f.params['balance'], isTrue);
  expect(f.beats, 4);
  expect(f.note, note);
}

void main() {
  group('interlocking long waves → form_a_long_wave', () {
    for (final line in const [
      '(4) Balance interlocking long waves in center',
      '(4) Balance interlocking long waves',
    ]) {
      test('"$line" on its own line', () async {
        final figures = await _figuresFor([
          '(8) Long lines forward & back',
          line,
        ]);
        expect(figures, hasLength(2));
        _expectInterlocking(figures[1]);
      });
    }

    test('the holds have no param, so they are kept as the note', () async {
      // Dances 268, 2491, 2498, 12330, 12331.
      final figures = await _figuresFor([
        '(4) Women slide right (past W) || '
            'Men walk forward; form interlocking long waves',
        '(4) Balance interlocking long waves in center '
            '(Men (R;L), Women (L;R))',
      ]);
      expect(figures, hasLength(2));
      expect(figures[0].move, 'meanwhile');
      _expectInterlocking(figures[1], note: 'role1s (R;L), role2s (L;R)');
      expect(_totalBeats(figures), 8);
    });

    test('a one-code annotation is kept as the note too', () async {
      final figures = await _figuresFor([
        '(8) Long lines forward & back',
        '(4) Balance interlocking long waves (ML)',
      ]);
      _expectInterlocking(figures[1], note: 'ML');
    });

    test('Gypsy Star B1 does not fold into the long waves before it', () async {
      // Dance 2463: the forming line already stated a wave, so the balance
      // keeps its text rather than forming a second one.
      final figures = await _figuresFor([
        '(6) Facing star clockwise 1/2 (MR, WL, free hand to partner); '
            'form long waves in center',
        '(4) Balance interlocking long waves in center',
      ]);
      expect(figures, hasLength(3));
      expect(figures[1].move, 'form_long_waves');
      expect(figures[1].params.containsKey('balance'), isFalse);
      expect(figures[2].isCustom, isTrue);
      expect(figures[2].params['text'], contains('interlocking'));
      expect(_totalBeats(figures), 10);
    });

    test('nor into a bare `form long wave`, which keeps its line', () async {
      // The in-centre follower reads a bare long wave plus an `in center`
      // balance as that centre wave; an interlocking balance is not one.
      final figures = await _figuresFor([
        '(8) Neighbor allemande left 1 & 1/4; form long wave',
        '(4) Balance interlocking long waves in center',
      ]);
      expect(figures.map((f) => f.move), [
        'allemande',
        'form_long_waves',
        'custom',
      ]);
      expect(figures[2].params['text'], contains('interlocking'));
      expect(_totalBeats(figures), 12);
    });

    test('nor into one that ends the previous phrase', () async {
      final figures = await _figuresFor(
        ['(4) Balance interlocking long waves in center'],
        before: [
          '(6) Facing star clockwise 1/2 (MR, WL, free hand to partner); '
              'form long waves in center',
        ],
      );
      expect(figures.last.isCustom, isTrue);
      expect(figures.last.params['text'], contains('interlocking'));
    });

    for (final line in const [
      // One role cannot balance both waves.
      '(4) Men balance interlocking long waves in center',
      // Words the figure cannot hold.
      '(4) Balance interlocking long waves in center and slide left',
    ]) {
      test('"$line" stays custom', () async {
        final figures = await _figuresFor([
          '(8) Long lines forward & back',
          line,
        ]);
        expect(figures[1].isCustom, isTrue);
      });
    }
  });

  group('right/left diagonal wave of four → form_short_waves axis', () {
    test('a right diagonal decodes its pair codes', () async {
      // Dance 2941.
      final figures = await _figuresFor([
        '(8) Long lines forward & back',
        '(4) Balance right diagonal wave of four (N2L,WR)',
      ]);
      expect(figures, hasLength(2));
      final f = figures[1];
      expect(f.move, 'form_short_waves');
      expect(f.params['axis'], 'rightDiagonal');
      expect(f.params['sides'], 'nextNeighbors');
      expect(f.params['center'], 'role2s');
      expect(f.params['centerHand'], 'right');
      expect(f.params['balance'], isTrue);
      expect(f.beats, 4);
    });

    test('a left diagonal keeps its bracket note', () async {
      // Dance 13624.
      final figures = await _figuresFor([
        '(8) Long lines forward & back',
        '(4) Balance left diagonal wave of four (N2R,WL) [with shadow]',
      ]);
      final f = figures[1];
      expect(f.move, 'form_short_waves');
      expect(f.params['axis'], 'leftDiagonal');
      expect(f.params['centerHand'], 'left');
      expect(f.note, 'with shadow');
    });

    test('a diagonal that does not say which stays custom', () async {
      // `axis` has no value for an unstated diagonal.
      final figures = await _figuresFor([
        '(8) Long lines forward & back',
        '(4) Balance diagonal wave of four (NR,WL)',
      ]);
      expect(figures[1].isCustom, isTrue);
    });

    test('it does not fold into a Rory O\'More, which has no axis', () async {
      final figures = await _figuresFor([
        '(4) Balance right diagonal wave of four (N2L,WR)',
        '(4) Slide left along set',
      ]);
      expect(figures, hasLength(2));
      expect(figures[0].move, 'form_short_waves');
      expect(figures[0].params['axis'], 'rightDiagonal');
      expect(figures[1].move, isNot('rory_o_more'));
      expect(_totalBeats(figures), 8);
    });

    test('it folds into a short wave formed before it', () async {
      final figures = await _figuresFor([
        '(4) Neighbor allemande left 3/4; form wave of four',
        '(4) Balance right diagonal wave of four (NL,WR)',
      ]);
      final wave = figures.last;
      expect(wave.move, 'form_short_waves');
      expect(wave.params['axis'], 'rightDiagonal');
      expect(wave.params['balance'], isTrue);
      expect(_totalBeats(figures), 8);
    });

    test('a pass the ocean, with no axis, does not take it', () async {
      final figures = await _figuresFor([
        '(4) Pass the ocean',
        '(4) Balance right diagonal wave of four (NL,WR)',
      ]);
      expect(figures, hasLength(2));
      expect(figures[0].move, 'pass_the_ocean');
      expect(figures[0].params['balance'], isNot(true));
      expect(figures[0].params.containsKey('axis'), isFalse);
      expect(figures[1].params['axis'], 'rightDiagonal');
    });
  });
}
