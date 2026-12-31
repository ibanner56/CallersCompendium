import '../dialect/canonicalize.dart';
import '../dialect/dialect.dart';
import '../dialect/renderer.dart' show FigureRenderer;
import '../model/bar_timing.dart';
import '../model/enums.dart';
import '../model/figure.dart';
import '../model/formation.dart';
import '../taxonomy/contra_taxonomy.dart';
import '../taxonomy/dance_formation_context.dart';
import '../taxonomy/figure_counterparts.dart';
import '../taxonomy/form_figures.dart';
import '../taxonomy/param_types.dart';
import '../taxonomy/taxonomy.dart';
import '../taxonomy/taxonomy_registry.dart' show TaxonomyRegistry;
import '../validation/validation.dart';
import 'beat_implied_balance.dart';
import 'borrowed_figure_reading.dart';
import 'callersbox_figure_dialect.dart'
    show hasTopLevelSeparator, isTcbFacingStatement, splitTopLevel;
import 'counted_figures.dart';
import 'ecd_bars.dart';
import 'ecd_figure_parser.dart';
import 'contradb_figure_dialect.dart'
    show
        readDisplayedCourtesyTurnWithWhom,
        readDisplayedHeyForThree,
        readDisplayedStarburst,
        readDisplayedTradeTheWave;
import 'callersbox_wave_balance.dart' show readsWaveBalance;
import 'figure_front_end_fan_out.dart';
import 'figure_parser.dart' show splitTopLevelOnWord;
import 'figure_text_scrub.dart';
import 'shorthand_mappings.dart';
import 'square_name_reader.dart';
import 'structured_draft.dart';
import 'typed_figure_names.dart';
import 'while_container.dart' show whileConnective, withUnreadSidesWhole;

/// Longest inline beat count we will parse from a free-text line. Bounds the
/// digits turned into an int so a hostile/absurd value (`(999999999999)`) can
/// never overflow one or drive downstream duration math off the rails — a count
/// past four digits is never parsed: it is not a beat count. Free-text entry
/// keeps it in the figure's note when the line states no readable count, and in
/// a custom's typed text otherwise ([_BeatSplit.unread], #1863). Four digits
/// (≤ 9999) comfortably covers any real contra figure while staying safe.
const int _maxInlineBeatDigits = 4;

/// Upper bound on the length of a single free-text entry line we will feed
/// through the parser. A real figure line — even a `;`-compound — is at most a
/// few dozen characters; anything beyond this is treated as malformed/hostile
/// input and yields nothing rather than driving unbounded recognition work.
/// This mirrors the OWASP "bounded input" posture of the rest of the import
/// path (see `maxReparseTextLength`): even though the text is typed locally we
/// treat it as untrusted, and the guard is enforced in core (defense in depth)
/// rather than relying on any UI-side field limit.
const int maxFreeTextEntryLength = 2000;

/// The optional unit after a count's digits: `16 beats`, `(8 beat)` (#1826).
const String _beatsUnit = '(?:\\s*beats?)';

/// A leading beat count: a bare `16 balance and swing`, or a bracketed
/// `(16) balance and swing` / `[16] balance and swing`, each optionally with a
/// `beats` unit (`16 beats …`, `(16 beats) …`). A bare count must be
/// followed by whitespace AND a non-empty remainder, so a fraction/positional
/// token glued to the digits (`1/2 hey`, `1s cross`) is NOT mistaken for a
/// count (there is no space after the leading digits in those). A bracketed
/// count needs no space (`(16)swing`), as the trailing form needs none.
/// A count in bars (`4 bars circle left`) is not a beat count: see
/// [_leadingBars]. Nor is the 1 of an amount (`1 1/2 allemande left`, `1 ½ …`,
/// `1 & 1/2 …`, `1 and a half …`).
final RegExp _leadingBeats = RegExp(
  '^(?:(?!1\\s+(?:(?:(?:and|&)\\s+)?(?:\\d/\\d|[½¼¾])|(?:and|&)\\s+(?:a\\s|three[\\s-])))(\\d+)(?:\\s+beats?)?\\s+(?!bars?\\b)'
  '|[(\\[](\\d+)$_beatsUnit?[)\\]]\\s*)(\\S.*)\$',
  caseSensitive: false,
);

/// A trailing beat count: a bracketed `balance and swing (16)` or `… [16]`, or
/// one with a `beats` unit, bracketed or not (`… (16 beats)`, `… 16 beats`).
/// Only digits (and the unit) at the very end count — a trailing prose
/// annotation (`allemande (once)`) is left untouched, and so is a bare
/// trailing number with no unit (`neighbors swing 16`), which free text keeps
/// custom (see `demoteNoteTails`).
final RegExp _trailingBeats = RegExp(
  '^(.*\\S)(?:\\s*[(\\[](\\d+)$_beatsUnit?[)\\]]'
  '|\\s+(\\d+)\\s*beats?)\$',
  caseSensitive: false,
);

/// A positive `(N)`/`[N]` group of ANY length at the start or end of a line,
/// or a count with a `beats` unit there (`(8 beats)`, `16 beats`). The
/// recogniser tolerates a digits-only group as an annotation and drops it, and
/// keeps a unit count as a note, so one that [_splitInlineBeats] did not turn
/// into the beat count (a second count) must keep the line out of the parser
/// or the number would vanish or be misread. A count too long to be beats is
/// peeled instead ([_BeatSplit.unread]). A zero count is not matched: 0 is
/// "unspecified", see [_splitInlineBeats].
final RegExp _strayLeadingCount = RegExp(
  r'^(?:[(\[]\s*0*[1-9]\d*(?:\s*beats?)?\s*[)\]]|0*[1-9]\d*\s*beats?\b)',
  caseSensitive: false,
);
final RegExp _strayTrailingCount = RegExp(
  r'(?:[(\[]\s*0*[1-9]\d*(?:\s*beats?)?\s*[)\]]|\b0*[1-9]\d*\s*beats?)$',
  caseSensitive: false,
);

/// A count in bars at the end of a line, bare or bracketed (`circle left 4
/// bars`, `… (4 bars)`). Never beats: how many beats a bar holds is the dance's
/// phrase structure, which a line does not see. Free-text entry keeps it as a
/// note on the figure ([_BeatSplit.unread]).
final RegExp _trailingBars = RegExp(
  r'^(.*\S)(?:\s*[(\[]\s*(\d+)\s*bars?\s*[)\]]|\s+(\d+)\s*bars?)$',
  caseSensitive: false,
);

/// A count in bars at the start of a line: `4 bars circle left`,
/// `(4 bars) circle left`. See [_trailingBars].
final RegExp _leadingBars = RegExp(
  r'^(?:[(\[]\s*(\d+)\s*bars?\s*[)\]]\s*|(\d+)\s*bars?\s+)(\S.*)$',
  caseSensitive: false,
);

/// The count forms of one reader: where a count may sit, and what a stated
/// count that was not read looks like. [bars] is `null` for a reader that
/// does not peel a count in bars.
typedef _CountForms = ({
  RegExp leading,
  RegExp trailing,
  RegExp strayLeading,
  RegExp strayTrailing,
  bool keepsUnread,
  ({RegExp leading, RegExp trailing})? bars,
});

/// Free-text entry's forms, `beats` unit included.
final _CountForms _typedCounts = (
  leading: _leadingBeats,
  trailing: _trailingBeats,
  strayLeading: _strayLeadingCount,
  strayTrailing: _strayTrailingCount,
  keepsUnread: true,
  bars: (leading: _leadingBars, trailing: _trailingBars),
);

/// The re-parse upgrade's forms ([splitForReparse]): the unit-less ones, as
/// before the `beats` unit (#1826). That upgrade also runs over customs that
/// came from imports, whose behaviour stays unchanged.
final _CountForms _reparseCounts = (
  leading: RegExp(
    '^(?:(\\d{1,$_maxInlineBeatDigits})\\s+'
    '|[(\\[](\\d{1,$_maxInlineBeatDigits})[)\\]]\\s*)(\\S.*)\$',
  ),
  trailing: RegExp('^(.*\\S)\\s*[(\\[](\\d{1,$_maxInlineBeatDigits})[)\\]]\$'),
  strayLeading: RegExp(r'^[(\[]\s*0*[1-9]\d*\s*[)\]]'),
  strayTrailing: RegExp(r'[(\[]\s*0*[1-9]\d*\s*[)\]]$'),
  keepsUnread: false,
  bars: null,
);

/// Result of splitting an optional inline beat count off a free-text line.
class _BeatSplit {
  const _BeatSplit(this.text, this.beats, this.forms, {this.unread});

  /// The line with any recognised inline beat token removed.
  final String text;

  /// The extracted beat count, or 0 when the line stated none (0 is treated as
  /// "unspecified" everywhere downstream — see [parseFigureLine]).
  final int beats;

  /// The count forms [text] was split with.
  final _CountForms forms;

  /// The count that was peeled off but is not a beat count: five or more
  /// digits (`10000 beats`, #1863), or a count in bars (`4 bars`). Free text
  /// keeps it as a note on the figure it was typed with; [beats] is 0, so the
  /// figure takes its default.
  final String? unread;

  /// Whether [text] still starts or ends with a stated count that was not read
  /// as [beats]. One at the end of a meanwhile is its last side's own, which
  /// [parseFigureLinesFanOut] reads.
  bool get hasStrayCount =>
      forms.strayLeading.hasMatch(text) ||
      (forms.strayTrailing.hasMatch(text) && !sideBreak.hasMatch(text));

  /// This count, or the same one read off [text] again where the line states
  /// it twice (`(8) circle left (8)`).
  _BeatSplit get readOnce {
    final again = _splitInlineBeats(text, forms);
    return again.beats == beats ? again : this;
  }
}

