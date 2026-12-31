import '../model/figure.dart';
import '../taxonomy/cast_vocabulary.dart';
import '../taxonomy/contra_taxonomy.dart';
import '../taxonomy/dance_formation_context.dart';
import '../taxonomy/dance_vocabulary.dart';
import '../taxonomy/mirror_figures.dart';
import '../taxonomy/param_types.dart';
import '../taxonomy/taxonomy.dart';
import '../validation/validation.dart';
import 'figure_text_scrub.dart';
import '../taxonomy/roll_away_relationships.dart';
import 'structured_draft.dart';
import 'recognizer_guard.dart';

/// Upper bound on a COMBINED [Figure.note] built by [combineFigureNotes].
///
/// Import text is untrusted (OWASP): each contributing part is already bounded
/// by its own producer (an annotation run by `_annotationRe`'s `{0,120}`, a
/// note-eligible `;` clause, or the words a Caller's Box balance-wave line
/// says after its balance, by `kMaxClauseNote`), so this only ever bites a
/// hostile line that stacks many parts. Generous by design — the longest
/// combined note the whole Caller's Box mirror produced was under 60
/// characters, measured before balance-wave leftovers were kept as notes
/// (not re-taken since; each adds at most `kMaxClauseNote`).
const int kMaxFigureNote = 400;

/// Combines two figure notes so that NEITHER is silently dropped.
///
/// Notes arrive from two independent producers and a figure can legitimately
/// carry both: a recognizer's own note (`chain`'s `to partner` target,
/// `right_left_through`'s `same-role` and `with N2`) and a note the caller layers on (a
/// CallersBox `()`/`[]` annotation, or a `;`-clause the splitter could not
/// structure). Resolving that with `existing ?? added` — as this code did
/// before — silently discards one of them; measured over the Caller's Box
/// mirror, that collision is live on 40 lines (`chain` 38, `courtesy_turn` 2,
/// e.g. `Ladies chain to partner; face down`).
///
/// [existing] LEADS the joined result: it is the recognizer's own note, which
/// is load-bearing choreography (`to partner` names the chain's target), while
/// [added] is commentary layered on afterwards. Blank/absent parts are dropped,
/// an [added] identical to [existing] is not duplicated, and the joined result
/// is truncated on a RUNE boundary to [kMaxFigureNote].
///
/// Only the JOINED result is truncated — a lone note passes through unchanged,
/// so this is provably behaviour-preserving everywhere a single note is in play.
/// Matches the `'; '` join and "original first" ordering of
/// `reparse_custom_figures.dart`'s note merge, so a figure's note reads the same
/// however it was assembled. Never throws.
String? combineFigureNotes(String? existing, String? added) {
  final left = _blankToNull(existing);
  final right = _blankToNull(added);
  if (left == null) return right;
  if (right == null || right == left) return left;
  return truncateOnRuneBoundary('$left; $right', kMaxFigureNote);
}

String? _blankToNull(String? s) {
  final trimmed = s?.trim();
  return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
}

/// Truncates [text] to at most [maxLength] UTF-16 code units, cutting only on a
/// RUNE boundary.
///
/// `String.substring` cuts code units, so a naive cut can split a surrogate pair
/// and leave a lone surrogate in stored text. Shared by every bounded free-text
/// field the importers build (annotation notes, combined figure notes) so the
/// rune-safety rule has exactly one implementation. Never throws.
///
/// Walks runes with a [RuneIterator] and stops at the limit rather than
/// materialising `text.runes.toList()`. The list form is O(n) in the FULL input
/// length, which defeats the point of a bound on untrusted import text: a
/// hostile note would pay the whole allocation before being truncated. This form
/// is O([maxLength]) regardless of how long [text] is (OWASP).
String truncateOnRuneBoundary(String text, int maxLength) {
  if (maxLength <= 0) return '';
  if (text.length <= maxLength) return text;
  // `end` accumulates the code-unit length of the runes accepted so far, which
  // is exactly the safe cut point because runes are visited in order.
  var end = 0;
  final runes = RuneIterator(text);
  while (runes.moveNext()) {
    final next = end + (runes.current > 0xFFFF ? 2 : 1);
    if (next > maxLength) break;
    end = next;
  }
  return text.substring(0, end);
}

/// A move recognised by a source-specific front-end pre-recognizer: the taxonomy
/// [moveId] plus the params/note extracted from the text (never including
/// `beats`, which [parseFigureLine] layers on from the source line).
///
/// This is the public counterpart of the parser's internal recognizer result,
/// used by a [FigureFrontEnd]'s pre-recognizers (e.g. the CallersBox hey
/// decoder in `callersbox_figure_dialect.dart`) so they can live outside this
/// file without exposing the private recognizer machinery. [parseFigureLine]
/// validates it against the taxonomy exactly like an internal match, so an
/// invalid front-end match still degrades to a custom figure.
class FigureMatch {
  const FigureMatch(
    this.moveId, {
    this.params = const {},
    this.note,
    this.assumedSubject = false,
  }) : forceCustom = false;

  /// Explicitly stops a source front-end from treating a line as structured.
  ///
  /// A dialect can recognize an unmodelled source shape before its
  /// recognition-only normalizer removes the evidence. Returning this result
  /// preserves the normal scrubbed custom fallback rather than structuring a
  /// lossy interpretation of the line.
  const FigureMatch.customFallback()
    : moveId = '',
      params = const {},
      note = null,
      assumedSubject = false,
      forceCustom = true;

  final String moveId;
  final Map<String, Object?> params;

  /// Optional free-text note preserved from the source when a detail cannot be
  /// expressed as a structured param.
  final String? note;

  /// Whether the subject in [params] was DEFAULTED (not stated by the source);
  /// propagated to [Figure.assumedSubject] (#460).
  final bool assumedSubject;

  final bool forceCustom;
}

/// The source-specific seam feeding the canonical single-line recognizer. Each
/// free-text source (adapter) supplies its own front-end so `figure_parser.dart`
/// stays a source-neutral core with no `source == X` branches: the front-end
/// carries the dialect-specific handling that must NOT leak across sources.
///
/// Two hooks, applied in the same order the parser used to hard-code them:
/// - [preRecognizers] run FIRST, on the RAW scrubbed text (before `_normalize`),
///   so a recognizer whose structured payload lives inside parentheses (the TCB
///   hey pass list) reads it before annotations are stripped. The first non-null
///   result wins.
/// - [recognitionNormalize] runs inside `_normalize`, on the lowercased text,
///   for RECOGNITION only (e.g. the TCB `()`/`[]` annotation strip). The custom
///   fallback uses the un-normalized scrubbed text, so anything the hook removes
///   still survives verbatim on an unrecognised line.
///
/// [canonicalFigureFrontEnd] is the neutral default (no pre-recognizers, no
/// normalization) — the ContraDB-aligned canonical dialect. Concrete source
/// front-ends (`tcbFigureFrontEnd`, `contraDbHtmlFigureFrontEnd` and the
/// ContraDB import's `contraDbImportFigureFrontEnd`,
/// `callersCompanionFigureFrontEnd`) are defined next to their adapters and are
/// independently callable, so the free-text fan-out (`figureFanOutFrontEnds`)
/// can select among them.
class FigureFrontEnd {
  const FigureFrontEnd({
    this.preRecognizers = const [],
    this.recognitionNormalize,
    this.declineToCustom,
  });

  /// Source-specific recognizers run before the shared ones, on raw scrubbed
  /// text. First non-null result wins.
  final List<FigureMatch? Function(String scrubbed)> preRecognizers;

  /// Optional recognition-only normalization applied to the lowercased text
  /// inside `_normalize` (does not affect the stored custom-fallback text).
  final String Function(String)? recognitionNormalize;

  /// Optional source-specific veto: when it returns true for a line, that line
  /// goes STRAIGHT to the custom fallback, skipping both the pre-recognizers
  /// and the shared ones.
  ///
  /// This exists because "delete the recognizer" is NOT how a front-end
  /// declines a move (taxonomy v26, #843). The shared recognizers in
  /// `figure_parser.dart` are source-neutral by design, so a grammar this
  /// front-end removes from its own dialect file can still be claimed by the
  /// shared layer — which is exactly what happened to ContraDB's
  /// `star promenade`, whose subject names the CENTER there and the pick-up
  /// relationship (`who`) everywhere else. Structuring it as `who` would
  /// assert the wrong dancers. Since taxonomy v41 (#2789) a ContraDB import
  /// reads the line with a front-end of its own that maps the subject to
  /// `center`; the veto stays for text not known to be ContraDB's.
  ///
  /// Use sparingly, and only where a source's wording means something
  /// materially different from the shared reading. When it fires the line takes
  /// the custom fallback with `CustomOrigin.importGap` — the same outcome as
  /// any unrecognised line — carrying the SCRUBBED text.
  ///
  /// Scrubbed, not verbatim: [scrubFigureText] has already canonicalized role
  /// terms by then, so `Gentlespoons star promenade right 1` is stored as
  /// `role1s star promenade right 1`. That is a user-visible difference, and it
  /// applies to every custom figure, not just this path. What IS preserved
  /// against the structured reading is everything `recognitionNormalize`
  /// removes — annotations and the like — which is the precise sense in which
  /// [recognitionNormalize] and [parseFigureLine] use the word "verbatim".
  final bool Function(String scrubbed)? declineToCustom;
}

/// The neutral canonical front-end: no source-specific handling. This is the
/// ContraDB-aligned baseline the shared recognizer targets.
const FigureFrontEnd canonicalFigureFrontEnd = FigureFrontEnd();

/// Parses a single free-text figure line into a structured taxonomy [Figure]
/// when it can do so *confidently*, and otherwise degrades to a [customFigure]
/// carrying the (scrubbed) text. This is the ONE parser every free-text import
/// adapter routes its figure lines through, so a line reads the same no matter
/// which source it came from.
///
/// ## Contract
/// - **Parse-never-fails.** Unrecognised text ALWAYS becomes a custom figure;
///   the parser never throws on a line it cannot read and never drops text
///   (`docs/design/imports.md`). Any unexpected `Exception` while scrubbing or
///   recognising falls back to custom. So does an `Error` (a recognizer bug:
///   a `StateError`, a `RangeError`, a failed cast, a stack overflow) in a
///   release build, but while assertions are on (`dart test`, debug builds) it
///   is rethrown, so a crashing recognizer fails a test instead of quietly
///   turning every line it touches custom (#2998, [rethrowRecognizerError]).
/// - **Conservative matching.** A line is only structured when it maps cleanly
///   onto exactly one taxonomy move AND the whole line is accounted for — any
///   leftover, unexplained prose forces the custom fallback. A wrong structured
///   match silently misrepresents choreography, which is worse than an honest
///   custom figure: when in doubt, custom. Free-text entry, and only it, adds
///   one exception after this parser misses: a line that is a move's
///   name (`hey.`, `mad robin`), alone or after a dancer (`ones arch and dive`),
///   reads as that move, with that dancer as its `who` and every other param
///   at its default (`typed_figure_names.dart`, #1826, #1857). The "bare X
///   degrades to custom" notes on the recognizers below describe this parser,
///   which imports use.
/// - **Validated.** Every candidate structured figure is checked against
///   [taxonomy]; if it produces any error-severity [ValidationIssue] (unknown
///   move/param, out-of-domain value) it is discarded in favour of custom.
///   Atypical-beat *warnings* are allowed through (source beats are preserved).
///
/// The parser runs AFTER [scrub] (dialect canonicalization + the
/// `gypsy → shoulder round` safety net), so gendered role terms have already
/// become canonical `role1`/`role2` tokens by the time recognition runs.
///
/// Returns `null` only when the line is empty after scrubbing (nothing to
/// store) — callers skip those, matching the previous per-adapter behaviour.
///
/// [beats] and [progression] come from the source line and are preserved on the
/// resulting figure (structured or custom). Section labels (e.g. `A1`) are NOT
/// stored in the figure text: they are derived from cumulative beats by the
/// domain model (`deriveSections`) and the beat count is already a structured
/// field, so embedding `'$label: $text'` would duplicate structured data that
/// can drift out of sync. Both the structured and custom paths therefore carry
/// clean text only.
Figure? parseFigureLine(
  String rawText, {
  int beats = 0,
  bool progression = false,
  Taxonomy? taxonomy,
  String Function(String)? scrub,
  FigureFrontEnd frontEnd = canonicalFigureFrontEnd,
}) {
  final scrubFn = scrub ?? scrubFigureText;
  final tax = taxonomy ?? contraTaxonomy;
  // Negative beats are meaningless; normalise to 0 (treated as absent) so the
  // parse-never-fails contract holds even for malformed source beats —
  // `customFigure` throws on a negative beat count.
  final safeBeats = beats < 0 ? 0 : beats;

  Figure fallback(String text) => customFigure(
    text,
    beats: safeBeats,
    progression: progression,
    origin: CustomOrigin.importGap,
  );

  // The scrub is part of the parse-never-fails contract too. The recognisers
  // assume it ran (role terms already canonical), so a scrub that throws (a
  // dialect substitution it cannot look up, say) does not attempt recognition
  // on the raw line: it degrades straight to an honest custom of that text.
  final String scrubbed;
  try {
    scrubbed = scrubFn(rawText);
  } catch (e, st) {
    rethrowRecognizerError(e, st);
    final raw = rawText.trim();
    return raw.isEmpty ? null : fallback(raw);
  }
  if (scrubbed.isEmpty) return null;

  try {
    // A source-specific veto runs BEFORE any recognizer, including this
    // front-end's own pre-recognizers: the point is that the line must not
    // structure at all for this source. Inside the try so a throwing predicate
    // degrades to custom like everything else (parse-never-fails).
    if (frontEnd.declineToCustom?.call(scrubbed) ?? false) {
      return fallback(scrubbed);
    }
    final match = _recognize(scrubbed, frontEnd);
    if (match == null || match.forceCustom) return fallback(scrubbed);

    final params = <String, Object?>{
      ...match.params,
      if (safeBeats > 0) 'beats': safeBeats,
    };
    final candidate = Figure(
      move: match.moveId,
      params: params,
      note: match.note,
      progression: progression,
      assumedSubject: match.assumedSubject,
    );
    final hasError = tax
        .validateFigure(candidate)
        .any((i) => i.severity == ValidationSeverity.error);
    return hasError ? fallback(scrubbed) : candidate;
  } catch (e, st) {
    rethrowRecognizerError(e, st);
    return fallback(scrubbed);
  }
}

/// A recognised move: its taxonomy [moveId] and the params extracted from the
/// text (never including `beats`, which the caller layers on from the source).
class _Match {
  const _Match(
    this.moveId, [
    this.params = const {},
    this.note,
    this.assumedSubject = false,
    this.forceCustom = false,
  ]);
  final String moveId;
  final Map<String, Object?> params;

  /// Optional free-text note preserved from the source when a detail cannot be
  /// expressed as a structured param (e.g. chain's "to neighbor" target).
  final String? note;

  /// Whether the subject in [params] (`who`) was DEFAULTED by the recognizer
  /// because the source line omitted it, rather than stated by the source. The
  /// caller propagates this to [Figure.assumedSubject] so the defaulted subject
  /// renders as a non-authoritative assumption, never as fabricated fact (#460).
  final bool assumedSubject;

  final bool forceCustom;
}

/// Resolves [text] to EXACTLY ONE canonical dancer-set token, or `null` when it
/// names none, names more than one, or carries any other word.
///
/// The strict "nothing left over" rule is what makes this safe to point at
/// source fragments a recognizer did not itself consume: a phrase we only
/// partly understand resolves to `null` rather than to its first dancer word.
/// Exposed for front-ends that must read a dancer out of source text the shared
/// grammar never sees — the CallersBox gate annotation (`(ones forward)`) is
/// stripped before `_normalize`, so its pre-recognizer resolves the dancer here
/// instead of duplicating [dancerWords].
///
/// Runs on POST-SCRUB text, so gendered terms have already become `role1`/
/// `role2` tokens. Never throws.
String? resolveDancerSetPhrase(String text) {
  final w = _normalize(text, null);
  if (w.isEmpty) return null;
  final token = _takeDancer(w);
  if (token == null) return null;
  _dropFiller(w);
  return w.isEmpty ? token : null;
}

/// Attempts to recognise [scrubbed] as one covered move using ONLY the shared,
/// source-neutral recognizers — no front-end pre-recognizers, so it can never
/// recurse back into a caller.
///
/// Exists for front-ends that must PRE-PROCESS a line and then delegate: the
/// CallersBox gate pre-recognizer lifts the `(ones forward)` annotation out
/// before `_normalize` would drop it, then hands the remainder here rather than
/// duplicating the gate grammar. [recognitionNormalize] is applied exactly as
/// `_normalize` would apply a front-end's own hook.
///
/// Returns `null` when no shared recognizer accounts for the whole line.
FigureMatch? recognizeSharedFigureLine(
  String scrubbed, {
  String Function(String)? recognitionNormalize,
}) {
  final words = _normalize(scrubbed, recognitionNormalize);
  if (words.isEmpty) return null;
  for (final recognizer in _recognizers) {
    final match = _runRecognizer(recognizer, words);
    if (match != null) {
      return FigureMatch(
        match.moveId,
        params: match.params,
        note: match.note,
        assumedSubject: match.assumedSubject,
      );
    }
  }
  return null;
}

/// Attempts to recognise [scrubbed] as one covered move. Returns `null` when no
/// recognizer accounts for the whole line (→ custom fallback).
_Match? _recognize(String scrubbed, FigureFrontEnd frontEnd) {
  // Source-specific pre-recognizers (supplied by the caller's front-end) run
  // FIRST and on the RAW scrubbed text, not the normalized word list: a move
  // whose structured payload lives INSIDE parentheses (the TCB hey pass list)
  // must read it before `_normalize`'s annotation strip removes it. The
  // canonical core carries none of these, so it stays source-neutral. Each is
  // highly specific (e.g. the hey decoder requires the `hey` anchor plus a fully
  // decodable pass list and rejects `dolphin hey`), so running them ahead of the
  // generic recognizers cannot shadow them.
  for (final pre in frontEnd.preRecognizers) {
    final m = pre(scrubbed);
    if (m != null) {
      return _Match(
        m.moveId,
        m.params,
        m.note,
        m.assumedSubject,
        m.forceCustom,
      );
    }
  }

  final words = _normalize(scrubbed, frontEnd.recognitionNormalize);
  if (words.isEmpty) return null;

  for (final recognizer in _recognizers) {
    final match = _runRecognizer(recognizer, words);
    if (match != null) return match;
  }
  return null;
}

/// Source spellings of the non-quarter amounts [_takeRotation]/[_takePlaces]
/// rounded during the CURRENT recognizer run, or `null` outside one.
///
/// Rounding changes the stated amount, so the source fraction must survive
/// (`prefer-custom`: a figure must not silently claim 1¾ where the source said
/// 1⅔). The takers return a bare number, so the spelling travels on this
/// side channel and [_runRecognizer] appends it to the match's note. When no
/// run is collecting, the takers do not round at all: an amount they could not
/// record is an amount they must not change.
List<String>? _roundedAmounts;

/// Runs [recognizer] on a copy of [words], collecting any amount it rounded
/// and folding the source spelling into the match's note (after the
/// recognizer's own note, per [combineFigureNotes]). Saves and restores the
/// collector so a nested parse cannot leak its amounts into this match.
_Match? _runRecognizer(_Recognizer recognizer, List<String> words) {
  final outer = _roundedAmounts;
  final rounded = <String>[];
  _roundedAmounts = rounded;
  try {
    final match = recognizer(List<String>.of(words));
    if (match == null || rounded.isEmpty) return match;
    return _Match(
      match.moveId,
      match.params,
      combineFigureNotes(match.note, rounded.join('; ')),
      match.assumedSubject,
      match.forceCustom,
    );
  } finally {
    _roundedAmounts = outer;
  }
}

/// Rounds the proper fraction [numerator]/[denominator] to whole quarter
/// turns, or returns `null` when it is already an exact quarter (the caller's
/// exact tables own those) or is not a proper fraction with a denominator in
/// 2..16.
///
/// Maintainer ruling: non-quarter rotations (⅓ ⅔ ⅛ ⅜ ⅝ ⅞, and the rarer ⅙/
/// 9/16) round to the NEAREST quarter rather than declining to custom.
/// Ties — every eighth sits exactly between two quarters — round HALF UP
/// (⅛→¼, ⅜→½, ⅝→¾, ⅞→1): one direction for every tie, and the direction in
/// which a stated nonzero amount can never become zero. For the same reason a
/// fraction below ⅛ (1/16, 1/9) rounds up to ¼ rather than down to nothing.
/// The result is 1..4 quarters; the caller records the source spelling so the
/// rounding is never silent. The denominator cap bounds untrusted import text
/// to amounts a caller actually writes (the corpus tops out at 16).
int? roundFractionToQuarters(int numerator, int denominator) {
  if (denominator < 2 || denominator > 16) return null;
  if (numerator < 1 || numerator >= denominator) return null;
  final scaled = numerator * 4;
  final remainder = scaled % denominator;
  if (remainder == 0) return null; // exact quarter: not a rounding
  var quarters = scaled ~/ denominator;
  if (remainder * 2 >= denominator) quarters++; // half up
  return quarters < 1 ? 1 : quarters;
}

final RegExp _slashFractionRe = RegExp(r'^([0-9]{1,2})/([0-9]{1,2})$');

/// [roundFractionToQuarters] for a single normalized `n/d` word, or `null`
/// when [token] is not a non-quarter fraction OR no recognizer run is
/// collecting rounded amounts (see [_roundedAmounts]).
int? _roundedQuarters(String token) {
  if (_roundedAmounts == null) return null;
  final m = _slashFractionRe.firstMatch(token);
  if (m == null) return null;
  return roundFractionToQuarters(int.parse(m[1]!), int.parse(m[2]!));
}

/// Records the source spelling of a rounded amount: `7/8`, or `1 & 2/3` for a
/// compound ([bridged] when the source joined them with `&`/`and`, which
/// `_normalize` has already folded to "and").
void _recordRounded(String fraction, {String? whole, bool bridged = false}) {
  final spelled = whole == null
      ? fraction
      : bridged
      ? '$whole & $fraction'
      : '$whole $fraction';
  _roundedAmounts?.add(spelled);
}

/// Lowercases, applies the front-end's optional recognition-only normalization
/// (e.g. the CallersBox `()`/`[]` annotation strip), reads `R&L` as right and
/// left (through), maps `&`→`and`, `thru`→`through` and `alle`→`allemande`,
/// folds the common unicode halves/quarters, strips surrounding punctuation,
/// splits into words, spells a bare side after a move ([_spellBareSides]) and
/// folds dancer numbers ([_foldDancerNumbers]).
///
/// [recognitionNormalize] affects RECOGNITION only: a structured match does NOT
/// retain whatever it removed, but the *custom fallback* runs on the
/// un-normalized scrubbed text, so a line that fails recognition keeps that
/// content verbatim in the custom figure (e.g. a TCB annotation survives).
List<String> _normalize(
  String text,
  String Function(String)? recognitionNormalize,
) {
  var s = text.toLowerCase();
  if (recognitionNormalize != null) s = recognitionNormalize(s);
  s = s
      // Caller's Companion's `R&L` is right and left through (maintainer
      // decision, #1975).
      .replaceAll(_rAndLThrough, ' right and left through ')
      .replaceAll(_rAndL, ' right and left ')
      .replaceAll('&', ' and ')
      .replaceAll('½', ' 1/2 ')
      .replaceAll('¼', ' 1/4 ')
      .replaceAll('¾', ' 3/4 ');
  final words = s
      .split(_wsRe)
      .map(_stripEdgePunct)
      .where((w) => w.isNotEmpty)
      .map((w) => w == 'thru' ? 'through' : w)
      .map((w) => w == 'alle' ? 'allemande' : w)
      .toList();
  _spellBareSides(words);
  _foldDancerNumbers(words);
  return words;
}

