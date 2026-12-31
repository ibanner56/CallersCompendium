import '../dialect/dialect.dart';
import '../model/figure.dart';
import '../taxonomy/dance_vocabulary.dart' show seriesDancerPhrases;
import '../taxonomy/dance_formation_context.dart';
import '../taxonomy/taxonomy.dart';
import '../validation/validation.dart';
import 'contradb_dancer_vocab.dart';
import 'figure_text_scrub.dart';
import 'recognizer_guard.dart';

/// The "typed by a caller" grammar of free-text entry (#1826): what a caller
/// types that the import grammar, which follows how source sites write calls,
/// does not read. Free-text entry only: the dance editor's, and that of the Dance
/// Organiser import, whose lines a caller typed. Other imports and the
/// "Re-parse custom figures" upgrade never consult it, except through the
/// name-only square reader (`readSquareCallName`, ADR-010 §9), which Re-check
/// reads a square call's name with.
///
/// Three parts, all bounded by the free-text line cap and never throwing on a
/// line they cannot read (an `Error` from a bug is rethrown while assertions
/// are on, [rethrowRecognizerError], #2998):
/// - [rewriteTypedSpellings], spoken turn amounts rewritten to the numerals the
///   grammar reads, tried before the line is parsed;
/// - [bracketedAmount], an amount added in brackets, which the grammar keeps as
///   a note;
/// - [figureFromTypedName], a lookup of a move's name, alone or after a
///   dancer, tried only when every parse of the line has failed; the same
///   lookup after a dancer's discouraged term has been read by its meaning is
///   [figureFromTypedDancerName].

/// `once and a half`, `one & a quarter`, `1 and three quarters`.
final RegExp _spokenTurns = RegExp(
  r'\b(?:once|one|1)\s+(?:and|&)\s+(a\s+half|a\s+quarter|(?:a\s+)?three\s+quarters)\b',
  caseSensitive: false,
);

/// [text] with each spoken turn amount written as the mixed number the import
/// grammar reads (`once and a half` → `1 1/2`). The grammar reads `once` and
/// leaves `and a half` as a note, which is the wrong amount, so the rewrite
/// runs before the parse rather than after a miss. Returns [text] itself when
/// nothing is rewritten.
String rewriteTypedSpellings(String text) {
  if (!_spokenTurns.hasMatch(text)) return text;
  return text.replaceAllMapped(_spokenTurns, (m) {
    final part = m.group(1)!.toLowerCase();
    if (part.contains('half')) return '1 1/2';
    if (part.contains('three')) return '1 3/4';
    return '1 1/4';
  });
}

/// An amount alone in brackets, as a caller adds one to a figure: `(1 1/2)`,
/// `(1½)`, `(3/4)`, `(1.5)`, `(1x)`, `(half)`, `(once and a half)`. A whole
/// number alone is a count, and one of 3 or more with a fraction is no amount that
/// callers write: the English grammar reads the 4 of `circle left 4 1/2` as
/// hands. The amount is group 1, without the `x` of `(1 1/2x)`, which the grammar
/// reads only after a whole number.
final RegExp bracketedAmount = RegExp(
  r'[(\[]\s*('
  r'(?:[12](?:\s+(?:and|&)\s+|[\s-]+))?\d/\d|'
  r'(?:[12](?:\s+(?:and|&)\s+|[\s-]*))?[½¼¾]|[0-2]\.\d{1,2}|\d{1,2}x|'
  r'half(?:\s?way)?|full|once|twice|'
  r'(?:once|one|1)\s+(?:and|&)\s+'
  r'(?:a\s+half|a\s+quarter|(?:a\s+)?three\s+quarters)'
  r')x?\s*[)\]]',
  caseSensitive: false,
);

/// A name's target: a move or alias id and the params the name itself states.
typedef _Named = ({String move, Map<String, Object?> params});