/// Extracts an optional inline beat count from a trimmed free-text [line]. A
/// trailing `(N)`/`[N]` or `N beats` is checked first (it is unambiguous —
/// digits inside brackets, or with their unit, at the end), then a leading
/// `N `, `(N)` or `[N]`, any of them with a `beats` unit. Returns the
/// line unchanged with 0 beats when neither form is present — or when the
/// stated count parses to 0. Because 0 is "unspecified" downstream, stripping a
/// `(0)`/`0 ` token would silently mutate the user's text for no gain, so a
/// zero count leaves the whole line intact (it flows into the parser verbatim
/// — e.g. as an honest custom). [forms] defaults to free-text entry's.
///
/// A count of more than [_maxInlineBeatDigits] digits is not a beat count. It is
/// only peeled when the line states no count that is: it becomes
/// [_BeatSplit.unread] with 0 beats, so the figure takes its default (#1863).
/// The reparse forms never read one. A count of four digits or fewer is the
/// beats here, whatever its size: the parser and [_parseCountedClauses] hold it
/// to the taxonomy's 0..64 range.
_BeatSplit _splitInlineBeats(String line, [_CountForms? forms]) {
  final f = forms ?? _typedCounts;
  bool isZero(String digits) => digits.replaceAll('0', '').isEmpty;
  int? readable(String digits) {
    if (digits.length > _maxInlineBeatDigits) return null;
    final beats = int.parse(digits);
    return beats > 0 ? beats : null;
  }

  final trailing = f.trailing.firstMatch(line);
  final trailingDigits = trailing == null
      ? null
      : trailing.group(2) ?? trailing.group(3)!;
  final leading = f.leading.firstMatch(line);
  final leadingDigits = leading == null
      ? null
      : leading.group(1) ?? leading.group(2)!;
  final trailingBeats = trailingDigits == null
      ? null
      : readable(trailingDigits);
  final leadingBeats = leadingDigits == null ? null : readable(leadingDigits);
  // On a meanwhile that starts with the group's count, the last is its last
  // side's.
  final sideHasTrailing = leadingBeats != null && sideBreak.hasMatch(line);
  if (trailingBeats != null && !sideHasTrailing) {
    return _BeatSplit(trailing!.group(1)!.trim(), trailingBeats, f).readOnce;
  }
  if (leadingBeats != null) {
    return _BeatSplit(leading!.group(3)!.trim(), leadingBeats, f).readOnce;
  }
  if (f.keepsUnread) {
    if (trailingDigits != null && !isZero(trailingDigits)) {
      final token = line.substring(trailing!.group(1)!.length);
      return _BeatSplit(
        trailing.group(1)!.trim(),
        0,
        f,
        unread: _countToken(token),
      );
    }
    if (leadingDigits != null && !isZero(leadingDigits)) {
      final token = line.substring(0, line.length - leading!.group(3)!.length);
      return _BeatSplit(
        leading.group(3)!.trim(),
        0,
        f,
        unread: _countToken(token),
      );
    }
  }
  final bars = f.bars;
  if (bars != null) {
    final trailingBars = bars.trailing.firstMatch(line);
    if (trailingBars != null) {
      final head = trailingBars.group(1)!;
      return _BeatSplit(
        head.trim(),
        0,
        f,
        unread: _countToken(line.substring(head.length)),
      );
    }
    final leadingBars = bars.leading.firstMatch(line);
    if (leadingBars != null) {
      final rest = leadingBars.group(3)!;
      return _BeatSplit(
        rest.trim(),
        0,
        f,
        unread: _countToken(line.substring(0, line.length - rest.length)),
      );
    }
  }
  return _BeatSplit(line, 0, f);
}

/// A count as typed, without its brackets: `(10000 beats)` is `10000 beats`.
String _countToken(String typed) => typed
    .replaceAll(RegExp(r'[()\[\]]'), '')
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');

/// [figure] with the unread count [token] added to its note.
Figure _withUnreadCount(Figure figure, String token) => figure.copyWith(
  note: figure.note == null ? token : '${figure.note}; $token',
);

/// Parses one free-text figure line typed in the dance editor (free-text entry,
/// issue #419) into structured/custom [Figure]s.
///
/// When a [shorthands] store is supplied it is consulted FIRST (issue #420):
/// the whole trimmed line is matched against the user's shorthand tokens as an
/// EXACT, whole-line token (case-insensitive + trim-insensitive; no mid-line or
/// substring substitution, keeping expansion deterministic). On a hit the line
/// expands to the mapped figure(s) and those are returned verbatim.
///
/// On a whole-line miss the shorthands are tried again, still token-exact, in
/// two further ways (issue #1827), so a shorthand does not stop working the
/// moment it is given a count or a neighbour:
/// - a **leading** `16 pbs` or **trailing** `pbs (16)` count (the same two forms
///   as below) is peeled off and the rest matched. A shorthand that expands to
///   exactly ONE figure (a single meanwhile or modifier container included, whose
///   own beats it sets) takes the count as that figure's beats, if the taxonomy
///   allows that many (0..64; `pbs (100)` stays one custom with its text as
///   typed, as `circle left (100)` does), and a count of five or more digits
///   rides in its note, as for any figure (#1879); one that expands to several
///   figures is inserted as saved and the count is dropped, because there is no
///   single figure it could belong to.
///   A token that itself contains a count (`3 swings`) still matches in
///   full, first.
/// - a `;` line is split into clauses at bracket depth 0, and each clause is
///   matched on its own (with its own count). The clauses that are not
///   shorthands are parsed one at a time. Like the parser's own `;` compound
///   the line is all-or-nothing: if any non-shorthand clause cannot be
///   structured, the whole line falls through to the ordinary path below
///   (usually one custom). A `;` line with no shorthand clause is untouched.
///
/// On a miss everywhere (or when no store is given) the line falls through to
/// the normal #419 parser path below.
///
/// This is the local-typed counterpart to the import adapters: it reuses the
/// SAME hardened, bounded core parser (never throws on a line it cannot read) (fanning out across the
/// source front-ends via [parseFigureLinesFanOut]) rather than any
/// "trusted-local" fast-path, so a typed line behaves identically to the same
/// line arriving from an import — `;`-compounds split all-or-nothing (in the
/// CallersBox/TCB attempt) and a top-level `||` builds a meanwhile container
/// when it is well-formed (a malformed one stays whole-custom). One exception
/// runs the other way: Caller's Companion imports also retry a missed line
/// with a hyphenated hand (`Left-hand allemande`, #1908), which typed text
/// does not get.
///
/// On top of that grammar, which follows how source sites write calls, free
/// text reads what a caller types (#1826, `typed_figure_names.dart`): spoken
/// turn amounts (`once and a half`) are rewritten to numerals before the
/// parse, an amount added in brackets (`do si do (1 1/2)`) is the figure's
/// ([_readBracketedAmounts]), and a line no parse reads is looked up as a move's name
/// (`hey`, `mad robin.`, `give & take`, an alias, the [dialect]'s own name),
/// alone or after a dancer (`ones arch and dive`; #1857).
/// That lookup is not a fast path: it runs after the parser, under the same
/// length bound, and its figure is validated against the taxonomy. The Dance
/// Organiser import reads its lines here; other imports and the re-parse
/// upgrade use none of these.
///
/// When a [dialect] is supplied, the line is parsed RAW first and the
/// dialect-canonicalised line is tried only if the raw parse reads no move: the
/// user's role words (`Follows chain` under [Dialect.leadsFollows]) are not in
/// the always-on legacy synonym set the parser's scrub applies, so they miss
/// raw but parse once [canonicalizeText] maps them back to `role1`/`role2`.
/// Since #2121 it is also tried when the raw parse reads a move but leaves a
/// note or an unread part (`half poussette - leads pull neighbor back then
/// left` kept `- leads pull …` as a note); then the retry is taken only if it
/// reads the whole line. Raw goes first because a dialect term can also be a
/// MOVE word — `lead` in `ones lead down the hall`. The canonicaliser keeps
/// such a verb when its neighbours show it is one (`RoleCanonicalizer`), but a
/// line that parses as typed should never depend on that judgement. When that
/// retry does not settle the line either, the built-in discouraged role terms
/// are read by their meaning (`ravens chain` → a `role2s` chain), as
/// user-glossary text is read ([canonicalizeGlossaryText]), so a role word the
/// [dialect] claims keeps the dialect's meaning; this retry runs with no
/// [dialect] too. When every retry misses, the raw result is returned, so the
/// custom is not dialect-canonicalised here. It is not verbatim either: the
/// parser's import scrub (`scrubFigureText`) has already run over it, and the
/// editor canonicalises custom text against the active dialect when the dance
/// is saved. With no [dialect], the dialect retry is skipped; the other steps
/// still run.
///
/// Before parsing, an optional inline beat count is peeled off the line and
/// passed as the `beats` argument:
/// - a **leading** `16 …`, `(16) …` or `[16] …` (a bare integer + space, or a
///   bracketed one, with or without a space), or
/// - a **trailing** `… (16)` or `… [16]` (a bracketed integer at the end),
///
/// any of them with a `beats` unit (`16 beats …`, `… (16 beats)`), which also
/// makes a bare trailing count a count (`… 16 beats`). A count in `bars` is
/// not read: beats per bar is the dance's phrase structure, which a line does
/// not see, so it stays in the text.
///
/// A line that gives each of several figures a count (`circle left (8) partner
/// swing (8)`) is read as those figures ([readCountedFigures]), unless
/// [splitCounts] is false. In any other, only ONE inline form is honoured per
/// line (per `;` clause, see below): a trailing count is checked first and wins,
/// but on a meanwhile that starts with a count too, where it is the last side's
/// own (each side may have one). The same count stated twice is read once. Any
/// other count that is not the one honoured (the leading digits of `16 … (8)`, a
/// second bracketed group) is never dropped: it stays in the text, which then no
/// longer parses and is kept as a custom, or in the figure's note. A zero count
/// is not a count (0 is "unspecified"); it is left where it is.
///
/// A count of five or more digits (`circle left 10000 beats`, `(10000) circle
/// left`) cannot be beats, and is not an error either (#1863). When the line
/// states no count that can be, it is taken off the line, the rest is read as
/// usual, and the figure keeps its default beats, as one entered through the
/// figure picker does. The number is kept as a note on the figure it was typed
/// with (`10000 beats`), so it is not dropped. If the rest is not read in full,
/// the whole line is kept as a custom with its text as typed. A count of up to
/// four digits is left to the beats range (0..64) as before.
///
/// In a `;` line each clause may state its own count, and keeps it
/// ([_parseCountedClauses], #1870): `circle left (8); turn alone` and
/// `circle left; turn alone (4)`. A count that cannot be placed on a figure
/// keeps the line whole as a custom.
///
/// A line that ends up custom keeps its typed text, counts included, rather
/// than the remainder after a count was peeled; the peeled count still rides
/// on the custom as its beats.
///
/// When the line states no inline count the beats argument is left at 0, which
/// [parseFigureLine] treats as "unspecified": a matched structured figure then
/// derives its move/param default beats on read via [Taxonomy.effectiveParams]
/// (never forced to a literal 0), and an unrecognised line stays a beats-absent
/// custom. The app's editors read a draft's beats straight from its params, so
/// they fill that derived count in when they insert the figures
/// (`FigureDraft.fromFreeTextFigure`).
///
/// When [taxonomy] is an English Country Dance's
/// (`shippedTaxonomies.forForm(DanceForm.ecd)`), the line is read by the ECD
/// grammar ([recognizeEcdLine], ADR-006 W6) in place of the contra
/// front-ends, the typed-name lookup and the beat-implied balances, so it does
/// not become a contra move, except as a figure borrowed from contra when
/// [danceForm] is given (below); shorthands, counts and `;` clauses work as
/// above.
/// [formationShape] is the dance's shape, from which a circle's or star's
/// fraction is read as a number of places ([ecdRingDancers]). A leading bar
/// range counts by [meter], or with [timing] (phrases that differ in beats per
/// bar, #2303) from [startBeat], where the line is placed ([ecdBarCount]).
///
/// Returns an empty list when the line is empty after trimming/scrubbing
/// (nothing to insert) or when it exceeds [maxFreeTextEntryLength] (treated as
/// malformed/hostile input). Matched lines yield structured taxonomy figures;
/// unrecognised lines yield [customMove] figures tagged
/// [CustomOrigin.importGap] so they surface the #398 parser-gap marker. They
/// remain eligible for the reparse-customs upgrade, except a line kept whole
/// for a stray count, which [splitForReparse] keeps custom.
///
/// [danceForm] is the form of the dance the line goes into, whose taxonomy
/// [taxonomy] is; null where the line goes into no dance (a combination, a
/// check of a shorthand's token). A line the dance's own reading leaves
/// unrecognized is read again with its lending forms' grammars in turn, and
/// taken as the figures of the first that reads the whole line when none of
/// them is shadowed in the dance (ADR-010 §4.4, [readBorrowedFigures]):
/// `siding` in a contra dance is ECD's siding, and `California twirl` in a
/// square dance is contra's. No square grammar reads a line yet (ADR-007 §9,
/// phase 3), so squares lend a line only when [readSquareCallName] reads it
/// (ADR-010 §9): a square call's name (`grand square` in a contra dance is
/// the square call), or one of the two longer lines that reader reads. A line
/// not borrowed whole has each unread side of a meanwhile read again on its
/// own ([withBorrowedSides]). A line the dance's own reading reads is never
/// read again. An `A || B` or `A while B` neither side of which is read either
/// way is one text, as typed ([withUnreadSidesWhole]).
///
/// A square dance's own reading is a square call's name, with or without a
/// count (`allemande left (8)`), or one of the two longer lines
/// [readSquareCallName] reads, read after the user's shorthands are
/// matched (ADR-010 §9). Contra's grammar runs in it only for what fits a
/// square dance ([figureFitsForm]): contra's stand still, the placeholder
/// every form holds, and a line's split into the sides of a meanwhile it
/// leaves unread, each side then read on its own; any other line is kept
/// custom by the square dance's own reading and goes to its lenders, contra
/// then English (the maintainer, 14 December 2026, #2903: each dance type
/// follows its own import path first, then passes a line that would decline
/// to custom text to the lenders, in their order).
///
/// [counterparts] is the shipped counterparts ([shippedCounterparts]) unless
/// a test gives others: which forms lend to [danceForm], in what order, and
/// which of their figures it shadows.
List<Figure> parseFreeTextFigureEntry(
  String input, {
  Taxonomy? taxonomy,
  DanceForm? danceForm,
  ShorthandMappings? shorthands,
  Dialect? dialect,
  FormationShape? formationShape,
  String? formationDetail,
  String? meter,
  BarTiming? timing,
  int startBeat = 0,
  FigureCounterparts? counterparts,
  bool splitCounts = true,
}) {
  List<Figure> read(String line) => withUnreadSidesWhole(
    _readOrBorrow(
      line,
      taxonomy: taxonomy,
      danceForm: danceForm,
      shorthands: shorthands,
      dialect: dialect,
      formationShape: formationShape,
      formationDetail: formationDetail,
      meter: meter,
      timing: timing,
      startBeat: startBeat,
      counterparts: counterparts,
    ),
    line,
    () => _typedCustom(line.trim(), _splitInlineBeats(line.trim()).beats),
  );
  // A square dance's lines aren't split. Nor is one that is a shorthand of the
  // caller's, with a count of its own or without.
  final line = input.trim();
  if (!splitCounts ||
      (danceForm ?? taxonomy?.form) == DanceForm.square ||
      shorthands?.resolve(line) != null ||
      shorthands?.resolve(_splitInlineBeats(line).text) != null) {
    return read(input);
  }
  final own = read(input);
  // A line with a `;` divides itself there.
  if (hasTopLevelSeparator(input, ';') && !leavesLineUnread(own)) return own;
  final counted = readCountedFigures(input, read, own: own, whole: true);
  // A facing is no figure of a contra dance's, but part of the one before it.
  return counted.any((figures) => isBorrowedFacingLine(danceForm, figures))
      ? own
      : [for (final figures in counted) ...figures];
}