final RegExp _rAndL = RegExp(r'\br\s*&\s*l\b');
final RegExp _rAndLThrough = RegExp(r'\br\s*&\s*l\b(?!\s*(?:through|thru)\b)');

/// Spells a bare `l`/`r` as `left`/`right` straight after a move that takes a
/// direction, hand or shoulder (maintainer decision, #1975): `Circle L`,
/// `pull by R`, `pass L`, `pass by L` (#2591), `Slide L`, `Slice L`, `alle R`. The set of moves is
/// the author's reading of the maintainer's list: the shared reader has no
/// `cross` or `step` move, `loop` (a cast of 0 places, v41) is read only
/// with its side spelled out, as The Caller's Box always writes it outside a
/// circulate (whose readers take `l`/`r` themselves), and ContraDB's zig-zag
/// reads its own sides (`_zigZagSide`), so those words are not listed. Anywhere else a lone
/// letter stays as written, so a position note such as `(Rob R, Lar L)` is not
/// read as directions.
void _spellBareSides(List<String> w) {
  for (var i = 1; i < w.length; i++) {
    final side = switch (w[i]) {
      'l' => 'left',
      'r' => 'right',
      _ => null,
    };
    if (side == null) continue;
    final before = w[i - 1];
    final afterMove =
        _sideTakingMoves.contains(before) ||
        (before == 'by' &&
            i >= 2 &&
            (w[i - 2] == 'pull' || w[i - 2] == 'pass'));
    if (afterMove) w[i] = side;
  }
}

/// The move words a bare side directly after reads as a side (#1975).
const Set<String> _sideTakingMoves = {
  'circle',
  'pass',
  'slide',
  'slice',
  'allemande',
};

/// The neighbour words a following `0`–`4` folds onto, as `Neighbor 2` is the
/// same dancer as the `N2` tag (#1971).
const Set<String> _neighborWords = {
  'neighbor',
  'neighbors',
  'neighbour',
  'neighbours',
};

/// Whether the words from [at] are the fraction of a mixed number: `1/2`, or
/// `and 1/2` as `_normalize` leaves TCB's `1 & 1/2`.
bool _startsMixedNumber(List<String> w, int at) {
  if (at < w.length && w[at] == 'and') at++;
  return at < w.length && _slashFractionRe.hasMatch(w[at]);
}

/// A bare whole number, as a dancer number or an amount is written.
final RegExp _bareInteger = RegExp(r'^\d+$');

/// Reads a number written straight after a dancer word as part of the dancer,
/// never as an amount (#1971): `Neighbor 2 Do-si-do` is next neighbors, not a
/// do-si-do twice, and `Neighbor 1 allemande Left 3/4` turns ¾, not 1¾.
///
/// A neighbour word followed by `0`–`5` becomes the matching `n0`–`n5` tag
/// (`5` since taxonomy v41, #2907), so
/// both spellings resolve through the same [dancerWords] entry. Any other
/// `Corner 1`/`2`/`3` names a corner set (below). Any other number after a
/// dancer word (`Neighbor 6`, `Partner 2`, `Shadow 3`) or a corner word
/// (`Corner 5`) is marked with a leading `#`, which no recognizer reads, so the
/// line falls to custom (or into a prefix match's note) rather than lending
/// its number to an amount. A number that starts a mixed number is left alone: it is the amount
/// (`Gypsy partner 1 1/2`, `Allemande left neighbor 1½`).
void _foldDancerNumbers(List<String> w) {
  for (var i = 0; i + 1 < w.length; i++) {
    final number = w[i + 1];
    if (!_bareInteger.hasMatch(number)) continue;
    // A whole number starting a mixed number is an amount, not a dancer:
    // `Allemande left neighbor 1½` (`_normalize` splits `1½` into `1 1/2`).
    if (_startsMixedNumber(w, i + 2)) continue;
    if (_neighborWords.contains(w[i]) && number.length == 1) {
      final n = int.parse(number);
      if (n <= 5) {
        w[i] = 'n$n';
        w.removeAt(i + 1);
        continue;
      }
    }
    // Caller's Companion's numbered corners (maintainer decision, #1975):
    // Corner 1, 2 and 3 are The Caller's Box's C1, C2 and C3.
    if (w[i] == 'corner' && _numberedCorners.containsKey('#corner$number')) {
      w[i] = '#corner$number';
      w.removeAt(i + 1);
      continue;
    }
    if (dancerWords.containsKey(w[i]) || _cornerWords.contains(w[i])) {
      w[i + 1] = '#$number';
    }
  }
}

String _stripEdgePunct(String w) {
  var start = 0;
  var end = w.length;
  while (start < end && _isEdgePunct(w.codeUnitAt(start))) {
    start++;
  }
  while (end > start && _isEdgePunct(w.codeUnitAt(end - 1))) {
    end--;
  }
  return start == 0 && end == w.length ? w : w.substring(start, end);
}

// . , ; : !
bool _isEdgePunct(int c) =>
    c == 0x2E || c == 0x2C || c == 0x3B || c == 0x3A || c == 0x21;

/// Splits [t] on the FIRST top-level (bracket-depth-0, outside any `()`/`[]`)
/// whole-word match of [word], returning exactly two trimmed pieces
/// `[before, after]`, or `null` when [word] has no top-level match.
///
/// This is the word-boundary counterpart of `hasTopLevelSeparator`/
/// `_splitTopLevel` in `callersbox_figure_dialect.dart` (which match a
/// literal character run, e.g. `||`/`;`): a connective WORD — ContraDB's
/// `while`/`whiles` (#591, part of the #572 "meanwhile" epic) — needs a word
/// boundary rather than a literal-substring match, because `while` is itself
/// a substring of `whiles` and a naive literal split would cut `whiles`
/// mid-word. Shared here (rather than duplicating the bracket-depth scan a
/// third time) since both dialect files already import this module.
///
/// Only the FIRST top-level match splits — a two-sided line is what every
/// surveyed source phrasing produces (no dialect chains two "while"s in one
/// line), so this always yields exactly 2 pieces when it returns non-null,
/// which is exactly what [Figure.meanwhile] needs at minimum. `()`/`[]`
/// content is treated as opaque, so a connective word inside an annotation
/// is never treated as a clause boundary.
///
/// Linear in `t.length` (a single forward scan tracks bracket depth
/// incrementally alongside the match stream), NOT per-match — [t] is
/// untrusted import text (OWASP #591), and rescanning from the start of the
/// string for every match would be O(length × matches), a CPU-cost lever an
/// adversarial line with many repeated `while`/`whiles` occurrences could
/// pull.
List<String>? splitTopLevelOnWord(String t, RegExp word) {
  final matches = word.allMatches(t).iterator;
  if (!matches.moveNext()) return null;
  var depth = 0;
  for (var i = 0; i <= t.length; i++) {
    // `allMatches` yields matches in ascending, non-overlapping start order,
    // so once a match's start is behind the scan position it is resolved
    // and the iterator advances — each character and each match is visited
    // at most once.
    while (matches.current.start == i) {
      if (depth == 0) {
        final m = matches.current;
        return [t.substring(0, m.start).trim(), t.substring(m.end).trim()];
      }
      if (!matches.moveNext()) return null;
    }
    if (i == t.length) break;
    final c = t.codeUnitAt(i);
    if (c == 0x28 || c == 0x5B) {
      depth++;
    } else if ((c == 0x29 || c == 0x5D) && depth > 0) {
      depth--;
    }
  }
  return null;
}

// --- Shared token vocabularies ----------------------------------------------

// The dancer and filler vocabularies ([dancerWords], [fillerWords]) live in
// `taxonomy/dance_vocabulary.dart`, outside this layer, so other code can read
// a line with the same words.

// --- Small word-list helpers ------------------------------------------------

/// Removes all leading/embedded [fillerWords] in place.
void _dropFiller(List<String> w) => w.removeWhere(fillerWords.contains);

/// Removes the first occurrence of the consecutive [phrase] found anywhere in
/// [w] and returns true; returns false (leaving [w] untouched) if absent.
bool _consumePhrase(List<String> w, List<String> phrase) {
  for (var i = 0; i + phrase.length <= w.length; i++) {
    var hit = true;
    for (var j = 0; j < phrase.length; j++) {
      if (w[i + j] != phrase[j]) {
        hit = false;
        break;
      }
    }
    if (hit) {
      w.removeRange(i, i + phrase.length);
      return true;
    }
  }
  return false;
}

/// Removes and returns the first dancer-set word found, or null.
String? _takeDancer(List<String> w) {
  for (var i = 0; i < w.length; i++) {
    // "Same-role neighbor" is ONE dancer set (`sameRoles`). Read the pair
    // before the plain lookup, which would otherwise take "neighbor" alone and
    // misreport the pairing as `neighbors`.
    if (_isSameRolePair(w, i)) {
      w.removeRange(i, i + 2);
      return 'sameRoles';
    }
    if (_takeNamedDancerAt(w, i) case final named?) return named;
    final token = dancerWords[w[i]];
    if (token != null) {
      final raw = w.removeAt(i);
      // TCB pairs the N-prefix with a redundant "neighbor(s)" word
      // ("N2 neighbor"); drop it so the pair reads as one dancer set rather
      // than leaving "neighbor" as unexplained leftover → custom.
      if (raw.length == 2 &&
          raw.startsWith('n') &&
          i < w.length &&
          (w[i] == 'neighbor' || w[i] == 'neighbors')) {
        w.removeAt(i);
      }
      // TCB pairs the P-prefix with a redundant "partner(s)" word
      // ("P2 partner swing"); drop it for the same reason.
      if (_pSeriesCodes.contains(raw) &&
          i < w.length &&
          (w[i] == 'partner' || w[i] == 'partners')) {
        w.removeAt(i);
      }
      // TCB pairs the S-prefix with a redundant "shadow(s)" word
      // ("S2 shadow swing"); drop it for the same reason.
      if (_sSeriesCodes.contains(raw) &&
          i < w.length &&
          (w[i] == 'shadow' || w[i] == 'shadows')) {
        w.removeAt(i);
      }
      return token;
    }
  }
  return null;
}

/// Whether `w[i]`, `w[i + 1]` is a [sameRoleQualifiers] word followed by
/// `neighbor`/`neighbors` — the two-word name of the `sameRoles` set.
bool _isSameRolePair(List<String> w, int i) =>
    i + 1 < w.length &&
    sameRoleQualifiers.contains(w[i]) &&
    (w[i + 1] == 'neighbor' || w[i + 1] == 'neighbors');

/// Removes and returns the dancer set Caller's Companion names at `w[i]`, or
/// null (#1975): "New Neighbor" is the next neighbors, and "Corner" the first
/// corners ("1st"/"2nd"/"3rd", "first"/"second"/"third" corner name each one,
/// and [_foldDancerNumbers] has read "Corner 1"/"2"/"3"). A bare plural ("the
/// corners") may mean both corners in turn, so only the singular is read.
/// "Opposite(s)" is the opposites, unless it describes a role, side,
/// direction, way or hand ("opposite role pull by L"). These are maintainer
/// decisions, except "3rd"/"third", the author's extension of the ordinals.
///
/// It also reads the names the figure display writes (#2121): the neighbour,
/// partner and shadow series ([seriesDancer]), `same roles`, `centers`, and
/// `first`/`second` (and, from v39, `third`/`fourth`) before a role word.
/// Those are the implementing author's call, so that a figure reads back from
/// its own displayed text. Since v40 it also reads The Caller's Box's role
/// word before a couple number (`role2 one`, from "Woman one"), which the
/// display never writes: the maintainer's ruling ([_singleDancers]). It
/// reads The Caller's Box's `Center people` as `centers`, which the display
/// never writes either: #2893's acceptance criterion, proposed by the
/// implementing agent. Since v41 it reads The Caller's Box's `opposite
/// neighbor` (through [seriesDancer], ahead of the bare `opposite`) and its
/// `trail buddy` by the dance's formation (#2907, the maintainer's rulings).
String? _takeNamedDancerAt(List<String> w, int i) {
  final word = w[i];
  final next = i + 1 < w.length ? w[i + 1] : null;
  if (word == 'new' && _neighborWords.contains(next)) {
    w.removeRange(i, i + 2);
    return 'nextNeighbors';
  }
  // The display's series names: `prev neighbor`, `third partner`, `second
  // shadow` (#2121).
  if (seriesDancer(word, next) case final series?) {
    w.removeRange(i, i + 2);
    return series;
  }
  // The Caller's Box's trail buddy (`Trail buddy`, `Trail-buddy`), which
  // names a different dancer by the dance's formation (v41, #2907, the
  // maintainer's ruling; [trailBuddyDancerSet]). With no formation to read it
  // in, the words are left as they are and the line stays as written.
  final trailWords = word == 'trail' && _trailBuddyNouns.contains(next)
      ? 2
      : word.startsWith('trail-') &&
            _trailBuddyNouns.contains(word.substring('trail-'.length))
      ? 1
      : 0;
  if (trailWords > 0) {
    if (trailBuddyDancerSet() case final trail?) {
      w.removeRange(i, i + trailWords);
      return trail;
    }
    return null;
  }
  // The display's names for the same-role pairs, the centres and one dancer
  // (`same roles`, `centers`, `first lark`, which arrives as `first role1`),
  // as the ContraDB reader reads them (`contradbRenderedSubjectEntries`,
  // #2121).
  if (word == 'same' && next == 'roles') {
    w.removeRange(i, i + 2);
    return 'sameRoles';
  }
  if (word == 'centers') {
    w.removeAt(i);
    return 'centers';
  }
  // The Caller's Box's name for the same group: `Center people` (#2893).
  if (word == 'center' && next == 'people') {
    w.removeRange(i, i + 2);
    return 'centers';
  }
  if (_singleDancers[(word, next)] case final dancer?) {
    w.removeRange(i, i + 2);
    return dancer;
  }
  if (_numberedCorners[word] case final corners?) {
    w.removeAt(i);
    return corners;
  }
  if ((word == 'opposite' || word == 'opposites') &&
      !_oppositeDescribes.contains(next)) {
    w.removeAt(i);
    return 'opposites';
  }
  if (_cornerOrdinals[word] case final corners?
      when _cornerWords.contains(next)) {
    w.removeRange(i, i + 2);
    return corners;
  }
  if (word == 'corner') {
    w.removeAt(i);
    return 'firstCorners';
  }
  return null;
}

/// The nouns after `trail` that name The Caller's Box's trail buddy.
const Set<String> _trailBuddyNouns = {'buddy', 'buddies'};

/// The corner words, which are not [dancerWords] keys: [_takeNamedDancerAt]
/// reads them. [_foldDancerNumbers] folds `Corner 1`/`2`/`3` into a
/// [_numberedCorners] mark and marks any other number after one, as
/// `Corner 5 swing` names a numbered corner, not a swing five times.
const Set<String> _cornerWords = {'corner', 'corners'};

const Map<String, String> _cornerOrdinals = {
  'first': 'firstCorners',
  '1st': 'firstCorners',
  'second': 'secondCorners',
  '2nd': 'secondCorners',
  'third': 'thirdCorners',
  '3rd': 'thirdCorners',
};

/// The marks [_foldDancerNumbers] leaves for "Corner 1"/"2"/"3", which no
/// other reader takes, and the dancer sets they name.
const Map<String, String> _numberedCorners = {
  '#corner1': 'firstCorners',
  '#corner2': 'opposites',
  '#corner3': 'thirdCorners',
};

/// One dancer of one couple, as the display names them once a role word is
/// canonical (`first lark` → `first role1`), and since v40 as The Caller's Box
/// names them after its scrub (`Woman one` → `role2 one`).
const Map<(String, String?), String> _singleDancers = {
  ('first', 'role1'): 'onesRole1',
  ('first', 'role2'): 'onesRole2',
  ('second', 'role1'): 'twosRole1',
  ('second', 'role2'): 'twosRole2',
  ('third', 'role1'): 'threesRole1',
  ('third', 'role2'): 'threesRole2',
  ('fourth', 'role1'): 'foursRole1',
  ('fourth', 'role2'): 'foursRole2',
  // The Caller's Box names one dancer by role and couple number, "Woman one"
  // or "Man three", which the import scrub turns into `role2 one` and
  // `role1 three`: the same dancers (v40, the maintainer's ruling).
  ('role1', 'one'): 'onesRole1',
  ('role2', 'one'): 'onesRole2',
  ('role1', 'two'): 'twosRole1',
  ('role2', 'two'): 'twosRole2',
  ('role1', 'three'): 'threesRole1',
  ('role2', 'three'): 'threesRole2',
  ('role1', 'four'): 'foursRole1',
  ('role2', 'four'): 'foursRole2',
};

/// The words after which "opposite" describes something rather than naming the
/// opposites (maintainer decision, #1975; the plurals are the author's). Today
/// the described word is never read, so such a line stays text even without
/// this; it keeps a recognizer that tolerated a leftover word from reading
/// "opposite role" as the opposites.
const Set<String> _oppositeDescribes = {
  'role',
  'roles',
  'side',
  'sides',
  'direction',
  'directions',
  'way',
  'ways',
  'hand',
  'hands',
};

/// Like [_takeDancer] but ONLY matches a dancer set at the FRONT of [w].
/// Recognizers whose grammar requires a *leading* dancer ("Ones turn contra
/// corners", "Men give-and-take partner") use this so an unattested word order
/// where the dancer appears later in the line (e.g. "turn contra corners ones")
/// is NOT structured — it falls through to custom instead.
String? _takeLeadingDancer(List<String> w) {
  if (w.isEmpty) return null;
  // Mirror _takeDancer's "same-role neighbor" pair.
  if (_isSameRolePair(w, 0)) {
    w.removeRange(0, 2);
    return 'sameRoles';
  }
  if (_takeNamedDancerAt(w, 0) case final named?) return named;
  final token = dancerWords[w[0]];
  if (token == null) return null;
  final raw = w.removeAt(0);
  // Mirror _takeDancer's "N2 neighbor" pair absorption for the leading slot.
  if (raw.length == 2 &&
      raw.startsWith('n') &&
      w.isNotEmpty &&
      (w[0] == 'neighbor' || w[0] == 'neighbors')) {
    w.removeAt(0);
  }
  // Mirror _takeDancer's "P2 partner" pair absorption for the leading slot.
  if (_pSeriesCodes.contains(raw) &&
      w.isNotEmpty &&
      (w[0] == 'partner' || w[0] == 'partners')) {
    w.removeAt(0);
  }
  // Mirror _takeDancer's "S2 shadow" pair absorption for the leading slot.
  if (_sSeriesCodes.contains(raw) &&
      w.isNotEmpty &&
      (w[0] == 'shadow' || w[0] == 'shadows')) {
    w.removeAt(0);
  }
  return token;
}

/// Removes and returns the first `left`/`right` word found, or null.
String? _takeSide(List<String> w) {
  for (var i = 0; i < w.length; i++) {
    if (w[i] == 'left' || w[i] == 'right') {
      final side = w.removeAt(i);
      return side;
    }
  }
  return null;
}

/// What a line says of a mirror figure (taxonomy v41, #2829): whether it
/// holds the word `mirror`, and the pair that splits the other, from a
/// `<pair> split <pair>` (canonical text's ", ones split twos"; The Caller's
/// Box's `(ones split twos)` is read by its own front-end). [declines] when
/// the split names pairs that are not each other's inverse
/// ([invertPairDancerSet]; `ones split threes`), or a split with no mirror:
/// the split pair is derived from the center, never stored, so such a line
/// stays a figure of its own text. Takes its words out of [w].
({bool mirror, String? center, bool declines}) _takeMirror(List<String> w) {
  String? center;
  var declines = false;
  final at = w.indexOf('split');
  if (at > 0 && at + 1 < w.length) {
    // Each pair may take more than one word (`first corners`): the longest
    // run of up to three words on each side that is wholly one dancer set.
    ({String token, int length})? pairAt(int from, int to) {
      for (var length = 3; length >= 1; length--) {
        final start = to < 0 ? from - length : from;
        final end = to < 0 ? from : from + length;
        if (start < 0 || end > w.length) continue;
        final words = w.sublist(start, end);
        final token = _takeDancer(words);
        if (token != null && words.isEmpty) {
          return (token: token, length: length);
        }
      }
      return null;
    }

    final first = pairAt(at, -1);
    final second = pairAt(at + 1, 1);
    if (first != null && second != null) {
      w.removeRange(at - first.length, at + 1 + second.length);
      if (invertPairDancerSet(first.token) == second.token) {
        center = first.token;
      } else {
        declines = true;
      }
    }
  }
  final mirror = _consumePhrase(w, [mirrorSide]);
  return (
    mirror: mirror,
    center: center,
    declines: declines || (center != null && !mirror),
  );
}

/// Removes and returns the side of the first stated hand, or null: a
/// hyphenated `left-hand`/`right-hand` token (one word after [_normalize]),
/// else a spaced `left hand`/`right hand` pair, else a bare side
/// ([_takeSide]). Any second side word stays in [w], so a contradictory line
/// (`right-hand star left`) is left over and declines to custom.
String? _takeHand(List<String> w) => _takeStatedHand(w) ?? _takeSide(w);

/// [_takeHand] without the bare-side fallback: only a hyphenated
/// `left-hand`/`right-hand` token or a spaced `left hand`/`right hand` pair.
String? _takeStatedHand(List<String> w) {
  for (var i = 0; i < w.length; i++) {
    if (w[i] == 'left-hand' || w[i] == 'right-hand') {
      return w.removeAt(i) == 'left-hand' ? 'left' : 'right';
    }
  }
  for (var i = 0; i + 1 < w.length; i++) {
    if ((w[i] == 'left' || w[i] == 'right') && w[i + 1] == 'hand') {
      final side = w[i];
      w.removeRange(i, i + 2);
      return side;
    }
  }
  return null;
}

/// TCB N-prefix neighbor tags (`N0`..`N5`; `N5` since taxonomy v41, #2907). Used to absorb a trailing numeric
/// neighbor qualifier ("with neighbor N2", "chain to neighbor N2") that would
/// otherwise be left over and force the custom fallback.
const Set<String> _neighborNumbers = {'n0', 'n1', 'n2', 'n3', 'n4', 'n5'};

/// TCB P-prefix partner tags that have taxonomy tokens (`P`/`P0`–`P5`; taxonomy
/// v24, issue #732). Used to identify the subset of [dancerWords] keys whose
/// "P2 partner" pair absorption should fire — membership is a taxonomy fact, not
/// a spelling heuristic. `partner` and `partners` also start with `p` in
/// [dancerWords] but must NOT trigger the absorption.
const Set<String> _pSeriesCodes = {'p', 'p0', 'p1', 'p2', 'p3', 'p4', 'p5'};

/// TCB S-prefix shadow tags that have a [dancerWords] entry (`S1`, `S-1`,
/// `S2`), whose "S2 shadow" pair absorption mirrors the N- and P-prefix ones.
/// `shadow` and `shadows` are [dancerWords] keys too but must NOT absorb a
/// following word.
const Set<String> _sSeriesCodes = {'s1', 's-1', 's2'};

/// Removes the first [_neighborNumbers] token from [w] and returns it, or null.
String? _takeNeighborNumber(List<String> w) {
  for (var i = 0; i < w.length; i++) {
    if (_neighborNumbers.contains(w[i])) return w.removeAt(i);
  }
  return null;
}

/// Takes a TCB relationship target, resolving an N-tag written in EITHER word
/// order. [_takeDancer] already absorbs the prefix form ("N2 neighbor butterfly
/// whirl clockwise"); TCB also writes the SUFFIX form ("Mad robin clockwise
/// around neighbor N2"), where a plain [_takeDancer] would match "neighbor"
/// first and resolve the very same relationship to `neighbors` instead of
/// `nextNeighbors`. Scanning for the `neighbor(s) N<i>` pair first makes both
/// orders agree. Falls back to [_takeDancer] when no such pair is present.
String? _takeRelationship(List<String> w) {
  for (var i = 0; i + 1 < w.length; i++) {
    if ((w[i] == 'neighbor' || w[i] == 'neighbors') &&
        _neighborNumbers.contains(w[i + 1])) {
      final tag = w[i + 1];
      w.removeRange(i, i + 2);
      return dancerWords[tag];
    }
  }
  return _takeDancer(w);
}