/// Caller phrasings that name a move but are not a taxonomy name. Each states
/// only what its words say, except that `hey for four` states a full hey
/// (decision: Isaac, 2026-10-17): a caller who means half a hey says so
/// (`half hey`), so the bare phrasing is a full one. `hey for 3` is the
/// `hey_for_three` move's name with the numeral, as `hey for 4` is `hey for
/// four`'s, and states nothing more.
const Map<String, _Named> _typedPhrasings = {
  'hey for four': (move: 'hey', params: {'length': 'full'}),
  'hey for 4': (move: 'hey', params: {'length': 'full'}),
  'half hey': (move: 'hey', params: {'length': 'half'}),
  'half hey for four': (move: 'hey', params: {'length': 'half'}),
  'half hey for 4': (move: 'hey', params: {'length': 'half'}),
  'full hey': (move: 'hey', params: {'length': 'full'}),
  'full hey for four': (move: 'hey', params: {'length': 'full'}),
  'full hey for 4': (move: 'hey', params: {'length': 'full'}),
  'hey for 3': (move: 'hey_for_three', params: {}),
  'turn as a couple': (move: 'turn_as_couples', params: {}),
};

/// The phrasings whose length is the phrasing's default rather than the
/// caller's words, so a count on the line chooses it instead: `(8) hey for
/// four` is the half hey 8 beats is, not a full hey squeezed into 8. A line
/// that names the length (`full hey for four`) keeps it whatever the count.
/// This exception was the implementer's call, not part of the decision above;
/// the alternative, a full hey whatever the count, was rejected because it
/// stores a full hey with a half hey's beats, which contradicts itself.
const Set<String> _lengthFromCount = {'hey for four', 'hey for 4'};

/// [named] with the length a half hey's count chooses, for a phrasing in
/// [_lengthFromCount] whose line stated [beats]; [named] itself otherwise. The
/// half hey's beats come from the taxonomy's `paramBeats`, so they follow it.
_Named _countedLength(String key, _Named named, int beats, Taxonomy taxonomy) {
  if (beats <= 0 || !_lengthFromCount.contains(key)) return named;
  final halfBeats = taxonomy.resolve(named.move)?.paramBeats?.byValue['half'];
  if (halfBeats != beats) return named;
  return (move: named.move, params: {...named.params, 'length': 'half'});
}

final RegExp _ampersand = RegExp(r'\s*&\s*');
final RegExp _hyphen = RegExp(r'\s*-\s*');
final RegExp _spaces = RegExp(r'\s+');

/// The lookup key of a typed or listed name: scrubbed as the parser scrubs a
/// line, lowercased, `&` read as `and`, a hyphen as a space.
String _nameKey(String text) => scrubFigureText(text)
    .toLowerCase()
    .replaceAll(_ampersand, ' and ')
    .replaceAll(_hyphen, ' ')
    .replaceAll(_spaces, ' ')
    .trim();

/// The name table of each taxonomy, built once.
final Expando<Map<String, _Named>> _tables = Expando();

/// Every move display name, then every alias display name, then
/// [_typedPhrasings]; an earlier entry wins a shared key (`pull by` is the
/// move's name and two aliases' names, and the move states nothing the caller
/// did not type).
Map<String, _Named> _tableFor(Taxonomy taxonomy) =>
    _tables[taxonomy] ??= Map.unmodifiable(() {
      final table = <String, _Named>{};
      for (final move in taxonomy.moves.values) {
        if (move.id == customMoveId) continue;
        table.putIfAbsent(
          _nameKey(move.displayName),
          () => (move: move.id, params: const {}),
        );
      }
      for (final alias in taxonomy.aliases.values) {
        table.putIfAbsent(
          _nameKey(alias.displayName),
          () => (move: alias.id, params: const {}),
        );
      }
      for (final entry in _typedPhrasings.entries) {
        if (taxonomy.resolve(entry.value.move) == null) continue;
        table.putIfAbsent(_nameKey(entry.key), () => entry.value);
      }
      return table;
    }());

/// The move [dialect] displays as [key], when it names one. A dialect's
/// wording with a `%S` side placeholder is a template, not a name.
_Named? _dialectName(String key, Dialect dialect, Taxonomy taxonomy) {
  for (final entry in dialect.moves.entries) {
    if (entry.key == customMoveId || entry.value.contains('%')) continue;
    if (taxonomy.resolve(entry.key) == null) continue;
    if (_nameKey(entry.value) == key) {
      return (move: entry.key, params: const {});
    }
  }
  return null;
}

/// Characters a caller ends a line with that are not part of a name.
final RegExp _trailingPunctuation = RegExp(r'[\s.,;:!]+$');