/// [line], one of a contra dance's lines typed or pasted together, as text with
/// its count as its beats, where it only says which way the dancers face
/// (`(0) Face neighbor`), for `addContraLine` to fold into the figure above it as
/// the other imports do; null for any other line.
///
/// [read] is what [parseFreeTextFigureEntry] gives [line]. A facing line is one
/// it reads as English's `face` step ([isBorrowedFacingLine]), or leaves as text
/// that says no more than a facing ([isTcbFacingStatement]) on every side it has:
/// `Ones face up || Twos swing` has a figure on the other. A line that is a
/// shorthand of the caller's is neither. [dialect] reads the caller's role words.
Figure? readContraFacingLine(
  String line,
  List<Figure> read, {
  Dialect? dialect,
}) {
  final asFace = isBorrowedFacingLine(DanceForm.contra, read);
  if (!asFace && !leavesLineUnread(read)) return null;
  final split = _splitInlineBeats(line.trim());
  if (split.unread != null) return null;
  final words = split.text
      .replaceFirst(_zeroCountBefore, '')
      .replaceFirst(_zeroCountAfter, '');
  final text = scrubFigureText(
    canonicalizeText(words, dialect ?? Dialect.canonical),
  );
  final sides = hasTopLevelSeparator(text, '||')
      ? splitTopLevel(text, '||')
      : splitTopLevelOnWord(text, whileConnective) ?? [text];
  if (!asFace && !sides.every(isTcbFacingStatement)) return null;
  return customFigure(text, beats: split.beats, origin: CustomOrigin.importGap);
}

/// A count of none written before or after a line's words, which
/// [_splitInlineBeats] leaves in them.
final RegExp _zeroCountBefore = RegExp(r'^[(\[]\s*0+\s*(?:beats?)?\s*[)\]]\s*');
final RegExp _zeroCountAfter = RegExp(r'\s*[(\[]\s*0+\s*(?:beats?)?\s*[)\]]$');

/// [parseFreeTextFigureEntry], with a `||` or `while` line neither side of which
/// reads still in its two sides.
List<Figure> _readOrBorrow(
  String input, {
  required Taxonomy? taxonomy,
  required DanceForm? danceForm,
  required ShorthandMappings? shorthands,
  required Dialect? dialect,
  required FormationShape? formationShape,
  required String? formationDetail,
  required String? meter,
  required BarTiming? timing,
  required int startBeat,
  required FigureCounterparts? counterparts,
}) {
  final own = _parseOwnForm(
    input,
    taxonomy: taxonomy,
    shorthands: shorthands,
    dialect: dialect,
    formationShape: formationShape,
    formationDetail: formationDetail,
    meter: meter,
    timing: timing,
    startBeat: startBeat,
  );
  if (danceForm == null || !leavesLineUnread(own)) return own;
  // A lending form's grammar reads the line as typed, as a dance of that form
  // would: no shorthands, which were matched above and are the user's own,
  // and no further fallback, since its [danceForm] is not passed.
  List<Figure>? borrowed(String line) => readUnreadLine(
    danceForm,
    line: line,
    counterparts: counterparts,
    (lender) => switch (lender.form) {
      DanceForm.contra || DanceForm.ecd => _parseOwnForm(
        line,
        taxonomy: lender,
        dialect: dialect,
        formationShape: formationShape,
        formationDetail: formationDetail,
        meter: meter,
        timing: timing,
        startBeat: startBeat,
      ),
      // No square grammar yet (ADR-007 §9, phase 3): the line is read by
      // the square-call name reader, or not at all (ADR-010 §9).
      DanceForm.square => [
        ?readTypedSquareCall(
          line,
          dialect: dialect,
          registry: (counterparts ?? shippedCounterparts).registry,
        ),
      ],
    },
  );
  return borrowed(input) ?? withBorrowedSides(own, (side, _) => borrowed(side));
}

/// [parseFreeTextFigureEntry] with the grammar of [taxonomy]'s form alone.
List<Figure> _parseOwnForm(
  String input, {
  Taxonomy? taxonomy,
  ShorthandMappings? shorthands,
  Dialect? dialect,
  FormationShape? formationShape,
  String? formationDetail,
  String? meter,
  BarTiming? timing,
  int startBeat = 0,
}) => withOwnWording(
  formationShape,
  () => _parseFreeTextFigureEntry(
    input,
    taxonomy: taxonomy,
    shorthands: shorthands,
    dialect: dialect,
    formationShape: formationShape,
    formationDetail: formationDetail,
    meter: meter,
    timing: timing,
    startBeat: startBeat,
  ),
);

