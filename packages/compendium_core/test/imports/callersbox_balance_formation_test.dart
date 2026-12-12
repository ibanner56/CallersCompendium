import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import '../figures_support.dart';

/// The Caller's Box's `Balance <shape>` (taxonomy v41, #2809): a balance by
/// the whole set in that shape, where it was a custom figure. Wordings are
/// the corpus's (cb-dances), as #2809's table quotes them.
Future<List<Figure>> _figuresFor(List<String> lines) async {
  final payload = jsonEncode({
    'ID': '42',
    'Name': 'Test Dance',
    'Permission': 'full',
    'phrases': [
      {'name': 'A1', 'figures': lines},
    ],
  });
  final adapter = CallersBoxAdapter();
  final discovered = await adapter.discover(ImportRequest(payload: payload));
  final raw = await adapter.fetch(discovered.single);
  return figuresOf(adapter.parse(raw).dance);
}

Future<Figure> _one(String line) async {
  final figures = await _figuresFor([line]);
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

void main() {
  group('a named shape', () {
    for (final (line, formation) in const [
      ('(4) Balance diamond', 'diamond'),
      ('(4) Balance star', 'star'),
      ('(4) Balance facing star', 'facingStar'),
      ('(4) Balance cloverleaf', 'cloverleaf'),
      ('(4) Balance long lines', 'longLines'),
    ]) {
      test(line, () async {
        final f = await _one(line);
        expect(f.move, 'balance');
        expect(f.params['who'], 'everyone');
        expect(f.params['formation'], formation);
        expect(f.params.containsKey('formationText'), isFalse);
        expect(f.assumedSubject, isFalse);
        expect(f.beats, 4);
      });
    }

    test('a star states its hand', () async {
      final f = await _one('(4) Balance star (RH)');
      expect(f.move, 'balance');
      expect(f.params['who'], 'everyone');
      expect(f.params['formation'], 'star');
      expect(f.params['hand'], 'right');
    });

    test('a note in brackets is kept as the note', () async {
      final f = await _one('(4) Balance diamond (role2s in center)');
      expect(f.move, 'balance');
      expect(f.params['formation'], 'diamond');
      expect(f.note, isNotNull);
      expect(f.note, contains('center'));
    });
  });

  group('a shape no token names is a custom formation', () {
    for (final (line, words) in const [
      ('(4) Balance wave of three', 'wave of three'),
      ('(4) Balance wave of six', 'wave of six'),
      ('(4) Balance wave of eight', 'wave of eight'),
      ('(4) Balance magic wave', 'magic wave'),
      ('(4) Balance two-faced line', 'two-faced line'),
      ('(4) Balance alone', 'alone'),
    ]) {
      test(line, () async {
        final f = await _one(line);
        expect(f.move, 'balance');
        expect(f.params['who'], 'everyone');
        expect(f.params['formation'], 'custom');
        expect(f.params['formationText'], words);
      });
    }
  });

  test('a custom shape keeps its codes as the note', () async {
    final f = await _one('(4) Balance wave of eight (OR,SRNL)');
    expect(f.move, 'balance');
    expect(f.params['formationText'], 'wave of eight');
    expect(f.note, 'OR,SRNL');
  });

  group('what stays as it was', () {
    test('a ring is still a balance the ring', () async {
      final f = await _one('(4) Balance ring');
      expect(f.move, 'balance_the_ring');
      expect(f.params, {'beats': 4});
    });

    test('a wave of two stays custom: its code names the pair', () async {
      final f = await _one('(4) Balance wave of two (PR)');
      expect(f.isCustom, isTrue);
    });

    test('a subject with a bare shape stays custom', () async {
      final f = await _one('(4) Partner balance diamond');
      expect(f.isCustom, isTrue);
    });

    test('intersecting waves stay custom, by ruling', () async {
      final f = await _one('(4) Balance intersecting waves of four');
      expect(f.isCustom, isTrue);
    });

    test('a wave of four stays with the wave figures', () async {
      final f = await _one('(4) Balance wave of four (NR,WL)');
      expect(f.move, isNot('balance'));
    });

    test('a plain balance is unchanged', () async {
      final f = await _one('(4) Neighbor balance');
      expect(f.move, 'balance');
      expect(f.params.containsKey('formation'), isFalse);
    });
  });

  group('a balance in a shape never folds into the next figure', () {
    test('before a swing by the same dancers', () async {
      // Not corpus wording: a swing by everyone would take a balance by
      // everyone, were it not in a shape.
      final figures = await _figuresFor([
        '(4) Balance diamond',
        '(12) Everyone swing',
      ]);
      expect(figures.map((f) => f.move), ['balance', 'swing']);
      expect(figures.first.params['formation'], 'diamond');
    });

    test('before a petronella', () async {
      final figures = await _figuresFor([
        '(4) Balance star (RH)',
        '(4) Petronella turn',
      ]);
      expect(figures.first.move, 'balance');
      expect(figures.first.params['formation'], 'star');
      expect(figures, hasLength(2));
    });
  });
}
