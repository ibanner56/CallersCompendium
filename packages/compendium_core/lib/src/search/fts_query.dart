/// Turns arbitrary user-typed search text into a safe FTS5 `MATCH` expression.
///
/// FTS5's query grammar treats `- " : * ^ ( )` and the bare keywords
/// `AND` / `OR` / `NOT` / `NEAR` as syntax, so binding raw user text straight
/// into `… MATCH ?` throws `fts5: syntax error` on perfectly ordinary contra
/// terms — `do-si-do`, `right-and-left`, `O'Neill`, or an unbalanced `"`.
///
/// The fix is to hand FTS5 a query it can never misparse: split the input on
/// whitespace and wrap each token in a double-quoted phrase (escaping any
/// embedded `"` by doubling it, per the FTS5 spec). Quoting neutralises every
/// special character and operator keyword — each token becomes a literal phrase
/// — while the tokenizer still splits `"do-si-do"` into the `do si do` phrase
/// at match time, so results are unchanged for ordinary queries. Tokens are
/// joined with a space, preserving FTS5's implicit-AND-between-terms semantics.
///
/// An input with no usable tokens (empty or whitespace-only) yields the empty
/// phrase `""`, which FTS5 accepts and matches nothing — as opposed to the
/// empty string `''`, which is itself a syntax error.
String toFtsMatchQuery(String raw) {
  final tokens = raw.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
  if (tokens.isEmpty) return '""';
  return tokens.map((t) => '"${t.replaceAll('"', '""')}"').join(' ');
}

/// Builds a literal FTS5 token-prefix query. Prefix syntax is appended outside
/// the quoted phrase so punctuation in the user input remains literal.
String toFtsPrefixMatchQuery(String raw) {
  final tokens = raw.trim().split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
  if (tokens.isEmpty) return '""';
  return tokens.map((t) => '"${t.replaceAll('"', '""')}"*').join(' ');
}

/// Builds a literal substring query for the FTS5 trigram tokenizer. The input
/// stays one phrase, punctuation and all, so a mid-token search such as `ronel`
/// or `(swing` matches literally (one phrase per spelling, for a word with a
/// quote or dash; see below). The search bar hands it one word at a
/// time (or one term of several words, such as "do si do"): the compiler has
/// already split the query and ANDs the words (`FilterCompiler`, FIND-5).
///
/// The trigram index holds text as it was written, so an apostrophe, double
/// quote or dash must be spelled as the stored text spells it. A query that
/// contains one is therefore the phrases of its [ftsPunctuationVariants] ORed
/// together, so "Gene’s", as iOS Smart Punctuation types it, finds "Gene's",
/// "Elsa's" finds "Elsa’s" (#3069), and "Quarter-Life" finds "Quarter–Life".
String toFtsSubstringMatchQuery(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return '""';
  final phrases = [
    for (final v in ftsPunctuationVariants(text))
      '"${v.replaceAll('"', '""')}"',
  ];
  return phrases.length == 1 ? phrases.single : '(${phrases.join(' OR ')})';
}

/// Typographic single quotes and apostrophes that [ftsPunctuationVariants]
/// reads as an apostrophe: right/left single quotation marks, single
/// high-reversed-9, modifier-letter apostrophe and turned comma, prime and
/// acute accent (the non-ASCII set `foldTitlePunctuation` folds).
final RegExp _typographicApostrophes = RegExp(
  '[\u2019\u2018\u201B\u02BC\u02BB\u2032\u00B4]',
);

/// Typographic double quotes that [ftsPunctuationVariants] reads as `"`.
final RegExp _typographicDoubleQuotes = RegExp(
  '[\u201C\u201D\u201E\u201F\u2033]',
);

/// Dashes that [ftsPunctuationVariants] reads as `-`: Unicode hyphen (U+2010),
/// non-breaking hyphen, figure dash, en dash, em dash, horizontal bar and minus sign (the
/// set `foldTitlePunctuation` folds).
final RegExp _typographicDashes = RegExp(
  '[\u2010\u2011\u2012\u2013\u2014\u2015\u2212]',
);

/// The dashes a dash in a query is tried as: hyphen-minus, en dash and em
/// dash, the three that keyboards and smart punctuation produce.
const _dashSpellings = ['-', '\u2013', '\u2014'];

/// The spellings of [text] that a substring search tries, so that a query
/// matches stored text whichever apostrophe, double-quote and dash style each
/// side uses. The first is always [text] itself. When it contains an
/// apostrophe, double quote or dash of any style, the others spell **every**
/// one of them alike.
///
/// Apostrophes and double quotes (#3069) are spelled
///
/// - in ASCII (`'` and `"`), as typed on most keyboards and stored by The
///   Caller's Box;
/// - typographically, as smart punctuation usually writes it: `‘` and `“`
///   opening (at the start, or after a space, opening bracket, `"`, a dash or
///   `/`), `’` and `”` elsewhere;
/// - with every apostrophe `’`, as typography writes an elision such as `’Tis`.
///
/// Dashes are spelled as a hyphen-minus (`-`), an en dash (`–`) and an em dash
/// (`—`), with each quote spelling. The rarer dashes (Unicode hyphen U+2010,
/// non-breaking hyphen, figure dash, horizontal bar, minus sign) are read as a dash in a
/// query but not tried, so stored text that uses one is found only by a query
/// that uses it too.
///
/// Duplicates are dropped, so there are at most ten. A query that mixes
/// styles is spelled in each style throughout, but stored text that mixes
/// styles within one word is found only by a query spelled the same way.
List<String> ftsPunctuationVariants(String text) {
  final ascii = text
      .replaceAll(_typographicApostrophes, "'")
      .replaceAll(_typographicDoubleQuotes, '"')
      .replaceAll(_typographicDashes, '-');
  final hasQuote = ascii.contains("'") || ascii.contains('"');
  final hasDash = ascii.contains('-');
  if (!hasQuote && !hasDash) return [text];
  String spell({required bool openingApostrophe}) {
    final out = StringBuffer();
    for (var i = 0; i < ascii.length; i++) {
      final c = ascii[i];
      final opens = i == 0 || ' ([{"-/'.contains(ascii[i - 1]);
      if (c == "'") {
        out.write(openingApostrophe && opens ? '\u2018' : '\u2019');
      } else if (c == '"') {
        out.write(opens ? '\u201C' : '\u201D');
      } else {
        out.write(c);
      }
    }
    return out.toString();
  }

  final quoteSpellings = [
    ascii,
    if (hasQuote) ...[
      spell(openingApostrophe: true),
      spell(openingApostrophe: false),
    ],
  ];
  return {
    text,
    for (final dash in hasDash ? _dashSpellings : const ['-'])
      for (final spelling in quoteSpellings) spelling.replaceAll('-', dash),
  }.toList();
}

/// Counts Unicode scalar values after the same trimming used by the query
/// builders. FTS5's short-query boundary is character-based, not byte-based.
int ftsQueryScalarLength(String raw) => raw.trim().runes.length;