List<Figure> _parseFreeTextFigureEntry(
  String input, {
  Taxonomy? taxonomy,
  ShorthandMappings? shorthands,
  Dialect? dialect,
  FormationShape? formationShape,
  String? formationDetail,
  String? meter,
  BarTiming? timing,
  int startBeat = 0,
}) {
  final ring = ecdRingDancers(formationShape, detail: formationDetail);
  final trimmed = input.trim();
  if (trimmed.isEmpty || trimmed.length > maxFreeTextEntryLength) {
    return const [];
  }
  // Shorthand resolution runs FIRST (issue #420): a hit for the whole line
  // expands to the mapped figure(s) and short-circuits the parser. Failing
  // that, a counted or `;`-separated shorthand expands (#1827). Otherwise (or
  // with no store) the line goes to the normal #419 recognition below.
  if (shorthands != null) {
    final expanded = shorthands.resolve(trimmed);
    if (expanded != null) return expanded;
    final withShorthands = _expandShorthandClauses(
      trimmed,
      shorthands,
      taxonomy,
      dialect,
      ring,
    );
    if (withShorthands != null) return withShorthands;
  }
  // An English line that starts with a bar range (`1-4 partners set`) counts
  // in bars of [meter] (ADR-006 W6), which the caller gives as the dance
  // counts its bars ([ecdMeterForBars]: a stated beats per bar, else its
  // meter, else its phrase structure), or by [timing] from [startBeat] where the dance's phrases differ
  // in beats per bar (#2303): the rest is read, and one figure read in full
  // takes the bars as its count. Anything else, a rest that also states a
  // count in beats (bracketed, with `beats`, or a bare number read as one) or
  // a line of several ranges (`(5-8) X (9-12) Y`, counted across all of them)
  // included, keeps the line whole as typed, with that count.
  final bars = _isEcd(taxonomy)
      ? ecdBarCount(trimmed, meter: meter, timing: timing, startBeat: startBeat)
      : null;
  if (bars != null) {
    // A count in beats as well would be dropped, and a line of several
    // ranges names several figures: the line is kept whole.
    if (bars.several || ecdRestStatesBeats(bars.rest)) {
      return [_typedCustom(trimmed, bars.beats)];
    }
    final read = _parseLine(bars.rest, taxonomy, dialect, ringDancers: ring);
    // A rest that reads with a count of its own (`1-4 8 circle left`, a bare
    // leading number read as beats) states a count as well, so it is kept
    // whole like a bracketed one. A number that is part of the figure (`1-4 2
    // hand turn`) leaves the figure without a count, and is read.
    final stated = _splitInlineBeats(bars.rest).beats;
    if (read.length == 1 &&
        !read.single.isCustom &&
        !(stated > 0 && read.single.params['beats'] == stated)) {
      final figure = read.single;
      return [
        figure.copyWith(params: {...figure.params, 'beats': bars.beats}),
      ];
    }
    return [_typedCustom(trimmed, bars.beats)];
  }
  // A square dance's line that is a square call's name is that call (ADR-010
  // §9), until squares have a grammar of their own (ADR-007 §9, phase 3).
  // Shorthands, the user's own, were matched above, as in every form.
  final square = taxonomy?.form == DanceForm.square;
  if (square) {
    final call = readTypedSquareCall(trimmed, dialect: dialect);
    if (call != null) return [call];
  }
  final read = _ownFormOnly(
    trimmed,
    taxonomy,
    _parseLine(trimmed, taxonomy, dialect, ringDancers: ring),
  );
  // An unread side of a meanwhile that is a square call's name is that call,
  // as Re-check, which reads each stored side on its own, would make it
  // *(agent's call: typing a line then gives what Re-check would)*.
  return square
      ? withBorrowedSides(read, (side, _) {
          final call = readTypedSquareCall(side, dialect: dialect);
          return call == null ? null : [call];
        })
      : read;
}

/// [figures], read from the typed line [trimmed], when each is a figure of
/// [taxonomy]'s form ([figureFitsForm]); otherwise the line kept whole as
/// typed, with its count. A dance's own reading gives only its own form's
/// figures (Hudson, 24 November 2026): contra's grammar reads a square's
/// line into contra's calls, so until squares have a grammar of their own
/// such a line is left unread here, keeping only contra's stand still and a
/// split into unread sides, and a square dance's line that is just a square
/// call's name was read before this, as that call ([readSquareCallName],
/// ADR-010 §9). Figures borrowed from another form, contra's in a square
/// dance included, are read after this, by [parseFreeTextFigureEntry] with a
/// `danceForm` (ADR-010 §4.4, §9).
List<Figure> _ownFormOnly(
  String trimmed,
  Taxonomy? taxonomy,
  List<Figure> figures,
) {
  if (taxonomy == null ||
      figures.every((figure) => figureFitsForm(figure, taxonomy.form))) {
    return figures;
  }
  return [_typedCustom(trimmed, _splitInlineBeats(trimmed).beats)];
}

/// Whether typing [token] as a free-text line already inserts a figure: the
/// parser structures it to one or more non-custom figures (issue #1827). A
/// shorthand with such a token would replace that reading, because shorthands
/// are matched before the parser, so the editors warn before it is saved.
/// [dialect] is the active one, so a token written in the user's own role words
/// is judged as it would be typed.
bool shorthandTokenShadowsFigure(
  String token, {
  Taxonomy? taxonomy,
  Dialect? dialect,
}) {
  final figures = parseFreeTextFigureEntry(
    token,
    taxonomy: taxonomy,
    dialect: dialect,
  );
  return figures.isNotEmpty && figures.every((f) => !f.isCustom);
}

/// Most `;` clauses a line is split into to look for shorthands. Matches
/// [maxShorthandTargetFigures], the most figures one shorthand may insert, so a
/// hostile line of a thousand `;` cannot drive a thousand parses.
const int _maxShorthandClauses = maxShorthandTargetFigures;

/// Resolves [line] against [shorthands] after the whole-line match missed: a
/// counted shorthand (`16 pbs`, `pbs (16)`) and/or a `;` line some of whose
/// clauses are shorthands. Returns `null` when no clause is a shorthand, or the
/// line cannot be expanded all-or-nothing, so the caller parses it as before.
List<Figure>? _expandShorthandClauses(
  String line,
  ShorthandMappings shorthands,
  Taxonomy? taxonomy,
  Dialect? dialect,
  int? ringDancers,
) {
  final clauses = splitShorthandClauses(line);
  if (clauses == null) return null;
  final expansions = <List<Figure>?>[];
  var anyShorthand = false;
  for (final clause in clauses) {
    final expansion = _resolveClause(clause, shorthands, taxonomy);
    // A count the shorthand's figure cannot take keeps the whole line custom
    // with its text as typed, as for a `;` line with a clause that does not
    // structure (#1879); the line's own edge count, if any, is its beats.
    if (expansion != null && expansion.refused) {
      return [_typedCustom(line, _splitInlineBeats(line).beats)];
    }
    anyShorthand = anyShorthand || expansion != null;
    expansions.add(expansion?.figures);
  }
  if (!anyShorthand) return null;
  final result = <Figure>[];
  for (var i = 0; i < clauses.length; i++) {
    final expansion = expansions[i];
    if (expansion != null) {
      result.addAll(expansion);
      continue;
    }
    final parsed = _parseLine(
      clauses[i],
      taxonomy,
      dialect,
      clause: true,
      ringDancers: ringDancers,
    );
    // A clause read only as another form's call does not structure either
    // (Hudson, 24 November 2026): the line falls through to stay custom.
    if (parsed.isEmpty ||
        parsed.any((f) => f.isCustom) ||
        (taxonomy != null &&
            !parsed.every((f) => figureFitsForm(f, taxonomy.form)))) {
      return null;
    }
    result.addAll(parsed);
  }
  return result;
}

/// What one `;` clause is as a shorthand: its [figures], or [refused] when the
/// count typed with it cannot be put on the one figure it expands to.
typedef _ClauseExpansion = ({List<Figure> figures, bool refused});

/// The figures a single [clause] expands to as a shorthand, with an inline
/// count applied when the shorthand is one figure, or `null` if it is not one.
///
/// The count follows the rule a line with no shorthand does: up to four digits
/// it is the figure's beats if the taxonomy allows that many (0..64), and
/// [_ClauseExpansion.refused] otherwise (`pbs (100)`, as `circle left (100)` is
/// kept custom); five or more digits are not beats, so the figure keeps its
/// beats and the count rides on its note (#1863). A shorthand of several
/// figures drops any count, as ever: it has no one figure to hold it. So does
/// one that expands to a sequence, whose count is its steps' own.
_ClauseExpansion? _resolveClause(
  String clause,
  ShorthandMappings shorthands,
  Taxonomy? taxonomy,
) {
  final whole = shorthands.resolve(clause);
  if (whole != null) return (figures: whole, refused: false);
  final split = _splitInlineBeats(clause);
  final unread = split.unread;
  if (split.beats == 0 && unread == null) return null;
  final expanded = shorthands.resolve(split.text);
  if (expanded == null) return null;
  if (expanded.length != 1 || expanded.single.isSequence) {
    return (figures: expanded, refused: false);
  }
  final only = expanded.single;
  if (unread != null) {
    return (figures: [_withUnreadCount(only, unread)], refused: false);
  }
  final counted = only.copyWith(params: {...only.params, 'beats': split.beats});
  return (
    figures: [counted],
    refused: _errorCount(counted, taxonomy) > _errorCount(only, taxonomy),
  );
}

/// How many errors [taxonomy] finds in [figure]: compared before and after a
/// count is put on a shorthand's figure, so only what the count broke counts
/// against it, not a fault the saved figure already had.
int _errorCount(Figure figure, Taxonomy? taxonomy) =>
    (taxonomy ?? contraTaxonomy)
        .validateFigure(figure)
        .where((i) => i.severity == ValidationSeverity.error)
        .length;

/// [line] split into its `;` clauses, trimmed, for a caller that matches a
/// shorthand of its own kind per clause (a compound, or one of the user's own
/// figures, #1866). The same split a plain shorthand gets
/// ([_expandShorthandClauses]), so the kinds agree on where a clause ends.
/// `null` when the line cannot be expanded clause by clause: it has an empty
/// clause (`pbs;;swing`) or more than [maxShorthandTargetFigures] clauses. A
/// line with no `;` is one clause.
List<String>? splitShorthandClauses(String line) {
  final clauses = _splitClauses(line);
  if (clauses.length > _maxShorthandClauses || clauses.any((c) => c.isEmpty)) {
    return null;
  }
  return clauses;
}

/// [line] with a leading `16 pbs` or trailing `pbs (16)` beat count peeled
/// off, or `null` when it states none (issue #1861). The same split a plain
/// shorthand gets above, for the callers that match a shorthand of their own
/// kind (a compound, or one of the user's own figures) and so cannot go
/// through [parseFreeTextFigureEntry]: the caller matches `text` against its
/// tokens and decides what `beats` means for what it inserts. A count that is
/// not beats is `unread`, with `beats` 0: one too long to be (five or more
/// digits, #1863) or a count in bars (`4 bars`). The caller decides where it
/// goes.
({String text, int beats, String? unread})? splitShorthandCount(String line) {
  final split = _splitInlineBeats(line.trim());
  if (split.beats == 0 && split.unread == null) return null;
  return (text: split.text, beats: split.beats, unread: split.unread);
}