/// Removes a rotation-direction word from anywhere in [w] and returns the
/// canonical `clockwise`/`counterclockwise` token, or null when the line states
/// none. The one spin-direction reader: every recognizer that reads a spin word
/// goes through it (directly, via [_takeGateDirection], or via
/// [_takeSpinDirectionPhrase], which shares its spelling table) so they all
/// accept the same spellings.
///
/// The counter-forms are tested FIRST: `_consumePhrase(['clockwise'])` would
/// otherwise match the second half of a two-token "counter clockwise" and leave
/// a stray "counter" behind, inverting the direction (the recognizer would then
/// reject the line for leftover text — safe, but needlessly lossy).
///
/// Accepted counter-forms: `counterclockwise`, `counter clockwise`,
/// `counter-clockwise`, `anticlockwise`, `anti-clockwise`, `anti clockwise`,
/// `ccw`; clockwise forms: `clockwise`, `cw`. [_takeGateDirection] wraps this
/// reader and additionally admits TCB's gate-only `mirror` value.
String? _takeSpinDirection(List<String> w) => _takeSpinDirectionPhrase(w)?.$1;

/// The spellings [_takeSpinDirection] accepts, in the order it tries them
/// (counter-forms first — see there), each with its canonical token.
const List<(List<String>, String)> _spinDirectionPhrases = [
  (['counterclockwise'], 'counterclockwise'),
  (['counter', 'clockwise'], 'counterclockwise'),
  (['counter-clockwise'], 'counterclockwise'),
  (['anticlockwise'], 'counterclockwise'),
  (['anti-clockwise'], 'counterclockwise'),
  (['anti', 'clockwise'], 'counterclockwise'),
  (['ccw'], 'counterclockwise'),
  (['clockwise'], 'clockwise'),
  (['cw'], 'clockwise'),
];

/// [_takeSpinDirection], also returning the words the line actually wrote
/// (`cw`, `counter clockwise`, …) as the record's second field. A move with no
/// direction param (`two_hand_turn`) keeps those source words as its note, so
/// the line's own spelling survives rather than a canonical rewrite of it.
(String, String)? _takeSpinDirectionPhrase(List<String> w) {
  for (final (phrase, canonical) in _spinDirectionPhrases) {
    if (_consumePhrase(w, phrase)) return (canonical, phrase.join(' '));
  }
  return null;
}

/// Whether the consecutive [phrase] occurs anywhere in [w], WITHOUT consuming.
bool _hasPhrase(List<String> w, List<String> phrase) =>
    _phraseIndex(w, phrase) != -1;

/// Index of the first occurrence of the consecutive [phrase] in [w], or -1.
/// Does NOT consume. Recognizers use this when a later clause's position must
/// be checked RELATIVE to an anchor phrase before anything is removed.
int _phraseIndex(List<String> w, List<String> phrase) {
  for (var i = 0; i + phrase.length <= w.length; i++) {
    var hit = true;
    for (var j = 0; j < phrase.length; j++) {
      if (w[i + j] != phrase[j]) {
        hit = false;
        break;
      }
    }
    if (hit) return i;
  }
  return -1;
}

/// Consumes a LEADING "on [the] left/right diagonal" clause (TCB writes it as a
/// prefix, e.g. "On left diagonal, ladies chain to neighbor"; the comma is
/// stripped by `_normalize`) and returns the canonical `where` value
/// `leftDiagonal`/`rightDiagonal`, or null when absent. Only fires at the FRONT
/// so the "left" in "on left diagonal" is never confused with a later figure
/// token (e.g. the "left" of "right and left through").
String? _takeDiagonal(List<String> w) {
  if (w.isEmpty || w[0] != 'on') return null;
  var i = 1;
  if (i < w.length && w[i] == 'the') i++;
  if (i + 1 < w.length &&
      (w[i] == 'left' || w[i] == 'right') &&
      w[i + 1] == 'diagonal') {
    final side = w[i];
    w.removeRange(0, i + 2);
    return side == 'left' ? 'leftDiagonal' : 'rightDiagonal';
  }
  return null;
}

/// Recognises a rotation amount (allemande/do si do/shoulder round `travel`).
/// Consumes the token(s) and returns turns in 0.25..2.5, or null if none.
///
/// A non-quarter fraction (`2/3`, `7/8`, `1 & 5/8`) is rounded to the nearest
/// quarter by [roundFractionToQuarters] and its source spelling is recorded
/// via [_recordRounded], so it reaches the figure's note.
double? _takeRotation(List<String> w) {
  const single = {
    'once': 1.0,
    '1x': 1.0,
    '1': 1.0,
    'twice': 2.0,
    '2x': 2.0,
    '2': 2.0,
    '1/4': 0.25,
    '1/2': 0.5,
    '3/4': 0.75,
    // Decimal turn counts, as Caller's Companion libraries write them (#1971).
    '0.25': 0.25,
    '0.5': 0.5,
    '0.75': 0.75,
    '1.0': 1.0,
    '1.25': 1.25,
    '1.5': 1.5,
    '1.75': 1.75,
    '2.0': 2.0,
    '2.5': 2.5,
    // Hyphenated mixed numbers (#1971).
    '1-1/4': 1.25,
    '1-1/2': 1.5,
    '1-3/4': 1.75,
    '2-1/2': 2.5,
  };
  for (var i = 0; i < w.length; i++) {
    // Two-token compound forms: "1 1/2" / "1 1/4" / "1 3/4" and "2 1/2"
    // (`_normalize` folds `½` to " 1/2 ", so "2½" arrives here the same way),
    // plus rounded non-quarter fractions ("1 & 2/3" → 1.75, "2 & 1/8" → 2.25).
    // A total beyond the 2.5 domain cap (2¾, or 2⅞ rounding to 3) declines the
    // whole rotation rather than read "2" and leave the fraction as unexplained
    // leftover — the line falls to custom either way, but without a
    // half-consumed amount.
    if (i + 1 < w.length && (w[i] == '1' || w[i] == '2')) {
      const fraction = {'1/4': 0.25, '1/2': 0.5, '3/4': 0.75};
      final whole = w[i] == '1' ? 1.0 : 2.0;
      // Three-token "1 and 1/2" form: TCB writes "1 & 1/2" and `_normalize`
      // maps `&`→"and", so bridge the intervening "and".
      var j = i + 1;
      final bridged = w[j] == 'and' && j + 1 < w.length;
      if (bridged) j++;
      final exact = fraction[w[j]];
      final rounded = exact == null ? _roundedQuarters(w[j]) : null;
      final frac = exact ?? (rounded == null ? null : rounded / 4);
      if (frac != null) {
        if (whole + frac > 2.5) return null;
        if (rounded != null) {
          _recordRounded(w[j], whole: w[i], bridged: bridged);
        }
        w.removeRange(i, j + 1);
        return whole + frac;
      }
    }
    final v = single[w[i]];
    if (v != null) {
      w.removeAt(i);
      return v;
    }
    final rounded = _roundedQuarters(w[i]);
    if (rounded != null) {
      _recordRounded(w[i]);
      w.removeAt(i);
      return rounded / 4;
    }
  }
  return null;
}

/// Recognises circle/star travel and returns a `places` count (1..10), or null.
/// Handles `N places`, quarter fractions (non-quarter ones rounded to the
/// nearest quarter, see [roundFractionToQuarters]), and
/// "once"/"all the way"/"halfway".
int? _takePlaces(List<String> w) {
  // "N places" (or "N place").
  for (var i = 0; i + 1 < w.length; i++) {
    if (w[i + 1] == 'places' || w[i + 1] == 'place') {
      final n = int.tryParse(w[i]);
      if (n != null && n >= 1 && n <= 10) {
        w.removeRange(i, i + 2);
        return n;
      }
    }
  }
  // Compound "N & 1/4|1/2|3/4" turn amount (TCB writes "1 & 1/2"; `_normalize`
  // maps `&`→"and"). `places` is an integer quarter-count (a full turn is 4),
  // so places = N*4 + fractionPlaces. A non-quarter fraction ("1 & 1/8",
  // "1 & 2/3") has no integer place of its own: per the maintainer's ruling it
  // is rounded to the nearest quarter by [roundFractionToQuarters], and the
  // source spelling is recorded via [_recordRounded] so it reaches the note.
  const quarterPlaces = {'1/4': 1, '2/4': 2, '1/2': 2, '3/4': 3};
  for (var i = 0; i + 1 < w.length; i++) {
    final whole = int.tryParse(w[i]);
    if (whole == null || whole < 1) continue;
    // Bridge the "and" that `_normalize` leaves between whole and fraction.
    final bridged = w[i + 1] == 'and';
    final fracIdx = bridged ? i + 2 : i + 1;
    if (fracIdx >= w.length) continue;
    final exact = quarterPlaces[w[fracIdx]];
    final rounded = exact == null ? _roundedQuarters(w[fracIdx]) : null;
    final frac = exact ?? rounded;
    if (frac == null) continue;
    final places = whole * 4 + frac;
    if (places < 1 || places > 10) continue;
    if (rounded != null) {
      _recordRounded(w[fracIdx], whole: w[i], bridged: bridged);
    }
    var end = fracIdx + 1;
    if (end < w.length && (w[end] == 'places' || w[end] == 'place')) end++;
    w.removeRange(i, end);
    return places;
  }
  const byToken = {
    '1/4': 1,
    '2/4': 2,
    '1/2': 2,
    '3/4': 3,
    '4/4': 4,
    // More than a full turn written as quarters ("Circle left 5/4", #1971).
    '5/4': 5,
    '6/4': 6,
    '7/4': 7,
    '8/4': 8,
    '9/4': 9,
    '10/4': 10,
    // Decimal turns, as Caller's Companion libraries write them (#1971).
    '0.25': 1,
    '0.5': 2,
    '0.75': 3,
    '1.0': 4,
    '1.25': 5,
    '1.5': 6,
    '1.75': 7,
    '2.0': 8,
    'once': 4,
    '1x': 4,
    '1': 4,
    'full': 4,
    'round': 4,
    'halfway': 2,
    'half': 2,
    'twice': 8,
    '2x': 8,
  };
  for (var i = 0; i < w.length; i++) {
    final v = byToken[w[i]];
    if (v != null) {
      w.removeAt(i);
      return v;
    }
    // A bare non-quarter fraction ("7/8" → 4, "2/3" → 3), rounded as above.
    final rounded = _roundedQuarters(w[i]);
    if (rounded != null) {
      _recordRounded(w[i]);
      w.removeAt(i);
      return rounded;
    }
  }
  // "all the way" / "all the way around" / bare "all around".
  if (_consumePhrase(w, ['all', 'the', 'way']) || _consumePhrase(w, ['all'])) {
    _consumePhrase(w, ['around']);
    return 4;
  }
  return null;
}

// --- Per-move recognizers ----------------------------------------------------
//
// Each recognizer works on a mutable copy of the word list, consuming the
// tokens it understands. It returns a [_Match] ONLY when the list is empty
// afterwards (the whole line is accounted for); otherwise it returns null and
// the next recognizer — or the custom fallback — takes over.

typedef _Recognizer = _Match? Function(List<String> words);

final List<_Recognizer> _recognizers = [
  _swing,
  _petronella,
  _balanceTheRing,
  _balanceAndSlide,
  _balance,
  _shoulderRound,
  _allemande,
  _twoHandTurn,
  _doSiDo,
  _revolvingDoor,
  _boxTheGnat,
  _boxCirculate,
  _circle,
  // Must precede _starPromenade / _star so the shared "star" lead phrase
  // resolves "star through" to this move before the bare-star recognizers.
  _starThrough,
  // _facingStar leads with the distinct phrase "facing star" (not "star …"), so
  // it is not affected by the bare-star ordering below; it is grouped with the
  // star family here purely for locality.
  _facingStar,
  // Must precede _star so the shared "star" lead phrase resolves to the more
  // specific "star promenade" move before the bare-star recognizer.
  _starPromenade,
  _star,
  // Taxonomy v41 (#2950): anchors on `grand chain` or `grand <role> chain`,
  // which `_chain` never reads (its `chain` must lead the rest of the line),
  // so its place here is for locality.
  _grandChain,
  _chain,
  // Taxonomy v23: TCB's standalone `courtesy turn`. Anchors on the two-word
  // `courtesy turn` phrase, which no other recognizer consumes, so its position
  // here is for locality (next to `chain`, its choreographic neighbour) rather
  // than correctness. Conservative — any leftover token declines to custom,
  // which is what keeps every chain-embedded courtesy turn whole-custom.
  _courtesyTurn,
  _rightLeftThrough,
  // Order among these three is not correctness-critical: each recognizer runs on
  // its own copy of the word list, and "pass the ocean" contains no "through" so
  // _passThrough never matches (or partially consumes) it. They are placed
  // together here purely for locality. _formShortWaves sits between the two
  // "pass …" recognizers and is independent of both (its lead word is "form",
  // or Caller's Companion's "make", #1975).
  _passTheOcean,
  _formShortWaves,
  // Long-wave forms lead with "form … long wave(s)"; the "long" token keeps
  // them disjoint from `_formShortWaves` ("form a wave" / "form short wave"),
  // so relative order is not correctness-critical.
  _formLongWave,
  _passThrough,
  // #733: TCB's "Walk forward to <dancer>" → the same `pass_through` move.
  // Leading-anchored on "walk forward to", a phrase no other recognizer
  // consumes, so its position here is for locality (next to `_passThrough`,
  // the move it resolves to) rather than correctness.
  _walkForwardTo,
  _promenade,
  _shift,
  _longLines,
  _slice,
  _turnAlone,
  _turnAsCouples,
  // Taxonomy v40 (#770): `hand cast` (an alias of `gate`) and `cast`. Each
  // anchors on the word `cast`, which no other recognizer consumes; `_cast`
  // steps aside for `hand cast`, so their relative order is not
  // correctness-critical either.
  _handCast,
  _cast,
  _loop,
  _contraCorners,
  _giveAndTake,
  _poussette,
  // Issue #295: standalone `orbit` (TCB "Men orbit clockwise 1/2"). A distinct
  // anchor word ("orbit"), so it neither shadows nor is shadowed by any other
  // recognizer. Conservative: the rotation direction and amount must both be
  // stated (never defaulted), so a bare "orbit" degrades to a custom figure.
  // With this in place the TCB `||` and ContraDB `while` fan-outs represent the
  // combined "X allemande while Y orbits" as meanwhile[allemande, orbit].
  _orbit,
  // Issue #295: TCB's `mad robin` and `butterfly whirl`. Each anchors on a
  // distinct multi-word lead phrase ("mad robin" / "butterfly whirl") that no
  // other recognizer consumes, so they neither shadow nor are shadowed. Both
  // require the direction TCB always states, so a bare "mad robin" or
  // "butterfly whirl" (ContraDB's own phrasing) still degrades to custom here —
  // ContraDB lines are recognized by `contradb_figure_dialect.dart` instead.
  _madRobin,
  _butterflyWhirl,
  // Free-text phrasing "half hey, ladies start by the right", and Caller's
  // Companion's "Half Hey, Robins start right shoulder" (#1975): anchors on the
  // `hey` word plus a `start (by)` clause that no other recognizer consumes.
  _heyStartBy,
  // `circular_hey` (taxonomy v36): the renderer's own sentence, "3/4 circular
  // hey, neighbors pass right across", and its "square hey" alias.
  _circularHey,
  // Additive TCB-attested moves (issue #553, Gap 1). Each is conservative
  // (leftover token → null → custom) and anchors on a distinct lead phrase, so
  // none shadows or is shadowed by the recognizers above.
  _rollAway,
  _crossTrails,
  _figure8,
  // "Men/Women/Neighbor trade" and "trade by [the] left/right [shoulder]"
  // (issue #945) → pass_by (the pair change places). Still excludes
  // "trade the wave"/"trade the line" internally, which corpus evidence shows
  // are distinct whole-wave/whole-line constructions, not a pass by.
  _tradePassBy,
  // "Men pass left" / "Women cross by right" → pass_by (who + shoulder). Placed
  // after the "pass …" family (_passTheOcean/_passThrough) and _crossTrails; it
  // requires an explicit side and empty leftover, so it declines "pass through",
  // "pass the ocean", and "cross trail through" and never shadows them.
  _passCrossBy,
  // "[who] pass by [side [shoulders]] [direction]" (#2591), the direction as
  // the display words it: the move named, so the side is optional; the words
  // must come in that order with nothing else, so it claims no line the
  // recognizers above read.
  _passByNamed,
  // The unified gate (taxonomy v22; was `rotation_gate`, issue #294). Structures
  // ONLY a gate line that fully resolves to (pair, direction, travel) — the TCB
  // shape. The ContraDB shape (`<who> gate <whom> to face <dir>`) is handled by
  // the ContraDB dialect's own `_gate`, which fills different slots on the same
  // move. Anything that doesn't resolve stays custom; the ending facing is never
  // parsed here and never derived (see gate_facing.dart).
  _gate,
  _californiaTwirl,
  // Anchors on the exact four-word `<pair> arch <other pair> dive` shape, which
  // no other recognizer consumes.
  _archAndDive,
  _weaveTheLine,
  // Anchors on `veer` followed straight by its side, which no other
  // recognizer consumes.
  _veer,
  _squareThrough,
  _pullBy,
  // Appended at the lowest precedence. End placement is safe because these
  // recognisers are conservative (any leftover token → null → custom) and no
  // earlier recogniser consumes their move anchors (`rory`/`o'more`, `hall`);
  // a leading dancer set alone (e.g. "Ones …", "Everyone …") never triggers an
  // earlier recogniser either, so they neither shadow nor are shadowed. They
  // emit only what a single line states, and set the neutral value for the
  // cross-line params (`balance: false` on rory, `ender: 'none'` on the halls)
  // EXPLICITLY — the CallersBox cross-line merge fills the real value later.
  _roryOMore,
  _downTheHall,
  _upTheHall,
];

