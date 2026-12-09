import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

void main() {
  group('rtfToPlainText', () {
    test('reads phrase-labelled lines and a \\\'be escape as \u00BE', () {
      const rtf =
          r'{\rtf1\ansi\ansicpg1252\deff0{\fonttbl{\f0\fnil\fcharset0 Arial;}}'
          r'\viewkind4\uc1\pard\b\fs24 Becket\b0\par '
          r"\b A1\b0 :\tab Circle left \'be. Neighbour swing.\par "
          r'\b A2\b0 :\tab Long lines forward and back.\par }';
      final result = rtfToPlainText(rtf);
      expect(result.complete, isTrue);
      expect(
        result.text,
        'Becket\n'
        'A1:\tCircle left \u00BE. Neighbour swing.\n'
        'A2:\tLong lines forward and back.\n',
      );
    });

    test('maps code page 1252 bytes in 0x80-0x9F', () {
      final result = rtfToPlainText(r"{\rtf1 \'93Hey\'94 \'96 \'80}");
      expect(result.text, '\u201CHey\u201D \u2013 \u20AC');
    });

    test('skips fonttbl, colortbl, stylesheet and \\* destinations', () {
      const rtf =
          r'{\rtf1{\fonttbl{\f0 Arial;}{\f1 Times;}}'
          r'{\colortbl;\red255\green0\blue0;}'
          r'{\stylesheet{\s0 Normal;}}'
          r'{\*\generator Riched20 10.0;}'
          r'{\*\unknowndest {nested {deeper} text} more}'
          r'Body {\b bold {\i nested}} end}';
      final result = rtfToPlainText(rtf);
      expect(result.text, 'Body bold nested end');
      expect(result.complete, isTrue);
    });

    test('reads \\uN and drops its fallback character', () {
      expect(rtfToPlainText(r'{\rtf1 a\u190?b}').text, 'a\u00BEb');
      // A negative N is the 16-bit value read as signed.
      expect(rtfToPlainText(r'{\rtf1 \u-3913?}').text, '\uF0B7');
      // \uc2 drops two fallback characters, an escape counting as one.
      expect(rtfToPlainText('{\\rtf1\\uc2 \\u8212\\\'97-x}').text, '\u2014x');
      // \uc0: no fallback, so what follows is text.
      expect(rtfToPlainText('{\\rtf1\\uc0 \\u8212-}').text, '\u2014-');
    });

    test('reads \\~ as a non-breaking space, and escaped braces', () {
      expect(rtfToPlainText(r'{\rtf1 A\~B \{x\} \\}').text, 'A\u00A0B {x} \\');
    });

    test('\\line is a line break and \\tab a tab; source line breaks are not '
        'text', () {
      expect(
        rtfToPlainText('{\\rtf1 one\\line two\r\n\\tab three}').text,
        'one\ntwo\tthree',
      );
    });

    test('skips \\binN bytes, braces included', () {
      expect(rtfToPlainText(r'{\rtf1 a\bin4 }{}}b}').text, 'ab');
    });

    test('an unterminated group returns what was read, marked incomplete', () {
      final result = rtfToPlainText(r'{\rtf1 Circle left{\b A1');
      expect(result.text, 'Circle leftA1');
      expect(result.complete, isFalse);
    });

    test('nesting past maxDepth stops the read', () {
      final rtf = '{\\rtf1 ok${'{' * 50}deep${'}' * 50}}';
      final bounded = rtfToPlainText(
        rtf,
        limits: const RtfTextLimits(maxDepth: 10),
      );
      expect(bounded.complete, isFalse);
      expect(bounded.text, 'ok');
      // Within the bound the same text reads in full.
      final within = rtfToPlainText(rtf);
      expect(within.complete, isTrue);
      expect(within.text, 'okdeep');
    });

    test('a hostile depth is bounded by the default limit', () {
      final rtf = '{\\rtf1 ${'{' * 100000}x${'}' * 100000}}';
      final result = rtfToPlainText(rtf);
      expect(result.complete, isFalse);
      expect(result.text, isEmpty);
    });

    test('output past maxOutputLength is cut and marked incomplete', () {
      final rtf = '{\\rtf1 ${'x' * 500}}';
      final result = rtfToPlainText(
        rtf,
        limits: const RtfTextLimits(maxOutputLength: 100),
      );
      expect(result.text.length, 100);
      expect(result.complete, isFalse);
    });

    test('a huge \\binN stops the read without reading past the end', () {
      final result = rtfToPlainText(r'{\rtf1 before\bin99999999999 after}');
      expect(result.text, 'before');
      expect(result.complete, isFalse);
    });

    test('a negative \\binN stops the read rather than stepping back', () {
      final result = rtfToPlainText(r'{\rtf1 a\bin-6 b}');
      expect(result.text, 'a');
      expect(result.complete, isFalse);
    }, timeout: const Timeout(Duration(seconds: 10)));

    test('a parameter longer than ten digits does not overflow', () {
      final result = rtfToPlainText(
        '{\\rtf1 a\\u${'9' * 40}?b\\fs${'1' * 40} c}',
      );
      expect(result.text, 'a\uFFFDbc');
    });

    test('a hex escape with a sign or a non-hex digit is not a byte', () {
      for (final bad in [r"\'-1", r"\'+f", r"\'1g", r"\' f"]) {
        final result = rtfToPlainText('{\\rtf1 a$bad b}');
        expect(result.text, startsWith('a'), reason: bad);
        expect(result.text, endsWith(' b'), reason: bad);
        expect(result.text.runes.every((r) => r >= 0x20), isTrue, reason: bad);
      }
    });

    test('looksLikeRtf', () {
      expect(looksLikeRtf('  {\\rtf1 x}'), isTrue);
      expect(looksLikeRtf('A1: circle left'), isFalse);
    });
  });
}