/// Splits [line] at bracket-depth-0 `;`, trimming each clause and keeping empty
/// ones so the caller can decline a degenerate run (`pbs;;swing`). Brackets are
/// opaque, as in the parser's own `;` split, so a `(PR;WL)` pass list is not
/// cut.
List<String> _splitClauses(String line) {
  final out = <String>[];
  var depth = 0;
  var start = 0;
  for (var i = 0; i < line.length; i++) {
    final c = line.codeUnitAt(i);
    if (c == 0x28 || c == 0x5B) {
      depth++;
    } else if (c == 0x29 || c == 0x5D) {
      if (depth > 0) depth--;
    } else if (depth == 0 && c == 0x3B) {
      out.add(line.substring(start, i).trim());
      start = i + 1;
    }
  }
  out.add(line.substring(start).trim());
  return out;
}

/// The ordinary (non-shorthand) path for one trimmed [trimmed] line: peel an
/// inline count, fan out across the front-ends, and retry dialect-canonicalised.
/// [clause] is set when [trimmed] is one clause of a `;` line read clause by
/// clause ([_expandShorthandClauses]), so it is not the whole line.
List<Figure> _parseLine(
  String trimmed,
  Taxonomy? taxonomy,
  Dialect? dialect, {
  bool clause = false,
  int? ringDancers,
}) {
  List<Figure> read(String text) => _parseLineAsWritten(
    text,
    taxonomy,
    dialect,
    clause: clause,
    ringDancers: ringDancers,
  );
  // A square dance reads contra's figures only through the contra lender
  // ([_ownFormOnly]), which comes here with contra's taxonomy.
  return taxonomy?.form == DanceForm.square
      ? read(trimmed)
      : _readBracketedAmounts(trimmed, read);
}

/// Most bracketed amounts of one line that are tried, each with a reading of
/// the line, or two where the line has a part that isn't read. More than a line
/// of figures holds.
const int _maxBracketedAmounts = 6;

/// The longest line whose bracketed amounts are tried, which bounds what those
/// readings cost. Longer than a line of figures is.
const int _maxBracketedAmountsLine = 150;

/// [line] as [read] reads it, with each amount in brackets (`do si do (1 1/2)`)
/// read without them where that states a value the figure otherwise lacks. The
/// grammar keeps what brackets hold as a note, or nowhere on a side of a
/// meanwhile, so the figure would be danced its usual amount.
///
/// An amount is taken only where it leaves its note and joins one figure, and
/// nothing else changes. So it never replaces a stated one (`allemande left
/// 1 1/2 (3/4)`), turns into a count or loses a word of the line. Nor is one of
/// two that a figure has in brackets (`circle left (half) (twice)`). The
/// alternative, always reading it, would make text of a line whose figure takes
/// no amount (`swing (1/2)`), which reads with the note today.
List<Figure> _readBracketedAmounts(
  String line,
  List<Figure> Function(String) read,
) {
  var figures = read(line);
  if (line.length > _maxBracketedAmountsLine) return figures;
  var text = line;
  var from = 0;
  for (var tried = 0; tried < _maxBracketedAmounts; tried++) {
    final amount = bracketedAmount.allMatches(text, from).firstOrNull;
    if (amount == null) break;
    final before = text.substring(0, amount.start).trimRight();
    final after = text.substring(amount.end).trimLeft();
    String joined(String? middle) =>
        [before, ?middle, after].where((part) => part.isNotEmpty).join(' ');
    final stated = amount.group(1)!.trim();
    final readStated = read(joined(stated));
    // A line that the brackets keep from being read (`hey || circle left,
    // [1 1/2]`) is compared without the amount instead. (Where the amount alone
    // doesn't help either, that would be a reading for nothing.)
    final added =
        _figuresAddedTo(
              figures,
              readStated,
              amount: _noteWords(amount.group(0)),
            ) ==
            1 ||
        _anyCustom(figures) &&
            !_nothingRead(readStated) &&
            _figuresAddedTo(read(joined(null)), readStated) == 1;
    if (added) {
      text = joined(stated);
      figures = readStated;
      from = before.length;
    } else {
      from = amount.end;
    }
  }
  return figures;
}

/// How many figures of [before] have more values in [after], or null when the
/// two differ in anything else or one gains a count. An amount can be more than
/// one value: `figure 8 1 1/2` has its `amount` and says that it is no usual
/// fraction. None is a count: `(2 1/4) partner do si do` without its brackets
/// would be a quarter turn in 2 beats. Null too when the note of a figure with
/// more values still has an amount. A note of [before] may hold [amount] as well.
int? _figuresAddedTo(
  List<Figure> before,
  List<Figure> after, {
  String? amount,
}) {
  if (before.length != after.length) return null;
  var changed = 0;
  for (final (i, was) in before.indexed) {
    final now = after[i];
    final note = _noteWords(now.note);
    if (note != _noteWords(was.note) &&
        (amount == null || note != _noteWords(was.note, without: amount))) {
      return null;
    }
    // [now] with other params and [was]'s note.
    Figure like(Map<String, Object?> params) => Figure(
      move: now.move,
      params: params,
      note: was.note,
      progression: now.progression,
      customOrigin: now.customOrigin,
      assumedSubject: now.assumedSubject,
    );
    if (was.isContainer && now.isContainer) {
      final inside = _figuresAddedTo(
        was.subFigures,
        now.subFigures,
        amount: amount,
      );
      if (inside == null ||
          like({...now.params, 'figures': was.params['figures']}) != was) {
        return null;
      }
      changed += inside;
      continue;
    }
    final more = now.params.keys.toSet().difference(was.params.keys.toSet());
    final without = {...now.params}
      ..removeWhere((key, _) => more.contains(key));
    if (more.contains('beats') || like(without) != was) return null;
    if (more.isEmpty) continue;
    if (_amountInNote.hasMatch(note)) return null;
    changed++;
  }
  return changed;
}

/// The words of [note], whatever separates them, with its spoken amounts in
/// numerals: taking an amount off a note also takes the brackets of the words
/// left (`(1 1/2) (smile)`). The words [without] are left out.
String _noteWords(String? note, {String? without}) {
  final words = rewriteTypedSpellings(
    note ?? '',
  ).split(_noteSeparators).where((word) => word != '').join(' ');
  return without == null
      ? words
      : ' $words '.replaceFirst(' $without ', ' ').trim();
}

final RegExp _noteSeparators = RegExp(r'[\s()\[\],;]+');

/// An amount among the [_noteWords] of a note, `3 places` included.
final RegExp _amountInNote = RegExp(
  r'\d/\d|[½¼¾]|\d\.\d|\b(?:\dx|half(?:way)?|full|once|twice|places?|times?)\b',
  caseSensitive: false,
);

/// [_parseLine] with brackets read as the grammar reads them.
List<Figure> _parseLineAsWritten(
  String trimmed,
  Taxonomy? taxonomy,
  Dialect? dialect, {
  bool clause = false,
  int? ringDancers,
}) {
  final split = _splitInlineBeats(trimmed);
  final counted = _parseCountedClauses(trimmed, taxonomy, dialect, ringDancers);
  if (counted != null) {
    // A clause that does not structure keeps the line whole, as for any other
    // `;` line, with its text as typed and the line's own edge count (if any)
    // as its beats.
    return counted.isEmpty
        ? [_typedCustom(trimmed, _typedBeats(trimmed, split, taxonomy))]
        : _isEcd(taxonomy)
        ? foldEcdFacings(counted, _splitClauses(trimmed))
        : counted;
  }
  // A stray count keeps the line out of the parser, which would take the
  // number for a note: it is kept whole as a custom.
  final result = split.hasStrayCount
      ? [_typedCustom(trimmed, split.beats)]
      : _parseSplit(
          split,
          taxonomy: taxonomy,
          dialect: dialect,
          ringDancers: ringDancers,
          whole: trimmed,
        );
  // A count that cannot be beats leaves the figure its default beats and rides
  // on it as a note; a line the parser did not read in full keeps the number in
  // its typed text instead (#1863).
  final unread = split.unread;
  if (unread != null) {
    final read =
        !split.hasStrayCount &&
        result.isNotEmpty &&
        !result.any((f) => f.isCustom);
    return read
        ? [_withUnreadCount(result.first, unread), ...result.skip(1)]
        : [_typedCustom(trimmed, 0)];
  }
  // A line that stayed custom keeps the text as typed: the count peeled above
  // would have left the custom with only its remainder.
  // A leading number that counts hands or dancers in an English line (`3
  // couples circle left`) is not its beats, so the custom states none.
  if (split.beats > 0 && result.length == 1 && result.single.isCustom) {
    return [_typedCustom(trimmed, _typedBeats(trimmed, split, taxonomy))];
  }
  // A typed `(8) Box circulate` or `(8) Square through 2` reads its balance
  // from its beats as an imported one does (#1975), and a typed balance and
  // box the gnat with no count gets 8 beats, the balance and the box (#2121),
  // unless it is one clause of a longer line, which leaves a clause
  // beats-absent.
  // Both read contra's moves, which an ECD line never holds.
  if (_isEcd(taxonomy)) return foldEcdFacings(result, _splitClauses(trimmed));
  final balanced = withBeatImpliedBalance(trimmed, result);
  return clause ? balanced : withBalancedBoxBeats(trimmed, balanced);
}

