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
    ]) {
      test('two unbounded repeats in a row in $pattern', () {
        expect(
          regExpRepeatHazards(RegExp(pattern, unicode: pattern.contains('p{'))),
          ['two unbounded repeats in a row at $offset: $pair'],
        );
      });
    }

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
      r'\s+(\d+)',
      r'[-/. ,]{3,}(\d{1,2})',
    ]) {
      test(pattern, () {
        expect(regExpRepeatHazards(RegExp(pattern)), isEmpty);
      });
    }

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
