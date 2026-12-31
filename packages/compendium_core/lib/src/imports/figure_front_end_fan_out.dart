import 'package:collection/collection.dart';

import '../model/figure.dart';
import '../taxonomy/contra_taxonomy.dart';
import '../taxonomy/dance_formation_context.dart' show trailBuddyPhrases;
import '../taxonomy/param_types.dart';
import '../taxonomy/taxonomy.dart';
import 'callers_companion_mapping.dart';
import 'callersbox_figure_dialect.dart';
import 'callersbox_wave_balance.dart';
import 'contradb_figure_dialect.dart';
import 'figure_parser.dart';
import 'figure_text_scrub.dart';
import 'hey_ricochets.dart';
import 'structured_draft.dart';

/// The source front-ends the local free-text consumers fan OUT across, in
/// descending PRECEDENCE order (issue: free-text fan-out). On a shorthand miss,
/// [parseFigureLineFanOut]/[parseFigureLinesFanOut] try each front-end in this
/// order and take the HIGHEST-PRECEDENCE result that yields a non-custom parse
/// (among note-bearing results, the one leaving fewer letters and digits in its
/// notes comes first; see [_AttemptTier]):
///
///   [contraDbHtmlFigureFrontEnd] > [tcbFigureFrontEnd] > [callersCompanionFigureFrontEnd]
///
/// Rationale (maintainer, 2026-07-28): ContraDB has the most defined/rigid
/// input→output rules (the shared recognizer's canonical dialect is
/// ContraDB-aligned), CallersBox/TCB is next, and CallersCompanion is the least
/// understood/supported. The three constants are referenced BY NAME so what
/// each one learns to read (ContraDB's own reverse-parsers, say) reaches this
/// orchestration with no change here.
///
/// This list is `final` (not `const`) because [tcbFigureFrontEnd] is itself a
/// runtime `final` (it closes over pre-recognizer functions).
final List<FigureFrontEnd> figureFanOutFrontEnds = List.unmodifiable([
  contraDbHtmlFigureFrontEnd,
  tcbFigureFrontEnd,
  callersCompanionFigureFrontEnd,
]);

/// The front-ends typed entry and Re-check fan out across: [figureFanOutFrontEnds]
/// with [tcbWaveBalanceFrontEnd] ahead of them, so a `Balance wave of four
/// (SRNL,1R)` line reads as the Caller's Box import reads it (#3023) instead
/// of as a balance of everyone with the line's words as the note. The other
/// consumers of [figureFanOutFrontEnds] (CSV, Caller's Companion, export) keep
/// the shorter list.
final List<FigureFrontEnd> typedFigureFrontEnds = List.unmodifiable([
  tcbWaveBalanceFrontEnd,
  ...figureFanOutFrontEnds,
]);

/// How a fan-out attempt ranks. The fan-out prefers a [clean] structured parse
/// over a [noteBearing] one REGARDLESS of front-end precedence, because the
/// enriched source front-ends (notably ContraDB) match a move as an anchored
/// PREFIX and capture whatever trails as a verbatim note. That note-tail is the
/// right structuring for genuine source-rendered input, but when a
/// TCB-dialect free-text line is fed through the fan-out it lets a front-end
/// greedily "structure" a line by swallowing the semantically-important
/// remainder into a note (e.g. `balance and swing (NR)` → a bare `balance` with
/// `and swing (NR)` dropped into a note, or `circle left 3/4` → `circle` with
/// `3/4` as a note instead of `places: 3`). Preferring a CLEAN (noteless) parse
/// from ANY front-end over a note-bearing one keeps the highest-fidelity reading
/// while still honouring precedence among clean parses. Among note-bearing ones
/// the reading that leaves fewer letters and digits in its notes wins
/// ([_unexplainedChars]), and precedence breaks a tie (#1971): ContraDB's
/// `allemande left {1.5 (face P)}` defaulted the amount the TCB reading,
/// `allemande left 1½ {face P}`, takes.
enum _AttemptTier {
  /// Non-empty, every figure structured (non-custom), and none carries a note.
  /// A container with a custom child is NOT clean (see [_hasCustomDescendant]):
  /// it is a partial parse, accepted only when no front-end reads the line whole.
  clean,

  /// Structured, but at least one figure carries a note — an acceptable
  /// last-resort structuring. Notes built by [combineFigureNotes] /
  /// `_joinAnnotations` (e.g. a `chain`'s recognizer note joined to a
  /// qualifier annotation) legitimately contain `'; '` as a combiner; the
  /// [none] demotion for a `;`/`||`-containing note only fires for
  /// **all non-TCB** front-ends — for those, a `;`/`||` in a produced note
  /// may indicate absorbed `;`-compound or simultaneity source syntax.
  noteBearing,

  /// Not a usable structured win: either custom/empty, OR (only when the caller
  /// opts in with `demoteNoteTails`: free-text entry and the re-parse upgrade)
  /// a note-bearing parse with a note that holds a leftover (another move's
  /// name, a turn amount, `and back` or a bare number) — see
  /// [_noteIsLeftover];
  /// such a note would otherwise structure the line with the wrong beats and
  /// hide the rest of it, so the line stays custom instead — OR a structured
  /// parse from a **non-TCB** front-end (ContraDB, CallersCompanion) whose
  /// captured note swallowed a top-level `;`/`||`. The latter means the
  /// front-end absorbed compound (`;`) or simultaneity (`||`) syntax it must
  /// not represent as one figure, so it is rejected here and the line is left
  /// to the TCB splitter / custom fallback. OR, for every caller, a figure whose
  /// note opens with an amount while it took none ([_leavesAmountUnread]): the
  /// line stated an amount and the figure would carry its default (#1971).
  /// OR, for every caller, a box circulate noting a balance written after it
  /// ([_balanceAfterCirculate], #2089).
  ///
  /// [tcbFigureFrontEnd] is exempt from the swallow check because it already
  /// handles top-level `;`/`||` splitting before producing any note. A `||`
  /// inside brackets can still appear in a TCB note as literal annotation text
  /// (it is caller text, not simultaneity syntax) — see [_classify] for the
  /// full account.
  none,
}

/// Whether [note] carries a top-level (bracket-depth-0) `;` or `||` — the
/// TCB-dialect compound/simultaneity separators. Applied to results from
/// **all non-TCB** front-ends (ContraDB, CallersCompanion): a captured note
/// from those containing one may indicate the front-end absorbed `;`-compound
/// or simultaneity source syntax that must not appear in a single figure's note.
///
/// [tcbFigureFrontEnd] results are exempt — see [_classify].
bool _noteSwallowedCompound(String? note) =>
    note != null &&
    (hasTopLevelSeparator(note, '||') || hasTopLevelSeparator(note, ';'));