_Match? _swing(List<String> w) {
  final who = _takeDancer(w);
  String prefix = 'none';
  if (_consumePhrase(w, ['balance', 'and'])) {
    prefix = 'balance';
  } else if (_consumePhrase(w, ['meltdown'])) {
    prefix = 'meltdown';
  }
  if (!_consumePhrase(w, ['swing'])) return null;
  final who2 = who ?? _takeDancer(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(
    'swing',
    {'who': who2 ?? 'partners', if (prefix != 'none') 'prefix': prefix},
    null,
    who2 == null,
  );
}

_Match? _petronella(List<String> w) {
  // A ring balance followed by a spin to the right is the petronella, balance
  // included (#1975): Caller's Companion's "Ring balance, spin to the right".
  if (_isRingBalanceThenSpinRight(w)) {
    return const _Match('petronella', {'balance': true});
  }
  // Optional "balance and", opening the line. The flag is written both ways:
  // a line that states no balance has none, though the flag's default is
  // true, so an import never shows a balance its source did not give. A
  // dancer before the balance (`Neighbor balance & petronella`) is the
  // balance's, not the petronella's, so such a line is not read here.
  final balance = _consumeLeading(w, ['balance', 'and']);
  // Contra v41: The Caller's Box's `Partner two-person petronella turn`,
  // `Ones reverse petronella turn` and `Petronella turn 2 places around
  // ring`, and the app's own display line, `ones two-person petronella 2
  // places to the left`.
  final twoPerson =
      _consumePhrase(w, ['two-person']) || _consumePhrase(w, ['two', 'person']);
  final who = _takeLeadingDancer(w);
  final reverse = _consumePhrase(w, ['reverse']);
  if (!_consumePhrase(w, ['petronella'])) return null;
  // Optional trailing descriptor.
  _consumePhrase(w, ['turn']);
  _consumePhrase(w, ['spin']);
  _consumePhrase(w, ['twirl']);
  final places = _takePetronellaPlaces(w);
  if (places == 0) return null;
  var direction = reverse ? 'left' : null;
  final stated = _takePetronellaDirection(w);
  if (stated != null) {
    if (direction != null && direction != stated) return null;
    direction = stated;
  }
  // TCB glosses a petronella's travel after a colon: `Reverse petronella
  // turn: move CW one place around ring while spinning CCW`. A gloss that
  // says what the line already does is dropped; one that disagrees with it,
  // or names another shape (a square, a star), leaves the line custom.
  if (!_takePetronellaGloss(w, direction ?? 'right', places ?? 1)) {
    return null;
  }
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  // A plain petronella's values are not stored (contra v41), so a line that
  // states one (`1 place`, `to the right`) reads as the plain petronella.
  return _Match('petronella', {
    'balance': balance,
    if (twoPerson) petronellaTwoPersonParam: true,
    if (who != null && who != 'everyone') 'who': who,
    if (places != null && places != 1) 'places': places,
    if (direction != null && direction != 'right') 'direction': direction,
  });
}

/// A petronella's whole-number travel, `N places` or `N place` with an
/// optional `around (the) ring`, from 1 to 10; null when the line states
/// none, and 0 when it states one the petronella cannot hold (a fraction,
/// `1 & 1/2 places`, or more than 10), so the line stays custom.
int? _takePetronellaPlaces(List<String> w) {
  for (var i = 0; i + 1 < w.length; i++) {
    if (w[i + 1] != 'places' && w[i + 1] != 'place') continue;
    // A spelled-out count is the gloss's (`move CW one place`), read there.
    if (!w[i].contains(_digit)) continue;
    final n = int.tryParse(w[i]);
    if (n == null || n < 1 || n > 10) return 0;
    if (i > 0 && w[i - 1] == 'and') return 0;
    w.removeRange(i, i + 2);
    // Only straight after the count: a later `around ring` is the gloss's.
    for (final ring in const [
      ['around', 'the', 'ring'],
      ['around', 'ring'],
    ]) {
      if (i + ring.length <= w.length &&
          [for (var j = 0; j < ring.length; j++) w[i + j]].join(' ') ==
              ring.join(' ')) {
        w.removeRange(i, i + ring.length);
        break;
      }
    }
    return n;
  }
  return null;
}

/// Any digit, for [_takePetronellaPlaces].
final RegExp _digit = RegExp(r'\d');

/// `to the left` / `to the right` (or without `the`) in a petronella line.
String? _takePetronellaDirection(List<String> w) {
  for (final side in ParamVocab.sides) {
    if (_consumePhrase(w, ['to', 'the', side]) ||
        _consumePhrase(w, ['to', side])) {
      return side;
    }
  }
  return null;
}

/// Consumes TCB's gloss of a petronella in a ring, `move CW one place around
/// ring while spinning CCW`, and returns whether the line may still be a
/// petronella: true when there is no gloss, or when it moves the way
/// [direction] does (right is counterclockwise around the ring, spinning
/// clockwise) by [places]; false when it says otherwise.
bool _takePetronellaGloss(List<String> w, String direction, int places) {
  final at = w.indexOf('move');
  if (at < 0) return true;
  final travel = direction == 'right' ? 'ccw' : 'cw';
  final spin = direction == 'right' ? 'cw' : 'ccw';
  final count = places == 1 ? const ['one', '1'] : ['$places'];
  final noun = places == 1 ? 'place' : 'places';
  for (final n in count) {
    for (final ring in const [
      ['around', 'ring'],
      ['around', 'the', 'ring'],
    ]) {
      final gloss = [
        'move',
        travel,
        n,
        noun,
        ...ring,
        'while',
        'spinning',
        spin,
      ];
      if (_consumePhrase(w, gloss)) return true;
    }
  }
  return false;
}

/// Whether [w] is exactly a ring balance and then a spin to the right, in
/// that order: `ring balance` or `balance (the) ring`, an optional `and`, then
/// `spin (to the) right` (#1975).
bool _isRingBalanceThenSpinRight(List<String> w) {
  final rest = [...w];
  if (!_takeRingBalance(rest)) return false;
  _consumeLeading(rest, ['and']);
  if (!_consumeLeading(rest, ['spin'])) return false;
  _consumeLeading(rest, ['to', 'the']) || _consumeLeading(rest, ['to']);
  return _consumeLeading(rest, ['right']) && rest.isEmpty;
}

/// Consumes a ring balance at the start of [w]: `balance the ring`, TCB's
/// `balance ring`, or Caller's Companion's `ring balance` (#1975).
bool _takeRingBalance(List<String> w) =>
    _consumeLeading(w, ['balance', 'the', 'ring']) ||
    _consumeLeading(w, ['balance', 'ring']) ||
    _consumeLeading(w, ['ring', 'balance']);

/// Consumes [phrase] only when [w] starts with it.
bool _consumeLeading(List<String> w, List<String> phrase) {
  if (w.length < phrase.length) return false;
  for (var i = 0; i < phrase.length; i++) {
    if (w[i] != phrase[i]) return false;
  }
  w.removeRange(0, phrase.length);
  return true;
}

_Match? _balanceTheRing(List<String> w) {
  // Accept "balance the ring", TCB's "balance ring" (no "the") and Caller's
  // Companion's "ring balance" (#1975).
  if (!_consumePhrase(w, ['balance', 'the', 'ring']) &&
      !_consumePhrase(w, ['balance', 'ring']) &&
      !_consumePhrase(w, ['ring', 'balance'])) {
    return null;
  }
  _dropFiller(w);
  return w.isEmpty ? const _Match('balance_the_ring') : null;
}

_Match? _balance(List<String> w) {
  final who = _takeDancer(w);
  final hand = _takeBalanceHand(w);
  if (!_consumePhrase(w, ['balance'])) return null;
  final who2 = who ?? _takeDancer(w);
  // The hand after the move, as the app displays it (#2810): "neighbor
  // balance right hand". Only a stated hand (`right hand`, `right-hand`), not
  // a bare side; a second hand after one already read is left over, so the
  // line declines to custom.
  final stated = hand ?? _takeStatedHand(w);
  // The shape (taxonomy v41, #2809): the app's own `in a diamond` after any
  // subject, and, with no subject or `everyone`, the bare shape the
  // Caller's Box writes (`Balance diamond`), which is the whole set's.
  final shape = _takeBalanceShape(w, whole: who2 == null || who2 == 'everyone');
  // A subset's bare shape (`Partner balance diamond`) is no formation the
  // taxonomy can hold, so it becomes the note, but only where the line
  // would not read otherwise (the maintainer's ruling on #2809's
  // follow-ups, 2026-12-12).
  final subsetShape = shape == null && who2 != null && who2 != 'everyone'
      ? _takeSubsetBalanceShape(w)
      : null;
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  if (subsetShape != null) {
    return _Match('balance', {'who': who2, 'hand': ?stated}, subsetShape);
  }
  if (shape != null) {
    return _Match('balance', {
      'who': who2 ?? 'everyone',
      'hand': ?stated,
      'formation': shape.formation,
      'formationText': ?shape.text,
    });
  }
  return _Match(
    'balance',
    {'who': who2 ?? 'neighbors', 'hand': ?stated},
    null,
    who2 == null,
  );
}

/// The shape of a balance (taxonomy v41, #2809) at the head of [w], taken
/// from it: `formation` one of `balance.formation`'s tokens and `text` the
/// words of a `custom` one. Null, and [w] untouched, when it holds none.
///
/// The app's display phrase (`in a star`) is read after any subject. The
/// bare words the Caller's Box writes (`Balance diamond`, `Balance wave of
/// two`) are read only for the [whole] set: with a subject, a shape is a
/// subset's, which the taxonomy cannot say (#2809). The custom shapes are
/// the corpus's, each in a few dances *(agent's list, from #2809's table)*;
/// a wave of four, a long wave, a diagonal or interlocking wave, which the
/// wave figures hold, and intersecting waves, which stay a custom figure by
/// the maintainer's ruling, are none of them, so they read as before.
({String formation, String? text})? _takeBalanceShape(
  List<String> w, {
  required bool whole,
}) {
  for (final MapEntry(key: phrase, value: token)
      in _balanceShapePhrases.entries) {
    if (_consumeLeadingWords(w, phrase)) return (formation: token, text: null);
  }
  if (!whole) return null;
  // `Balance the star` as well as `Balance star` (#2809's follow-ups).
  final the = w.isNotEmpty && w.first == 'the';
  if (the) w.removeAt(0);
  for (final MapEntry(key: phrase, value: token)
      in _balanceShapeWords.entries) {
    if (_consumeLeadingWords(w, phrase)) return (formation: token, text: null);
  }
  for (final phrase in _balanceCustomShapes) {
    if (_consumeLeadingWords(w, phrase)) {
      return (formation: 'custom', text: phrase);
    }
  }
  if (the) w.insert(0, 'the');
  return null;
}

/// A subset's bare shape at the head of [w], taken from it and returned in
/// the line's words (`diamond`, `long lines`), or null with [w] untouched:
/// a named shape's words, a ring, or a custom shape the corpus writes. Not
/// a wave of two, which is left to what read it before: The Caller's Box's
/// row 56 reader (`Men balance wave of two (L;R)`), its pair reader
/// (`Balance wave of two (PR)`, #3023), or custom.
String? _takeSubsetBalanceShape(List<String> w) {
  for (final phrase in balanceSubsetShapes) {
    if (_consumeLeadingWords(w, phrase)) return phrase;
  }
  return null;
}

/// The shapes a subset's balance may name (`Partner balance diamond`), kept
/// as the figure's note: longest first, so `ring of three` is taken whole
/// rather than as `ring`, which would leave `of three` and the line unread.
final List<String> balanceSubsetShapes = List.unmodifiable(
  <String>[
    ..._balanceShapeWords.keys,
    ..._balanceCustomShapes,
    'big ring',
    'ring',
  ]..sort((a, b) => b.length.compareTo(a.length)),
);

/// Whether [note] starts with a shape a subset's balance named
/// ([balanceSubsetShapes]), alone or before the `; `-joined annotations.
bool isBalanceSubsetShapeNote(String? note) =>
    note != null &&
    balanceSubsetShapes.any((p) => note == p || note.startsWith('$p; '));

/// Whether [figure] is a subset's balance whose shape is its note, as the
/// grammar reads `Partner balance diamond`: a stated subject other than
/// everyone, and a shape at the head of the note. A balance whose subject
/// was assumed or is the whole set (`Balance (ring)`) is not one, so its
/// bracketed note folds as it did before #2809's follow-ups *(agent's call:
/// the note's text alone cannot tell a bracket from the shape)*.
bool isSubsetShapeBalance(Figure figure) {
  if (figure.move != 'balance' || figure.assumedSubject) return false;
  final who = figure.params['who'];
  return who is String &&
      who != 'everyone' &&
      isBalanceSubsetShapeNote(figure.note);
}

/// [phrase]'s words at the head of [w], consumed. False, [w] untouched,
/// when [w] does not start with them.
bool _consumeLeadingWords(List<String> w, String phrase) {
  final words = phrase.split(' ');
  if (w.length < words.length) return false;
  for (var i = 0; i < words.length; i++) {
    if (w[i] != words[i]) return false;
  }
  w.removeRange(0, words.length);
  return true;
}

/// The app's display phrase for each named balance shape, as the renderer
/// writes it (`FigureRenderer.balanceFormationWords`).
const Map<String, String> _balanceShapePhrases = {
  'in a ring': 'ring',
  'in a facing star': 'facingStar',
  'in a star': 'star',
  'in a diamond': 'diamond',
  'in a cloverleaf': 'cloverleaf',
  'in long lines': 'longLines',
};

/// The Caller's Box's bare words for each named balance shape but the ring,
/// which `Balance ring` already reads as `balance_the_ring`.
const Map<String, String> _balanceShapeWords = {
  'facing star': 'facingStar',
  'star': 'star',
  'diamond': 'diamond',
  'cloverleaf': 'cloverleaf',
  'long lines': 'longLines',
};

/// The shapes the corpus balances in that no token names, read as a
/// `custom` formation with these words.
///
/// Not a wave of two: The Caller's Box's code on one names the pair that
/// balances (`Balance wave of two (PR)`), not the whole set, so this grammar
/// leaves it *(agent's call, from row 56's guard)*; the import reads it as
/// that pair's balance (#3023).
///
/// A ring of three (#2809's follow-ups) is one of them, so `Balance ring of
/// three` is a balance in that shape and never folds into the petronella
/// after it, which would lose the ring's size: the maintainer asked for the
/// balance, then the petronella without one.
const List<String> _balanceCustomShapes = [
  'wave of three',
  'wave of five',
  'wave of six',
  'wave of eight',
  'circular wave',
  'magic wave',
  'two-faced line',
  'line of three',
  'line of four',
  'lines of three',
  'lines of four',
  'ring of three',
  'alone',
];

/// Takes the hand Caller's Companion names before a balance (#1975):
/// `R-hand balance`, `Right-hand balance`, `Right hand balance`, `RH-balance`.
/// A `RH-balance` token is split so the `balance` after it is still consumed.
String? _takeBalanceHand(List<String> w) {
  if (w.isEmpty) return null;
  final hyphenated = _balanceHandToken.firstMatch(w[0]);
  if (hyphenated != null) {
    w.removeAt(0);
    if (hyphenated[2] != null) w.insert(0, 'balance');
    return hyphenated[1]!.startsWith('r') ? 'right' : 'left';
  }
  if (w.length >= 2 && w[1] == 'hand' && _balanceSides.containsKey(w[0])) {
    final side = _balanceSides[w[0]]!;
    w.removeRange(0, 2);
    return side;
  }
  return null;
}

/// `r-hand`, `right-hand`, `rh`, and each followed by `-balance`.
final RegExp _balanceHandToken = RegExp(
  r'^(r|l|right|left)(?:-hand|h)(-balance)?$',
);

/// The sides [_takeBalanceHand] reads before `hand`.
const Map<String, String> _balanceSides = {
  'r': 'right',
  'right': 'right',
  'l': 'left',
  'left': 'left',
};

_Match? _shoulderRound(List<String> w) {
  if (_phraseIndex(w, ['shoulder', 'round']) == -1) return null;
  final mirror = _takeMirror(w);
  if (mirror.declines) return null;
  final who = _takeDancer(w);
  final side = _takeSide(w); // leading "left shoulder round"
  if (!_consumePhrase(w, ['shoulder', 'round'])) return null;
  final who2 = who ?? _takeDancer(w);
  final side2 = side ?? _takeSide(w);
  // A mirror is no one side: "mirror left shoulder round" contradicts itself.
  if (mirror.mirror && side2 != null) return null;
  final turn = _takeRotation(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(
    'shoulder_round',
    {
      'who': who2 ?? 'neighbors',
      'shoulder': ?(mirror.mirror ? mirrorSide : side2),
      'travel': ?turn,
      mirrorCenterParam: ?mirror.center,
    },
    null,
    who2 == null,
  );
}

_Match? _allemande(List<String> w) {
  if (!w.contains('allemande')) return null;
  final mirror = _takeMirror(w);
  if (mirror.declines) return null;
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['allemande'])) return null;
  // "allemande left 1 1/2 with neighbor": a trailing `with <dancer>` names the
  // `who` (precedent: _weaveTheLine's "with <dancer>").
  _consumePhrase(w, ['with']);
  final who2 = who ?? _takeDancer(w);
  final hand = _takeSide(w);
  if (mirror.mirror && hand != null) return null;
  final turn = _takeRotation(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(
    'allemande',
    {
      'who': who2 ?? 'neighbors',
      'hand': ?(mirror.mirror ? mirrorSide : hand),
      'travel': ?turn,
      mirrorCenterParam: ?mirror.center,
    },
    null,
    who2 == null,
  );
}

/// `two_hand_turn`: `[who] two hand turn [who] [direction] [rotation]
/// [and face …]`.
///
/// - Both `two hand turn` and the hyphenated `two-hand turn` (TCB's usual
///   spelling) anchor, with the subject before or after the move.
/// - `two_hand_turn` has no direction param, so a stated spin word (`cw`,
///   `clockwise`, `counterclockwise`, …) or `reverse` is kept VERBATIM as the
///   note — never dropped, and never asserted as a param the move lacks.
/// - A trailing `and face <…>` is kept as the note `face <…>`: the same note the
///   TCB front-end gives a `; face <…>` clause, whose `face …` allowlist entry is
///   a measured, maintainer-ruled reading of facing statements as commentary.
///   It is split off BEFORE the subject is read, so `… and face partner` cannot
///   lend the facing target to `who`.
/// - A subject outside the dancer vocabulary (`next individual`) is not
///   guessed: its words are leftover, and the line declines to custom, as for
///   every other recognizer here.
_Match? _twoHandTurn(List<String> w) {
  final anchor = _phraseIndex(w, ['two', 'hand', 'turn']) != -1
      ? ['two', 'hand', 'turn']
      : ['two-hand', 'turn'];
  final anchorAt = _phraseIndex(w, anchor);
  if (anchorAt == -1) return null;
  String? faceNote;
  final faceAt = _phraseIndex(w, ['and', 'face']);
  if (faceAt > anchorAt) {
    // `face` plus at least one word of what is faced.
    if (faceAt + 2 >= w.length) return null;
    faceNote = w.sublist(faceAt + 1).join(' ');
    w.removeRange(faceAt, w.length);
  }
  final who = _takeDancer(w);
  if (!_consumePhrase(w, anchor)) return null;
  final who2 = who ?? _takeDancer(w);
  final direction =
      _takeSpinDirectionPhrase(w)?.$2 ??
      (_consumePhrase(w, ['reverse']) ? 'reverse' : null);
  final turn = _takeRotation(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(
    'two_hand_turn',
    {'who': who2 ?? 'partners', 'travel': ?turn},
    combineFigureNotes(direction, faceNote),
    who2 == null,
  );
}

_Match? _doSiDo(List<String> w) {
  final mirror = _takeMirror(w);
  if (mirror.declines) return null;
  final who = _takeDancer(w);
  final seeSaw =
      _consumePhrase(w, ['see', 'saw']) || _consumePhrase(w, ['seesaw']);
  final isDoSiDo =
      _consumePhrase(w, ['do', 'si', 'do']) ||
      _consumePhrase(w, ['do', 'sa', 'do']) ||
      _consumePhrase(w, ['dosido']);
  if (!seeSaw && !isDoSiDo) return null;
  // A seesaw is the left shoulder: a mirror seesaw contradicts itself.
  if (mirror.mirror && seeSaw) return null;
  final who2 = who ?? _takeDancer(w);
  final turn = _takeRotation(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  final moveId = seeSaw ? 'see_saw' : 'do_si_do';
  return _Match(
    moveId,
    {
      'who': who2 ?? 'neighbors',
      if (mirror.mirror) 'shoulder': mirrorSide,
      'travel': ?turn,
      mirrorCenterParam: ?mirror.center,
    },
    null,
    who2 == null,
  );
}

_Match? _revolvingDoor(List<String> w) {
  // Optional leading dancer set, then the two-word anchor. TCB writes the
  // compound parent as a bare "Revolving door"; ContraDB may qualify it
  // ("ladles revolving door right partners"). Only parsed tokens are emitted —
  // absent who/hand/whom fall to the taxonomy defaults, never fabricated.
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['revolving', 'door'])) return null;
  final who2 = who ?? _takeDancer(w);
  final hand = _takeSide(w);
  final whom = _takeDancer(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('revolving_door', {'who': ?who2, 'hand': ?hand, 'whom': ?whom});
}

/// `<who> box the gnat`, and `<who> balance & box the gnat`, the display's
/// own wording for a box with its balance (#2121). The balance is read only
/// where it leads the line once the subject is taken out, as in the display;
/// a line that does not state one leaves the flag absent, so it stays
/// unbalanced.
///
/// No beats are set here: a later clause of a `;` line is read beats-absent,
/// and a count set here would be counted on top of the line's total.
/// Free-text entry gives a lone balanced box with no stated count its 8 beats
/// (`withBalancedBoxBeats`).
_Match? _boxTheGnat(List<String> w) {
  final who = _takeDancer(w);
  final balance = _consumeLeading(w, ['balance', 'and']);
  final swat = _consumePhrase(w, ['swat', 'the', 'flea']);
  final box = _consumePhrase(w, ['box', 'the', 'gnat']);
  if (!swat && !box) return null;
  final who2 = who ?? _takeDancer(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  final moveId = swat ? 'swat_the_flea' : 'box_the_gnat';
  return _Match(
    moveId,
    {'who': who2 ?? 'partners', if (balance) 'balance': true},
    null,
    who2 == null,
  );
}

// ContraDB `box circulate`. A single "box circulate" line states no balance, so
// the recognizer leaves the `balance` flag absent; an importer sets it from the
// line's beats (`withBeatImpliedBalance`, #1975), and the CallersBox cross-line
// merge folds a preceding balance line in as true. `hand` stays on the taxonomy
// default (ContraDB right_hand_spin) — TCB does not write it inline.
_Match? _boxCirculate(List<String> w) {
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['box', 'circulate'])) return null;
  final who2 = who ?? _takeDancer(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('box_circulate', {'who': ?who2}, null, who2 == null);
}

// Takes a TCB rotation-gate direction from anywhere in [w]: `mirror`, or any
// spelling [_takeSpinDirection] accepts. Returns the canonical `direction`
// choice token, or null if none is present.
String? _takeGateDirection(List<String> w) {
  if (_consumePhrase(w, ['mirror'])) return 'mirror';
  return _takeSpinDirection(w);
}

// The unified gate (taxonomy v22; was the TCB-only `rotation_gate`, issue
// #294). Structures a TCB gate line ONLY when it fully resolves to
// (pair, direction, travel): the `gate` anchor, a rotation direction, and a
// turn fraction, with nothing left over. A bare "gate", a missing direction or
// fraction, adversarial tokens, or trailing prose all yield null so the line
// degrades to a faithful custom figure (never a throw, never a fabricated
// facing).
//
// The subject goes to `pair`, NOT `who`. TCB's "Neighbor gate…" / "Partner
// gate…" names the pairing you gate WITH; ContraDB's `who` names the side that
// extends a hand and BACKS UP (libfigure `figure.js:844`, and `chooser.js:114`
// shows its domain admits only role-sides — never `neighbors`/`partners`).
// Writing TCB's subject into `who` would reinterpret every imported TCB gate as
// a claim about which side moves.
//
// The ending facing is NOT parsed here and NOT derived: no TCB gate line in the
// corpus states a cardinal one, so `endFacing` stays `unspecified` for the user
// to fill in. (A `; face up` clause after a gate would fill it:
// `tcbWithEndFacing`.) (Before v22 it
// was derived from a nominal `in` start orientation and was wrong after any
// orientation-changing figure — see gate_facing.dart.)
//
// The `(ones forward)`/`(NR)` parentheticals are dropped by `_normalize` for
// recognition; the TCB front-end's `_gateAnnotation` pre-recognizer runs first
// and preserves them verbatim as the figure's note, so nothing is lost. Beats
// are layered on from the source line (variable 2/3/4/6/8), not here.
_Match? _gate(List<String> w) {
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['gate'])) return null;
  final who2 = who ?? _takeDancer(w);
  final direction = _takeGateDirection(w);
  if (direction == null) return null;
  final turn = _takeRotation(w);
  if (turn == null) return null;
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(
    'gate',
    {'pair': who2 ?? 'neighbors', 'direction': direction, 'travel': turn},
    null,
    who2 == null,
  );
}

// The Caller's Box's bare `Hand cast` (taxonomy v40, #770): the `hand_cast`
// alias of `gate`, which the maintainer ruled a hand cast is. Only the bare
// phrase structures here. A named dancer ("Ones hand cast") is left over and
// the line stays custom, because a gate's dancer slots each mean something
// specific (the side that backs up, the side that walks forward, the pairing)
// and the source does not say which one it names. The app's own display of a
// hand cast with params is read by `_handCastDisplay` in the ContraDB front
// end, which the free-text fan-out tries first.
_Match? _handCast(List<String> w) {
  if (!_consumePhrase(w, ['hand', 'cast'])) return null;
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return const _Match('hand_cast');
}

// Contra's `cast` (taxonomy v40, #770). Grammar, in this order:
//
//   <dancer>? "cast" <direction>? <places>? ("around" <dancer>)?
//       ("to" <destination> | "to" <dancer> | "ending" <proper|improper>)?
//
// where <direction> is one of
//   * `off`: down, with `places` 1 unless a number follows ("cast off 2"):
//     the maintainer's ruling that a cast off is a cast down one place;
//   * `up` / `down`;
//   * `back`, optionally followed by a shoulder;
//   * a shoulder alone: `right`/`clockwise` or `left`/`counterclockwise` (the
//     maintainer's mapping of the rotation words onto shoulders).
//
// This reads both The Caller's Box's wording and the app's own display wording
// ("ones cast back right 2 places around neighbor to partner's place"), so a
// displayed cast types back in as itself. A bare "cast" and "cast back" both
// leave `direction` unstated, which the display shows as "cast back".
//
// A shoulder with no "back" before it, no count, no `around` and no
// destination is a cast of 0 places, a loop (taxonomy v41): "role1s cast right" is how the app
// shows one (the maintainer, 2026-12-13: a bare cast left or right now reads
// as 0 places, so the display reads back as itself; "cast back left" keeps
// places unstated).
//
// "To <dancer>" (The Caller's Box's mixer "Women cast back to P2") has no slot:
// the cast's `destination` is a place, not a person. It is kept as a note
// rather than dropped.
//
// What this reader does NOT do, deliberately: give a cast with no shoulder the
// shoulder of its dancers' role. The maintainer limited that convention to The
// Caller's Box adapter (`CallersBoxAdapter`, `_assumeCastShoulders`), so typed
// text and other sources leave an unstated shoulder unstated.
//
// Conservative, per the whole-line contract: anything left over (a second
// direction, "behind partner", "around the major set", "to the ends of a line
// of four") declines the line to custom.
_Match? _cast(List<String> w) {
  final at = w.indexOf('cast');
  if (at == -1) return null;
  if (at > 0 && w[at - 1] == 'hand') return null;
  final subject = w.sublist(0, at);
  final rest = w.sublist(at + 1);
  _dropFiller(rest);
  String? who;
  if (subject.isNotEmpty) {
    who = _takeDancer(subject);
    _dropFiller(subject);
    if (who == null || subject.isNotEmpty) return null;
  }

  var i = 0;
  String? peek([int ahead = 0]) =>
      i + ahead < rest.length ? rest[i + ahead] : null;

  String? direction;
  var castOff = false;
  switch (peek()) {
    case 'off':
      direction = 'down';
      castOff = true;
      i++;
    case 'up' || 'down':
      direction = peek();
      i++;
    case 'back':
      i++;
      direction = _castShoulder(peek());
      if (direction != null) i++;
    default:
      direction = _castShoulder(peek());
      if (direction != null) i++;
  }
  final bareShoulder = direction == 'left' || direction == 'right'
      ? rest.isNotEmpty && rest.first != 'back'
      : false;

  int? places;
  final count = _castPlaceCount(peek());
  if (!castOff && peek() == '0' && peek(1) == 'places') {
    // "0 places": how the app shows a cast of 0 places it cannot show as a
    // loop ("ones cast up 0 places"), so that display reads back.
    places = 0;
    i += 2;
  } else if (count != null && (peek(1) == 'place' || peek(1) == 'places')) {
    places = count;
    i += 2;
  } else if (castOff && count != null && int.tryParse(peek()!) != null) {
    // "cast off 2": TCB's bare count after `off`.
    places = count;
    i++;
  }
  if (castOff) places ??= 1;

  String? whom;
  if (peek() == 'around') {
    final end = _castClauseEnd(rest, i + 1);
    whom = resolveDancerSetPhrase(rest.sublist(i + 1, end).join(' '));
    if (whom == null) return null;
    i = end;
  }

  String? destination;
  String? note;
  if (peek() == 'to' || peek() == 'ending') {
    final words = rest.sublist(peek() == 'to' ? i + 1 : i);
    destination = castDestinationFromWords(words);
    if (destination == null) {
      if (peek() != 'to' || words.length != 1) return null;
      final dancer = dancerWords[words.single];
      if (dancer == null) return null;
      note = 'to ${_castNoteDancer(words.single)}';
    }
    i = rest.length;
  }
  if (i != rest.length) return null;
  // A cast around someone keeps places unstated: a loop around someone is
  // not a loop (the maintainer, 2026-12-12: "Leave looping around someone
  // custom"), so the agent's call is that "cast right around neighbor" stays
  // the cast it was read as before.
  if (bareShoulder &&
      places == null &&
      whom == null &&
      destination == null &&
      note == null) {
    places = 0;
  }

  return _Match('cast', {
    'who': ?who,
    'direction': ?direction,
    'places': ?places,
    'whom': ?whom,
    'destination': ?destination,
  }, note);
}