/// The key of a typed line: [_nameKey] without the punctuation that ends it
/// (`hey.`, `mad robin!`, `hey ...`), and with the length of a hey before it
/// ([_lengthAfterHey]). Only the end of the line is trimmed, so
/// a question mark, a quote or punctuation inside the line is still a miss.
String _typedKey(String text) => _nameKey(text)
    .replaceFirst(_trailingPunctuation, '')
    .replaceFirstMapped(_lengthAfterHey, (hey) {
      final length = hey[2] ?? hey[3]!;
      return '${length == 'full' ? 'full' : 'half'} ${hey[1]}';
    });

/// A hey with its length after it, in brackets or not (`hey for four (half)`),
/// which is the phrasing that has it first (`half hey for four`).
final RegExp _lengthAfterHey = RegExp(
  r'\b(?<!half |full )(hey(?: for (?:four|4))?)'
  r' (?:\(\s*(half(?:\s?way)?|1/2|½|full)\s*\)|(half(?:\s?way)?|1/2|½|full))$',
);

/// The dancers a line may start with, each mapped to the canonical set it
/// names, longest phrase first. The single words are a subset of
/// [contradbDancerVocab], whose tokens they reuse, plus `threes` and `fours`
/// (taxonomy v40), which ContraDB does not name: the role words (`gents`,
/// `ravens`, …) are left out because they are discouraged terms whose meaning
/// the active dialect may claim, which free text resolves by
/// [canonicalizeGlossaryText] (see [figureFromTypedDancerName]). The rest are
/// the subjects the figure display writes before a move's name (`same roles
/// gate`, `third corners gate`, `prev neighbor gate`, `first role1 gate` once
/// a role word is canonical), so a figure read by name reads back (#2121).
final List<MapEntry<String, String>> _dancerPhrases = [
  ...{
    for (final word in const [
      'everyone',
      'ones',
      'twos',
      'partners',
      'partner',
      'neighbors',
      'neighbor',
      'role1s',
      'role2s',
    ])
      word: contradbDancerVocab[word]!,
    'shadow': 'shadows',
    'shadows': 'shadows',
    // v40: the third and fourth couples, which ContraDB does not name.
    'threes': 'threes',
    'fours': 'fours',
    // v41 (#2907): the fifth couple.
    'fives': 'fives',
    'centers': 'centers',
    'opposites': 'opposites',
    'same roles': 'sameRoles',
    'first corners': 'firstCorners',
    'second corners': 'secondCorners',
    'third corners': 'thirdCorners',
    'first role1': 'onesRole1',
    'first role2': 'onesRole2',
    'second role1': 'twosRole1',
    'second role2': 'twosRole2',
    'third role1': 'threesRole1',
    'third role2': 'threesRole2',
    'fourth role1': 'foursRole1',
    'fourth role2': 'foursRole2',
    for (final MapEntry(key: phrase, value: token) in seriesDancerPhrases())
      phrase: token,
  }.entries,
]..sort((a, b) => b.key.length.compareTo(a.key.length));

/// The figure [text] names when the whole line is a move's name, or a dancer
/// and a move's name, else `null`.
///
/// Names are, in order: a taxonomy display name, an alias display name, a
/// caller phrasing ([_typedPhrasings]), and the active [dialect]'s own name
/// for a move. A name shared by two of these reads as the first, so a dialect
/// that renames a move to another move's taxonomy name does not shadow that
/// move. Matching is whole-line, case-insensitive, with `&` for `and` and a
/// hyphen for a space, and punctuation at the end of the line ignored (`hey.`);
/// anything else on the line is a miss. A name read whole wins over the same
/// words read as a dancer and a name.
///
/// The dancer form is one of [_dancerPhrases] then a name
/// (`ones arch and dive`): the figure's `who` is that dancer set. A move with no
/// `who` (`neighbor slice`), or a set the taxonomy rejects for the move, is a
/// miss (validation rejects the unknown param), and so is an unknown word in
/// the dancer's place; nothing is guessed.
///
/// The figure states only what the name and the dancer state plus [beats],
/// and for a phrasing in [_lengthFromCount] the length [beats] chooses:
/// every other param reads as the taxonomy default, as for any bare name the
/// import grammar reads (`chain`, `circle`). A move with a subject is marked
/// [Figure.assumedSubject] (#460) unless the line stated a dancer, since the
/// caller did not state one otherwise.
///
/// A candidate the taxonomy rejects is a miss, as in `parseFigureLine`; any
/// `Exception` is a miss, never a throw; an `Error` (a bug) is rethrown while
/// assertions are on ([rethrowRecognizerError], #2998).
Figure? figureFromTypedName(
  String text, {
  int beats = 0,
  required Taxonomy taxonomy,
  Dialect? dialect,
}) => _fromTypedName(text, beats, taxonomy, dialect, dancer: true);