/// Classifies a fan-out attempt [result] into an [_AttemptTier].
///
/// [frontEnd] identifies which front-end produced [result]. When it is
/// [tcbFigureFrontEnd], the [_noteSwallowedCompound] check is skipped: the TCB
/// front-end already splits on `;` (via `parseFigureLines`) and on `||` (via
/// `meanwhileFromDoublePipe`) before producing any figure, so a `'; '` in its
/// output is a deliberately-constructed joiner from `combineFigureNotes` /
/// `_joinAnnotations` — not a sign that compound source syntax was absorbed.
/// A top-level `||` from the raw line never demotes a structured TCB result:
/// when [meanwhileFromDoublePipe] accepts (≤ `kMaxMeanwhileSides` well-formed
/// sides), every top-level `||` becomes a [Figure.meanwhile] container. When
/// it declines, [_attemptLine] falls back to [parseFigureLine] on the raw
/// text; the `||`-bearing line is unrecognised, the result is a custom figure,
/// and `_classify`'s `result.any((f) => f.isCustom)` check fires before the
/// note check applies. A `||` inside `(...)`/`[...]` is different: it is
/// invisible to `_splitTopLevel` and CAN appear in a TCB note as literal
/// annotation text — deliberately exempted here, since a `||` inside brackets
/// is caller text, not simultaneity syntax. For all other front-ends the
/// check is applied as before — ContraDB and CallersCompanion do not split on
/// `;`, so a top-level `;`/`||` in their note still means the front-end absorbed
/// compound/simultaneity source syntax it must not represent as one figure.
///
/// With [demoteNoteTails] (free-text entry and [parseTypedFigureLine]), a
/// note-bearing result with any note that passes [_noteIsLeftover] is also
/// [_AttemptTier.none].
_AttemptTier _classify(
  List<Figure> result, {
  required FigureFrontEnd frontEnd,
  bool demoteNoteTails = false,
  _LeftoverVocabulary? vocabulary,
  Taxonomy? taxonomy,
}) {
  if (result.isEmpty || result.any((f) => f.isCustom)) return _AttemptTier.none;
  // [tcbWaveBalanceFrontEnd] is exempt too: it reads only a whole line that is
  // one balance wave (an anchored match, so a `;`-compound or `||` line never
  // reaches it), and builds its note with `combineFigureNotes` (`wave of two;
  // (L;R)`), a joiner, not absorbed source syntax.
  if (!identical(frontEnd, tcbFigureFrontEnd) &&
      !identical(frontEnd, tcbWaveBalanceFrontEnd) &&
      result.any((f) => _noteSwallowedCompound(f.note))) {
    return _AttemptTier.none;
  }
  // A note that opens with an amount, on a figure that took none, is an amount
  // the reader did not read: the figure would carry its default instead of
  // what the line said (#1971).
  if (_leavesAmountUnread(result, taxonomy ?? contraTaxonomy)) {
    return _AttemptTier.none;
  }
  if (_balanceAfterCirculate(result)) return _AttemptTier.none;
  if (demoteNoteTails) {
    // Descendants count too: a ContraDB `while` builds a noteless container
    // whose first child carries the tail (`neighbors swing 16 while partners
    // swing`), which would otherwise rank clean.
    // A note that only names the figure's own move (`(petronella)` on a
    // petronella) repeats it rather than leaving text unread (#1975).
    final notes = _allNotes(
      result,
      exceptOwnName: taxonomy ?? contraTaxonomy,
    ).toList();
    if (notes.isNotEmpty &&
        notes.any(
          (n) => _noteIsLeftover(n, vocabulary ?? _LeftoverVocabulary.none),
        )) {
      return _AttemptTier.none;
    }
  }
  return result.any((f) => f.note != null || _hasCustomDescendant(f))
      ? _AttemptTier.noteBearing
      : _AttemptTier.clean;
}

/// A note opening with an amount: a whole number, a fraction, a decimal
/// (`.5` too), a hyphenated mixed number (`1-1/2`) or a fraction glyph, with an
/// optional `th(s)` (`3/4ths`), standing alone (so `1s arch` and `2nd time` are
/// not amounts, and `(8 beats)` opens with a bracket). A count with `x` (`1x`)
/// is not one of decision 7's forms (#1971), so ContraDB's `1x - don't let go`
/// tail stays a note. A number with a unit (`8 beats`, `4 bars`) is a count, which
/// keeps the note it always had (#1863).
final RegExp _amountLed = RegExp(
  r'^\s*(?:(?:\d+(?:[./]\d+)?|\.\d+)(?:-\d+/\d+)?(?:ths?)?'
  r'|[\u00BC-\u00BE\u2150-\u215E])'
  r'(?=$|[\s,;:.()\[\]])(?!\s+(?:beats?|bars?|counts?)\b)',
  caseSensitive: false,
);

/// A note opening with a bracketed choice of amounts, `(1 or 2)`: the reading
/// kept the choice as text and took no amount, so the figure would carry its
/// default, which is neither (#2331 follow-up). The TCB reading takes the
/// first amount and notes the choice.
final RegExp _amountChoiceLed = RegExp(
  r'^\s*\(\s*(?:\d+\s*&\s*)?\d+(?:/\d+)?\s+or\s+(?:\d+\s*&\s*)?\d+(?:/\d+)?\s*[),;]',
);

/// Whether a figure in [figures] (sub-figures included) has a note opening
/// with an amount while carrying no amount param of its own. A figure that
/// did take an amount may legitimately open its note with one: a rounded
/// fraction's source spelling (`Star left 1 & 1/8` → 5 places, note
/// `1 & 1/8`).
bool _leavesAmountUnread(Iterable<Figure> figures, Taxonomy taxonomy) {
  for (final f in figures) {
    final note = f.note;
    if (note != null &&
        (_amountLed.hasMatch(note) || _amountChoiceLed.hasMatch(note))) {
      final specs = taxonomy.moves[f.move]?.params ?? const {};
      final tookAmount = f.params.keys.any(
        (k) => _amountKinds.contains(specs[k]?.kind),
      );
      if (!tookAmount) return true;
    }
    if (f.isContainer && _leavesAmountUnread(f.subFigures, taxonomy)) {
      return true;
    }
  }
  return false;
}

/// Whether a box circulate in [figures] (sub-figures included) notes a balance
/// written after it: `Box circulate, balance the wave`, `Box circulate to a
/// wave, balance the wave`. Its balance flag can only put the balance first,
/// and a line's 8 beats turn that flag on, so the fan-out has no reading for the
/// line (maintainer decision on #2089, for the wave balance; any other balance
/// is the author's call). A front-end that keeps any trailing text as a note
/// (ContraDB) is the one that reads such a line. The line then stays text,
/// unless a Caller's Companion import splits it at the comma into the box
/// circulate and a balance that reads alone (`balance the ring`).
bool _balanceAfterCirculate(Iterable<Figure> figures) => figures.any(
  (f) =>
      (f.move == 'box_circulate' &&
          f.note != null &&
          _balanceInNote.hasMatch(f.note!)) ||
      (f.isContainer && _balanceAfterCirculate(f.subFigures)),
);

/// A balance, or one word and a balance (`wave balance`, `Neighbor balance`),
/// opening a note or following a comma, `;`, dash, `and` or `then` in it.
/// `no balance` and `without balance` say there is none, and `with balance`
/// and a `balance first` that ends its clause that the box circulate's own
/// balance is there; `balance first corners` is a balance after it.
final RegExp _balanceInNote = RegExp(
  r'(?:^|[,;\-\u2013]|\band\b|\bthen\b)\s*(?:and\s+)?(?:then\s+)?'
  r'(?!(?:no|without|with)\s)(?:\w+\s+)?balance\b'
  r'(?!\s+first\s*(?:$|[,;.)\-\u2013]))',
  caseSensitive: false,
);