/// A loop (survey batch F, T6 row 23): a cast of 0 places, turning out and
/// coming back to the same place, read from The Caller's Box's
/// `role1s loop right`. The maintainer's reading (2026-12-12): "`cast`, but
/// updated to accept 0 places"; "All loop lines with recognized named dancers
/// parse to this, but unrecognized groups remain custom". `loop` must be
/// followed straight by its side; `to <dancer>'s place` (`role1s loop right
/// to neighbor's place`) is kept as the note, as proposed and approved. A
/// loop around someone (`role1s loop clockwise around partner`) and anything
/// else on the line stay custom ("Leave looping around someone custom").
_Match? _loop(List<String> w) {
  final at = w.indexOf('loop');
  if (at == -1 || at + 1 >= w.length) return null;
  final subject = w.sublist(0, at);
  String? who;
  if (subject.isNotEmpty) {
    who = _takeDancer(subject);
    _dropFiller(subject);
    if (who == null || subject.isNotEmpty) return null;
  }
  final direction = _castShoulder(w[at + 1]);
  if (direction == null) return null;
  final rest = w.sublist(at + 2);
  String? note;
  if (rest.isNotEmpty) {
    if (rest.first != 'to') return null;
    final place = castDestinationFromWords(rest.sublist(1));
    // Only a dancer's place: a numbered place or "the top" is a cast that
    // travels, not a loop.
    final phrase = place == null ? '' : castDestinationPhrase(place);
    if (!phrase.endsWith("'s place")) return null;
    note = phrase;
  }
  return _Match('cast', {
    'who': ?who,
    'direction': direction,
    'places': 0,
  }, note);
}

/// The shoulder a cast's direction word names, or null.
String? _castShoulder(String? word) => switch (word) {
  'right' || 'clockwise' => 'right',
  'left' || 'counterclockwise' => 'left',
  _ => null,
};

/// A cast's count of places, as a digit or a small number word, or null.
int? _castPlaceCount(String? word) {
  if (word == null) return null;
  final n = int.tryParse(word) ?? _castNumberWords[word];
  return (n != null && n >= 1 && n <= 10) ? n : null;
}

const Map<String, int> _castNumberWords = {
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
};

/// The index in [w], at or after [from], where an `around <dancer>` phrase
/// ends: the next `to`/`ending`, or the end of the line.
int _castClauseEnd(List<String> w, int from) {
  for (var j = from; j < w.length; j++) {
    if (w[j] == 'to' || w[j] == 'ending') return j;
  }
  return w.length;
}

/// A dancer word as a cast's `to <dancer>` note writes it: The Caller's Box's
/// numbered codes upper-cased as the source writes them (`P2`, `N3`), anything
/// else as read.
String _castNoteDancer(String word) =>
    _castNumberedDancer.hasMatch(word) ? word.toUpperCase() : word;

final RegExp _castNumberedDancer = RegExp(r'^[pns]\d$');

// `star through`: mirrors california_twirl — who only, no `balance` param,
// and it does NOT take part in the balance cross-line merge (v12 dropped it
// from the merge set to match california_twirl). No inline
// hand — star through's handedness is role-fixed. `_normalize` maps thru →
// through, so "star thru" reaches here too. Ordered before the bare-star
// recognizers so the shared "star" lead resolves here first.
_Match? _starThrough(List<String> w) {
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['star', 'through'])) return null;
  final who2 = who ?? _takeDancer(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(
    'star_through',
    {'who': who2 ?? 'partners'},
    null,
    who2 == null,
  );
}

_Match? _circle(List<String> w) {
  // A leading dancer set names who circles (contra v41, #3022); everyone is
  // the default, so stating it stores nothing.
  final who = _takeLeadingDancer(w);
  if (!_consumePhrase(w, ['circle'])) return null;
  // Circle `direction` is stored as left/right. A spin word maps onto it: a
  // circle left travels clockwise, a circle right counterclockwise. A line
  // stating both a side and a spin word must agree, else it stays custom.
  final side = _takeSide(w);
  final spin = _takeSpinDirection(w);
  final spinSide = switch (spin) {
    'clockwise' => 'left',
    'counterclockwise' => 'right',
    _ => null,
  };
  if (side != null && spinSide != null && side != spinSide) return null;
  final turn = side ?? spinSide;
  final places = _takePlaces(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('circle', {
    'who': ?(who == 'everyone' ? null : who),
    'direction': ?turn,
    'places': ?places,
  });
}

/// Tier A: TCB writes "Facing star clockwise 3/4" / "Facing star clockwise 1"
/// (e.g. "… free hand to partner" dances). A facing star is an inherently
/// four-person figure, so TCB never names the dancers — `who` is set EXPLICITLY
/// to `everyone` (the whole set), never a fabricated pair/`ones` default. Both
/// the rotation direction (clockwise / counterclockwise) AND the turn-amount
/// ("3/4" -> 3 places, "1"/full -> 4 places) are load-bearing choreography (they
/// determine who you end up facing) and MUST be stated in-line; if either is
/// missing the line stays CUSTOM (never default `direction`/`places`). The ornamental
/// hand-hold annotation ("(MR, WL, free hand to partner)") and the "[with N2]"
/// bracket are stripped by `_normalize`. "Women walk forward; form facing star"
/// / "form facing star" do not LEAD with "facing star" and carry no direction or
/// amount, so they stay custom.
_Match? _facingStar(List<String> w) {
  // Leading-anchored: the line must START with "facing star" (after optional
  // framing filler); a mid-line "facing star" is left for the custom fallback.
  const framing = {'the', 'a', 'an'};
  var i = 0;
  while (i < w.length && framing.contains(w[i])) {
    i++;
  }
  if (i + 2 > w.length || w[i] != 'facing' || w[i + 1] != 'star') return null;
  w.removeRange(0, i + 2);
  // Direction MUST be stated (never defaulted).
  final spin = _takeSpinDirection(w);
  if (spin == null) return null;
  // Turn-amount MUST be stated ("3/4" -> 3, "1"/full -> 4). Never defaulted.
  final places = _takePlaces(w);
  if (places == null) return null;
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('facing_star', {
    'who': 'everyone',
    'direction': spin,
    'places': places,
  });
}

_Match? _star(List<String> w) {
  // A leading dancer set names who stars (contra v41, #3022), as for a circle.
  final who = _takeLeadingDancer(w);
  if (!_consumePhrase(w, ['star'])) return null;
  // "Star left", "left star", and the glossary's "left-hand star" (#1908).
  final hand = _takeHand(w);
  final places = _takePlaces(w);
  // TCB writes "Hands-across star right/left"; recognise the grip qualifier
  // (hyphenated single token or two words). It carries no render token.
  final grip =
      _consumePhrase(w, ['hands-across']) ||
          _consumePhrase(w, ['hands', 'across'])
      ? 'handsAcross'
      : null;
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('star', {
    'who': ?(who == 'everyone' ? null : who),
    'hand': ?hand,
    'places': ?places,
    'grip': ?grip,
  });
}

/// Removes a `to <dancer>` target at [toIdx] from [w] and returns its words,
/// for [_chain] and [_grandChain] to keep as the note; null, removing
/// nothing, when [toIdx] is not such a target. The target is one dancer word,
/// or since v41 (#2907) one of the display's two-word series names (`to
/// opposite neighbor`, `to third partner`; [seriesDancer]), which the
/// ContraDB reader already kept as the note, so the importer and Re-check
/// agree on the line. An optional trailing neighbour number (`to neighbor
/// n2`) is part of the target, so it does not survive as leftover.
String? _takeToTarget(List<String> w, int toIdx) {
  if (toIdx == -1 || toIdx + 1 >= w.length) return null;
  final words = dancerWords.containsKey(w[toIdx + 1])
      ? 1
      : toIdx + 2 < w.length && seriesDancer(w[toIdx + 1], w[toIdx + 2]) != null
      ? 2
      : 0;
  if (words == 0) return null;
  var end = toIdx + 1 + words;
  if (end < w.length && _neighborNumbers.contains(w[end])) end++;
  final note = w.sublist(toIdx, end).join(' ');
  w.removeRange(toIdx, end);
  return note;
}

_Match? _chain(List<String> w) {
  // Optional leading "on left/right diagonal" → the diagonal `where`.
  final diag = _takeDiagonal(w);
  // TCB writes "Ladies chain to neighbor/partner" exclusively. Preserve the
  // "to <dancer>" target as a Figure NOTE rather than folding it into `who`
  // (which would misrepresent the chaining set). Capture it FIRST so its
  // dancer isn't consumed as the chaining set by the _takeDancer calls below.
  // A bare `to opposite(s)` / `to corner(s)` is kept the same way (#2997).
  //
  final toIdx = w.indexOf('to');
  final note = _takeToTarget(w, toIdx) ?? _takeBareToTarget(w, toIdx);
  final who = _takeDancer(w);
  // v28 (#976): "<actor> do a <side>-hand <ladies|gents> chain". The token
  // immediately before `chain` here — already normalized to `role1s`/`role2s`
  // by `canonicalize.dart`'s legacy role synonyms, same as [who] above — is
  // ALWAYS "ladies" or "gents" across all 126 corpus lines that use this
  // construction (issue #976 §2.4), REGARDLESS of the actual actor (e.g.
  // "Women do a left-hand gents chain to partner"): it is TCB's fixed
  // idiomatic name for the two chain hand-patterns, not a second, independent
  // role statement. So it is consumed here but never read into a param —
  // [who] (the actor read above, BEFORE "do a") is the real `who`. Matched as
  // a strict, contiguous shape (not a general scan), since that is the only
  // shape attested; a partial/non-matching "do a" survives as leftover and
  // falls through to the plain-chain path below, which then declines it via
  // the ordinary "leftover tokens → custom" rule.
  String? statedHand;
  for (var i = 0; i + 4 < w.length; i++) {
    if (w[i] != 'do' || w[i + 1] != 'a') continue;
    final handTok = w[i + 2];
    final roleTok = w[i + 3];
    final hand = handTok == 'left-hand'
        ? 'left'
        : handTok == 'right-hand'
        ? 'right'
        : null;
    if (hand != null &&
        (roleTok == 'role1s' || roleTok == 'role2s') &&
        w[i + 4] == 'chain') {
      statedHand = hand;
      w.removeRange(i, i + 5);
    }
    break;
  }
  if (statedHand == null && !_consumePhrase(w, ['chain'])) return null;
  final who2 = who ?? _takeDancer(w);
  // Optional direction (a leading diagonal wins over a trailing across/along).
  String? dir = diag;
  if (dir == null) {
    if (_consumePhrase(w, ['across'])) {
      dir = 'across';
    } else if (_consumePhrase(w, ['along'])) {
      dir = 'along';
    }
  }
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  // chain's `who` domain is a role, or since v40 a role among the previous or
  // next neighbours (`nextRole2s`). An explicit dancer set outside that
  // domain (e.g. "partners chain") must NOT be silently dropped to the
  // taxonomy default — that would misrepresent the source — so reject the
  // match and let it fall back to custom. No explicit dancer → leave `who`
  // unset so the taxonomy default (role2s) applies.
  if (who2 != null && chainHandForWho(who2) == null) return null;
  // v28 (#976): populate `hand` ONLY when a role token was actually read for
  // `who` (`who2 != null`) — never when `who` is left unset for the taxonomy
  // default to fill at read time, per #976 §6.1.3: deriving a hand from OUR
  // default rather than the source would be fabrication. When `who` IS
  // known, an explicitly stated hand (the "do a" construction) is used
  // as-is, even when it contradicts the role-implied side (a deliberate
  // "women do a left-hand gents chain"); otherwise the role-implied side
  // (`chainHandForWho`) is written explicitly, matching every other write
  // site (#976 §6.1) so search/canonical stay consistent regardless of which
  // site wrote the figure.
  final hand = who2 == null ? null : (statedHand ?? chainHandForWho(who2));
  return _Match('chain', {'who': ?who2, 'hand': ?hand, 'where': ?dir}, note);
}

/// The Caller's Box's grand ladies chain (taxonomy v41, #2950):
///
/// ```text
/// <role>? "grand" <role>? "chain" (<count> "place"|"places")?
///      ("to" (<dancer> | "corner(s)" | "opposite(s)") <neighbour number>?)?
/// ```
///
/// The Caller's Box writes the role first (`Robins grand chain`), its
/// glossary between the words (`Grand ladies chain one place`); a line names
/// at most one. No role leaves `who` unset for the taxonomy default, as
/// [_chain] does. Only a role is a grand chain's `who`: any other dancer
/// set declines the line. A `to <dancer>` target ([_takeToTarget]: one
/// dancer word or, since v41, a two-word series name such as `to opposite
/// neighbor`, with a neighbour number after it), or a bare `to opposite(s)`
/// or `to corner(s)`, is kept as the note in the line's words, as [_chain]
/// keeps its own; anything else left over declines the line to custom. The
/// Caller's Box's `to corner C2` is its front end's (`_tcbToNumberedTarget`).
_Match? _grandChain(List<String> w) {
  final grand = w.indexOf('grand');
  if (grand == -1 || grand > 1) return null;
  String? who;
  if (grand == 1) {
    who = w[0];
    w.removeAt(0);
  }
  w.removeAt(0); // grand
  if (who == null && w.length > 1 && w[1] == 'chain') {
    who = w.removeAt(0);
  }
  if (w.isEmpty || w[0] != 'chain') return null;
  w.removeAt(0);
  if (who != null && who != 'role1s' && who != 'role2s') return null;
  int? places;
  final count = w.isEmpty ? null : _castPlaceCount(w[0]);
  if (count != null &&
      w.length > 1 &&
      w[1] == (count == 1 ? 'place' : 'places')) {
    places = count;
    w.removeRange(0, 2);
  }
  var note = w.isNotEmpty && w[0] == 'to' ? _takeToTarget(w, 0) : null;
  if (note == null && w.length >= 2 && w[0] == 'to' && _isBareToTarget(w[1])) {
    final end = w.length > 2 && _neighborNumbers.contains(w[2]) ? 3 : 2;
    note = w.sublist(0, end).join(' ');
    w.removeRange(0, end);
  }
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('grand_chain', {'who': ?who, 'places': ?places}, note);
}

/// Whether [word] is the square's bare `corner` or `opposite`, which a chain
/// or a grand chain usually goes to and which [_takeToTarget] does not read
/// (they are not [dancerWords] keys). Kept as the note, as written.
bool _isBareToTarget(String word) =>
    _cornerWords.contains(word) || word == 'opposite' || word == 'opposites';

/// Removes a bare `to opposite(s)` or `to corner(s)` at [toIdx] from [w] and
/// returns its words, for [_chain] to keep as the note; null, removing
/// nothing, when [toIdx] is not one (#2997). No neighbour number follows it
/// here: `to opposite N2` is left over, so the shared grammar still declines
/// that line. [_grandChain] reads its own bare target, which does take one.
///
/// [_takeToTarget] is tried first, so `to opposite neighbor` is still the
/// two-word series name and never the bare `opposite` with `neighbor` left
/// over.
String? _takeBareToTarget(List<String> w, int toIdx) {
  if (toIdx == -1 || toIdx + 1 >= w.length || !_isBareToTarget(w[toIdx + 1])) {
    return null;
  }
  final note = w.sublist(toIdx, toIdx + 2).join(' ');
  w.removeRange(toIdx, toIdx + 2);
  return note;
}

// The Caller's Box's standalone courtesy turn (taxonomy v23). Grammar:
//
//   <dancer>? "courtesy turn" <dancer>? <clockwise|counterclockwise>?
//                                                      ("face" <dancer>)?
//
// Read the two `<dancer>?` slots carefully: they are ALTERNATIVE POSITIONS FOR
// THE SAME VALUE (`who`), not two different params. TCB writes the subject
// before the anchor ("Partner courtesy turn"); the post-anchor position exists
// only as a fallback for a line that omits it. **`whom` is never emitted by
// this recognizer**, and that is deliberate: no corpus line writes the
// two-dancer form `<X> courtesy turn <Y>`, so filling `whom` would invent a
// reading no source states. A line that DOES name two dancers
// ("ones courtesy turn twos") therefore leaves one of them over and declines to
// `custom` — the honest outcome, not a gap. `whom` exists on the MoveDef for
// manual authoring only (the maintainer's ruling: "left out by default unless
// it actually shows up in parsing data").
//
// Lives in the SHARED core rather than the TCB dialect because the grammar is
// source-neutral — nothing in it is TCB-only notation. (ContraDB will never
// exercise it: libfigure models no courtesy turn at all.)
//
// Placement in `_recognizers` is not correctness-critical. The `courtesy turn`
// anchor phrase is consumed by no other recognizer, and every recognizer runs
// on its own copy of the word list, so this neither shadows nor is shadowed;
// it sits next to `_chain` purely for locality, since the two are choreographic
// neighbours and the chain interaction below is the thing a reader will look
// for here.
//
// Conservative, per the whole-line contract: any leftover token declines the
// line to `custom`. That single rule is what keeps every unmodelable corpus
// wording honest, WITHOUT a word of exclusion logic:
//   * a chain that also names a courtesy turn — `Ladies chain to partner with
//     double courtesy turn`, `[W1+W2] Ladies chain, with half courtesy turn in
//     center`, `Right and left through with partner with double courtesy
//     turn`, `Neighbor promenade across with double courtesy turn` (30 corpus
//     lines) — leaves `chain`/`with`/`double`/`half` over and stays whole
//     `custom`. It must: emitting a standalone courtesy turn alongside the
//     chain would double-count both the figure and its beats, and neither our
//     `chain` nor ContraDB's has a slot for the qualifier to ride in.
//   * `Partner arky courtesy turn` (7 lines) leaves `arky` over here: this
//     grammar has no model for the roles' reversed sides, so structuring the
//     rest would silently drop real choreography. The Caller's Box front end
//     reads it before this grammar does (`_tcbArky`), keeping `arky` as the
//     note the maintainer chose (2026-12-10).
//   * `Phantom partner`, `P1/P2/P4 partner`, `Next corner`, `Bottom couple`,
//     `Left-end partner and right-end partner` all leave their unmappable
//     qualifier over. (`Opposite neighbor` and `Fives` read since taxonomy
//     v41, #2907.) Those dancers are
//     deliberately unmapped (see docs/research/callersbox.md) and must decline,
//     not be approximated onto a token that means someone else.
//   * `Partner courtesy turn without hands`, `Partner courtesy turn 3/4`,
//     `Partner courtesy turn 1 // partner courtesy turn 2` leave a modifier or
//     a rotation amount over. The move has no `travel` param — the maintainer's
//     four-slot ruling gives it none — so an amount-bearing line stays custom
//     rather than losing the amount.
_Match? _courtesyTurn(List<String> w) {
  // Locate the anchor WITHOUT consuming it, so the ending-facing clause can be
  // required to FOLLOW it (see `_takeFacingDancer`).
  final anchor = _phraseIndex(w, ['courtesy', 'turn']);
  if (anchor == -1) return null;
  // Capture the ending-facing clause before any `_takeDancer` runs, so its
  // dancer can never be mistaken for the subject — the same ordering guard
  // `_chain` uses for its "to <dancer>" note. Without it, `courtesy turn face
  // N2` would resolve `who: nextNeighbors`, inverting the line's meaning.
  final endFacing = _takeFacingDancer(w, after: anchor + 2);
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['courtesy', 'turn'])) return null;
  final who2 = who ?? _takeDancer(w);
  // Emitted only when the line STATES it. Omitted otherwise, so the taxonomy's
  // default (`counterclockwise` since v37) applies without the figure claiming
  // the source said so. Every one of the 10 corpus lines that states a
  // direction says `clockwise`: a source names the rotation only when it is the
  // unusual, mirrored turn. `counterclockwise` is accepted for authoring parity.
  final direction = _takeSpinDirection(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(
    'courtesy_turn',
    {
      'who': who2 ?? 'partners',
      'direction': ?direction,
      'endFacing': ?endFacing,
    },
    null,
    who2 == null,
  );
}

/// Consumes a TRAILING `face <dancer>` clause — one that begins at or after
/// [after], the index just past the `courtesy turn` anchor — and returns the
/// canonical dancer token, or null when absent. TCB writes it as `Partner
/// courtesy turn, face N2`; the comma is stripped by `_normalize`, so `face`
/// and the dancer arrive as adjacent words.
///
/// The [after] bound is load-bearing, not defensive tidiness. Scanning the
/// whole list would let a `face` clause that PRECEDES the move name be lifted
/// out before the main parse runs, so an unattested word order like `face N2
/// courtesy turn` would structure as though it were the attested one. No source
/// writes the facing first, and this file's settled posture on unattested word
/// order is to DECLINE rather than to normalise it into a reading the source
/// never expressed (cf. `_takeLeadingDancer`, which exists for exactly this
/// reason). With the bound, such a line leaves `face`/`n2` over and correctly
/// falls to `custom`.
///
/// The value is a **DANCER**, not a cardinal facing: all 13 attested lines say
/// `face N0`/`N2`/`N3`. TCB does also write cardinal facings (`Ones courtesy
/// turn; face down`), but always after a `;`, and The Caller's Box importer
/// splits the line there first, so the clause never reaches this reader with
/// the move (it becomes the figure's note where the move reads). Requiring the
/// very next word to be a dancer keeps a cardinal out of this param without the
/// `;` too: `face down` resolves no dancer, so it is left as leftover and
/// declines the line.
String? _takeFacingDancer(List<String> w, {required int after}) {
  // The scan STARTS at `after` (the index just past the anchor) rather than
  // searching the whole list and rejecting an early hit on the following line.
  // The bound IS the contract, so it belongs in the search call: a guard on the
  // next line is invisible to every cheap check — a grep for the bare search, an
  // eye-skim, a reviewer scanning a diff hunk — and reading such a search as
  // unbounded is then a reasonable, wrong conclusion. (Deliberately phrased
  // without quoting the unbounded form: writing it here, even as an example,
  // would put the very string back into the file and re-create the false grep
  // hit this exists to remove.)
  final i = w.indexOf('face', after);
  if (i == -1 || i + 1 >= w.length) return null;
  final token = dancerWords[w[i + 1]];
  if (token == null) return null;
  // Absorb TCB's redundant "N2 neighbor" pairing, mirroring `_takeDancer`.
  var end = i + 2;
  if (w[i + 1].length == 2 &&
      w[i + 1].startsWith('n') &&
      end < w.length &&
      (w[end] == 'neighbor' || w[end] == 'neighbors')) {
    end++;
  }
  w.removeRange(i, end);
  return token;
}