/// A `;` line in which some clause states a count, read so each count stays on
/// the clause it was typed with (#1870). Peeled off the whole line, a count at
/// the far end would ride on the FIRST clause (the parser puts a line's total
/// on its first figure), and one inside the line would be dropped.
///
/// The clauses are read together, count-free, because the parser reads a clause
/// in the context of its neighbours (`face up` after a move is that move's
/// note, not a figure). The first clause's count is the line's, as ever; a
/// count on a later clause is put on that clause's figure, which is only known
/// when every clause made exactly one figure, in order. Anything else (a clause
/// that became a note or was folded into a neighbour) cannot say which figure
/// the count belongs to, so the line is kept whole rather than guess.
///
/// Returns `null` when the line is not such a line (no `;`, a `||`, an empty
/// clause, or no clause with a count), so it is read whole as before; the
/// empty list when the counts cannot be kept, so the caller keeps the line as
/// one custom with its text as typed.
List<Figure>? _parseCountedClauses(
  String line,
  Taxonomy? taxonomy,
  Dialect? dialect,
  int? ringDancers,
) {
  if (hasTopLevelSeparator(line, '||')) return null;
  final clauses = splitShorthandClauses(line);
  if (clauses == null || clauses.length < 2) return null;
  final splits = [for (final c in clauses) _splitInlineBeats(c)];
  if (!splits.any((s) => s.beats > 0 || s.unread != null || s.hasStrayCount)) {
    return null;
  }
  if (splits.any((s) => s.hasStrayCount)) return const [];
  // A clause whose leading number counts hands or dancers (`3 couples circle
  // left; turn single`) states no beats; the line is kept whole, as typed.
  if (_isEcd(taxonomy)) {
    for (var i = 0; i < clauses.length; i++) {
      if (_leadingNumberCountsNotBeats(clauses[i], splits[i])) return const [];
    }
  }
  final first = splits.first;
  final figures = _parseSplit(
    _BeatSplit(splits.map((s) => s.text).join('; '), first.beats, first.forms),
    taxonomy: taxonomy,
    dialect: dialect,
    ringDancers: ringDancers,
  );
  if (figures.isEmpty || figures.any((f) => f.isCustom)) return const [];
  final later = splits.skip(1);
  if (later.every((s) => s.beats == 0 && s.unread == null)) {
    final unread = first.unread;
    return unread == null
        ? figures
        : [_withUnreadCount(figures.first, unread), ...figures.skip(1)];
  }
  if (figures.length != clauses.length) return const [];
  final counted = [
    for (var i = 0; i < figures.length; i++)
      _placeClauseCount(figures[i], splits[i], first: i == 0),
  ];
  // The first clause's count went through the parser, which refuses a value
  // the taxonomy does not allow (more than 64 beats); a later clause's was set
  // here, so it is held to the same rule.
  final tax = taxonomy ?? contraTaxonomy;
  final invalid = counted.any(
    (f) => tax
        .validateFigure(f)
        .any((i) => i.severity == ValidationSeverity.error),
  );
  return invalid ? const [] : counted;
}

/// [figure], the one made from the clause [split] was read from, with that
/// clause's own count on it. The first clause's beats went through the parser.
Figure _placeClauseCount(
  Figure figure,
  _BeatSplit split, {
  required bool first,
}) {
  final beats = first ? 0 : split.beats;
  final counted = beats > 0
      ? figure.copyWith(params: {...figure.params, 'beats': beats})
      : figure;
  final unread = split.unread;
  return unread == null ? counted : _withUnreadCount(counted, unread);
}

/// What to re-parse for a saved import-gap custom with [text] and [beats]
/// (`reparseImportGapFigures`), or `null` when the line must stay custom.
///
/// A free-text custom keeps its count in its text and in its beats; peeling the
/// count the beats already state lets the line upgrade once the parser learns
/// it. A bracketed count after a custom that has no beats is its count, as the
/// imports read it ([takeCountAfter]). A stray count (see
/// [_BeatSplit.hasStrayCount]) keeps the line custom, since the recogniser
/// would take the number for a note.
///
/// The count the beats already state is peeled only where it has no `beats` unit
/// (`_reparseCounts`): this also runs over customs that came from imports, which
/// leave that unit in the text (#1826). A line that free-text entry
/// would itself keep custom for a stray count, honouring the stored [beats]
/// (`circle left 8 beats (16)`, `circle left 8 beats (16 beats)`), stays
/// custom here too, rather than upgrading with two counts. Free-text and
/// import customs share [CustomOrigin.importGap], so this applies to both.
({String text, int beats})? splitForReparse(String text, int beats) {
  final typed = _splitInlineBeats(text);
  if (beats > 0 && typed.beats == beats && typed.hasStrayCount) return null;
  final split = _splitInlineBeats(text, _reparseCounts);
  final peel = split.beats > 0 && split.beats == beats;
  final line = peel ? split : _BeatSplit(text, 0, _reparseCounts);
  final counted = takeCountAfter(line.text, beats);
  final rest = _BeatSplit(counted.text, counted.beats, _reparseCounts);
  return rest.hasStrayCount ? null : counted;
}

/// The square call [line] names, with a count typed on it (`allemande left
/// (8)`), or `null` ([readSquareCallName], ADR-010 §9): the reading of a
/// square call's name every text-import path shares, free-text entry and
/// every importer (the maintainer, 14 December 2026, #2903 comment
/// 7703572964). A count that is not beats rides on the call as a note, as
/// on any typed figure; a stray count is a miss.
///
/// [beats] is a count the caller already read off the line, as an importer
/// reads a `(8)` prefix or a count column for its contra and English
/// readings too; 0 states none. A line that states a count of its own as
/// well is a miss *(agent's call: two counts for one call are a stray
/// count; the rejected alternative let either win, which would drop the
/// other without a trace)*.
Figure? readTypedSquareCall(
  String line, {
  int beats = 0,
  Dialect? dialect,
  TaxonomyRegistry? registry,
}) {
  final trimmed = line.trim();
  if (trimmed.isEmpty || trimmed.length > maxFreeTextEntryLength) return null;
  final split = _splitInlineBeats(trimmed);
  if (split.hasStrayCount) return null;
  final unread = split.unread;
  final statesCount = split.beats > 0 || unread != null;
  if (beats > 0 && statesCount) return null;
  final call = readSquareCallName(
    split.text,
    beats: statesCount ? split.beats : beats,
    dialect: dialect,
    registry: registry,
  );
  return call == null || unread == null ? call : _withUnreadCount(call, unread);
}

Figure _typedCustom(String trimmed, int beats) => customFigure(
  scrubFigureText(trimmed),
  beats: beats,
  origin: CustomOrigin.importGap,
);

List<Figure> _parseSplit(
  _BeatSplit split, {
  Taxonomy? taxonomy,
  Dialect? dialect,
  int? ringDancers,
  String? whole,
}) {
  if (_isEcd(taxonomy)) {
    return _parseEcdSplit(
      split,
      dialect: dialect,
      ringDancers: ringDancers,
      whole: whole,
    );
  }
  // Fan OUT across the three source front-ends in precedence order
  // (ContraDB > CallersBox/TCB > CallersCompanion) and take the highest-
  // precedence attempt that structures the whole line to non-custom figure(s);
  // on a full miss the line stays an import-gap custom (byte-identical to the
  // pre-fan-out CallersBox fallback). Only the TCB attempt `;`-splits, so a
  // `;`-compound still resolves through it, and it also builds a top-level
  // `||` into a meanwhile.
  List<Figure> attempt(String text, {bool keepAsides = true}) =>
      parseFigureLinesFanOut(
        text,
        beats: split.beats,
        taxonomy: taxonomy,
        demoteNoteTails: true,
        keepAsides: keepAsides,
        // A balance-wave line reads as an import reads it (#3023), each line on
        // its own: nothing here sees the figure before it, so a balance typed
        // straight after a wave-forming figure is read as typed.
        frontEnds: readsWaveBalance
            ? typedFigureFrontEnds
            : figureFanOutFrontEnds,
      );
  // Spoken turn amounts first (`once and a half` → `1 1/2`): the grammar would
  // read `once` and keep `and a half` as a note, so this cannot wait for a
  // miss. Only a reading that accounts for the whole line is taken, here and
  // with its role words read below, so the rewrite never changes a line the
  // grammar already read, or the user's words after it. (An amount spelled out
  // in an aside is kept in figures.)
  final rewritten = rewriteTypedSpellings(split.text);
  if (!identical(rewritten, split.text)) {
    final read = attempt(rewritten, keepAsides: false);
    if (!_nothingRead(read) && !_anyNote(read)) return attempt(rewritten);
  }
  // With words in brackets on the line, which would be a note, the rest of it is
  // what is to be accounted for, if the amount is there.
  String unbracketed(String text) =>
      text.replaceAll(bracketedAside, ' ').trim();
  final outside = unbracketed(split.text);
  final spelledOutside =
      outside.length != split.text.length &&
      !identical(rewriteTypedSpellings(outside), outside);
  List<Figure>? pastBrackets(String text) {
    if (!spelledOutside) return null;
    final bare = attempt(unbracketed(text), keepAsides: false);
    if (bare.isEmpty || !_readsWholeLine(bare)) return null;
    final read = attempt(text);
    return read.length == bare.length && !_anyCustom(read) ? read : null;
  }

  if (pastBrackets(rewritten) case final read?) return read;
  final raw = attempt(split.text);
  if (raw.isEmpty) return raw;
  // Retries: the dialect's role words, then the built-in discouraged role
  // terms by their meaning (`ravens` → `role2s`), read as user-glossary text
  // is (`canonicalizeGlossaryText`), so a role word the dialect claims keeps
  // the dialect's meaning. On a miss the first reading that finds a move is
  // taken. When the line as typed found a move but did not read all of it — a
  // note (`half poussette - leads pull neighbor back then left` keeps `- leads
  // pull …`) or an unread part (`leads dance out while follows dance in …`
  // splits into two unread halves) — a retry is taken only if it reads the
  // whole line (#2121). So a line read as typed keeps that reading unless the
  // role words account for all of it.
  final rawMissed = _nothingRead(raw);
  // An aside the readers read past is a note, and no word of the line unread.
  bool readsWhole(String text) =>
      _readsWholeLine(attempt(text, keepAsides: false));
  if (!rawMissed && readsWhole(split.text)) return raw;
  if (!identical(rewritten, split.text)) {
    final retry = canonicalizeGlossaryText(
      rewritten,
      dialect ?? Dialect.canonical,
    );
    if (readsWhole(retry)) return attempt(retry);
    if (pastBrackets(retry) case final read?) return read;
  }
  final tried = {split.text};
  final readTexts = <String>[];
  for (final retry in [
    if (dialect != null) canonicalizeText(split.text, dialect),
    canonicalizeGlossaryText(split.text, dialect ?? Dialect.canonical),
  ]) {
    if (!tried.add(retry)) continue;
    readTexts.add(retry);
    final retried = attempt(retry);
    if (_nothingRead(retried)) continue;
    if (rawMissed || readsWhole(retry)) return retried;
  }
  if (!rawMissed) return raw;
  // Last, the line as a move's name (`hey.`, `mad robin`), alone or after a
  // dancer (`ones arch and dive`): only when no parse read it, so a line the
  // grammar reads keeps every fact it states. A role word in the dancer's place
  // (`ravens mad robin`) is read by the retries' meaning of it, as it is above.
  // A square dance's line is read with contra's names here, as by the grammar
  // above, and kept custom unless it reads as figures that fit a square dance
  // ([_ownFormOnly]: stand still): a line [readSquareCallName] reads (a
  // square call's name, or one of its two longer lines) was read before the
  // grammar (ADR-010 §9), and a contra figure reaches a square dance only
  // through the contra lender, as a borrowed figure
  // ([parseFreeTextFigureEntry]), until squares have a parser of their own
  // (ADR-007 §9, phase 3).
  final names = taxonomy == null || taxonomy.form == DanceForm.square
      ? contraTaxonomy
      : taxonomy;
  final named =
      figureFromTypedName(
        split.text,
        beats: split.beats,
        taxonomy: names,
        dialect: dialect,
      ) ??
      readTexts
          .map(
            (text) => figureFromTypedDancerName(
              text,
              beats: split.beats,
              taxonomy: names,
              dialect: dialect,
            ),
          )
          .nonNulls
          .firstOrNull ??
      [split.text, ...readTexts]
          .map((text) => _displayedCourtesyTurn(text, split.beats, names))
          .nonNulls
          .firstOrNull ??
      [split.text, ...readTexts]
          .map((text) => _displayedTradeTheWave(text, split.beats, names))
          .nonNulls
          .firstOrNull ??
      // The role words read first, so a custom formation's words store them
      // as custom text does (`robins forward & back` keeps `role2s`).
      [...readTexts, split.text]
          .map(
            (text) =>
                _displayedForwardAndBack(text, split.beats, names, dialect),
          )
          .nonNulls
          .firstOrNull ??
      [split.text, ...readTexts, ..._starburstVerbSplits(split.text, dialect)]
          .map((text) => _displayedStarburst(text, split.beats, names, dialect))
          .nonNulls
          .firstOrNull ??
      [split.text, ...readTexts]
          .map(
            (text) => _displayedHeyForThree(text, split.beats, names, dialect),
          )
          .nonNulls
          .firstOrNull;
  return named == null ? raw : [named];
}