/// [f] with `balance: false` when it is a box circulate whose note says there
/// is no balance (`Box circulate, no balance`). An absent flag renders as a
/// balance, and a line's 8 beats would turn it on (`withBeatImpliedBalance`),
/// so the note alone would be contradicted.
Figure _noBalanceWhereStated(Figure f) {
  if (f.move != 'box_circulate' ||
      f.params.containsKey('balance') ||
      f.note == null ||
      !_noBalanceInNote.hasMatch(f.note!)) {
    return f;
  }
  return f.copyWith(params: {...f.params, 'balance': false});
}

final RegExp _noBalanceInNote = RegExp(
  r'\b(?:no|without)\s+(?:a\s+)?balance\b',
  caseSensitive: false,
);

/// The param kinds that state how far a figure goes.
const Set<ParamKind> _amountKinds = {
  ParamKind.rotation,
  ParamKind.places,
  ParamKind.fraction,
};

/// How much of the line [figures] left unexplained: the letters and digits in
/// their notes, sub-figures included. Brackets and punctuation do not count, so
/// a front-end that only tidies `(NR)` to `NR` does not outrank one that kept
/// the brackets (#1971).
///
/// Either-or lines (T6 batch D): the Caller's Box reads `A // B` as `A` with
/// the note `or B`, and another front-end can read `A` with the note `// B`.
/// The word `or` that joins an either-or note's alternatives does not count,
/// and a `//` left in a note counts as two, since it is the source's either-or
/// operator kept unread. So the reading that explained the `//` wins, rather
/// than tying and falling to precedence.
int _unexplainedChars(List<Figure> figures) {
  var n = 0;
  for (final note in _allNotes(figures)) {
    for (final part in note.split(';')) {
      final text = _eitherOrNote.hasMatch(part)
          ? part.replaceAll(_orWord, ' ')
          : part;
      n += text.replaceAll(_notLetterOrDigit, '').length;
      n += 2 * _eitherOrOperator.allMatches(text).length;
    }
  }
  return n;
}

final RegExp _eitherOrOperator = RegExp('//');

final RegExp _notLetterOrDigit = RegExp(r'[^A-Za-z0-9]');

/// A note clause that opens with `or `: an either-or note's alternatives.
final RegExp _eitherOrNote = RegExp(r'^\s*or\s', caseSensitive: false);

final RegExp _orWord = RegExp(r'\bor\b', caseSensitive: false);

/// Every non-null note on [figures] and, recursively, their sub-figures.
Iterable<String> _allNotes(
  Iterable<Figure> figures, {
  Taxonomy? exceptOwnName,
}) sync* {
  for (final f in figures) {
    final note = isSubsetShapeBalance(f) ? _withoutSubsetShape(f.note) : f.note;
    if (note != null &&
        !(exceptOwnName != null && _namesOwnMove(note, f, exceptOwnName))) {
      yield note;
    }
    if (f.isContainer) {
      yield* _allNotes(f.subFigures, exceptOwnName: exceptOwnName);
    }
  }
}

/// A balance's [note] without the subset's shape that opens it (`star` in
/// `Partner balance star`, #2809's follow-ups): the shape is a word of the
/// line the grammar read, not one it left, though it can name a move (`star`,
/// `long lines`). Null when the shape is the whole note.
String? _withoutSubsetShape(String? note) {
  if (note == null) return null;
  for (final shape in balanceSubsetShapes) {
    if (note == shape) return null;
    if (note.startsWith('$shape; ')) return note.substring(shape.length + 2);
  }
  return note;
}

/// Whether [note] is nothing but [figure]'s own move name.
bool _namesOwnMove(String note, Figure figure, Taxonomy taxonomy) {
  // An alias's own name (`long lines`), not its target's.
  final name =
      taxonomy.aliases[figure.move]?.displayName ??
      taxonomy.resolve(figure.move)?.displayName;
  return name != null && note.trim().toLowerCase() == name.trim().toLowerCase();
}

/// The whole-line import-gap custom a demoted line falls to when no front-end
/// produced a custom of its own.
Figure _demotedCustom(String rawText, int beats, bool progression) =>
    customFigure(
      scrubFigureText(rawText),
      beats: beats < 0 ? 0 : beats,
      progression: progression,
      origin: CustomOrigin.importGap,
    );

/// Whether [note] holds a leftover that must not count as a parse: the
/// unconsumed tail of a line a recognizer matched only as a PREFIX, so the
/// structured figure would carry the wrong beats, turn or moves while the rest
/// of what was typed sits in the note (#1612). A note is a leftover when it is
/// `and back` (`over & back` too), a bare number (`16`) or exactly a move's
/// name (`petronella`), as before; or when
/// - a clause of it is another figure. The note is cut at `,`, `;`, `:`,
///   `and` and `then`, and a clause is a figure when it starts with a move's
///   name (`and swing, end facing down`, `four in line, turn alone`,
///   `and swing with partner`), unless the name is followed by a word that
///   makes it a hold, a place or an aside (`promenade hold`,
///   `long wave in center`, `wave of four (NR,WL)`) and the clause does not
///   read, on its own, as a whole figure with no note; or
/// - it holds a turn amount: a fraction (`3/4`, `½`), a decimal (`1.5`),
///   `twice`, `x2` or `2x`, or `N times` (`petronella twice`), for N of 2
///   or more; or one spelled out: `two times`, or a fraction such as
///   `three quarters` or `a half` (so `and a half`) at the end of a clause or
///   before `turn`, `around`, `way`, `times` or `of`.
///
/// Anything else keeps the structured reading with the words as its note:
/// that is the designed behaviour. So do plain words (`slowly`,
/// `to new neighbors`, `in lines of 4`); a move named mid-clause, where it is
/// usually where the figure happens (`in the circle`,
/// `to partner (optional courtesy turn)`); a hold, a place or an aside as
/// above; and `once`, which is what a
/// figure does by default (`once around`). A count with a unit (`8 beats`,
/// `4 bars`) is not one either: free-text entry peels those off before the
/// parse, and the re-parse upgrade keeps a unit count it does not read as
/// the note (#1826).
///
/// [vocabulary] is derived from the active taxonomy ([_LeftoverVocabulary]);
/// nothing here is a hard-coded move list.
bool _noteIsLeftover(String note, _LeftoverVocabulary vocabulary) {
  var n = note
      .toLowerCase()
      .replaceAll('&', ' and ')
      .replaceAll(_whitespace, ' ')
      .trim();
  n = n.replaceAll(_edgePunctuation, '');
  // Checked before the leading "and"/"then" is stripped: "[then] [over] and
  // back" is the leftover the rule targets, but a bare "back" ("ladies chain
  // back") is the ordinary phrasing for the return chain and must keep the
  // structured parse.
  if (_andBackNote.hasMatch(n)) return true;
  n = n.replaceFirst(_leadingConnective, '');
  if (n.isEmpty) return false;
  if (_bareNumber.hasMatch(n) || vocabulary.names.contains(n)) return true;
  if (_turnToken.hasMatch(n)) return true;
  return n.split(_clauseBreak).map((c) => c.trim()).any(vocabulary.isFigure);
}

final RegExp _andBackNote = RegExp(r'^((and|then) )?(over )?and back$');
final RegExp _whitespace = RegExp(r'\s+');
final RegExp _edgePunctuation = RegExp(r'^[\s,.;:!?-]+|[\s,.;:!?-]+$');
final RegExp _leadingConnective = RegExp(r'^(and|then) ');
final RegExp _bareNumber = RegExp(r'^\d+$');