/// [figureFromTypedName] without the dancer form: the figure [text] names
/// when the whole line is a move's name, else `null`. `ones arch and dive`
/// is a miss here. The square name reader reads a line with it
/// (`readSquareCallName`, ADR-010 §9).
Figure? figureFromWholeTypedName(
  String text, {
  int beats = 0,
  required Taxonomy taxonomy,
  Dialect? dialect,
}) => _fromTypedName(text, beats, taxonomy, dialect, dancer: false);

Figure? _fromTypedName(
  String text,
  int beats,
  Taxonomy taxonomy,
  Dialect? dialect, {
  required bool dancer,
}) {
  try {
    final key = _typedKey(text);
    if (key.isEmpty) return null;
    final whole = _lookup(key, taxonomy, dialect);
    if (whole != null) {
      return _figureFor(
        _countedLength(key, whole, beats, taxonomy),
        beats,
        taxonomy,
      );
    }
    return dancer ? _dancerFigure(key, beats, taxonomy, dialect) : null;
  } catch (e, st) {
    rethrowRecognizerError(e, st);
    return null;
  }
}

/// The figure [text] names as a dancer and a move's name (`ravens mad robin`), else
/// `null`; [text] is a line that a dialect or the built-in role terms have
/// already been read out of, such as the result of `canonicalizeGlossaryText`
/// (`ravens mad robin` → `role2s mad robin`). Unlike [figureFromTypedName] it never reads
/// the whole line as a name, so it cannot change a name that line reads.
Figure? figureFromTypedDancerName(
  String text, {
  int beats = 0,
  required Taxonomy taxonomy,
  Dialect? dialect,
}) {
  try {
    final key = _typedKey(text);
    return key.isEmpty ? null : _dancerFigure(key, beats, taxonomy, dialect);
  } catch (e, st) {
    rethrowRecognizerError(e, st);
    return null;
  }
}

_Named? _lookup(String key, Taxonomy taxonomy, Dialect? dialect) =>
    _tableFor(taxonomy)[key] ??
    (dialect == null ? null : _dialectName(key, dialect, taxonomy));

Figure? _dancerFigure(
  String key,
  int beats,
  Taxonomy taxonomy,
  Dialect? dialect,
) {
  // A trail buddy (v41, #2907) names a set only where the line's formation,
  // or the app's own wording, says which ([trailBuddyDancerSet]).
  final trailBuddy = trailBuddyDancerSet();
  final dancer =
      _dancerPhrases.where((e) => key.startsWith('${e.key} ')).firstOrNull ??
      (trailBuddy == null
          ? null
          : [
              for (final phrase in trailBuddyPhrases)
                MapEntry(phrase, trailBuddy),
            ].where((e) => key.startsWith('${e.key} ')).firstOrNull);
  if (dancer == null) return null;
  final who = dancer.value;
  final named = _lookup(
    key.substring(dancer.key.length + 1),
    taxonomy,
    dialect,
  );
  if (named == null || named.params.containsKey('who')) return null;
  return _figureFor(
    (move: named.move, params: {...named.params, 'who': who}),
    beats,
    taxonomy,
  );
}

Figure? _figureFor(_Named named, int beats, Taxonomy taxonomy) {
  final def = taxonomy.resolve(named.move);
  if (def == null) return null;
  final figure = Figure(
    move: named.move,
    params: {...named.params, if (beats > 0) 'beats': beats},
    assumedSubject:
        def.params.containsKey('who') && !named.params.containsKey('who'),
  );
  final rejected = taxonomy
      .validateFigure(figure)
      .any((i) => i.severity == ValidationSeverity.error);
  if (rejected) return null;
  // Under the id it is stored with: a bare `forward and back` is in long
  // lines, its default formation, so it reads as `long_lines` (taxonomy v39).
  final stored = taxonomy.resolvedMoveId(figure);
  return stored == figure.move ? figure : figure.copyWith(move: stored);
}
