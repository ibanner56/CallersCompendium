import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

void main() {
  group('toFtsMatchQuery', () {
    test('wraps a single term in a phrase', () {
      expect(toFtsMatchQuery('swing'), '"swing"');
    });

    test('quotes each whitespace token, preserving implicit AND', () {
      expect(toFtsMatchQuery('right left'), '"right" "left"');
    });

    test(
      'neutralizes hyphens so contra terms never reach FTS as operators',
      () {
        expect(toFtsMatchQuery('do-si-do'), '"do-si-do"');
        expect(toFtsMatchQuery('right-and-left'), '"right-and-left"');
      },
    );

    test('neutralizes apostrophes', () {
      expect(toFtsMatchQuery("O'Neill"), '"O\'Neill"');
    });

    test('escapes embedded double quotes by doubling', () {
      expect(toFtsMatchQuery('foo"'), '"foo"""');
      expect(toFtsMatchQuery('a"b'), '"a""b"');
    });

    test('treats operator keywords as literal phrases', () {
      expect(toFtsMatchQuery('AND'), '"AND"');
      expect(toFtsMatchQuery('NEAR OR NOT'), '"NEAR" "OR" "NOT"');
    });

    test('neutralizes grouping, prefix, column, and caret syntax', () {
      // The doc comment promises `( ) : * ^` are all defused; each stays inside
      // its quoted phrase so FTS5 can never read it as grouping, a prefix query,
      // a column filter, or an initial-token match.
      expect(toFtsMatchQuery('(swing)'), '"(swing)"');
      expect(toFtsMatchQuery('swing*'), '"swing*"');
      expect(toFtsMatchQuery('title:swing'), '"title:swing"');
      expect(toFtsMatchQuery('^swing'), '"^swing"');
    });

    test('quotes an unbalanced parenthesis token rather than grouping', () {
      // A lone `(` or `)` is FTS5 grouping syntax that would otherwise be an
      // unbalanced-parens syntax error.
      expect(toFtsMatchQuery('(swing'), '"(swing"');
      expect(toFtsMatchQuery('swing)'), '"swing)"');
    });

    test('collapses runs of whitespace and trims', () {
      expect(toFtsMatchQuery('  swing   partners  '), '"swing" "partners"');
    });

    test('empty or whitespace-only yields the safe empty phrase', () {
      expect(toFtsMatchQuery(''), '""');
      expect(toFtsMatchQuery('   '), '""');
    });
  });

  group('scoped query builders', () {
    test('builds safe token prefixes', () {
      expect(toFtsPrefixMatchQuery('Al'), '"Al"*');
      expect(toFtsPrefixMatchQuery('right left'), '"right"* "left"*');
      expect(toFtsPrefixMatchQuery('foo"'), '"foo"""*');
    });

    test('keeps a long substring query as one literal phrase', () {
      expect(toFtsSubstringMatchQuery('man {alter'), '"man {alter"');
      expect(toFtsSubstringMatchQuery('swing'), '"swing"');
    });

    test('ORs the quote spellings of a word with a quote in it (#3069)', () {
      expect(
        toFtsSubstringMatchQuery('Gene\u2019s'),
        '("Gene\u2019s" OR "Gene\'s")',
      );
      expect(
        toFtsSubstringMatchQuery('foo"bar'),
        '("foo""bar" OR "foo\u201Dbar")',
      );
    });
  });

  group('ftsQuoteVariants (#3069)', () {
    test('text without a quote is tried once, as typed', () {
      expect(ftsQuoteVariants('do-si-do'), ['do-si-do']);
      expect(ftsQuoteVariants('a\u2013b'), ['a\u2013b']);
    });

    test('a straight apostrophe is also tried curly', () {
      expect(ftsQuoteVariants("Elsa's"), ["Elsa's", 'Elsa\u2019s']);
    });

    test('a curly apostrophe of any kind is also tried straight', () {
      for (final mark in ['\u2019', '\u2018', '\u02BC', '\u00B4']) {
        expect(
          ftsQuoteVariants('Gene${mark}s'),
          containsAll(["Gene's", 'Gene\u2019s']),
          reason: mark,
        );
      }
    });

    test('an opening apostrophe is tried as \u2018 and as \u2019', () {
      expect(ftsQuoteVariants("'Tis"), ["'Tis", '\u2018Tis', '\u2019Tis']);
    });

    test('an apostrophe after a quote, dash or slash also opens', () {
      expect(ftsQuoteVariants('"\'Tis"'), contains('\u201C\u2018Tis\u201D'));
      expect(ftsQuoteVariants("rock-'n'"), contains('rock-\u2018n\u2019'));
    });

    test('double quotes are tried straight and smart', () {
      expect(ftsQuoteVariants('"Hey"'), ['"Hey"', '\u201CHey\u201D']);
      expect(ftsQuoteVariants('\u201CHey\u201D'), ['\u201CHey\u201D', '"Hey"']);
    });

    test('counts trimmed Unicode scalar values', () {
      expect(ftsQueryScalarLength('  Al  '), 2);
      expect(ftsQueryScalarLength('é'), 1);
      expect(ftsQueryScalarLength(''), 0);
    });
  });
}