/// What, right after a move's name at the start of a note's clause, makes the
/// clause a hold, a place or an aside rather than a figure: see
/// [_noteIsLeftover].
final RegExp _qualifierAfterName = RegExp(
  r'^\s*(?:[(\[]|(?:hold|position|grip|optional|in|at|on|facing)\b)',
);

/// Where a note's clauses break: see [_noteIsLeftover].
final RegExp _clauseBreak = RegExp(r'[,;:]|\b(?:and|then)\b');

/// A turn amount anywhere in a normalised note: see [_noteIsLeftover].
final RegExp _turnToken = RegExp(
  r'\d\s*/\s*\d|[¼½¾⅓⅔]|\d\.\d|\b(twice|thrice)\b'
  '|\\bx\\s*$_moreThanOne\\b|\\b$_moreThanOne\\s*(x|times)\\b'
  '|\\b$_spelledMoreThanOne\\s+times\\b'
  '|\\b$_spelledCount\\s+$_spelledFraction\\b$_turnFollows',
);

/// A count of two or more: `1x` is once, the default turn.
const String _moreThanOne = r'(?:[2-9]|[1-9]\d+)';

/// [_moreThanOne] spelled out (`two times`): `one time` is once, the default.
const String _spelledMoreThanOne =
    '(?:two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)';

/// A spelled-out count before a fraction word: `three quarters`, `one half`,
/// `a half` (and so `one and a half`, whose `and` breaks no amount here).
const String _spelledCount = '(?:a|one|$_spelledMoreThanOne)';

/// A fraction spelled out: `quarter(s)`, `half`/`halves`, `third(s)`,
/// `eighth(s)`.
const String _spelledFraction = '(?:quarters?|half|halves|thirds?|eighths?)';

/// What may follow a spelled-out fraction for it to be a turn amount: the end
/// of the note or of a clause, or a word that says it is one (`three quarters
/// around`, `a half turn`, `one and a half times`). So `a half step` and `a
/// half sashay` are plain words.
const String _turnFollows =
    r'(?=\s*(?:$|[,;:.!?)\]]|(?:turns?|around|round|way|times|of)\b))';

/// The active taxonomy's move and alias names, as a pattern that matches one
/// at the start of a clause, as whole words (display names, ids spelled with
/// spaces, and search keywords, lowercase), and the taxonomy a clause is read
/// against ([isFigure]). The custom
/// move is left out: "custom" is not a move a caller types.
class _LeftoverVocabulary {
  _LeftoverVocabulary._(this.names, this.leadingMoveName, this.taxonomy);

  factory _LeftoverVocabulary.of(Taxonomy taxonomy) =>
      _cache[taxonomy] ??= _build(taxonomy);

  static final Expando<_LeftoverVocabulary> _cache = Expando();

  static _LeftoverVocabulary _build(Taxonomy taxonomy) {
    Iterable<String> namesOf(String id, String displayName, List<String> kw) =>
        [
          displayName,
          id.replaceAll('_', ' '),
          ...kw,
        ].map((n) => n.toLowerCase());
    final names = {
      for (final m in taxonomy.moves.values)
        if (m.id != customMoveId)
          ...namesOf(m.id, m.displayName, m.searchKeywords),
      for (final a in taxonomy.aliases.values)
        ...namesOf(a.id, a.displayName, a.searchKeywords),
    }..removeWhere((n) => n.trim().isEmpty);
    return _LeftoverVocabulary._(
      names,
      RegExp('^(?:${names.map(RegExp.escape).join('|')})(?![a-z0-9])'),
      taxonomy,
    );
  }

  /// Never matches: the vocabulary of a caller that does not demote.
  static final _LeftoverVocabulary none = _LeftoverVocabulary._(
    const {},
    RegExp(r'(?!)'),
    contraTaxonomy,
  );

  final Set<String> names;
  final RegExp leadingMoveName;
  final Taxonomy taxonomy;

  /// Whether [clause] is a figure of its own: see [_noteIsLeftover]. The
  /// parser runs only for a clause whose name is followed by a
  /// [_qualifierAfterName].
  bool isFigure(String clause) {
    final name = leadingMoveName.firstMatch(clause);
    if (name == null) return false;
    if (!_qualifierAfterName.hasMatch(clause.substring(name.end))) return true;
    for (final fe in figureFanOutFrontEnds) {
      final f = parseFigureLine(clause, taxonomy: taxonomy, frontEnd: fe);
      if (f != null && !f.isCustom && f.note == null) return true;
    }
    return false;
  }
}

/// Whether a container [f] holds a custom child. A container is never itself
/// [Figure.isCustom], so without this a `meanwhile[long_lines, custom]` built by
/// one front-end's `while` fan-out would rank [_AttemptTier.clean] and shadow a
/// later front-end's genuinely structured reading of the same line (#1415).
bool _hasCustomDescendant(Figure f) =>
    f.isContainer &&
    f.subFigures.any((c) => c.isCustom || _hasCustomDescendant(c));

/// Runs one [frontEnd] over [rawText] for the PLURAL (free-text entry) path,
/// returning one [Figure] per emitted clause.
///
/// The top-level `;`-compound splitter is a TCB-dialect construct that lives in
/// `callersbox_figure_dialect.dart` ([parseFigureLines]); ContraDB and
/// CallersCompanion do NOT `;`-split, so only the [tcbFigureFrontEnd] attempt is
/// routed through [parseFigureLines] — every other front-end (including any
/// caller-injected one) attempts the WHOLE line as a single figure via
/// [parseFigureLine]. [contraDbHtmlFigureFrontEnd] is routed through
/// [parseContraDbFigureLine] instead of a plain [parseFigureLine] call so a
/// ContraDB `A while B`/`A whiles B` simultaneity line fans into a
/// [Figure.meanwhile] container (#591/#572) with the same precedence
/// guarantees as the dedicated ContraDB import adapter — [parseFigureLines]
/// already gives [tcbFigureFrontEnd] the equivalent `||` fan-out for free. An
/// empty result means the line was empty after scrubbing (front-end-
/// independent), which the plural fan-out treats as "nothing to insert".
List<Figure> _attemptLines(
  String rawText,
  FigureFrontEnd frontEnd, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required bool laterClausesShareLineCount,
}) {
  if (identical(frontEnd, tcbFigureFrontEnd)) {
    return parseFigureLines(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      frontEnd: frontEnd,
      laterClausesShareLineCount: laterClausesShareLineCount,
    );
  }
  if (identical(frontEnd, contraDbHtmlFigureFrontEnd)) {
    final figure = parseContraDbFigureLine(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
    );
    return figure == null ? const [] : [figure];
  }
  final figure = parseFigureLine(
    rawText,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    frontEnd: frontEnd,
  );
  return figure == null ? const [] : [figure];
}

