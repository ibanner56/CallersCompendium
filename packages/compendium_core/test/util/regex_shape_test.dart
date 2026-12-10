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
  });

  group('regExpRepeatHazards does not report', () {
    for (final pattern in [
      r'\(a\)+',
      r'[(]+[)]*',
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