_Match? _rightLeftThrough(List<String> w) {
  // Optional leading "on left/right diagonal" and/or "same-role" qualifier.
  final diag = _takeDiagonal(w);
  final sameRole =
      _consumePhrase(w, ['same-role']) || _consumePhrase(w, ['same', 'role']);
  final ok =
      _consumePhrase(w, ['right', 'left', 'through']) ||
      _consumePhrase(w, ['right', 'and', 'left', 'through']);
  if (!ok) return null;
  String? dir = diag;
  if (dir == null) {
    if (_consumePhrase(w, ['across'])) {
      dir = 'across';
    } else if (_consumePhrase(w, ['along'])) {
      dir = 'along';
    }
  }
  // TCB writes "...right and left through with partner/neighbor" exclusively;
  // consume the trailing "with <dancer>" qualifier (no structured slot; a line
  // of the caller's own keeps it as a note, see parseFigureLinesFanOut), plus
  // an optional numeric neighbor tag ("with neighbor N2"). The tag is kept as
  // a `with N2` note, in the bracket notes' spelling: it is the only place the
  // line says which neighbours are met, which is where a Caller's Box dance
  // marks its progression.
  String? neighborTag;
  if (_consumePhrase(w, ['with'])) {
    // The tag first: a bare "with N3" would otherwise be taken as the dancer.
    // Kept only when it tags the neighbours ("with neighbor N2", "with N2"),
    // never another dancer ("with partner N2"). A tag written before another
    // dancer ("with N2 partner") is not a reading this knows: it stays custom,
    // so the text is kept rather than the tag dropped.
    final tagAt = w.indexWhere(_neighborNumbers.contains);
    neighborTag = _takeNeighborNumber(w);
    final before = [...w];
    final dancer = _takeDancer(w);
    // Where the dancer stood: the first word _takeDancer removed.
    var dancerAt = 0;
    while (dancerAt < w.length && w[dancerAt] == before[dancerAt]) {
      dancerAt++;
    }
    if (dancer != null && dancer != 'neighbors') {
      if (neighborTag != null && tagAt <= dancerAt) return null;
      neighborTag = null;
    }
  }
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  // right_left_through has no same-role slot, so the same-role variant is
  // preserved as a note (the move + dir still structure faithfully).
  final notes = [
    if (sameRole) 'same-role',
    if (neighborTag != null) 'with ${neighborTag.toUpperCase()}',
  ];
  return _Match('right_left_through', {
    'where': ?dir,
  }, notes.isEmpty ? null : notes.join('; '));
}

_Match? _passThrough(List<String> w) {
  if (_phraseIndex(w, ['pass', 'through']) == -1) return null;
  final mirror = _takeMirror(w);
  if (mirror.declines) return null;
  // A mirror pass through names the pairs that pass (`Neighbor mirror pass
  // through along`), read as `who` (v40). Only a mirror one: a plain pass
  // through's subject is not read here, as it never has been (see
  // `_walkForwardTo` for why The Caller's Box's subject is not `who`).
  final who = mirror.mirror ? _takeDancer(w) : null;
  if (!_consumePhrase(w, ['pass', 'through'])) return null;
  String? dir;
  if (_consumePhrase(w, ['across'])) {
    dir = 'across';
  } else if (_consumePhrase(w, ['along'])) {
    dir = 'along';
  }
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('pass_through', {
    'who': ?who,
    'where': ?dir,
    if (mirror.mirror) 'shoulder': mirrorSide,
    mirrorCenterParam: ?mirror.center,
  });
}

/// Tier B (#733): TCB writes "Walk forward to N2" / "… to shadow" / "… to N1"
/// / "… to partner" / "… to N0" / "… to N3" — a **pass through**. (Line counts
/// and the population they are measured over live in the `walk forward` census
/// in `docs/research/callersbox.md`; they are not repeated here, where they
/// would drift silently the next time the mirror is re-pulled and could not
/// state their own population filter.)
///
/// `to <dancer>` names the DESTINATION you arrive at, not a dancer you pass:
/// you walk forward past your current neighbour and finish facing the named
/// one. That is the standard contra progression, which is why the next line so
/// often dances WITH that dancer (`(4) Walk forward to N1` / `(12) N1 neighbor
/// swing`) — "walk forward to N2" then "<figure> with N2" is the same
/// choreography as "pass through (from N1 to N2)" then "<figure> with N2".
///
/// `pass_through` has no destination param, so the destination is preserved
/// VERBATIM as the figure's note (`to n2`), the same shape [_chain] uses for
/// its `to <dancer>` target (maintainer ruling on #729: parse the recognized
/// figure, preserve the remainder as a note). This is what keeps `to n0` /
/// `to n1` / `to shadow` — which are NOT the ordinary progression target —
/// recoverable instead of flattened into an undifferentiated pass through.
///
/// Deliberately narrow (prefer-custom):
/// - The line must LEAD with "walk forward to", after at most one dancer word
///   naming who walks ("Women walk forward to N2"). That subject is NOT read
///   as `who`, which stays unstated: The Caller's Box uses it too unevenly to
///   say who passes whom (the maintainer's ruling, 2026-11-26, after
///   reviewing real lines). It leads the note instead (`role2s to n2`), so
///   the line keeps every word it stated.
/// - `where` and `shoulder` are NEVER written. `pass_through` declares
///   `along`/`right` as its own taxonomy defaults; writing either here would
///   assert a direction and a shoulder the source did not state.
/// - The destination must resolve to exactly one dancer set. A non-dancer
///   destination ("to center", "to next star", "to second person"), a qualified
///   one ("to shadow S1", "to same-role neighbor") or any other leftover token
///   declines to custom — as does every walk-forward line carrying a travel
///   qualifier ("walk forward on left diagonal to N1"), which never reaches the
///   leading anchor.
_Match? _walkForwardTo(List<String> w) {
  // A leading subject ("Women walk forward to N2") is kept in the note, not
  // read as `who`: The Caller's Box uses the subject too unevenly to say who
  // passes whom (the maintainer's ruling, 2026-11-26).
  final subject = w.isNotEmpty && dancerWords.containsKey(w[0]) ? w[0] : null;
  final at = subject == null ? 0 : 1;
  if (w.length < at + 4 ||
      w[at] != 'walk' ||
      w[at + 1] != 'forward' ||
      w[at + 2] != 'to') {
    return null;
  }
  final dest = w[at + 3];
  if (!dancerWords.containsKey(dest)) return null;
  var end = at + 4;
  var note = subject == null ? 'to $dest' : '$subject to $dest';
  // Absorb an optional trailing N-tag ("to neighbor N2") exactly as `_chain`
  // does, so the numeric qualifier does not survive as leftover → custom.
  if (end < w.length && _neighborNumbers.contains(w[end])) {
    note = '$note ${w[end]}';
    end++;
  }
  w.removeRange(0, end);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('pass_through', const {}, note);
}

// "pass the ocean" — the pass-through-to-an-ocean-wave figure (issue #290).
// Distinct from `pass_through`: the pass-through is intrinsic and the figure
// ends in a wave. A bare line states no balance/hands, so only the move id
// (plus an optional direction) is emitted; the MoveDef defaults supply the
// rest. "the" is filler, so "pass ocean" is accepted too. Deliberately does
// NOT recognise the legacy "form an ocean wave" phrasing — that stays custom
// here (the ContraDB adapter now maps it to pass_the_ocean; the legacy move
// was removed at v14).
_Match? _passTheOcean(List<String> w) {
  if (!_consumePhrase(w, ['pass', 'the', 'ocean']) &&
      !_consumePhrase(w, ['pass', 'ocean'])) {
    return null;
  }
  String? dir;
  if (_consumePhrase(w, ['across'])) {
    dir = 'across';
  }
  _dropFiller(w);
  return w.isEmpty ? _Match('pass_the_ocean', {'where': ?dir}) : null;
}

// "form a wave" / "form short waves" / "form a short wave" / "form (a) wave of
// four" — the default short-wave case (issue #290; the "of four" wordings and
// the `with <dancer>` tail added at #295, TCB's dominant phrasings at ~1,000
// corpus clauses). Conservative: only the move id, an optional direction and an
// explicitly-stated `sides` pair are emitted; the rest come from defaults.
//
// Does not match the long-wave lines ("form a long wave", "form long waves") —
// their tokens are never consecutive with these phrases — so it neither shadows
// nor is shadowed. Waves of a DIFFERENT size ("form wave of two/three/six"),
// and the qualified formations TCB writes as "form NEW wave …", "form DIAGONAL
// wave of four", "form INTERSECTING/INTERLOCKING waves" all leave an
// unexplained token behind, so they still fall to custom (prefer-custom): the
// leading qualifier is never consumed and "of two/three/…" never matches.
_Match? _formShortWaves(List<String> w) {
  // Caller's Companion's `make short waves`, `make short wave` and `make wave
  // of 4` are form short waves (maintainer decision, #1975); the same with an
  // article or `four` (`make a short wave`, `make a wave of four`) is the
  // author's call. A bare `make a wave` names no kind of wave and is not read.
  if (w.isNotEmpty && w.first == 'make') {
    final made = [...w]..[0] = 'form';
    if (!_madeShortWave.any((phrase) => _startsWith(made, phrase))) {
      return null;
    }
    w[0] = 'form';
  }
  if (!_consumePhrase(w, ['form', 'a', 'wave', 'of', 'four']) &&
      !_consumePhrase(w, ['form', 'wave', 'of', 'four']) &&
      !_consumePhrase(w, ['form', 'a', 'wave', 'of', '4']) &&
      !_consumePhrase(w, ['form', 'wave', 'of', '4']) &&
      !_consumePhrase(w, ['form', 'a', 'wave']) &&
      !_consumePhrase(w, ['form', 'wave']) &&
      !_consumePhrase(w, ['form', 'a', 'short', 'wave']) &&
      !_consumePhrase(w, ['form', 'short', 'wave']) &&
      !_consumePhrase(w, ['form', 'short', 'waves'])) {
    return null;
  }
  String? dir;
  if (_consumePhrase(w, ['across'])) {
    dir = 'across';
  }
  // TCB names the pair on the ENDS of the wave as a "with <dancer>" tail
  // ("form wave of four with N2" / "… with shadow") — that is the `sides` pair.
  // Only consumed when the "with" is actually present, so no pair is invented.
  String? sides;
  if (_consumePhrase(w, ['with'])) {
    sides = _takeDancer(w);
    if (sides == null) return null; // "with <unknown>" -> custom.
  }
  _dropFiller(w);
  return w.isEmpty
      ? _Match('form_short_waves', {'axis': ?dir, 'sides': ?sides})
      : null;
}

/// The `make …` phrasings read as form short waves (see [_formShortWaves]),
/// each with `make` already read as `form`.
const List<List<String>> _madeShortWave = [
  ['form', 'short', 'waves'],
  ['form', 'short', 'wave'],
  ['form', 'a', 'short', 'wave'],
  ['form', 'wave', 'of', '4'],
  ['form', 'wave', 'of', 'four'],
  ['form', 'a', 'wave', 'of', '4'],
  ['form', 'a', 'wave', 'of', 'four'],
];

bool _startsWith(List<String> w, List<String> phrase) {
  if (w.length < phrase.length) return false;
  for (var i = 0; i < phrase.length; i++) {
    if (w[i] != phrase[i]) return false;
  }
  return true;
}

/// Caller's Companion's `Balance wave and slide to the right` is one Rory
/// O'More with its balance, and so is `Balance and slide` (maintainer decision
/// 11 on #1975). Requiring the side is the author's call (#2088): a bare
/// `Balance and slide` is declined here and reads as a balance noting
/// `and slide`, because a Rory O'More's `slide` defaults to `right`, which would
/// invent a direction the line never gave. `Balance long wave and slide` is the
/// same with the long wave as the note, and a line that names who slides (`… and Larks slide to the
/// right`) is not read (maintainer decisions). Reading `Balance wave of 4 and
/// slide` the same way, and not reading anything after the side, is the
/// author's call.
_Match? _balanceAndSlide(List<String> w) {
  if (!_consumePhrase(w, ['balance'])) return null;
  _consumePhrase(w, ['the']);
  final long = _consumePhrase(w, ['long']);
  if (_consumePhrase(w, ['waves']) || _consumePhrase(w, ['wave'])) {
    if (!_consumePhrase(w, ['of', '4'])) _consumePhrase(w, ['of', 'four']);
  } else if (long) {
    return null;
  }
  if (!_consumePhrase(w, ['and', 'slide'])) return null;
  _consumePhrase(w, ['to']);
  _consumePhrase(w, ['the']);
  final slide = _takeSide(w);
  if (slide == null) return null;
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('rory_o_more', {
    'balance': true,
    'slide': slide,
  }, long ? 'long wave' : null);
}

_Match? _promenade(List<String> w) {
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['promenade'])) return null;
  final who2 = who ?? _takeDancer(w);
  // Consume an optional trailing direction (promenade's `where` param). Prior to
  // this it was never consumed, so any directed promenade fell to custom. The
  // display's diagonal and facing phrases are read too (#2121).
  final dir = _takeDirection(w);
  final turn = _takeSpinDirection(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('promenade', {'who': ?who2, 'where': ?dir, 'direction': ?turn});
}

/// Tier B: TCB writes "Shift left/right" *and* "Slide left/right" for a slide
/// along the set (the Becket slide to the next couple). Both are the same
/// `slide_along_set` move; TCB's "Slide right (past N)" spells the passed dancer
/// in a `(past …)` annotation, which `_normalize` strips (all 25 surveyed
/// "Slide" lines are this Becket slide, never a progression/other sense). A
/// direction is required — a bare "shift"/"slide" is too ambiguous → custom.
///
/// A line that names who shifts ("Men shift left", "Twos shift up") is the
/// `shift` move (taxonomy v40): that group sidesteps, and nobody else. The
/// dancers must lead, and only "shift" reads this way, never "slide". A line
/// with no dancers stays `slide_along_set`, which is how TCB writes everyone
/// sliding, so this reading never takes one of those lines. A leading
/// `everyone` does not structure: `shift.who` does not offer it (everyone
/// shifting is the slide), so the match fails validation and the line stays
/// custom. A count of places ("Men shift left one place", "two places") is
/// kept as the note, in the line's words; no param holds it. So is a
/// destination, by the maintainer's ruling (2026-11-24): a group shift's tail
/// ([_shiftTailStarts]) and a bare shift's `to <dancer>` or `with neighbor`
/// ([_isSlideTail]).
_Match? _shift(List<String> w) {
  final who = _takeLeadingDancer(w);
  if (who != null) return _groupShift(who, w);
  if (!_consumePhrase(w, ['shift']) && !_consumePhrase(w, ['slide'])) {
    return null;
  }
  final slide = _takeSide(w);
  if (slide == null) return null;
  final tail = _isSlideTail(w) ? _tailNote(w) : null;
  if (tail != null) w.clear();
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('slide_along_set', {'slide': slide}, tail);
}

/// Whether [w], what is left of a slide line after its side, says where or
/// with whom everyone slides: `to <dancer>` ("Shift left to N2") or `with
/// neighbor [<dancer>]` ("Shift left with neighbor"). Such a tail is kept as
/// the note, in the line's words. Anything else leaves the line custom.
bool _isSlideTail(List<String> w) {
  if (w.length == 2 && w[0] == 'to') return _isSlideTarget(w[1]);
  if ((w.length == 2 || w.length == 3) &&
      w[0] == 'with' &&
      (w[1] == 'neighbor' || w[1] == 'neighbors')) {
    return w.length == 2 || _dancerCodeRe.hasMatch(w[2]);
  }
  return false;
}

/// Who a bare slide goes to: a Caller's Box code (`N2`, `P1`, `S1`, `N`) or
/// a neighbour, partner or shadow by name.
bool _isSlideTarget(String word) =>
    _dancerCodeRe.hasMatch(word) || _slideTargetWords.contains(word);

const Set<String> _slideTargetWords = {
  'neighbor', 'neighbors', 'partner', 'partners', 'shadow', 'shadows', //
};

/// The rest of a `<who> shift <direction> [<n> place(s)]` line, after [who];
/// see [_shift].
_Match? _groupShift(String who, List<String> w) {
  if (w.length < 2 || w[0] != 'shift') return null;
  final direction = w[1];
  if (!_shiftDirectionWords.contains(direction)) return null;
  final rest = w.sublist(2);
  String? note;
  final count = rest.length == 2 ? _castPlaceCount(rest[0]) : null;
  if (count != null && rest[1] == (count == 1 ? 'place' : 'places')) {
    note = rest.join(' ');
  } else if (_isShiftDestination(rest)) {
    note = _tailNote(rest);
  } else if (rest.isNotEmpty) {
    return null;
  }
  return _Match('shift', {'who': who, 'direction': direction}, note);
}

const Set<String> _shiftDirectionWords = {'left', 'right', 'up', 'down'};

/// Whether [w], the rest of a group shift after its direction, only says
/// where the group goes, which [_groupShift] keeps as the note: "Women shift
/// right to next woman's position", "Men shift right behind neighbor",
/// "Women shift left a step until across from N3 women", "one step", "to
/// bottom" (The Caller's Box's `Ones sashay down to bottom`).
///
/// It must open with `to`, `behind`, `until`, `one step` or `a step`, and
/// every word must be a place or dancer word ([_destinationWords], a dancer
/// code or name, or its possessive). Any other word, such as a move ("to
/// swing"), a conjunction ("and allemande") or a `face …` clause, leaves the
/// line custom: inside a `||` side a clause's `;` or `,` is already gone, so
/// this is what keeps a second figure out of the note.
bool _isShiftDestination(List<String> w) {
  final opens =
      (w.isNotEmpty && _shiftTailStarts.contains(w[0])) ||
      (w.length >= 2 && (w[0] == 'one' || w[0] == 'a') && w[1] == 'step');
  return opens && w.every(_isDestinationWord);
}

bool _isDestinationWord(String word) {
  final stem = word.endsWith("'s") ? word.substring(0, word.length - 2) : word;
  return _destinationWords.contains(stem) ||
      _dancerCodeRe.hasMatch(stem) ||
      _slideTargetWords.contains(stem);
}

const Set<String> _shiftTailStarts = {'to', 'behind', 'until'};

const Set<String> _destinationWords = {
  'to', 'behind', 'until', 'across', 'from', 'one', 'a', 'step', 'the', //
  'next', 'new', 'original', 'place', 'position', 'ones', 'twos', //
  'role1', 'role2', 'role1s', 'role2s', 'top', 'bottom', //
};

/// A shift or slide line's tail as its note. The words are lowercased by
/// [_normalize], so a Caller's Box dancer code (`n2`, `p1`, `s1`, `n`, `w`),
/// possessive or not, is put back in capitals ("to N2", "to N2's place"),
/// as the source writes it.
String _tailNote(List<String> w) =>
    [for (final word in w) _restoreDancerCode(word)].join(' ');

/// [word] with a dancer code, or the code a possessive is made from ("n2's"),
/// in capitals; any other word as it is.
String _restoreDancerCode(String word) {
  final possessive = word.endsWith("'s");
  final stem = possessive ? word.substring(0, word.length - 2) : word;
  if (!_dancerCodeRe.hasMatch(stem)) return word;
  return possessive ? "${stem.toUpperCase()}'s" : stem.toUpperCase();
}

final RegExp _dancerCodeRe = RegExp(r'^(?:[nps]\d?|n\d[mw]|[mw])$');

/// Tier A: TCB writes "Men give-and-take partner" / "Men give-and-take
/// neighbor" (hyphenated; TCB never spells the "give & take only" variant, so
/// `give` stays on its `true` default). The LEADING role is the giver (`who`,
/// restricted to role1s/role2s) and the TRAILING relationship is the target
/// (`whom`). Both are stated in-text — nothing is defaulted from an annotation.
/// The giver must LEAD and must be role1s/role2s, and the target must be
/// present; anything else (no leading role, a giver outside role1s/role2s, a
/// missing target, or leftover tokens) is rejected → custom rather than
/// structuring an unattested word order or dropping choreography.
_Match? _giveAndTake(List<String> w) {
  final who = _takeLeadingDancer(w); // leading giver role (must lead)
  final isGiveTake =
      _consumePhrase(w, ['give-and-take']) ||
      _consumePhrase(w, ['give', 'and', 'take']);
  if (!isGiveTake) return null;
  final whom = _takeLeadingDancer(w); // target relationship (leads remainder)
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  // The giver's domain is role1s/role2s only, and the target must be stated;
  // otherwise fall back to custom (never coerce a default giver/target).
  if (who != 'role1s' && who != 'role2s') return null;
  if (whom == null) return null;
  return _Match('give_and_take', {'who': who, 'whom': whom});
}

/// Tier A: TCB writes "Ones/Twos turn contra corners" (16 beats) — it ALWAYS
/// names the turning couple and uses the identifying "turn" lead word. The
/// LEADING dancer set maps to `who`; both the leading couple and the "turn"
/// keyword are REQUIRED. TCB never spells the embedded turning figure inline,
/// so contra_corners' `custom` text stays empty (its taxonomy default). A bare
/// "contra corners", a missing "turn", a dancer that does not lead, or any
/// leftover token all force the custom fallback (defaulting `who` would
/// fabricate the couple).
///
/// A trailing `1/2` is half a contra corners (taxonomy v41, #2847): `Ones
/// turn contra corners 1/2`, 8 beats. It is the only fraction the Caller's
/// Box writes on one, and the only one the move holds besides full, so any
/// other amount leaves a token and the line custom.
///
/// The app's own display of a half one, `ones contra corners halfway`, reads
/// back too (#2121's round trip): a trailing `halfway` is half, and with it
/// the `turn` is not needed, as the display does not write one. Without
/// `halfway` the `turn` is still required. ContraDB's front end reads a
/// `<who> contra corners` line first, as a full one with any tail its note,
/// so a ContraDB import never reaches this and never sets the fraction.
_Match? _contraCorners(List<String> w) {
  final who = _takeLeadingDancer(w);
  if (who == null) return null; // couple must be stated and lead
  final turn = _consumePhrase(w, ['turn']); // identifying "turn" keyword
  if (!_consumePhrase(w, ['contra', 'corners'])) return null;
  final halfway = _consumePhrase(w, ['halfway']);
  if (!turn && !halfway) return null;
  final half = halfway || _consumePhrase(w, ['1/2']);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('contra_corners', {
    'who': who,
    if (half) contraCornersFractionParam: 'half',
  });
}

_Match? _longLines(List<String> w) {
  // TCB writes "In long lines, ..." exclusively; consume the leading "in".
  _consumePhrase(w, ['in']);
  if (!_consumePhrase(w, ['long', 'lines'])) return null;
  // Accept only the canonical "[go] forward and back" descriptor, or bare
  // "long lines"; a partial "forward"/"back"/"and" alone is NOT enough — it
  // would leave the phrase half-described, so it falls through to custom.
  _consumePhrase(w, ['go']);
  _consumePhrase(w, ['forward', 'and', 'back']);
  _dropFiller(w);
  return w.isEmpty ? const _Match('long_lines') : null;
}

/// Tier A: TCB writes "Slice left/right" (dance id 1860 "Power Surge"). The
/// direction maps to the `slice` choice param; `by`/`return` stay on their
/// taxonomy defaults. A side is required — a bare "slice" is too ambiguous, so
/// it falls to custom.
_Match? _slice(List<String> w) {
  if (!_consumePhrase(w, ['slice'])) return null;
  final side = _takeSide(w);
  _dropFiller(w);
  if (side == null || w.isNotEmpty) return null;
  return _Match('slice', {'slice': side});
}