/// Runs one [frontEnd] over [rawText] for the SINGULAR (reparse/free-text
/// single-line) path, returning the best single [Figure].
///
/// Mirrors [_attemptLines] but never `;`-splits a line into several figures
/// (the singular path's historical single-line contract — see
/// [parseFigureLineFanOut]); the one TCB `;` line it reads is a slice and its
/// give and take, which is one modifier ([tcbNamedModifier], T6 batch E). `||`/
/// `while` simultaneity fan-out IS extended to this path (#591/#572,
/// maintainer decision 2026-07-31): the reparse-upgrade mechanism exists
/// precisely to upgrade an old whole-custom figure when recognition
/// improves, so an old `||`/`while` whole-custom (including a TCB
/// `<core> while <modifier>` line, [modifierFromWhile]) gets the SAME upgrade a
/// freshly-imported line does. [tcbFigureFrontEnd] tries
/// [meanwhileFromDoublePipe] first (falling back to a plain [parseFigureLine]
/// attempt when it declines — no top-level `||`, or a malformed/oversized
/// split); [contraDbHtmlFigureFrontEnd] is routed through
/// [parseContraDbFigureLine], which already runs the full recognizer
/// pipeline before attempting its own `while`/`whiles` fallback.
///
/// The TCB attempt also reads a `Grand right and left (<pass list>)` or
/// `Weave the ring (<pass list>)` line as the one titled sequence
/// [parseFigureLines] gives it ([grandRightAndLeftFromPassList],
/// [weaveTheRingFromPassList]), so Re-check upgrades such a stored custom.
/// A grand right and left of more passes than a sequence holds is several
/// figures, which this single-figure path never returns, so it stays custom
/// here *(agent's call, accepted by the session, 2026-12-11)*. Re-check
/// ([reparseImportGapFigures]) also keeps such a sequence out of a
/// meanwhile's side or a modifier's part, and keeps it only where it fits the
/// phrase it starts in. It does not rebalance a 10-count line, which only the
/// Caller's Box importer does, reading the line with its phrase partner.
///
/// T6 batch D: the TCB attempt also reads `<role> balance while <move>` as a
/// meanwhile ([balanceWhileMeanwhile]) and `Grand right and left (…); face
/// …` as the sequence with the facing as its note
/// ([grandRightAndLeftWithFacingTail]), as [parseFigureLines] does. The other
/// batch D `;` tails (`Partner do si do; finish back-to-back …`) need the
/// `;` split this path never makes, so Re-check leaves such a stored custom
/// as it is.
///
/// T6 batch E: the TCB attempt also reads `Slice left; men give-and-take
/// neighbor N2` as the one modifier [parseFigureLines] gives it
/// ([tcbNamedModifier]).
Figure? _attemptLine(
  String rawText,
  FigureFrontEnd frontEnd, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
}) {
  if (identical(frontEnd, tcbFigureFrontEnd)) {
    final fallBackLongWave = fallBackLongWaveFromDoublePipe(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: null,
      frontEnd: frontEnd,
    );
    if (fallBackLongWave != null) return fallBackLongWave;
    final meanwhile = meanwhileFromDoublePipe(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: null,
      frontEnd: frontEnd,
    );
    if (meanwhile != null) return meanwhile;
    final whileModifier = modifierFromWhile(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: null,
      frontEnd: frontEnd,
    );
    if (whileModifier != null) return whileModifier;
    // T6 batch E: a hole-in-the-wall trade and a slice with its `; …
    // give-and-take` are each one modifier, as `parseFigureLines` reads them.
    final named = tcbNamedModifier(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: null,
    );
    if (named != null) return named;
    // T6 batch D: `Partner balance while men cross by left` is a meanwhile,
    // and `Grand right and left (…); face …` the sequence with the facing as
    // its note, as `parseFigureLines` reads them.
    final balanceWhile = balanceWhileMeanwhile(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: null,
      frontEnd: frontEnd,
    );
    if (balanceWhile != null) return balanceWhile;
    final facingGrandRightAndLeft = grandRightAndLeftWithFacingTail(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: null,
    );
    if (facingGrandRightAndLeft != null) return facingGrandRightAndLeft;
    // A grand right and left or weave the ring is one titled sequence (the
    // maintainer's rulings, 2026-12-11), so the single-line path takes it
    // too. A grand right and left of more passes than a sequence holds is
    // still several figures, which this path never returns.
    final grandRightAndLeft = grandRightAndLeftFromPassList(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: null,
    );
    if (grandRightAndLeft != null && grandRightAndLeft.length == 1) {
      return grandRightAndLeft.single;
    }
    final weaveTheRing = weaveTheRingFromPassList(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: null,
    );
    if (weaveTheRing != null) return weaveTheRing;
    final plain = parseFigureLine(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      frontEnd: frontEnd,
    );
    // S8: a figure and a relational trailer, as `parseFigureLines` reads it.
    // Every trailer clause must read as nothing ([tcbFigureWithTrailerNote]),
    // so a `;` line `parseFigureLines` reads as two figures is not read here
    // as one figure and a note.
    if (plain != null && plain.isCustom) {
      // Batch F: a heading glossed after a colon ([tcbGlossedHeading]) and
      // two heys for three at once ([tcbTwoHeysForThree]), tried first as
      // `parseFigureLines` does.
      return tcbGlossedHeading(
            rawText,
            beats: beats,
            progression: progression,
            taxonomy: taxonomy,
          ) ??
          tcbTwoHeysForThree(
            rawText,
            beats: beats,
            progression: progression,
            taxonomy: taxonomy,
          ) ??
          tcbFigureWithTrailerNote(
            rawText,
            beats: beats,
            progression: progression,
            taxonomy: taxonomy,
          ) ??
          plain;
    }
    return plain;
  }
  if (identical(frontEnd, contraDbHtmlFigureFrontEnd)) {
    return parseContraDbFigureLine(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
    );
  }
  return parseFigureLine(
    rawText,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    frontEnd: frontEnd,
  );
}

/// Parses a SINGLE free-text figure line by fanning OUT across [frontEnds] (the
/// [figureFanOutFrontEnds] precedence list by default) and returning the
/// best structured (non-custom) [Figure].
///
/// This is the single-line orchestrator behind [parseTypedFigureLine]: it never
/// `;`-splits a line into several figures (a TCB slice and its `; …
/// give-and-take` is one modifier, [tcbNamedModifier]), though it DOES fan a
/// top-level `||`/`while` simultaneity line
/// into a [Figure.meanwhile] container — see [_attemptLine]. Each front-end
/// is tried in precedence order via [_attemptLine] and its result is ranked
/// with the [_AttemptTier] two-tier rule:
/// - the FIRST front-end that yields a CLEAN (noteless) structured figure wins
///   outright — a clean parse always beats a note-bearing one, so a
///   lower-precedence front-end that reads the whole line cleanly is preferred
///   over a higher-precedence front-end that only prefix-matched and dumped the
///   remainder into a note (e.g. TCB's `swing{prefix: balance}` is taken over
///   ContraDB's bare `balance` + `"and swing"` note);
/// - failing any clean parse, the NOTE-BEARING structured figure that leaves
///   the fewest letters and digits unexplained is returned, precedence
///   breaking a tie (e.g. a legitimate ContraDB note-tail such as an
///   allemande's `- don't let go`, #1971), UNLESS it came from a non-TCB
///   front-end (ContraDB, CallersCompanion) whose note swallowed a top-level
///   `;`/`||` — compound/simultaneity syntax a single figure must not absorb,
///   so it is rejected in favour of custom. [tcbFigureFrontEnd] is exempt: its
///   note-bearing results are always accepted because its own splitters run
///   before any note is built;
/// - failing any structured parse, the custom fallback is returned.
///   [parseFigureLine]'s custom fallback uses the UN-normalized scrubbed text,
///   so it is byte-identical across all front-ends; the first front-end's custom
///   is a faithful, source-neutral fallback carrying today's
///   [CustomOrigin.importGap] flag, beats, and progression;
/// - `null` is returned only when the line is empty after scrubbing (nothing to
///   store) — this is front-end-independent, so the first `null` short-circuits.
///
/// [frontEnds] defaults to (and an EMPTY list is coalesced to)
/// [figureFanOutFrontEnds]; the parameter exists to substitute a DIFFERENT,
/// non-empty set of front-ends in tests, and an empty set is meaningless (you
/// cannot fan out across nothing), so it is treated as "use the defaults" rather
/// than silently dropping a non-empty line.
///
/// [demoteNoteTails] has the same opt-in meaning as on [parseFigureLinesFanOut]
/// (free-text entry, and [parseTypedFigureLine]'s readers).
Figure? parseFigureLineFanOut(
  String rawText, {
  int beats = 0,
  bool progression = false,
  Taxonomy? taxonomy,
  List<FigureFrontEnd>? frontEnds,
  bool demoteNoteTails = false,
}) {
  final read = _withRicochets(
    rawText,
    (line) => _withCountsAfter(
      line,
      (text, beats) {
        final figure = _lineFanOut(
          text,
          beats: beats,
          progression: progression,
          taxonomy: taxonomy,
          frontEnds: frontEnds,
          demoteNoteTails: demoteNoteTails,
        );
        return figure == null ? const [] : [figure];
      },
      beats: beats,
      progression: progression,
    ),
  );
  return read.isEmpty ? null : _withWhomKept(rawText, read).single;
}