/// Whether [taxonomy] is the one an English Country Dance is read with
/// (`shippedTaxonomies.forForm(DanceForm.ecd)`, or ECD's own).
bool _isEcd(Taxonomy? taxonomy) => taxonomy?.form == DanceForm.ecd;

/// A line of an English Country Dance, read by the ECD grammar
/// ([recognizeEcdLine], ADR-006 W6) instead of the contra front-ends, so this
/// reading never gives a contra move. A contra figure in an English dance is
/// one stored before the ECD taxonomy existed (ADR-006 §5.1), or one borrowed
/// from contra, which [parseFreeTextFigureEntry] reads only after this
/// reading leaves the line unrecognized (ADR-010 §4.4).
///
/// The same order as a contra line: the line as typed, then with the
/// [dialect]'s role words read, then with the built-in discouraged role terms
/// read by their meaning. A `;` line is read clause by clause, all or nothing.
/// [whole] is the line before a leading count was peeled off: `2 changes of
/// rights and lefts` and `2 hand turn` start with a number that is part of the
/// figure, so the line is read whole first when its count was a bare leading
/// number. A line no reading takes is one custom with its text as typed.
List<Figure> _parseEcdSplit(
  _BeatSplit split, {
  Dialect? dialect,
  int? ringDancers,
  String? whole,
}) {
  List<Figure>? read(String text, int beats) {
    final clauses = _splitClauses(text);
    if (clauses.length > _maxShorthandClauses ||
        clauses.any((c) => c.isEmpty)) {
      return null;
    }
    final figures = <Figure>[];
    for (var i = 0; i < clauses.length; i++) {
      final figure = recognizeEcdLine(
        scrubFigureText(clauses[i]),
        // A `;` line's count is its first figure's, as for contra.
        beats: i == 0 ? beats : 0,
        ringDancers: ringDancers,
      );
      if (figure == null) return null;
      figures.add(figure);
    }
    // `right and left through; courtesy turn`: the clauses are rows danced
    // one after another, so the through's own courtesy turn is not a row of
    // its own either (#2966).
    if (ecdStepsRepeat(figures)) return null;
    return figures;
  }

  List<Figure>? readEach(String text, int beats) {
    for (final candidate in [
      text,
      if (dialect != null) canonicalizeText(text, dialect),
      canonicalizeGlossaryText(text, dialect ?? Dialect.canonical),
    ]) {
      final figures = read(candidate, beats);
      if (figures != null) return figures;
    }
    return null;
  }

  final leading = whole == null ? null : _bareLeadingCount.firstMatch(whole);
  final leadingCount =
      leading != null &&
      split.beats > 0 &&
      leading.group(2)!.trim() == split.text &&
      int.tryParse(leading.group(1)!) == split.beats;
  // `4 hands across`: the number counts hands, so the line is never read as
  // beats and a star. `3 couples circle left` and `2 men turn single` count
  // dancers the same way: the line is kept as typed, not read as a 3-beat
  // circle of everyone or a turn single of all the larks.
  final countsNotBeats =
      leadingCount && _leadingNumberCountsNotBeats(whole!, split);
  final figures =
      (leadingCount ? readEach(whole!, 0) : null) ??
      (countsNotBeats ? null : readEach(split.text, split.beats));
  if (figures != null) return figures;
  // A count over the beats range is not read off the line, as for contra:
  // the custom keeps the whole line as typed (`circle left (100)`).
  final text = scrubFigureText(
    split.beats > 64 && whole != null ? whole : split.text,
  );
  if (text.isEmpty) return const [];
  return [
    customFigure(text, beats: split.beats, origin: CustomOrigin.importGap),
  ];
}

/// A line that starts with a bare number and a space: `2 changes of …`.
final RegExp _bareLeadingCount = RegExp(r'^(\d+)\s+(.*)$');

/// Whether the count [split] peeled from [line] is a bare leading number that
/// counts the hands or dancers its next word names ([_countedWord]), not
/// beats. A count stated elsewhere on the line (`4 hands across (8)`) is beats.
bool _leadingNumberCountsNotBeats(String line, _BeatSplit split) {
  final leading = _bareLeadingCount.firstMatch(line.trim());
  if (leading == null || split.beats == 0) return false;
  final rest = leading.group(2)!.trim();
  if (int.tryParse(leading.group(1)!) != split.beats || rest != split.text) {
    return false;
  }
  // Any number of hands, couples or dancers; of one role, only a few, since
  // four or eight is far likelier the beats (`8 ladies chain`).
  return _countedWord.hasMatch(rest) ||
      (split.beats <= _maxRoleCount && _countedRoleWord.hasMatch(rest));
}

/// The most dancers of one role a leading number counts (`3 men hey for
/// three`): a set has few of each role to name, while 4 and 8 are common
/// counts in beats. An agent's call in the pre-release audit (finding C-04,
/// after review): no limit read `8 ladies chain` as eight ladies.
const int _maxRoleCount = 3;

/// The beats a custom kept whole from the typed [line] states: [split]'s
/// count, unless an English line's leading number counts dancers.
int _typedBeats(String line, _BeatSplit split, Taxonomy? taxonomy) =>
    _isEcd(taxonomy) && _leadingNumberCountsNotBeats(line, split)
    ? 0
    : split.beats;

/// A line's first word, after its leading number, that the number counts
/// instead of beats, whatever the number: hands (`4 hands across`), couples
/// (`3 couples`) or dancers. Role words are [_countedRoleWord].
final RegExp _countedWord = RegExp(
  r'^(?:hands?|couples?|dancers?)\b',
  caseSensitive: false,
);

/// A role word as a line's first word, after its leading number: a count of
/// dancers only up to [_maxRoleCount]. Corners are not counted: a set's
/// corners are named by order (`1st corners`), so `8 corners cross` is beats.
final RegExp _countedRoleWord = RegExp(
  r'^(?:men|man|women|woman|ladies|lady|gents?|gentlemen|gentleman|larks?|'
  r'robins?)\b',
  caseSensitive: false,
);

final RegExp _whitespaceRun = RegExp(r'\s+');

/// Punctuation a caller may end a displayed line with.
final RegExp _closingStop = RegExp(r'\s*[.!]$');

/// A forward and back as the app displays one (taxonomy v39): a formation's
/// words, then `forward & back` (or `forward and back`, or [dialect]'s name
/// for the move), or `forward` alone when the dancers do not come back. Read
/// by the free-text entry (an importer that reads its lines as typed text, as
/// Dance Organiser's does, reads them too), and, for one side of a meanwhile
/// or `while` line that every importer reads, through
/// [displayedForwardAndBackSide]; a line of its own in an import is otherwise
/// read by the shared grammar alone. The Caller's Box writes them its own
/// way (`In lines of three, go forward and back`), which its front end reads
/// (`_tcbGroupForwardAndBack`), and long lines going forward and back the
/// shared grammar already reads. The figure is returned under the id it would be stored with, so a
/// formation of long lines reads as `long_lines`.
///
/// Words that name no listed formation, before `forward & back` or `forward
/// and back` (or [dialect]'s name), are a `custom` formation in those words
/// (taxonomy v41, #2808), as the display writes one: `lines of eight forward
/// & back`, `ones forward and back`. Only a shape or a group of dancers
/// [_customFormationShape] names is taken, so `partners rock forward and
/// back` and `then forward and back` stay custom text; and not before
/// `forward` alone, which ends too many lines that are not a forward and back.
/// The words are stored as read, role words as their tokens (the caller reads
/// the dialect's role words first), with the first letter lowercased as the
/// app shows a formation. In [parseFreeTextFigureEntry], every reading
/// before this one has missed the line by the time it runs; for a meanwhile
/// side ([displayedForwardAndBackSide]), the side's own front end and the
/// Caller's Box reading have.
Figure? _displayedForwardAndBack(
  String text,
  int beats,
  Taxonomy taxonomy,
  Dialect? dialect,
) {
  final spec = taxonomy.moves['forward_and_back']?.params['formation'];
  final formations = spec?.choices;
  if (formations == null) return null;
  final line = text
      .trim()
      .replaceFirst(_closingStop, '')
      .replaceAll(_whitespaceRun, ' ')
      .toLowerCase();
  final dialectName = dialect?.moves['forward_and_back'];
  // Each ending the display writes, with whether it means coming back.
  final endings = <(String, bool)>[
    ('forward & back', true),
    ('forward and back', true),
    if (dialectName != null && !dialectName.contains('%'))
      (dialectName.trim().replaceAll(_whitespaceRun, ' ').toLowerCase(), true),
    ('forward', false),
  ];
  Figure stored(Map<String, Object?> params) {
    final figure = Figure(move: 'forward_and_back', params: params);
    final id = taxonomy.resolvedMoveId(figure);
    return figure.copyWith(
      move: id,
      params: taxonomy.withoutListedAliasPins(id, figure.params),
    );
  }

  for (final (ending, goBack) in endings) {
    if (ending.isEmpty || !line.endsWith(' $ending')) continue;
    final words = line.substring(0, line.length - ending.length - 1);
    for (final token in formations) {
      if (token == forwardAndBackCustomFormation ||
          FigureRenderer.displayToken(token, spec, Dialect.canonical) !=
              words) {
        continue;
      }
      return stored({
        'formation': token,
        if (!goBack) 'goBack': false,
        if (beats > 0) 'beats': beats,
      });
    }
  }
  // A `custom` formation: the words as typed, case and all.
  if (!formations.contains(forwardAndBackCustomFormation)) return null;
  final typed = text
      .trim()
      .replaceFirst(_closingStop, '')
      .replaceAll(_whitespaceRun, ' ');
  // Lowercasing kept every offset, so an ending found in [line] is at the
  // same place in [typed].
  if (typed.length != line.length) return null;
  for (final (ending, goBack) in endings) {
    if (ending.isEmpty || !line.endsWith(' $ending')) continue;
    // `All go forward and back`: `go` is the verb, not the dancers.
    final words = typed
        .substring(0, typed.length - ending.length - 1)
        .replaceFirst(_trailingGo, '');
    // A listed formation spelled as typed rather than as displayed (`Lines of
    // 4`, `lines at sides`) is that formation, not words.
    final listed = _listedFormationAsTyped(words, formations, spec);
    if (listed != null) {
      return stored({
        'formation': listed,
        if (!goBack) 'goBack': false,
        if (beats > 0) 'beats': beats,
      });
    }
    if (!goBack || !_customFormationShape.hasMatch(words.toLowerCase())) {
      continue;
    }
    return stored({
      'formation': forwardAndBackCustomFormation,
      forwardAndBackFormationTextParam:
          '${words[0].toLowerCase()}${words.substring(1)}',
      if (beats > 0) 'beats': beats,
    });
  }
  return null;
}