/// Tier A: TCB writes "Turn alone" / "Ones turn alone" (dance ids 25, 2), and
/// "Women turn around", which is the same move *(user-ruled 2026-11-27)*. An
/// optional dancer set maps to `who`; otherwise the taxonomy default
/// (everyone) applies. After `turn alone` the set may also follow the phrase;
/// after `turn around` it may not, because a dancer there is the one turned
/// around (`turn around your partner`), not the one turning, so such a line
/// stays text.
_Match? _turnAlone(List<String> w) {
  // `turn around` must end the clause: anything after it is what is turned
  // around. Checked before [_takeDancer], which takes a set from anywhere.
  final around =
      w.length >= 2 && w[w.length - 2] == 'turn' && w[w.length - 1] == 'around';
  final who = _takeDancer(w);
  final alone = _consumePhrase(w, ['turn', 'alone']);
  if (!alone && !(around && _consumePhrase(w, ['turn', 'around']))) {
    return null;
  }
  final who2 = who ?? (alone ? _takeDancer(w) : null);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('turn_alone', {'who': ?who2});
}

_Match? _turnAsCouples(List<String> w) {
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['turn', 'as', 'couples'])) return null;
  final who2 = who ?? _takeDancer(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(
    'turn_as_couples',
    {'who': who2 ?? 'partners'},
    null,
    who2 == null,
  );
}

/// Tier A: TCB writes "Partner poussette clockwise 1/2" (dance id 488 "Rough
/// Ride"). The spin word maps to `direction` (spinDirection) and the fraction to
/// `fraction`. Anything else left over (e.g. "draw", or a non-half fraction like
/// "9/16") forces the custom fallback.
_Match? _poussette(List<String> w) {
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['poussette'])) return null;
  final who2 = who ?? _takeDancer(w);
  final spin = _takeSpinDirection(w);
  final amount = _takeFractionAmount(w);
  String? frac;
  if (amount != null) {
    frac = 'other';
  } else if (_consumePhrase(w, ['1/2']) ||
      _consumePhrase(w, ['half', 'way']) ||
      _consumePhrase(w, ['halfway']) ||
      _consumePhrase(w, ['half'])) {
    frac = 'half';
  } else if (_consumePhrase(w, ['full']) || _consumePhrase(w, ['1'])) {
    frac = 'full';
  }
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('poussette', {
    'who': ?who2,
    'direction': ?spin,
    'fraction': ?frac,
    fractionAmountParam: ?amount,
  });
}

/// Removes and returns a mixed fraction amount, `1 1/4` to `2 1/2` (the
/// display's `1½` is normalized to `1 1/2`), for a figure 8 or poussette
/// whose fraction no named value states (#2120). Null, leaving [w] as it was,
/// when there is none. A bare `2` is not read: a lone digit is too often a
/// dancer number or a position note.
double? _takeFractionAmount(List<String> w) {
  const parts = {'1/4': 0.25, '1/2': 0.5, '3/4': 0.75};
  for (var i = 0; i + 1 < w.length; i++) {
    final whole = switch (w[i]) {
      '1' => 1,
      '2' => 2,
      _ => null,
    };
    final part = parts[w[i + 1]];
    if (whole == null || part == null) continue;
    final amount = whole + part;
    if (!isFractionAmount(amount)) continue;
    w.removeRange(i, i + 2);
    return amount;
  }
  return null;
}

/// Issue #295: standalone `orbit` — TCB writes "Men orbit clockwise 1/2" /
/// "Women orbit counterclockwise 1/2". Conservative whole-line recognition:
/// the rotation direction (`direction`, reusing `ParamKind.spinDirection`) and the
/// travel amount (`travel`) must BOTH be stated; a bare "orbit", a missing
/// direction or amount, or any leftover token yields null so the line degrades
/// to a faithful custom figure. An optional trailing "around" (the ContraDB
/// combined-side phrasing "… orbit clockwise ½ around") is consumed as filler
/// so the recognizer still fully accounts for the line. Only `who` falls back
/// to a default (flagged as an assumed subject), never the direction/amount.
_Match? _orbit(List<String> w) {
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['orbit'])) return null;
  final who2 = who ?? _takeDancer(w);
  final spin = _takeSpinDirection(w);
  if (spin == null) return null; // an orbit always states its direction
  final amount = _takeRotation(w);
  if (amount == null) return null; // the amount is never fabricated
  _consumePhrase(w, ['around']); // optional ContraDB-side trailing token
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(
    'orbit',
    {'who': who2 ?? 'ones', 'direction': spin, 'travel': amount},
    null,
    who2 == null,
  );
}

/// Issue #295: TCB's `mad robin`. TCB writes the figure with detail ContraDB
/// does not model — "Mad robin clockwise around neighbor", "Mad robin
/// counterclockwise around partner", "Mad robin clockwise 1 & 1/2 around
/// neighbor N2" — and states BOTH facts on every surveyed line (24/24 in a
/// 5,147-line sample), so both are REQUIRED here:
/// - the rotation `direction` (TCB glossary: "a clockwise mad robin begins with
///   the left-hand person going in front"), and
/// - the "around `<whom>`" target (TCB glossary: "you travel in an oval around
///   the person at your side… **Who you go around is listed**").
///
/// `whom` is deliberately NOT folded into `who`: ContraDB's `who` names which
/// pair steps IN FRONT (`madRobinWords` renders "`<who>` in front"), a different
/// concept, so reusing it would invert the meaning of every ContraDB import.
/// TCB never states the in-front role, so `who` is explicitly stored as
/// `unspecified` rather than defaulting to a fabricated subject.
///
/// A rotation amount is optional (TCB states one on 2/24 lines) and maps to the
/// existing `travel` — ContraDB's `circling`/`once_around` angle. A missing
/// direction, a missing "around `<target>`", or ANY leftover token yields null so
/// the line degrades to a faithful custom figure.
_Match? _madRobin(List<String> w) {
  if (_phraseIndex(w, ['mad', 'robin']) == -1) return null;
  final mirror = _takeMirror(w);
  if (mirror.declines) return null;
  if (!_consumePhrase(w, ['mad', 'robin'])) return null;
  final spin = _takeSpinDirection(w);
  // A mirror is the direction (v41): the two pairs turn opposite ways, so a
  // mirror line that also states one contradicts itself.
  if (mirror.mirror && spin != null) return null;
  final direction = mirror.mirror ? mirrorSide : spin;
  if (direction == null) return null; // TCB always states the direction
  final turn = _takeRotation(w);
  if (!_consumePhrase(w, ['around'])) return null;
  final whom = _takeRelationship(w);
  if (whom == null) return null; // and always states what you go around
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(
    'mad_robin',
    {
      'who': ParamVocab.unspecified,
      'direction': direction,
      'travel': ?turn,
      'whom': whom,
      mirrorCenterParam: ?mirror.center,
    },
    null,
    false,
  );
}

/// Issue #295: TCB's `butterfly whirl` — "Partner butterfly whirl
/// counterclockwise", "N2 neighbor butterfly whirl clockwise". TCB's glossary
/// defines the figure as "two people … rotate clockwise or counterclockwise
/// about a common center", and states BOTH the pair and the direction on every
/// surveyed line (18/18), so both are required here. ContraDB models `beats`
/// alone, so its own recognizer (`contradb_figure_dialect.dart`) is unchanged
/// and keeps asserting neither.
///
/// There is deliberately NO rotation-amount slot: TCB states an amount on 4/18
/// lines ("… counterclockwise 1 & 1/2"), but neither ContraDB nor the TCB
/// glossary models one, so those lines correctly stay custom (prefer-custom)
/// rather than having the amount silently dropped from a structured figure.
_Match? _butterflyWhirl(List<String> w) {
  final who = _takeRelationship(w);
  if (!_consumePhrase(w, ['butterfly', 'whirl'])) return null;
  final who2 = who ?? _takeRelationship(w);
  if (who2 == null) return null; // TCB always names the whirling pair
  final direction = _takeSpinDirection(w);
  if (direction == null) return null; // … and always states the direction
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('butterfly_whirl', {'who': who2, 'direction': direction});
}

/// Free-text phrasing of a hey with a starting position: "half hey, ladies start
/// by the right", "full hey, ones start by the left", and Caller's Companion's
/// "Half Hey, Robins start right shoulder" (#1975). Maps onto the taxonomy's
/// existing hey params: `length`, `pass1` (the pair that starts), `shoulder`
/// (the shoulder of the first pass), and from Caller's Companion's wording
/// `where` (a leading "left/right diagonal") and a ricochet flag.
///
/// Both the starting pair and the shoulder are REQUIRED: a bare "half hey" is
/// not matched here (an import keeps it custom; free-text entry reads it as a
/// name, see `typed_figure_names.dart`), and any leftover token yields null so
/// the line degrades to a faithful custom figure.
///
/// The "start" wording (also "starts") must state a length.
///
/// Lengths: half (`1/2`) and full, and the partial `1/4` → `lessThanHalf` and
/// `3/4` → `betweenHalfAndFull`, as the Caller's Box pass-list decoder maps
/// them. A trailing "`role` ricochet" is read only on a half hey started by a
/// role: the ricochet flags count the same-role passes through the centre, so
/// the starting role's is `rico1` and the other role's `rico2` (maintainer
/// decision, #1975). Any other ricochet keeps the line custom.
_Match? _heyStartBy(List<String> w) {
  // A dash may stand between the hey and its start ("3/4 Hey - Neighbor
  // start Right shoulder").
  w.removeWhere(_standaloneDashes.contains);
  String? where;
  if (w.length >= 2 &&
      (w[0] == 'left' || w[0] == 'right') &&
      w[1] == 'diagonal') {
    where = w[0] == 'left' ? 'leftDiagonal' : 'rightDiagonal';
    w.removeRange(0, 2);
  }
  String? ricochetBy;
  if (w.length >= 2 && w.last == 'ricochet') {
    ricochetBy = dancerWords[w[w.length - 2]];
    if (ricochetBy == null) return null;
    w.removeRange(w.length - 2, w.length);
  }
  String? length;
  for (final MapEntry(key: word, value: named) in _heyLengths.entries) {
    if (_consumePhrase(w, [word, 'hey'])) {
      length = named;
      break;
    }
  }
  if (length == null && !_consumePhrase(w, ['hey'])) return null;
  final startBy = _consumePhrase(w, ['start', 'by']);
  if (!startBy &&
      !_consumePhrase(w, ['start']) &&
      !_consumePhrase(w, ['starts'])) {
    return null;
  }
  // Caller's Companion always states the length; without one, the half-hey
  // default could contradict the line's beats (a 16-beat hey is a full one),
  // so only the older "start by" phrasing may leave it out.
  if (length == null && !startBy) return null;
  final pass1 = _takeDancer(w);
  if (pass1 == null) return null;
  final shoulder = _takeSide(w);
  if (shoulder == null) return null;
  _consumePhrase(w, ['shoulders']) || _consumePhrase(w, ['shoulder']);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  String? rico;
  if (ricochetBy != null) {
    const roles = {'role1s', 'role2s'};
    if (length != 'half' ||
        !roles.contains(pass1) ||
        !roles.contains(ricochetBy)) {
      return null;
    }
    rico = ricochetBy == pass1 ? 'rico1' : 'rico2';
  }
  return _Match('hey', {
    'pass1': pass1,
    'length': ?length,
    'shoulder': shoulder,
    'where': ?where,
    ?rico: true,
  });
}

const Set<String> _standaloneDashes = {'-', '\u2013', '\u2014'};

/// The hey lengths [_heyStartBy] reads before "hey" (#1975 adds `1/2` and the
/// partial lengths).
const Map<String, String> _heyLengths = {
  'half': 'half',
  '1/2': 'half',
  'full': 'full',
  '1/4': 'lessThanHalf',
  '3/4': 'betweenHalfAndFull',
};

/// Removes and returns a set direction from anywhere in [w], worded as the
/// figure display words one: `across`, `along`, or one of
/// [displayDirectionPhrases] (`on right diagonal`, `facing in`; #2121). Null,
/// consuming nothing, when [w] states none.
String? _takeDirection(List<String> w) {
  if (_consumePhrase(w, ['across'])) return 'across';
  if (_consumePhrase(w, ['along'])) return 'along';
  for (final MapEntry(key: token, value: phrase)
      in displayDirectionPhrases.entries) {
    if (_consumePhrase(w, phrase.split(' '))) return token;
  }
  return null;
}

/// The changes in a full circular hey, which its display states with no extent.
const int _circularHeyFullCircuit = 4;

/// Extent words of a circular hey -> number of changes (quarters of a full
/// four-change circuit). `1/2` is the only non-quarter spelling accepted.
final Map<String, int> _circularHeyExtents = {
  for (var n = 1; n <= 10; n++) '$n/4': n,
  '1/2': 2,
  'full': 4,
};

/// `circular_hey` (taxonomy v36): "3/4 circular hey, neighbors pass right
/// across" / "full circular hey, ones pass left along", plus the "square hey"
/// alias (ADR-006 §7.4). This is the shape the display renderer writes for
/// every count except the full circuit: four changes (the default) renders with
/// no extent ("circular hey, neighbors pass right across").
///
/// Every other fact the move stores is REQUIRED from the text, never defaulted:
/// the group that passes first, the shoulder and the direction. The extent is
/// a quarter-fraction of a full circuit (`N/4` -> `changes: N`, `1/2` -> 2,
/// `full` -> 4); a line that states the rest and no extent is the display's
/// four changes (#2121). That reverses the earlier rule that such a line stays
/// text: the implementing author's call, so that a full circular hey reads
/// back from its own displayed line, as every other figure does. This reader
/// still declines a bare "circular hey", which states nothing else (free-text
/// entry reads a move's name alone through its own lookup). An
/// extent outside `1/4`..`10/4` or ANY leftover token yields null, so the line
/// degrades to a faithful custom figure.
///
/// v37: the display line may end with the second pass, "…, partners pass
/// left", which is read into `who2`. That pass must use the other shoulder —
/// a circular hey alternates — so a same-shoulder second pass also yields
/// null.
_Match? _circularHey(List<String> w) {
  int? changes;
  for (final entry in _circularHeyExtents.entries) {
    if (_consumePhrase(w, [entry.key])) {
      changes = entry.value;
      break;
    }
  }
  // No extent is the display's full circuit, the default (#2121).
  changes ??= _circularHeyFullCircuit;
  if (!_consumePhrase(w, ['circular', 'hey']) &&
      !_consumePhrase(w, ['square', 'hey'])) {
    return null;
  }
  final who = _takeDancer(w);
  if (who == null || !_consumePhrase(w, ['pass'])) return null;
  final shoulder = _takeSide(w);
  if (shoulder == null) return null;
  final where = _takeDirection(w);
  if (where == null) return null;
  _dropFiller(w);
  String? who2;
  if (w.isNotEmpty) {
    who2 = _takeDancer(w);
    if (who2 == null || !_consumePhrase(w, ['pass'])) return null;
    final shoulder2 = _takeSide(w);
    if (shoulder2 == null || shoulder2 == shoulder) return null;
    _dropFiller(w);
    if (w.isNotEmpty) return null;
  }
  return _Match('circular_hey', {
    'who': who,
    'changes': changes,
    'shoulder': shoulder,
    'who2': ?who2,
    'where': where,
  });
}

/// Tier A: TCB writes "Partner California twirl" (dance id 11 "Hocus Pocus").
_Match? _californiaTwirl(List<String> w) {
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['california', 'twirl'])) return null;
  final who2 = who ?? _takeDancer(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('california_twirl', {'who': ?who2});
}

/// `arch_and_dive`: TCB's `<ones|twos> arch, <twos|ones> dive` (the comma is
/// stripped by `_normalize`).
///
/// `who` is the ARCHING pair. That is the ContraDB reading the taxonomy move was
/// ported from — its words are `<who> arch <other> dive`, and
/// `contradb_figure_dialect.dart`'s `_archAndDive` stores the archers as `who`
/// — so `Twos arch, ones dive` is `who: twos`.
///
/// The move has no slot for the divers: they are implied as "the other pair".
/// So only the complementary `ones`/`twos` pairing structures, where the divers
/// follow from `who` and nothing the line said is lost. Any other diver
/// (`Ones arch, threes dive`, `Ones arch, role2 two dive`), the same pair on
/// both sides, or any further word declines here. The Caller's Box front end reads
/// two whole groups first, with the divers as the note (`_tcbArchAndDive`).
_Match? _archAndDive(List<String> w) {
  if (w.length != 4 || w[1] != 'arch' || w[3] != 'dive') return null;
  const other = {'ones': 'twos', 'twos': 'ones'};
  final archers = w[0];
  if (other[archers] != w[2]) return null;
  return _Match('arch_and_dive', {'who': archers});
}

// "Weave the line" is a caller synonym for the existing (ContraDB-sourced)
// `zig_zag` move (ratified in D4). The line itself carries no turn/ender, so
// those stay at zig_zag's inherent taxonomy defaults (there is no cross-line
// turn/ender fold for zig_zag), and so does `slide`: this recognizer never sets
// it. TCB's `(R;L …)` bracket states the slide, but `_normalize` drops it before
// this runs, so it is read by `_weaveSlideAnnotation` in
// `callersbox_figure_dialect.dart`. An optional leading/trailing dancer set maps
// to `who`; any other leftover token forces the custom fallback.
_Match? _weaveTheLine(List<String> w) {
  if (!_consumePhrase(w, ['weave', 'the', 'line'])) return null;
  // TCB writes "Weave the line with partner (L;R to N2)": the bracket is an
  // annotation (dropped by `_normalize`), and "with <dancer>" names the set —
  // consume the optional "with" so the dancer resolves to `who` instead of
  // leaving a stray "with" that would force custom.
  _consumePhrase(w, ['with']);
  final who = _takeDancer(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('zig_zag', {'who': ?who});
}

/// A veer (#2919): one slide of a zig zag and no zag, `zig_zag` with half a
/// place ([halfPlaceValue]). The Caller's Box writes `Veer left with partner`
/// (dance 1060) and `Veer right with neighbor`; the app's own display line
/// adds a stated `to <dancers>` and an ender, as a whole zig zag's does, so
/// it reads back too. `veer` must be followed straight by its side, and a
/// dancer set may follow `with`, or lead when it is a pair (`Partner veer left`), not both. Any
/// other word declines to custom: `role2s veer left past P1 (role1s step
/// right)` names two groups moving differently and stays text (maintainer,
/// in the issue).
_Match? _veer(List<String> w) {
  final lead = _takeLeadingDancer(w);
  // A leading pair is who the veer is danced with (`Partner veer left`); a
  // leading role or group (`Ladies veer left`) names who moves, which `who`
  // does not say, so it stays custom (the agent's call).
  if (lead != null && !_veerLeadPairs.contains(lead)) return null;
  if (w.length < 2 || w[0] != 'veer') return null;
  final slide = w[1];
  if (slide != 'left' && slide != 'right') return null;
  w.removeRange(0, 2);
  var who = lead;
  if (w.isNotEmpty && w[0] == 'with') {
    if (lead != null) return null;
    w.removeAt(0);
    who = _takeLeadingDancer(w);
    if (who == null) return null;
  }
  String? destination;
  if (w.isNotEmpty && w[0] == 'to') {
    w.removeAt(0);
    destination = _takeLeadingDancer(w);
    if (destination == null) return null;
  }
  String? ender;
  if (_consumePhrase(w, ['into', 'a', 'ring'])) {
    ender = 'ring';
  } else if (_consumePhrase(w, ['trailing', 'two', 'catching', 'hands'])) {
    ender = 'allemande';
  }
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('zig_zag', {
    'who': ?who,
    'slide': slide,
    'places': halfPlaceValue,
    'destination': ?destination,
    'ender': ?ender,
  });
}

/// The pairs a leading dancer set may name on a veer ([_veer]).
const Set<String> _veerLeadPairs = {'partners', 'neighbors', 'shadows'};

/// Tier A: TCB writes "Partner star promenade 1/2" (dance id 30 "Mad Gypsy").
/// The optional dancer set maps to `who` — the dancer you PICK UP on the side
/// (taxonomy v26, #843) — and a rotation amount to `travel`.
///
/// **A stated hand is the CENTER's hand** (`centerHand`, taxonomy v41, #2789;
/// the maintainer's decision 4 there). `star_promenade` declared a `hand` until
/// v26, which rendered beside the subject, so "Neighbor star promenade right
/// 1/2" read as a right-hand connection with the neighbor; the hand is held by
/// the two dancers in the center. From v26 to v40 the side was consumed and
/// discarded (so the line still structured); since v41 it fills `centerHand`
/// and leaves `center` unstated, because the words do not say who is in the
/// center.
///
/// **No subject states no pick-up** (#2789, the maintainer's ruling of
/// 2026-12-12): `star promenade ½` reads as `who: unspecified`, not as the
/// `role1s` default, which the display also leaves out. A ContraDB import's
/// unspecified `who` therefore reads back from its own display as it was, and
/// typed text no longer states a pick-up it does not name.
///
/// The app's own display ends a star promenade with that clause
/// (`, larks by the left in the center`, `, larks in the center`, `, right
/// hands in the center`), which is read back here into `center` and
/// `centerHand` (#2121). TCB's `(WR)`/`(ML)` annotations state the same thing;
/// `_normalize` strips them before this runs, so they are read earlier, by
/// `_starPromenadeAnnotation` in `callersbox_figure_dialect.dart`. Must
/// precede `_star` in `_recognizers` so the shared "star" lead phrase resolves
/// to this more specific move first.
_Match? _starPromenade(List<String> w) {
  if (!_hasPhrase(w, const ['star', 'promenade'])) return null;
  // First: the subject and side below are searched for anywhere in the line,
  // and would otherwise take the clause's dancers or hand.
  final center = _takeStarPromenadeCenter(w);
  if (center == null) return null;
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['star', 'promenade'])) return null;
  final who2 = who ?? _takeDancer(w);
  final hand = _takeSide(w);
  final turn = _takeRotation(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  final centerHand = hand ?? center.hand;
  if (hand != null && center.hand != null && hand != center.hand) return null;
  return _Match('star_promenade', {
    // No subject states no pick-up: `unspecified`, not the `role1s` default
    // (the maintainer's ruling on #2789, 2026-12-12, option c). The display
    // omits the subject for both, so this is also how its read-back keeps a
    // ContraDB import's `who: unspecified`.
    'who': who2 ?? ParamVocab.unspecified,
    'travel': ?turn,
    'center': ?center.dancers,
    'centerHand': ?centerHand,
  });
}

/// The display's trailing center clause on a star promenade (taxonomy v41,
/// #2789), consumed from the end of [w]:
/// `<dancers> by the <side> in the center`, `<dancers> in the center`, or
/// `<side> hands in the center`. The
/// renderer writes it after a comma, which `_normalize` has already dropped.
/// Returns an empty reading when [w] does not end in `in the center`, and
/// `null` when it does but the words before it are not one of the three forms
/// (the line then stays unread rather than lose them).
({String? dancers, String? hand})? _takeStarPromenadeCenter(List<String> w) {
  const tail = ['in', 'the', 'center'];
  if (w.length < tail.length || !_listEndsWith(w, tail)) {
    return (dancers: null, hand: null);
  }
  // The clause follows the move's own words (`star promenade`, an amount):
  // the longest run of words before `in the center` that reads as the clause.
  final at = _phraseIndex(w, const ['star', 'promenade']);
  if (at < 0) return null;
  final promenade = at + 2;
  final end = w.length - tail.length;
  for (var start = promenade; start < end; start++) {
    final clause = _starPromenadeCenterWords(w.sublist(start, end));
    if (clause == null) continue;
    w.removeRange(start, w.length);
    return clause;
  }
  return null;
}

/// [words] as a star promenade's center clause without its `in the center`:
/// `<dancers> by the <side>`, `<dancers>`, or `<side> hands`. `null` when the
/// words are anything else.
({String? dancers, String? hand})? _starPromenadeCenterWords(
  List<String> words,
) {
  bool side(String word) => word == 'left' || word == 'right';
  if (words.length == 2 && side(words.first) && words.last == 'hands') {
    return (dancers: null, hand: words.first);
  }
  String? hand;
  var dancerWords = words;
  if (words.length >= 3 &&
      words[words.length - 3] == 'by' &&
      words[words.length - 2] == 'the' &&
      side(words.last)) {
    hand = words.last;
    dancerWords = words.sublist(0, words.length - 3);
  }
  final rest = List<String>.of(dancerWords);
  final dancers = _takeDancer(rest);
  if (dancers == null || rest.isNotEmpty) return null;
  return (dancers: dancers, hand: hand);
}