/// [line] as [read] reads it, or a hey in it with the ricochets that the line
/// names the dancers of, where [read] leaves those in its words or a note.
List<Figure> _withRicochets(
  String line,
  List<Figure> Function(String line) read,
) {
  final figures = read(line);
  if (figures.length != 1 ||
      !(figures.single.isCustom ||
          (figures.single.note?.toLowerCase().contains('ricochet') ?? false))) {
    return figures;
  }
  final taken = takeNamedRicochets(line);
  if (taken == null) return figures;
  return withNamedRicochets(read(taken.rest), taken.ricochets) ?? figures;
}

/// [figures], read from [line], with whom a right and left through is danced
/// with as its note (`right and left through with neighbor`). The figure has no
/// value for it, so the grammar reads past it. The Caller's Box names someone on
/// every such line, and its import, which doesn't read through here, keeps none.
List<Figure> _withWhomKept(String line, List<Figure> figures) {
  final clauses = _rightLeftThrough.allMatches(line).toList();
  if (clauses.every((clause) => clause.group(1) == null)) return figures;
  int countIn(List<Figure> figures) => figures.fold(
    0,
    (count, f) =>
        count +
        (f.move == 'right_left_through' ? 1 : 0) +
        (f.isContainer ? countIn(f.subFigures) : 0),
  );
  // One of them may be in the words of a custom figure or a note.
  if (countIn(figures) != clauses.length) return figures;
  var at = 0;
  List<Figure> noted(List<Figure> figures) => [
    for (final f in figures)
      if (f.isContainer)
        f.copyWith(
          params: {
            ...f.params,
            'figures': List<Figure>.unmodifiable(noted(f.subFigures)),
          },
        )
      else if (f.move == 'right_left_through')
        switch (clauses[at++].group(1)) {
          final whom? => _withWhom(f, scrubFigureText(whom)),
          null => f,
        }
      else
        f,
  ];
  return noted(figures);
}

/// [figure] with [whom] in its note, unless the note says it already, as it does
/// for a neighbor with a number (`with N2`).
Figure _withWhom(Figure figure, String whom) {
  final said = (figure.note?.toLowerCase() ?? '').split('; ');
  return said.any(
        (part) => part == whom.toLowerCase() || _withNumber.hasMatch(part),
      )
      ? figure
      : figure.copyWith(note: combineFigureNotes(whom, figure.note));
}

final RegExp _withNumber = RegExp(r'^with n\d+$');

/// The note of [figure] without the words that say with whom a right and left
/// through is danced: what its reader left over of the line, or found beside the
/// figure. Null when that is nothing.
String? leftoverNote(Figure figure) {
  final note = figure.note;
  if (note == null || figure.move != 'right_left_through') return note;
  final parts = note.split('; ');
  final whom = parts.first.toLowerCase();
  if (!whom.startsWith('with ')) return note;
  final dancer = whom.substring(5).replaceFirst(_numberAfter, '');
  // Whose trail buddy it is depends on the formation, which isn't at hand.
  if (!trailBuddyPhrases.any(dancer.endsWith) &&
      resolveDancerSetPhrase(dancer) == null) {
    return note;
  }
  return parts.length == 1 ? null : parts.skip(1).join('; ');
}

final RegExp _numberAfter = RegExp(r'\s+n\d+$');

/// A right and left through, and with whom.
final RegExp _rightLeftThrough = RegExp(
  r'\b(?:left|r\s*&\s*l)[\s-]+thr(?:ough|u)\b'
  r'(?:(?:\s*,?\s+(?:across|along|\([^()]*\)|\[[^\[\]]*\]))?\s*,?\s+'
  r"(with(?:\s+(?!\d|whiles?\b)[\w'’-]+)+))?",
  caseSensitive: false,
);

/// [text] as one figure, read with typed entry's rules, for a reader that keeps
/// one figure for a line (Re-check, and the ContraDB import for a custom move's
/// words): a move with the facing or shape clauses after it
/// ([lineWithTrailingFacings], since [parseFigureLineFanOut] never splits at
/// `;`), its bracketed asides kept as [withAsidesReadPast] keeps them, or the
/// line whole. Custom or null where a leftover in its note keeps the line text
/// (`demoteNoteTails`), and where typed entry would make several figures of it.
Figure? parseTypedFigureLine(
  String text, {
  int beats = 0,
  bool progression = false,
  Taxonomy? taxonomy,
  List<FigureFrontEnd>? frontEnds,
}) {
  final withFacings = withAsidesReadPast(
    text,
    (text) => [
      ?lineWithTrailingFacings(
        text,
        beats: beats,
        progression: progression,
        taxonomy: taxonomy,
        // The move must read on its own as the reader below would read it, or
        // this would undo the demotion of a leftover.
        firstClauseReads: (clause) {
          final head = parseFigureLineFanOut(
            clause,
            taxonomy: taxonomy,
            demoteNoteTails: true,
          );
          return head != null && !head.isCustom;
        },
      ),
    ],
    beats: beats,
    progression: progression,
  );
  return withFacings.isNotEmpty
      ? _withWhomKept(text, withFacings).single
      : parseFigureLineFanOut(
          text,
          beats: beats,
          progression: progression,
          taxonomy: taxonomy,
          demoteNoteTails: true,
          frontEnds: frontEnds,
        );
}

