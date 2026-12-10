import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

void main() {
  group('regExpRepeatHazards reports', () {
    for (final (pattern, offset) in [
      (r'(a+)+', 0),
      (r'(?:a|ab)*', 0),
      (r'(a|b){30}', 0),
      (r'x(y){2,}', 1),
      (r'(y){0,2}', 0),
      (r'^(\d+)*$', 1),
      (r'((a)?)+', 0),
      (r'(?<w>\w+\s?)+$', 0),
      (r'[(](?=a)+', 3),
      (r'(?i:a|ab)+', 0),
    ]) {
      test('a repeated group in $pattern', () {
        expect(regExpRepeatHazards(RegExp(pattern)), [
          startsWith('a repeated group at $offset: '),
        ]);
      });
    }

    test('a backreference, numbered or named', () {
      expect(regExpRepeatHazards(RegExp(r'(x)\1')), [
        'a backreference \\1 at 3',
      ]);
      expect(regExpRepeatHazards(RegExp(r'(?<n>x)\k<n>')), [
        'a named backreference at 7',
      ]);
    });

    test('each hazard, in the order they appear', () {
      expect(regExpRepeatHazards(RegExp(r'(a)+b(c)*\1')), [
        'a repeated group at 0: (a)+',
        'a repeated group at 5: (c)*',
        'a backreference \\1 at 9',
      ]);
    });

    for (final (pattern, offset, pair) in [
      (r'\s*\s*$', 3, r'\s*'),
      (r'x[-/. ,]+[-/. ,]+y', 9, '[-/. ,]+'),
      (r'a+?b{2,}', 3, 'b{2,}'),
      (r'\d+[a-z]+', 3, '[a-z]+'),
      (r'\p{L}+\p{N}*', 6, r'\p{N}*'),
      (r'\x41+\x41+', 5, r'\x41+'),
      (r'\u0041+\u0041*', 7, r'\u0041*'),
      (r'\cA+\cA+', 4, r'\cA+'),
      (r'\s+\B\s+', 5, r'\s+'),
      (r'a+$b*', 3, 'b*'),
      // Where a group opens or closes matches no character.
      (r'(?:[-/. ,]+)(?:[-/. ,]+)', 15, '[-/. ,]+'),
      (r'([-/. ,]+)[-/. ,]+', 10, '[-/. ,]+'),
      (r'[-/. ,]+([-/. ,]+)', 9, '[-/. ,]+'),
      (r'(\s*)\s*$', 5, r'\s*'),
      (r'\s+(\d+)', 4, r'\d+'),
      // Nor does what may be left out, or a lookaround.
      (r'a+b?a+', 4, 'a+'),
      (r'a+b{0,3}a+', 8, 'a+'),
      (r'a+b{0}a+', 6, 'a+'),
      (r'\s+(?:x)?\s+', 9, r'\s+'),
      (r'a+(?=a)a+', 7, 'a+'),
      // The first can end any alternative, the second start any.
      (r'(?:a+|b)c+', 8, 'c+'),
      (r'a+(?:c|b+)', 7, 'b+'),
      // A group that sets flags opens like any other.
      (r'a+(?i:a+)', 6, 'a+'),
      (r'a+(?-i:a+)', 7, 'a+'),
      // A group allowed no times never matches, so it parts nothing; what it
      // holds is still read.
      (r'a+(?:b){0}a+', 10, 'a+'),
      (r'(?:a+a+){0}', 5, 'a+'),
    ]) {
      test('two unbounded repeats in a row in $pattern', () {
        expect(
          regExpRepeatHazards(RegExp(pattern, unicode: pattern.contains('p{'))),
          ['two unbounded repeats in a row at $offset: $pair'],
        );
      });
    }

    test('two repeats of a character above U+FFFF in a Unicode pattern, '
        'written as itself or as escapes', () {
      expect(
        regExpRepeatHazards(RegExp('\u{1F600}+\u{1F600}+', unicode: true)),
        ['two unbounded repeats in a row at 3: \u{1F600}+'],
      );
      expect(
        regExpRepeatHazards(
          RegExp(r'\uD83D\uDE00+\uD83D\uDE00+', unicode: true),
        ),
        [r'two unbounded repeats in a row at 13: \uD83D\uDE00+'],
      );
    });

    test(r'a group that \p{ hides outside a Unicode pattern', () {
      // Without `unicode: true`, `\p` is a plain `p` and the group closes at
      // the `)`.
      expect(regExpRepeatHazards(RegExp(r'(\p{)+x}')), [
        startsWith('a repeated group at 0'),
      ]);
    });

    test('a count too large for an int', () {
      expect(regExpRepeatHazards(RegExp(r'(a){99999999999999999999}')), [
        startsWith('a repeated group at 0'),
      ]);
      expect(regExpRepeatHazards(RegExp(r'(a){0,99999999999999999999}')), [
        startsWith('a repeated group at 0'),
      ]);
    });
  });

  group('regExpRepeatHazards does not report', () {
    for (final pattern in [
      r'\(a\)+',
      r'[(]+x[)]*',
      r'[\]()]+',
      r'[^)]+(x)',
      r'[)+]',
      r'x[a)*]{2}',
      r'(?:st|nd|rd|th)?',
      r'(x){1}(y){0,1}(z){1,1}',
      r'\b(\d{1,2})[-/. ,]+(\d{4})\b',
      r'(a)\{2,}',
      r'(a){x}',
      r'(?<name>a)\s+',
      r'(?<=a)b(?!c)d(?<!e)',
      r'/|&|\+|;|\band\b|\bwith\b',
      r'\d{1,2}\d{1,2}',
      r'a+|b+',
      r'\x41+x\x41+',
      r'[-/. ,]{3,}(\d{1,2})',
      // What has to match a character parts two repeats.
      r'a+(?:b)c+',
      r'a+b{1,2}a+',
      r'(?:a+|b)c',
      r'a+(?:c|b)d+',
      // What a lookaround holds pairs with nothing outside it.
      r'a+(?=b+)',
      r'(?!a+)b+',
      // A group allowed no times matches nothing, so what it holds cannot
      // end a pair.
      r'(?:a+){0}b+',
      r'(?:a+){0,0}b+',
      r'a+(?:a+){0}',
      r'a+(?:b|a+){0,0}',
      // A parenthesis in a class or escaped does not close the group.
      r'(?:[)]a+){0}b+',
      r'(?:\)a+){0}b+',
      // With no letter after it, `\c` is a backslash, which parts the two.
      r'a+\c+',
    ]) {
      test(pattern, () {
        expect(regExpRepeatHazards(RegExp(pattern)), isEmpty);
      });
    }

    test('the two halves of a character above U+FFFF outside a Unicode '
        'pattern', () {
      // There `+` repeats only the second half, and the first half of the
      // next parts the two.
      expect(regExpRepeatHazards(RegExp('\u{1F600}+\u{1F600}+')), isEmpty);
    });

    test(r'the braces of \p{…} as a repeat', () {
      expect(regExpRepeatHazards(RegExp(r'(\p{L}){2}', unicode: true)), [
        startsWith('a repeated group at 0'),
      ]);
      expect(
        regExpRepeatHazards(RegExp(r'(?:x)\p{L}+', unicode: true)),
        isEmpty,
      );
    });
  });
}