bool _listEndsWith(List<String> w, List<String> tail) {
  for (var i = 0; i < tail.length; i++) {
    if (w[w.length - tail.length + i] != tail[i]) return false;
  }
  return true;
}

/// Tier A: TCB writes "Square through 3" / "Square through 4" (dance id 322
/// "Whim's Gym"). Only a digit count is consumed (TCB never spells the count
/// out); the word form "square through four" stays custom. A bare "square
/// through" uses the taxonomy default (2 places).
_Match? _squareThrough(List<String> w) {
  if (!_consumePhrase(w, ['square', 'through'])) return null;
  int? places;
  for (var i = 0; i < w.length; i++) {
    final n = int.tryParse(w[i]);
    if (n != null && n >= 1 && n <= 10) {
      w.removeAt(i);
      places = n;
      break;
    }
  }
  // "Square through 3 without hands" with a pass list is a circular hey, read
  // by the TCB decoder; without one there is nothing to build it from, so the
  // words stay as the note on the square through (#1971).
  final withoutHands = _consumePhrase(w, ['without', 'hands']);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('square_through', {
    'places': ?places,
    // Passing without hands is no balance-and-pull, so the line states that
    // there is none, and the beat rule leaves it so (#1971, #1975).
    if (withoutHands) 'balance': false,
  }, withoutHands ? 'without hands' : null);
}

/// Tier A: TCB writes "Men pull by left" / "Partner pull by left" (dance ids
/// 481, 467). A named dancer set and/or spatial direction maps to the unified
/// `pull_by` move; absent axes remain the taxonomy sentinel.
_Match? _pullBy(List<String> w) {
  if (_phraseIndex(w, ['pull', 'by']) == -1) return null;
  final mirror = _takeMirror(w);
  if (mirror.declines) return null;
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['pull', 'by'])) return null;
  final who2 = who ?? _takeDancer(w);
  final side = _takeSide(w);
  if (mirror.mirror && side != null) return null;
  final hand = mirror.mirror ? mirrorSide : side;
  String? where;
  if (_consumePhrase(w, ['across'])) {
    where = 'across';
  } else if (_consumePhrase(w, ['along'])) {
    where = 'along';
  }
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('pull_by', {
    'who': ?who2,
    'where': ?where,
    'hand': ?hand,
    mirrorCenterParam: ?mirror.center,
  });
}

/// Tier B: TCB writes "Neighbor roll away" / "Partner roll away (W roll R, M
/// side-step L)" — the styling parenthetical is dropped by `_normalize`. The
/// canonical ContraDB order is "gentlespoons roll away neighbors with a half
/// sashay …": the dancer before "roll away" is `who`, a dancer after it
/// `whom`. A relationship that is the line's only dancer set is `whom`
/// instead, with `who` left to the default (#1975): neighbors do not roll one
/// another away. "with a half sashay" sets the `halfSashay` flag.
///
/// Since taxonomy v41 (#2736) a direction is `where`: `across`, `along`, or
/// `diagonally` (the display writes "diagonally across", and canonical text
/// the bare `diagonally`). The display's closing clause for a roll away
/// without a half sashay, ", larks stay put", sets `halfSashay` false and
/// names `who`, the dancer who stays put; a line whose stayer is not its
/// roller, or that also says "half sashay", is not read.
_Match? _rollAway(List<String> w) {
  final stayer = _takeStayPut(w);
  if (stayer == _unreadStayPut) return null;
  final lead = _takeDancer(w);
  if (!_consumePhrase(w, ['roll', 'away']) &&
      !_consumePhrase(w, ['rollaway'])) {
    return null;
  }
  final after = _takeDancer(w);
  String? who;
  String? whom;
  if (lead != null && after == null && rollAwayRelationships.contains(lead)) {
    // A relationship that is the line's only dancer set is whom the roll away
    // is with: Caller's Companion's "Neighbor Roll Away" (#1975). `lead` is
    // the first dancer set anywhere on the line, so "roll away neighbors"
    // reads the same way. The roller keeps its default, unless the line says
    // who stays put.
    whom = lead;
  } else {
    who = lead ?? after;
    whom = lead == null ? _takeDancer(w) : after;
  }
  final half =
      _consumePhrase(w, ['with', 'a', 'half', 'sashay']) ||
      _consumePhrase(w, ['with', 'half', 'sashay']) ||
      _consumePhrase(w, ['w/', 'half', 'sashay']) ||
      _consumePhrase(w, ['half', 'sashay']);
  final where = _consumePhrase(w, ['diagonally', 'across'])
      ? 'diagonally'
      : _consumePhrase(w, ['diagonally'])
      ? 'diagonally'
      : _consumePhrase(w, ['across'])
      ? 'across'
      : _consumePhrase(w, ['along'])
      ? 'along'
      : null;
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  if (stayer != null) {
    // A stayer that is not the roller, or that is whom it rolls away ("neighbor
    // roll away, neighbors stay put": #1975's neighbors do not roll one another
    // away), is not a stay-put roll away.
    if (half || (who != null && who != stayer) || stayer == whom) return null;
    who = stayer;
  }
  return _Match(
    'roll_away',
    {
      'who': ?who,
      'whom': ?whom,
      'where': ?where,
      if (half) 'halfSashay': true,
      if (stayer != null) 'halfSashay': false,
    },
    null,
    who == null,
  );
}

/// The verb forms of "stay put" a line can hold: the display's "stay", "stays",
/// and the modifier line's "staying" ("larks rolling away partner, larks
/// staying put").
const Set<String> _stayWords = {'stay', 'stays', 'staying'};

/// [_takeStayPut]'s answer for a "stay put" with no dancer set before it.
const String _unreadStayPut = '';

/// Removes a "`<dancer>` stay put" (or "stays put", "staying put") clause from
/// [w] and returns
/// its dancer set: null when the line has none, [_unreadStayPut] when it
/// has one whose dancer cannot be read.
String? _takeStayPut(List<String> w) {
  for (var i = 1; i + 1 < w.length; i++) {
    if (!_stayWords.contains(w[i]) || w[i + 1] != 'put') continue;
    // The longest run of words just before "stay put" that is one dancer set
    // and nothing else ("next larks", "same-role neighbors", "larks").
    for (var start = i - 3 < 0 ? 0 : i - 3; start < i; start++) {
      final words = w.sublist(start, i);
      final dancer = _takeDancer(words);
      if (dancer == null || words.isNotEmpty) continue;
      w.removeRange(start, i + 2);
      return dancer;
    }
    return _unreadStayPut;
  }
  return null;
}

/// Tier B: TCB writes "Cross trail through (PR;NL)" — the pass-list annotation
/// is dropped by `_normalize`, leaving the bare figure. An optional leading
/// dancer maps to `who`, a following dancer to `who2`, and across/along to
/// `where`; all else falls to the taxonomy defaults. "cross trail" (no "through")
/// and the plural "cross trails" are accepted too.
_Match? _crossTrails(List<String> w) {
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['cross', 'trail', 'through']) &&
      !_consumePhrase(w, ['cross', 'trails']) &&
      !_consumePhrase(w, ['cross', 'trail'])) {
    return null;
  }
  final who2 = who ?? _takeDancer(w);
  String? dir;
  if (_consumePhrase(w, ['across'])) {
    dir = 'across';
  } else if (_consumePhrase(w, ['along'])) {
    dir = 'along';
  }
  final second = _takeDancer(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('cross_trails', {'who': ?who2, 'where': ?dir, 'who2': ?second});
}

/// Tier B: TCB writes "Ones figure eight 1/2 up" / "Twos figure eight down".
/// The dancer maps to `who`; the fraction to `fraction`
/// (1/2→half, 1/4→quarter, 3/4→threeQuarter, 1|full→full, and a mixed amount
/// such as `1 1/2`→other with that `amount`, #2120); and the TCB
/// direction vocabulary up/down maps to the taxonomy's above/below (`across`
/// passes through unchanged). Anything left over → custom.
_Match? _figure8(List<String> w) {
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['figure', '8']) &&
      !_consumePhrase(w, ['figure', 'eight'])) {
    return null;
  }
  final who2 = who ?? _takeDancer(w);
  // A mixed amount first, so "1 1/2" is not read as `1` with a stray `1/2`.
  final amount = _takeFractionAmount(w);
  String? half;
  if (amount != null) {
    half = 'other';
  } else if (_consumePhrase(w, ['1/2'])) {
    half = 'half';
  } else if (_consumePhrase(w, ['1/4'])) {
    half = 'quarter';
  } else if (_consumePhrase(w, ['3/4'])) {
    half = 'threeQuarter';
  } else if (_consumePhrase(w, ['1']) ||
      _consumePhrase(w, ['full']) ||
      _consumePhrase(w, ['once'])) {
    half = 'full';
  }
  String? dir;
  if (_consumePhrase(w, ['up']) || _consumePhrase(w, ['above'])) {
    dir = 'above';
  } else if (_consumePhrase(w, ['down']) || _consumePhrase(w, ['below'])) {
    dir = 'below';
  } else if (_consumePhrase(w, ['across'])) {
    dir = 'across';
  }
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(
    'figure_8',
    {
      'who': ?who2,
      'fraction': ?half,
      fractionAmountParam: ?amount,
      'where': ?dir,
    },
    null,
    who2 == null,
  );
}

/// Tier B: TCB writes "Form long waves" / "Form (a) long wave [in center]".
/// The plural maps to `form_long_waves`; the singular to `form_a_long_wave`.
/// An optional leading dancer maps to `who`; a trailing "in (the) center"
/// locator (a formation cue, not a structured slot) is consumed. TCB almost
/// always writes these inside a `;`-compound ("Star left 1; form long wave"),
/// which the fan-out splits — this recognizer structures the wave clause so the
/// whole compound can succeed when the other clause structures too.
_Match? _formLongWave(List<String> w) {
  String? consumeLongWave() {
    if (_consumePhrase(w, ['form', 'long', 'waves']) ||
        _consumePhrase(w, ['form', 'a', 'long', 'waves'])) {
      return 'form_long_waves';
    }
    if (_consumePhrase(w, ['form', 'a', 'long', 'wave']) ||
        _consumePhrase(w, ['form', 'long', 'wave'])) {
      return 'form_a_long_wave';
    }
    return null;
  }

  final who = _takeDancer(w);
  final moveId = consumeLongWave();
  if (moveId == null) return null;
  final who2 = who ?? _takeDancer(w);
  // Optional "in (the) center" formation locator.
  _consumePhrase(w, ['in', 'the', 'center']) ||
      _consumePhrase(w, ['in', 'center']);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(moveId, {'who': ?who2}, null, who2 == null);
}

/// Tier B: TCB writes "Men trade" / "Women trade" / "Neighbor trade" — a trade
/// is a pass-by (the pair change places passing right shoulders), so it maps to
/// `pass_by` with the stated `who` and the taxonomy's default right shoulder
/// (an explicit "left/right [shoulder]" overrides), and likewise "trade by
/// [the] left/right [shoulder(s)]" (issue #945, defect C — the owner ruled
/// this is the MWSD "Trade By" call and should structure; a corpus scan of
/// ~24k dances found 709 `trade by` occurrences and zero instances of `trade
/// by the` used any other way). `trade the wave` / `trade the line` remain
/// excluded: corpus evidence supports them as distinct whole-wave/line
/// constructions rather than a two-dancer pass-by. Trade the wave is the
/// `trade_the_wave` move since taxonomy v39, but no recognizer here reads it:
/// a bare "Trade the wave" names none of the wave it ends in, so an import
/// keeps it as text. The Caller's Box's glossed one, which names the wave,
/// is read by its own front end (`tcbGlossedHeading`). Free-text entry reads
/// the move's bare name, as it does every move's, and its whole display line
/// (`readDisplayedTradeTheWave`, which no import calls).
_Match? _tradePassBy(List<String> w) {
  if (_hasPhrase(w, ['trade', 'the', 'wave']) ||
      _hasPhrase(w, ['trade', 'the', 'line'])) {
    return null;
  }
  final who = _takeDancer(w);
  if (!_consumePhrase(w, ['trade'])) return null;
  final who2 = who ?? _takeDancer(w);
  // The trade rule was decided for men, women and neighbors (#945). The
  // centers of a wave usually trade with a hand turn, so `centers trade` stays
  // text rather than read as a pass by (#2121 made `centers` a subject).
  if (who2 == 'centers') return null;
  // "trade by" is consumed here (rather than folded into a shoulder phrase)
  // because a leftover `by` with no side word (e.g. a bare "trade by") must
  // still structure, matching the plain "trade" case above.
  _consumePhrase(w, ['by']);
  final shoulder = _takeSide(w);
  _consumePhrase(w, ['shoulder']);
  _consumePhrase(w, ['shoulders']);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(
    'pass_by',
    {'who': ?who2, 'shoulder': ?shoulder},
    null,
    who2 == null,
  );
}

/// Tier B: TCB writes "Men pass left" / "Women pass right" / "Men cross by
/// right" / "Partner pass right" — all a pass-by, unified onto `pass_by` with
/// the stated `who` and the left/right `shoulder`. A side is REQUIRED: a bare
/// "pass"/"cross by" is left for the more specific pass recognizers
/// ("pass through", "pass the ocean", "cross trail through") and otherwise
/// falls to custom, so this never mis-claims them (each declines here because a
/// side is absent and/or tokens are left over). A line that names the move,
/// "pass by", is [_passByNamed]'s: here its `by` is left over.
_Match? _passCrossBy(List<String> w) {
  final who = _takeDancer(w);
  final ok = _consumePhrase(w, ['pass']) || _consumePhrase(w, ['cross', 'by']);
  if (!ok) return null;
  final who2 = who ?? _takeDancer(w);
  final shoulder = _takeSide(w);
  if (shoulder == null) return null;
  _consumePhrase(w, ['shoulder']);
  _consumePhrase(w, ['shoulders']);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match(
    'pass_by',
    {'who': ?who2, 'shoulder': shoulder},
    null,
    who2 == null,
  );
}

/// Whether [w] holds [phrase] starting at index [at].
bool _startsWithAt(List<String> w, int at, List<String> phrase) {
  if (at + phrase.length > w.length) return false;
  for (var k = 0; k < phrase.length; k++) {
    if (w[at + k] != phrase[k]) return false;
  }
  return true;
}

/// A line that names the move, in this order and with nothing else on the
/// line (#2591): an optional dancer, `pass by`, an optional side (`[the]
/// left|right`, then `shoulder` or `shoulders` if stated), and an optional
/// direction as the display words it: `across`, `along`, or one of
/// [displayDirectionPhrases] (`facing in`, `on right diagonal`). It is the
/// app's own wording (`role1s pass by right shoulders facing in`, the
/// direction its display of a stated `where`, taxonomy v40), so a figure
/// written in the app's words reads back through every front end. The
/// canonical (search) text's bare tokens (`right diagonal`, `in`) are not
/// read: it states no shoulder, and `right` there would read as one.
/// The side is optional, as a bare "trade by" needs none in [_tradePassBy]:
/// an unstated shoulder keeps the taxonomy default. A bare side is the
/// shoulder (`pass by left`, and `pass by L`, which `_normalize` spells), but
/// a stated hand (`pass by left hand`) is left over and declines, and so is a
/// dancer after the move (`pass by the ladies` names whom they pass, not who).
_Match? _passByNamed(List<String> w) {
  if (_phraseIndex(w, ['pass', 'by']) == -1) return null;
  // A mirror pass by (taxonomy v41, #2829), which the renderer writes as
  // "mirror pass by" with an optional ", ones split twos".
  final mirror = _takeMirror(w);
  if (mirror.declines) return null;
  var at = -1;
  for (var i = 0; i + 1 < w.length; i++) {
    if (w[i] == 'pass' && w[i + 1] == 'by') {
      at = i;
      break;
    }
  }
  if (at < 0) return null;
  final head = w.sublist(0, at);
  final tail = w.sublist(at + 2);
  final who = _takeDancer(head);
  if (head.isNotEmpty) return null;
  var i = 0;
  String? shoulder;
  final sideAt = i < tail.length && tail[i] == 'the' ? i + 1 : i;
  if (sideAt < tail.length &&
      (tail[sideAt] == 'left' || tail[sideAt] == 'right')) {
    shoulder = tail[sideAt];
    i = sideAt + 1;
    if (i < tail.length && (tail[i] == 'shoulder' || tail[i] == 'shoulders')) {
      i++;
    }
  }
  String? dir;
  if (i < tail.length && (tail[i] == 'across' || tail[i] == 'along')) {
    dir = tail[i++];
  } else {
    for (final MapEntry(key: token, value: phrase)
        in displayDirectionPhrases.entries) {
      final words = phrase.split(' ');
      if (_startsWithAt(tail, i, words)) {
        dir = token;
        i += words.length;
        break;
      }
    }
  }
  if (i != tail.length) return null;
  if (mirror.mirror && shoulder != null) return null;
  return _Match(
    'pass_by',
    {
      'who': ?who,
      'shoulder': ?(mirror.mirror ? mirrorSide : shoulder),
      'where': ?dir,
      mirrorCenterParam: ?mirror.center,
    },
    null,
    who == null,
  );
}

/// Tier A: TCB writes "Rory O'More" (dance ids 6, 39), optionally with a slide
/// direction ("Rory O'More right"). An optional dancer set maps to `who` and a
/// left/right to `slide`; both fall to the taxonomy default when absent. The
/// surname is accepted in the common apostrophe spellings (`o'more` with an
/// ASCII apostrophe, `o’more` with U+2019, or `omore`) and is optional (a bare
/// "Rory" is unambiguous). Rarer apostrophe codepoints are not recognised and
/// fall to custom via the leftover-token guard.
///
/// We emit `balance: false` EXPLICITLY for import fidelity. TCB writes the
/// balance as a SEPARATE preceding line (ratified D1: "balance(4)+rory(4)"), so
/// a standalone rory LINE is the 4-beat unbalanced slide — it does NOT carry a
/// balance. Rory's MoveDef defaults `balance: true`, so DO NOT restore that
/// default here: inheriting it would fabricate a balance the line never stated
/// (and `false`→4 beats matches rory's paramBeats). PR3b's cross-line merge
/// flips this to `true` when a preceding balance line exists.
///
/// Trailing structure ("Rory O'More and swing") leaves leftover tokens, so it
/// falls to custom. An out-of-domain `who` (e.g. "neighbors", not in Rory's
/// dancer choices) is rejected by validation → custom.
_Match? _roryOMore(List<String> w) {
  final who = _takeDancer(w);
  final slide = _takeSide(w);
  if (!_consumePhrase(w, ['rory'])) return null;
  // Optional "O'More" surname token, in the common apostrophe spellings.
  const surnames = {"o'more", 'o\u2019more', 'omore'};
  if (w.isNotEmpty && surnames.contains(w.first)) w.removeAt(0);
  final who2 = who ?? _takeDancer(w);
  final slide2 = slide ?? _takeSide(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('rory_o_more', {
    'who': ?who2,
    'slide': ?slide2,
    'balance': false,
  });
}

/// Consumes an optional LEADING "[In] [a] [cozy] line of four" formation clause
/// that TCB puts before a down/up-the-hall figure (across the corpus:
/// "In a line of four, go down the hall (M1-W2-M2-W1)"). A line of four is the
/// DEFAULT formation for a hall figure, so — exactly like the stripped
/// dancer-order annotation "(M1-W2-M2-W1)" — dropping it does not change the
/// move (down_the_hall/up_the_hall carry no formation param). The clause is
/// stripped ONLY when it leads the line: every token before "line of four" must
/// be part of the allowed framing (in / a / an / the / cozy). A "line of four"
/// that appears mid-line (belonging to some other construction) is left in
/// place, so the recognizer never structures a line it wasn't meant to cover.
void _consumeLineOfFour(List<String> w) {
  const framing = {'in', 'a', 'an', 'the', 'cozy'};
  var i = 0;
  while (i < w.length && framing.contains(w[i])) {
    i++;
  }
  if (i + 3 <= w.length &&
      w[i] == 'line' &&
      w[i + 1] == 'of' &&
      w[i + 2] == 'four') {
    w.removeRange(0, i + 3);
  }
}

/// Tier A: TCB writes "Go down the hall" / "Down the hall" (dance ids 10945,
/// 11239, 12001), and frames a foursome as "In a line of four, go down the
/// hall" — the optional leading formation clause is consumed by
/// [_consumeLineOfFour] (a line of four is the default hall formation). An
/// optional leading "go" and an optional dancer set are also consumed, and the
/// "the" is optional so the shorter alias "down hall" is accepted. A TRAILING
/// descriptor that changes the move — "and back" (forward-then-backward) or a
/// "four in line" that is not the leading "line of four" clause — is left as
/// leftover, so those lines stay custom.
///
/// We emit `ender: 'none'` EXPLICITLY for import fidelity. TCB usually writes the
/// ender as a SEPARATE following line (the bend-the-line cross-line proof, ids
/// 10945/11239/12001), so a bare hall line states no ender. down_the_hall's
/// MoveDef defaults `ender: 'turnCouple'`, so DO NOT restore that default here:
/// inheriting it would assert a turn the line never stated and double-count the
/// ender when it IS on the next line. `none` = "ender not determined on this
/// line"; PR3b's cross-line merge upgrades `none`→`bendTheLine`.
_Match? _downTheHall(List<String> w) {
  _consumeLineOfFour(w);
  final who = _takeDancer(w);
  // "Ones lead down" (the actives lead down the center) — TCB's shorthand for
  // a hall figure whose `moving` set is the center couple.
  final lead = _consumePhrase(w, [leadVerb]);
  _consumePhrase(w, ['go']);
  final hall =
      _consumePhrase(w, ['down', 'the', 'hall']) ||
      _consumePhrase(w, ['down', 'hall']);
  String? moving;
  if (!hall) {
    if (_consumePhrase(w, ['down', 'the', 'outside']) ||
        _consumePhrase(w, ['down', 'outside'])) {
      // "Ones go down outside" → the outside dancers travel down.
      moving = 'outsides';
    } else if (lead && _consumePhrase(w, ['down'])) {
      moving = 'center';
    } else {
      return null;
    }
  }
  final who2 = who ?? _takeDancer(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('down_the_hall', {
    'who': ?who2,
    'moving': ?moving,
    'ender': 'none',
  });
}

/// Tier A: TCB writes "Go up the hall" / "Up the hall". Mirror of
/// [_downTheHall]; same conservative descriptor handling and the same optional
/// "the" (so "up hall" is accepted). Emits `ender: 'none'` explicitly for the
/// same reason (up_the_hall's MoveDef defaults `circle`; DO NOT restore that
/// default here — PR3b's merge sets the real ender).
_Match? _upTheHall(List<String> w) {
  _consumeLineOfFour(w);
  final who = _takeDancer(w);
  final lead = _consumePhrase(w, [leadVerb]);
  _consumePhrase(w, ['go']);
  final hall =
      _consumePhrase(w, ['up', 'the', 'hall']) ||
      _consumePhrase(w, ['up', 'hall']);
  String? moving;
  if (!hall) {
    if (_consumePhrase(w, ['up', 'the', 'outside']) ||
        _consumePhrase(w, ['up', 'outside'])) {
      moving = 'outsides';
    } else if (lead && _consumePhrase(w, ['up'])) {
      moving = 'center';
    } else {
      return null;
    }
  }
  final who2 = who ?? _takeDancer(w);
  _dropFiller(w);
  if (w.isNotEmpty) return null;
  return _Match('up_the_hall', {
    'who': ?who2,
    'moving': ?moving,
    'ender': 'none',
  });
}

final RegExp _wsRe = RegExp(r'\s+');