/// What [read] gives for [rawText], with each count written after a figure
/// taken as its beats (the maintainer, 25 December 2026): on a side of a
/// meanwhile, that side's; at the end of the line, the line's.
///
/// [beats] is a count the caller already took off the line. Stated again it is
/// read once, and a line whose two counts disagree stays text.
List<Figure> _withCountsAfter(
  String rawText,
  List<Figure> Function(String text, int beats) read, {
  required int beats,
  required bool progression,
  bool keepAsides = true,
}) {
  List<Figure> readAt(String text, int beats) => keepAsides
      ? withAsidesReadPast(
          text,
          (text) => read(text, beats),
          beats: beats,
          progression: progression,
        )
      : read(text, beats);
  final (:text, beats: lineBeats) = takeCountAfter(rawText, beats);
  final counts = _countsSteps(text)
      ? const <RegExpMatch>[]
      : _countAfter.allMatches(text).toList();
  final figures = readAt(
    counts.isEmpty ? text : text.replaceAll(_countAfter, ' '),
    lineBeats,
  );
  if (figures.length == 1 && figures.single.isCustom) {
    return counts.isEmpty && text == rawText ? figures : readAt(rawText, beats);
  }
  if (counts.isEmpty) return figures;
  final sides = figures.length == 1 && figures.single.isMeanwhile
      ? [...figures.single.subFigures]
      : const <Figure>[];
  for (final count in counts) {
    final before = text.substring(0, count.start);
    var side = sideBreak.allMatches(before).length;
    if (side > 0 && sides.isNotEmpty) {
      // A figure's own words can hold a `while` (`box circulate - ones cross
      // while twos loop right`), so the side is the last one read up to here.
      final read = readAt(before.replaceAll(_countAfter, ' '), 0);
      if (read.length == 1 && !read.single.isCustom) {
        side = read.single.isMeanwhile ? read.single.subFigures.length - 1 : 0;
      }
    }
    final stated = int.parse(count.group(1)!);
    if (side < sides.length) {
      sides[side] = sides[side].copyWith(
        params: {...sides[side].params, 'beats': stated},
      );
    } else if (stated != lineBeats) {
      return [_demotedCustom(rawText, beats, progression)];
    }
  }
  if (sides.isEmpty) return figures;
  return [
    figures.single.copyWith(
      params: {
        ...figures.single.params,
        'figures': List<Figure>.unmodifiable(sides),
      },
    ),
  ];
}

/// [text] without the count written at its end, and that count: `(8)`, `[8]`
/// or `(8 beats)`, of the 1 to 64 beats a figure can take. [beats] is a count
/// already read off the line, 0 for none: one that differs from it is left in
/// the text, and so is the last of a line that counts its steps, which is that
/// step's and not the line's.
({String text, int beats}) takeCountAfter(String text, int beats) {
  final count = _countAfter.allMatches(text).lastOrNull;
  if (count == null || count.end != text.length) {
    return (text: text, beats: beats);
  }
  final stated = int.parse(count.group(1)!);
  final before = text.substring(0, count.start);
  if (beats != 0 && beats != stated || _countsSteps(before)) {
    return (text: text, beats: beats);
  }
  return (text: before, beats: stated);
}

/// Whether a count in [text] may be one part's and not a whole figure's: the
/// line has a `;` outside brackets, or a count that something follows (`Women
/// set (4), turn single right`).
bool _countsSteps(String text) =>
    hasTopLevelSeparator(text, ';') ||
    _anyCount.allMatches(text).length > _countAfter.allMatches(text).length;

const String _bracketedCount =
    r'[(\[]\s*0*([1-9]|[1-5]\d|6[0-4])(?:\s*beats?)?\s*[)\]]';

final RegExp _anyCount = RegExp(_bracketedCount, caseSensitive: false);

/// A bracketed count at the end of a line or of a side of a meanwhile.
final RegExp _countAfter = RegExp(
  '(?<=\\S)\\s*$_bracketedCount\\s*(?=\$|\\|\\||\\bwhiles?\\b)',
  caseSensitive: false,
);

/// What [read] gives for [rawText], with each bracketed aside it reads past
/// kept as the note of the figure, or the side of a meanwhile, it is written
/// on: `Cross trails (PR, NL)` is the cross trails with the note `PR, NL` (the
/// maintainer, 23 December 2026). The readers keep most asides in words
/// themselves. They leave out one that looks like the Caller's Box's hand and
/// pass codes (a rule measured on the Caller's Box, whose import does not read
/// through here), and one with brackets inside it.
///
/// An aside is read past when the line reads the same without it, so not when
/// the line, or its side, is left unread and keeps its words, asides and all.
/// The line is read once more for each aside, so one with more than
/// [_maxAsides] becomes text.
List<Figure> withAsidesReadPast(
  String rawText,
  List<Figure> Function(String text) read, {
  required int beats,
  required bool progression,
}) {
  final figures = read(rawText);
  final asides = bracketedAside.allMatches(rawText).toList();
  if (asides.isEmpty || figures.isEmpty) return figures;
  if (asides.length > _maxAsides) {
    return [_demotedCustom(rawText, beats, progression)];
  }
  // A range at the start (`(1-4) Pass through across (PR)`) keeps the reader
  // from an aside it knows, so the line is read without it.
  final range = _leadingRange.firstMatch(rawText);
  if (range != null) {
    final rest = withAsidesReadPast(
      rawText.substring(range.end),
      read,
      beats: beats,
      progression: progression,
    );
    if (rest.isEmpty || rest.first.isCustom) return figures;
    final note = combineFigureNotes(range.group(1), rest.first.note);
    return [rest.first.copyWith(note: note), ...rest.skip(1)];
  }
  final out = [...figures];
  for (final aside in asides) {
    final without = rawText.replaceRange(aside.start, aside.end, '');
    if (!const ListEquality<Figure>().equals(read(without), figures)) continue;
    final body = rawText.substring(aside.start + 1, aside.end - 1);
    Figure noted(Figure f) =>
        f.copyWith(note: combineFigureNotes(f.note, scrubFigureText(body)));
    final clauseEnd = rawText.indexOf(';', aside.end);
    final at = out.length == 1 || clauseEnd < 0
        ? out.length - 1
        : read(rawText.substring(0, clauseEnd)).length.clamp(1, out.length) - 1;
    final sides = [...out[at].subFigures];
    final side = '||'.allMatches(rawText.substring(0, aside.start)).length;
    if (out[at].isMeanwhile && side < sides.length) {
      sides[side] = noted(sides[side]);
      out[at] = out[at].copyWith(
        params: {
          ...out[at].params,
          'figures': List<Figure>.unmodifiable(sides),
        },
      );
    } else {
      out[at] = noted(out[at]);
    }
  }
  return out;
}

const int _maxAsides = 8;

/// A bracketed aside, round or square, with any brackets inside it.
final RegExp bracketedAside = RegExp(
  r'\((?:[^()\[\]]|\([^()]*\)|\[[^\[\]]*\])*\)'
  r'|\[(?:[^()\[\]]|\([^()]*\)|\[[^\[\]]*\])*\]',
);
final RegExp _leadingRange = RegExp(r'^\s*\((\d+-\d+)\)\s*');

/// Where one side of a line that reads as a meanwhile ends.
final RegExp sideBreak = RegExp(r'\|\||\bwhiles?\b', caseSensitive: false);