/// [_displayedForwardAndBack] for one side of a meanwhile or a `while` line
/// ([parseMeanwhileSide]): [scrubbed] is the side as the import scrub wrote it,
/// so its role words are already tokens (`role2s forward and back`). It reads
/// a side the way it reads a typed line of its own, so a side that names a
/// shape or a group of dancers is the same forward and back there (#2808).
Figure? displayedForwardAndBackSide(String scrubbed, Taxonomy taxonomy) =>
    _displayedForwardAndBack(scrubbed, 0, taxonomy, null);

/// `go` between the words and `forward`, which the verb owns, with the comma
/// the Caller's Box writes before it (`In lines of eight, go forward`). A
/// comma with no `go` stays, so `Slice left, forward and back` has no words
/// [_customFormationShape] takes.
final RegExp _trailingGo = RegExp(r',?\s+go$', caseSensitive: false);

/// The listed formation [words] name when a count is written as a digit
/// (`lines of 4`) or the display's leading `in` is left out or added (`lines
/// at sides`), or null. Never `custom`.
String? _listedFormationAsTyped(
  String words,
  List<String> formations,
  ParamSpec? spec,
) {
  const counts = {
    '2': 'two',
    '3': 'three',
    '4': 'four',
    '5': 'five',
    '6': 'six',
  };
  final spelled = words.toLowerCase().replaceAllMapped(
    RegExp(r'\b[2-6]\b'),
    (m) => counts[m[0]]!,
  );
  final bare = spelled.startsWith('in ') ? spelled.substring(3) : spelled;
  for (final token in formations) {
    if (token == forwardAndBackCustomFormation) continue;
    final shown = FigureRenderer.displayToken(token, spec, Dialect.canonical);
    if (shown == spelled || shown == bare || shown == 'in $bare') return token;
  }
  return null;
}

/// The words [_displayedForwardAndBack] takes as a `custom` formation,
/// lowercased: lines of a size (`lines of eight`, `a line of 2`, `diagonal
/// lines of four`, `lines of five at sides`), a double square, two rings or
/// circles, a ring of a size, or a group of dancers with no formation (a
/// numbered couple, a role token, `top and bottom couples`, `individually`),
/// each with or without a leading `in` or `the`. The shapes are the ones the
/// Caller's Box writes (`_tcbCustomFormationRe`), and the groups the ones a
/// forward and back is called for.
final RegExp _customFormationShape = RegExp(
  r'^(?:in )?(?:the )?(?:'
  r'(?:a |other |two )?(?:diagonal )?lines? of '
  r'(?:two|three|four|five|six|seven|eight|[2-8])(?: at (?:sides|heads))?'
  r'|(?:a )?double squares?'
  r'|two (?:big |concentric )?(?:rings|circles)'
  r'|(?:a )?(?:big )?(?:ring|circle) of (?:four|six|eight|ten|twelve|\d{1,2})'
  r'|ones|twos|threes|fours|role1s|role2s'
  r'|top and bottom couples?'
  r'|individually'
  r')$',
);

/// A courtesy turn naming `whom` as the app displays one (#2121), read only
/// here so imports keep leaving `whom` out ([readDisplayedCourtesyTurnWithWhom]
/// says why). A figure [taxonomy] rejects is a miss.
Figure? _displayedCourtesyTurn(String text, int beats, Taxonomy taxonomy) {
  final match = readDisplayedCourtesyTurnWithWhom(text);
  if (match == null) return null;
  final figure = Figure(
    move: match.moveId,
    params: {...match.params, if (beats > 0) 'beats': beats},
  );
  final invalid = taxonomy
      .validateFigure(figure)
      .any((i) => i.severity == ValidationSeverity.error);
  return invalid ? null : figure;
}

/// A trade the wave as the app displays one (taxonomy v39), read only here
/// so imports are unchanged ([readDisplayedTradeTheWave] says why). A figure
/// [taxonomy] rejects is a miss.
Figure? _displayedTradeTheWave(String text, int beats, Taxonomy taxonomy) {
  final match = readDisplayedTradeTheWave(text);
  if (match == null) return null;
  final figure = Figure(
    move: match.moveId,
    params: {...match.params, if (beats > 0) 'beats': beats},
  );
  final invalid = taxonomy
      .validateFigure(figure)
      .any((i) => i.severity == ValidationSeverity.error);
  return invalid ? null : figure;
}

/// The verb `lead` as a whole word, any case.
final RegExp _leadVerb = RegExp(r'\blead\b', caseSensitive: false);

/// [text] with [dialect]'s role words canonicalized on each side of one `lead`
/// in turn, that `lead` kept as typed: one reading per `lead` in the line.
///
/// A starburst's display ("…, leads lead third neighbor out of the set")
/// names its leaders and those they lead around the verb `lead`, which is a
/// role word under a dialect whose roles are lead and follow. Read as a whole
/// line, [canonicalizeText] keeps `lead` a verb only before a word it knows
/// as a dancer's (`partner`), so before `third neighbor`, `centers` or
/// `first lead` the verb becomes `role1` and the line no longer reads. Each
/// side canonicalized on its own keeps the verb whichever dancer follows it.
/// Trying every `lead` covers a subject that holds the word itself (`first
/// lead lead partner …`).
Iterable<String> _starburstVerbSplits(String text, Dialect? dialect) sync* {
  if (dialect == null) return;
  for (final verb in _leadVerb.allMatches(text)) {
    yield '${canonicalizeText(text.substring(0, verb.start), dialect)}'
        '${verb[0]}'
        '${canonicalizeText(text.substring(verb.end), dialect)}';
  }
}

/// A starburst as the app displays one (taxonomy v39), read only here
/// ([readDisplayedStarburst] says why), under its own name or [dialect]'s name
/// for it, which the display writes in its place. A figure [taxonomy] rejects
/// is a miss.
Figure? _displayedStarburst(
  String text,
  int beats,
  Taxonomy taxonomy,
  Dialect? dialect,
) {
  final dialectName = dialect?.moves['starburst'];
  final match =
      readDisplayedStarburst(text) ??
      (dialectName == null || dialectName.contains('%')
          ? null
          : readDisplayedStarburst(
              text,
              name: dialectName
                  .trim()
                  .replaceAll(_whitespaceRun, ' ')
                  .toLowerCase(),
            ));
  if (match == null) return null;
  final figure = Figure(
    move: match.moveId,
    params: {...match.params, if (beats > 0) 'beats': beats},
  );
  final invalid = taxonomy
      .validateFigure(figure)
      .any((i) => i.severity == ValidationSeverity.error);
  return invalid ? null : figure;
}

/// A hey for three as the app displays one (taxonomy v39), read only here
/// ([readDisplayedHeyForThree] says why), under its own name, that name with
/// the numeral (`hey for 3`, as a caller types the bare name), or [dialect]'s
/// name for it, which the display writes in its place. A figure [taxonomy]
/// rejects is a miss.
Figure? _displayedHeyForThree(
  String text,
  int beats,
  Taxonomy taxonomy,
  Dialect? dialect,
) {
  final dialectName = dialect?.moves['hey_for_three'];
  final match =
      readDisplayedHeyForThree(text) ??
      readDisplayedHeyForThree(text, name: 'hey for 3') ??
      (dialectName == null || dialectName.contains('%')
          ? null
          : readDisplayedHeyForThree(
              text,
              name: dialectName
                  .trim()
                  .replaceAll(_whitespaceRun, ' ')
                  .toLowerCase(),
            ));
  if (match == null) return null;
  final figure = Figure(
    move: match.moveId,
    params: {...match.params, if (beats > 0) 'beats': beats},
  );
  final invalid = taxonomy
      .validateFigure(figure)
      .any((i) => i.severity == ValidationSeverity.error);
  return invalid ? null : figure;
}

/// Whether [figures] account for their whole line: none of them, and no figure
/// inside one, is custom or carries a note.
bool _readsWholeLine(Iterable<Figure> figures) =>
    !_anyNote(figures) && !_anyCustom(figures);

/// Whether none of [figures] was read. A container counts as unread when nothing
/// inside it was (`leads swing while follows chain` as typed is two unread
/// halves).
bool _nothingRead(Iterable<Figure> figures) => figures.every(
  (f) => f.isCustom || (f.isContainer && _nothingRead(f.subFigures)),
);

/// Whether any of [figures], or any figure inside one, is custom.
bool _anyCustom(Iterable<Figure> figures) => figures.any(
  (f) => f.isCustom || (f.isContainer && _anyCustom(f.subFigures)),
);

/// Whether any of [figures], or any figure inside one, carries a note.
bool _anyNote(Iterable<Figure> figures) => figures.any(
  (f) => f.note != null || (f.isContainer && _anyNote(f.subFigures)),
);