Figure? _lineFanOut(
  String rawText, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required List<FigureFrontEnd>? frontEnds,
  required bool demoteNoteTails,
}) {
  final fes = (frontEnds == null || frontEnds.isEmpty)
      ? figureFanOutFrontEnds
      : frontEnds;
  final vocabulary = demoteNoteTails
      ? _LeftoverVocabulary.of(taxonomy ?? contraTaxonomy)
      : null;
  Figure? noteWin;
  Figure? customFallback;
  var demoted = false;
  for (final fe in fes) {
    final parsed = _attemptLine(
      rawText,
      fe,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
    );
    // Empty after scrubbing is front-end-independent: nothing to store.
    if (parsed == null) return null;
    switch (_classify(
      [parsed],
      frontEnd: fe,
      demoteNoteTails: demoteNoteTails,
      vocabulary: vocabulary,
      taxonomy: taxonomy,
    )) {
      case _AttemptTier.clean:
        // Highest-precedence clean parse: nothing lower can beat it.
        return parsed;
      case _AttemptTier.noteBearing:
        if (noteWin == null ||
            _unexplainedChars([parsed]) < _unexplainedChars([noteWin])) {
          noteWin = parsed;
        }
      case _AttemptTier.none:
        if (parsed.isCustom) {
          customFallback ??= parsed;
        } else {
          demoted = true;
        }
    }
  }
  if (noteWin == null && customFallback == null && demoted) {
    return _demotedCustom(rawText, beats, progression);
  }
  final win = noteWin;
  return win != null ? _noBalanceWhereStated(win) : customFallback;
}

/// Parses a free-text figure line — possibly a `;`-compound — by fanning OUT
/// across [frontEnds] (the [figureFanOutFrontEnds] precedence list by default)
/// and returning the best attempt that structures the WHOLE line to non-custom
/// figure(s).
///
/// This is the plural orchestrator used by the local "free-text entry" path.
/// Each front-end is tried in precedence order over the whole line
/// (via [_attemptLines], so only the TCB attempt `;`-splits) and ranked with the
/// [_AttemptTier] two-tier rule:
/// - the FIRST attempt that is CLEAN (all figures structured, none carrying a
///   note) wins outright, so a `;`-compound structures via the TCB attempt's
///   all-or-nothing split (its clauses are clean) rather than being swallowed
///   whole by a higher-precedence front-end that would capture the `;`-tail as a
///   single figure's note;
/// - failing any clean attempt, the NOTE-BEARING attempt leaving the fewest
///   letters and digits unexplained wins, precedence breaking a tie (#1971),
///   UNLESS it came from a non-TCB front-end (ContraDB,
///   CallersCompanion) whose note swallowed a top-level `;`/`||`
///   (compound/simultaneity syntax that the front-end absorbed instead of
///   splitting) — such an attempt is rejected so the line stays custom.
///   [tcbFigureFrontEnd] is exempt: its note-bearing results are always
///   accepted because its own splitters run before any note is built;
/// - failing any structured attempt, the custom fallback is returned. Every
///   front-end's failing attempt collapses to the SAME single whole-line custom
///   (identical un-normalized scrubbed text, beats, progression, and
///   [CustomOrigin.importGap] origin), so the first front-end's custom preserves
///   the pre-fan-out free-text fallback byte-for-byte;
/// - an empty list is returned when the line is empty after scrubbing (nothing
///   to insert) — front-end-independent, so the first empty short-circuits.
///
/// [frontEnds] defaults to (and an EMPTY list is coalesced to)
/// [figureFanOutFrontEnds] — see [parseFigureLineFanOut] for the rationale — so
/// an empty set never silently turns a real line into "nothing to insert".
///
/// [demoteNoteTails] is OPT-IN. Free-text entry, the "Re-parse custom
/// figures" upgrade (`reparse_custom_figures.dart`) and the ContraDB import, for
/// the words of a custom move, pass it; the other imports keep
/// `false`. The re-parse upgrade passes it deliberately: a custom that
/// free-text entry demoted carries the same `CustomOrigin.importGap` as an
/// import-gap custom, so the upgrade cannot tell them apart and must apply the
/// same rule, or it would undo the demotion. When
/// true, a note-bearing attempt with a note that holds a leftover (another
/// move's name, a turn amount, `and back` or a bare number;
/// see [_noteIsLeftover]) is treated as a miss (see [_classify]) and the line
/// falls to the custom fallback, instead of becoming a structured figure with
/// the wrong beats and the rest of the line hidden in a note
/// (`ladies chain over and back`, `neighbors swing 16`, `petronella twice`). It defaults to false
/// because source-rendered text (a ContraDB row its own reader reads, `.USR`,
/// CallersBox)
/// legitimately rely on the note tail, and changing it there would churn the
/// import fixtures.
///
/// [laterClausesShareLineCount] is passed to [parseFigureLines]: true for an
/// importer whose source states one count for a whole `;` line.
///
/// [keepAsides] false leaves out the asides the readers read past
/// ([withAsidesReadPast]): free-text entry chooses between two readings of a
/// line by which leaves a note, and such an aside is no word left unread.
List<Figure> parseFigureLinesFanOut(
  String rawText, {
  int beats = 0,
  bool progression = false,
  Taxonomy? taxonomy,
  List<FigureFrontEnd>? frontEnds,
  bool demoteNoteTails = false,
  bool laterClausesShareLineCount = false,
  bool keepAsides = true,
}) {
  final figures = _withRicochets(
    rawText,
    (line) => _withCountsAfter(
      line,
      (text, beats) => _linesFanOut(
        text,
        beats: beats,
        progression: progression,
        taxonomy: taxonomy,
        frontEnds: frontEnds,
        demoteNoteTails: demoteNoteTails,
        laterClausesShareLineCount: laterClausesShareLineCount,
      ),
      beats: beats,
      progression: progression,
      keepAsides: keepAsides,
    ),
  );
  return keepAsides ? _withWhomKept(rawText, figures) : figures;
}

List<Figure> _linesFanOut(
  String rawText, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required List<FigureFrontEnd>? frontEnds,
  required bool demoteNoteTails,
  required bool laterClausesShareLineCount,
}) {
  final fes = (frontEnds == null || frontEnds.isEmpty)
      ? figureFanOutFrontEnds
      : frontEnds;
  final vocabulary = demoteNoteTails
      ? _LeftoverVocabulary.of(taxonomy ?? contraTaxonomy)
      : null;
  List<Figure>? noteWin;
  List<Figure>? customFallback;
  var demoted = false;
  for (final fe in fes) {
    final result = _attemptLines(
      rawText,
      fe,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      laterClausesShareLineCount: laterClausesShareLineCount,
    );
    // Empty after scrubbing is front-end-independent: nothing to insert.
    if (result.isEmpty) return const [];
    switch (_classify(
      result,
      frontEnd: fe,
      demoteNoteTails: demoteNoteTails,
      vocabulary: vocabulary,
      taxonomy: taxonomy,
    )) {
      case _AttemptTier.clean:
        return result;
      case _AttemptTier.noteBearing:
        if (noteWin == null ||
            _unexplainedChars(result) < _unexplainedChars(noteWin)) {
          noteWin = result;
        }
      case _AttemptTier.none:
        if (result.every((f) => f.isCustom)) {
          customFallback ??= result;
        } else {
          demoted = true;
        }
    }
  }
  if (noteWin == null && customFallback == null && demoted) {
    // Every attempt was a demoted note tail, so no front-end produced the
    // custom itself: build the same whole-line import-gap custom they would.
    return [_demotedCustom(rawText, beats, progression)];
  }
  final win = noteWin;
  return win != null
      ? win.map(_noBalanceWhereStated).toList()
      : customFallback ?? const [];
}
