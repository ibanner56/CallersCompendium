import 'dart:async';

import '../model/figure.dart';
import '../taxonomy/contra_taxonomy.dart';
import '../taxonomy/mirror_figures.dart';
import '../taxonomy/dance_formation_context.dart';
import '../taxonomy/dance_vocabulary.dart' show seriesDancerWords;
import '../taxonomy/gate_facing.dart' show gateFacings;
import '../taxonomy/move_def.dart';
import '../taxonomy/param_opposites.dart';
import '../taxonomy/param_types.dart';
import '../taxonomy/taxonomy.dart';
import '../validation/validation.dart';
import 'bracket_blank.dart';
import 'figure_parser.dart';
import 'figure_text_scrub.dart';
import '../taxonomy/roll_away_relationships.dart';
import 'while_container.dart';
import 'recognizer_guard.dart';

/// The CallersBox / The Caller's Box (TCB) figure-text **front-end**: the
/// source-specific grammar that lowers TCB's free-text dialect toward the
/// canonical single-line recognizer in `figure_parser.dart`.
///
/// This module owns the idioms that are UNAMBIGUOUSLY TCB notation — no other
/// source emits them — so relocating them here out of the shared recognizer is
/// behavior-preserving (the shared core no longer carries a TCB flavor):
/// - the top-level `;`-compound splitter ([parseFigureLines]) plus its
///   bracket-depth guards ([hasTopLevelSeparator]/`_splitTopLevel`), which
///   protect a hey's `(PR;WL;NR)` pass list from the `;` splitter;
/// - the hey pass-list decoder ([tcbFigureFrontEnd]'s pre-recognizer), TCB's
///   `(WR;NL;MR)` notation;
/// - the grand-right-and-left pass-list decoder
///   ([grandRightAndLeftFromPassList]), which reads the SAME people-code
///   notation and lowers TCB's compound shorthand onto a titled `sequence`
///   container of canonical `pull_by` figures, and its `weave the ring`
///   sibling ([weaveTheRingFromPassList]), a titled sequence of `pass_by`s;
///   and
/// - the `()`/`[]` recognition-only annotation stripper (TCB appends `(NR)` /
///   `(W1-M2-W2-M1)` param/shoulder notes).
///
/// It is exposed as an independently-callable [FigureFrontEnd]
/// ([tcbFigureFrontEnd]). The CallersBox adapter binds to it directly;
/// `free_text_entry` and `reparse_custom_figures` reach it through the
/// free-text fan-out (`figureFanOutFrontEnds`), which tries it by precedence
/// among the other sources' front-ends.

/// The CallersBox/TCB front-end: the hey pass-list pre-recognizer plus the
/// `()`/`[]` recognition-only annotation strip. Pass this as the `frontEnd` to
/// [parseFigureLine]/[parseFigureLines] to recognize the full TCB dialect.
///
/// **Pre-recognizer ordering.** `_tcbEitherOr` is first: it reads an
/// either-or line's first alternative through every other entry, so a `(1 or
/// 2)` in a later alternative stays that alternative's words.
/// `_amountAlternativeAnnotation` is next: it writes a `(1 or 2)` line's first
/// amount into the line and reads the result through every other entry.
/// `_tcbBalanceShapeGroups` is next: it reads a line with `[…]` groups before
/// a balance through every other entry without them, and claims it only when
/// that reading is a balance in a shape, or any balance with a role-set
/// descriptor before it, so it must come before the entries
/// that would claim the bracket (`_balanceCustomShapeAnnotation`,
/// `_bracketAnnotation`) and otherwise takes nothing from them. The
/// four T6 batch D entries after it (`_tcbModified`, `_tcbFormationPrefix`,
/// `_tcbCentreWaveOfRole`, `_tcbTriangleRightLeftThrough`) each read a line
/// only when every other entry and the shared grammar leave it unread, so
/// they can take nothing from the entries below. The entries after them
/// (through
/// `_singleFileCircleRecognizer`) all anchor on a move keyword (or, for
/// `_tcbNumberedRolePair`, `_tcbBracketedRolePair`, `_asCouplesDoSiDo`,
/// `_tcbDiagonalPrefix`, `_tcbNumberedCorner` and `_tcbGroupForwardAndBack`,
/// a fixed prefix, suffix or phrase around one), and all but four require a
/// successful resolution to their own move, so in most cases order is not
/// correctness-critical. The exceptions are `_tcbNumberedRolePair`,
/// `_tcbBracketedRolePair`, `_tcbDiagonalPrefix` and `_tcbNumberedCorner`,
/// which return whatever their re-read of the rest of the line finds. The
/// first claims only lines that open `N0`–`N5 role1s|role2s`, which no other
/// entry anchors on; the second only lines that open `role1s|role2s` and end in
/// a lone `[with N0]`–`[with N5]`, which `_bracketAnnotation` would also claim,
/// so it must stay before that one. The last two re-read their rewritten line
/// through every other entry, so an entry that anchors on the same move still
/// sees it, and `_tcbDiagonalPrefix` gives the lines the shared grammar
/// already read with a diagonal the same figure that reading did.
/// `_eighthHey` and `_hey` share the `hey` anchor: `_eighthHey` is listed
/// first and claims only a `1/8` hey, which `_hey` declines. Four further overlapping anchor groups each resolve
/// safely:
///
/// 1. `_balanceHandAnnotation` and `_balancePairHandAnnotation` share the
///    `\bbalance\b` anchor but match mutually exclusive annotation shapes:
///    `_balanceHandRe` matches a single cell `(RH)`/`(LH)` (no comma);
///    `_balancePairHandRe` requires a comma-separated pair `(MRH,WLH)`.
///    Neither regex can match what the other requires.
///
/// 2. `_starPromenadeAnnotation` / `_promenadeAnnotation`: `\bpromenades?\b`
///    can match a `star promenade` line, but that line resolves to
///    `star_promenade`, so `_promenadeAnnotation` (which pins `promenade`)
///    declines it.  Listed star-first so the ordering reads the way the
///    precedence works.
///
/// 3. `_singleFileWholeSetPromenade` / `_promenadeAnnotation` /
///    `_singleFileCircleRecognizer`: all three can match a `single file
///    promenade` line. The first claims only `… clockwise|counterclockwise
///    around the major set` (#2331) and is listed first, because the third
///    would read that line as a circle. `_promenadeAnnotation` declines every
///    single-file line, because the shared recognizer cannot read the full
///    "single file promenade …" phrase as `promenade`.  Listed specific-first.
///
/// 4. `_handBalanceSquareThrough` shares `square through` with
///    `_squareThroughPassList` and `balance` with `_balanceHandAnnotation`, but
///    it needs a `<who> <side>-hand balance` lead before the square through,
///    which neither of the others accepts: the pass-list decoder needs exactly
///    `square through <n>` outside the list (or a bare `square through`
///    straight before a pass list), and a `(RH)`-style cell is not
///    the `R-hand` word.
///
/// **The final entries are order-dependent.** `_bracketAnnotation` runs before
/// the parenthetical handlers because it must combine a square bracket with an
/// adjacent `(…)` annotation on the same figure. It reuses their synthesis and
/// prose rules, so neither can claim the line first and silently lose its bracket.
/// `_decodeSideRunAnnotation` remains last deliberately so the general `;`-run consume
/// claims whatever the bespoke decoders left behind.
final FigureFrontEnd tcbFigureFrontEnd = FigureFrontEnd(
  preRecognizers: [
    // T6 batch D: `A // B (dancer's choice)` reads the first alternative
    // through every other entry here and keeps the rest as the note, so it is
    // listed first: a `(1 or 2)` in a later alternative is that alternative's
    // words, not the first one's amount.
    _tcbEitherOr,
    // #2331 follow-up: `(1 or 2)` writes the first amount into the line and
    // reads the result through every other entry here, so it is listed first.
    _amountAlternativeAnnotation,
    // #2809's follow-ups: a `[…]` group before a balance in a shape is that
    // balance's note. It reads the rest of the line through every other
    // entry here, so it must come before any that would claim the bracket.
    _tcbBalanceShapeGroups,
    // T6 batch D: `Modified …`, a formation prefix, `form long wave of <role>
    // in center` and `Right and left through in a triangle`. Each reads a line
    // only when every other entry here and the shared grammar leave it
    // unread, so it can claim nothing an existing reader already reads.
    _tcbModified,
    _tcbFormationPrefix,
    _tcbCentreWaveOfRole,
    _tcbTriangleRightLeftThrough,
    // Five wordings measured on the 2026-12-08 corpus survey. Each anchors on
    // its own whole-line shape; the three that rewrite or strip part of the
    // line read the rest through every other entry here, so they are listed
    // early. `_tcbDiagonalPrefix` gives a move the shared grammar already read
    // with a diagonal the same figure that reading did.
    _tcbDiagonalPrefix,
    // Two more measured on the 2026-12-09 re-survey. `_tcbToNumberedTarget`
    // strips a trailer and reads the rest through every other entry here, so
    // it is listed before `_tcbNumberedCorner`, which would rewrite the
    // corner and then fail on the trailer.
    _tcbToNumberedTarget,
    // `Robins grand chain, form ring of 8`: a grand chain's comma tail is its
    // note (#2950 follow-up). Reads the rest through every entry but itself.
    _tcbGrandChainTail,
    _tcbStandStill,
    _tcbNumberedCorner,
    _tcbGroupForwardAndBack,
    _tcbMoveUpOrDown,
    _tcbCouplePassThrough,
    // Dancer forms the maintainer marked "Parser fix" on the 2026-12-10
    // survey. Each anchors on its own whole-line shape and reads the rest
    // through every other entry here. `_tcbTwirlToSwap` is listed before
    // `_tcbArky` only for clarity: `arky` inside a twirl's bracket is not a
    // word `_tcbArky` anchors on.
    _tcbShoulderRoundGroup,
    _tcbChainShifting,
    _tcbTwirlToSwap,
    _tcbTrailingPairCode,
    _tcbArky,
    _tcbStarburst,
    // `Hey 1/8 (WR)` is one pass by, so it must claim the line before [_hey].
    _eighthHey,
    _hey,
    // `Dolphin hey (ones pass W2L to begin)` anchors on `dolphin hey`, which
    // [_hey] declines.
    _tcbDolphinHey,
    // T6 batch E (the maintainer's rulings, 2026-12-12): a couple's hey for
    // three is a dolphin hey; a pull by's closing turn, a mad robin's
    // numbered or stationary dancer and a slice's qualifier are read through
    // every other entry here, like the batch D readers.
    _tcbCoupleHeyForThree,
    _tcbPullByTurning,
    _tcbMadRobinAround,
    _tcbSliceQualifier,
    // An arch and dive by any two groups (the maintainer's ruling, 25
    // December 2026).
    _tcbArchAndDive,
    // `In a line of four, go down the hall (W2-M1-W1-M2)`: the order of the
    // dancers is the walk's note. `In a line of four, go up the hall
    // (backwards)`: the walk's own `facing`.
    _tcbHallBrackets,
    // `N2 Men allemande left 3/4` is `next role1s allemande left 3/4`;
    // `N2 Men roll away neighbor` is `role1s` rolling away `nextNeighbors`;
    // anything else is read as `Men … [with N2]`. It reads the rest of the
    // line through every other entry here except `_tcbBracketedRolePair`,
    // which shares its reading.
    _tcbNumberedRolePair,
    // `Men allemande left 3/4 [with N2]` is read as `N2 Men allemande left
    // 3/4`. It must stay before `_bracketAnnotation`, which would otherwise
    // keep the number as a note.
    _tcbBracketedRolePair,
    _passTheOceanToWave,
    // `As couples, neighbor do si do` and `Partner Jersey twirl` read the rest
    // of the line through every other entry here.
    _asCouplesDoSiDo,
    _jerseyTwirl,
    _circulate,
    _waveBalanceCirculate,
    _circulateCrossBracket,
    _handBalanceSquareThrough,
    _squareThroughPassList,
    _balanceHandAnnotation,
    _balancePairHandAnnotation,
    // Taxonomy v41 (#2809): a balance in a shape no token names keeps its
    // `(…)` codes. After the hand readers, which claim a `(RH)` star.
    _balanceCustomShapeAnnotation,
    _gateAnnotation,
    // Taxonomy v41 (#2829): `Neighbor mirror allemande 1 & 1/2 (ones split
    // twos)`. Fires only on a mirror figure of one of the six moves that
    // carries an annotation, so its position among these is not
    // correctness-critical; it must stay before `_proseAnnotation`, which
    // would keep the split as a note.
    _mirrorSplitAnnotation,
    _courtesyTurnAnnotation,
    // Taxonomy v40 (#770): TCB's `(past …)` count on a cast. It fires only on
    // a cast line carrying one, and reads the rest of the line through every
    // other entry here, so its position is not correctness-critical.
    _tcbCast,
    _walkForwardAnnotation,
    // #2331: TCB's bare `form long wave` is the side-of-set long waves, not
    // the single wave in the centre that `form long wave in center` names.
    // Anchored on the whole line, so no other move-anchored entry here claims
    // the same line. Its position IS correctness-critical in one direction: it
    // must stay before `_bracketAnnotation`, which would otherwise claim
    // `form long wave [M1 with N2, …]` through the shared recognizer.
    _tcbBareLongWave,
    _chainAnnotation,
    _starPromenadeAnnotation,
    // #2331: a single-file promenade `clockwise`/`counterclockwise` around the
    // major set is a promenade, not a single-file circle. Listed before
    // `_promenadeAnnotation` and `_singleFileCircleRecognizer`, both of which
    // anchor on the same words; it claims only that whole-set shape.
    _singleFileWholeSetPromenade,
    _promenadeAnnotation,
    _rightLeftThroughAnnotation,
    // Single-file circle recognition (taxonomy v27, issue #840): "Single file
    // promenade clockwise/counterclockwise" maps to `circle` with `direction:
    // left/right` and `singleFile: true`. Listed before `_decodeSideRunAnnotation`
    // so the general `;`-run consume sees a structured result rather than raw
    // text when this fires. Listed after `_promenadeAnnotation` — the anchor
    // overlaps (`promenade`), but this fires on the FULL phrase including
    // "single file" prefix, so it does not claim plain promenade lines — and
    // after `_singleFileWholeSetPromenade`, which claims the whole-set lines
    // (`… around the major set`, #2331) this would read as a circle.
    //
    // Places amounts that are not fractions at all (an improper `5/3`, a
    // denominator past 16) are handled by [_declineSingleFileCircle] BEFORE
    // this recognizer fires, so they never reach _promenadeAnnotation.
    // Non-quarter fractions (⅔, 5/8) are rounded, not declined.
    _singleFileCircleRecognizer,
    // Per-role choreography annotations (#744): synthesise before the general
    // prose pass so `W roll R, M side-step L` becomes canonical role tokens
    // rather than verbatim gendered shorthand.
    _bracketAnnotation,
    // `Weave the line … (R;L to N2)` (#1415): the bracket's first letter is the
    // slide direction. Listed after `_bracketAnnotation` (a square-bracket line
    // keeps that handler) and before the prose/side-run handlers that would
    // otherwise preserve the bracket as a note without reading it.
    _weaveSlideAnnotation,
    _perRoleChoreoAnnotation,
    // General prose annotations (#744): shape-gated verbatim preserve for any
    // structured figure with lowercase-containing annotations.
    _proseAnnotation,
    // LAST, deliberately: the general `;`-run consume (#843) claims whatever
    // the bespoke decoders above left behind, so none of them loses a line.
    _decodeSideRunAnnotation,
  ],
  recognitionNormalize: _tcbRecognitionNormalize,
  declineToCustom: _tcbDeclineToCustom,
);

/// The TCB front-end's veto: every line one of these rejects goes straight to
/// the custom fallback (see [FigureFrontEnd.declineToCustom]).
bool _tcbDeclineToCustom(String scrubbed) =>
    _declineSingleFileCircle(scrubbed) || _declineRoleSplitAmount(scrubbed);

/// Vetoes a line that states a DIFFERENT turn amount per role in a
/// parenthetical: `Same-role neighbor allemande left (M 1 & 1/2, W 2)`.
///
/// No move models a per-role amount, the shape rule in [_proseAnnotation]
/// drops the all-uppercase body, and the move's `travel` then falls back to its
/// taxonomy default (1½ for an allemande) — so the structured figure would
/// render an amount neither role dances and lose the one each does. Custom
/// keeps the line.
///
/// Scoped to the bare-role form (`M <amount>, W <amount>`). The couple-coded
/// form (`M1+W2 1 & 1/4, W1+M2 3/4`) is listed as correctly skipped by
/// [_proseAnnotation]'s shape-rule measurement and still structures; this
/// veto does not change that.
bool _declineRoleSplitAmount(String scrubbed) =>
    _parenAnnotations(scrubbed).any(_roleSplitAmountRe.hasMatch);

/// `M <amount>, W <amount>` (either order). An amount is a whole number, a
/// fraction, or `<whole> & <fraction>`. Anchored, no unbounded nesting.
final RegExp _roleSplitAmountRe = RegExp(
  r'^[MW]\s+(?:\d+\s*&\s*)?\d+(?:/\d+)?\s*,\s*[MW]\s+(?:\d+\s*&\s*)?\d+(?:/\d+)?$',
);

/// Reads a parenthetical that opens with a CHOICE of amounts — `Men allemande
/// right (1 or 2)`, `Ones allemande right (1/2 or 1 & 1/2)`, `Partner allemande
/// right (1 or 1 & 1/2, until men face down)` — as the FIRST amount, with the
/// whole parenthetical kept as the note (#2331 follow-up). Either amount is
/// correct; the maintainer ruled (2026-11-23) that the figure takes the first
/// and the note says the other also works. The note keeps the source's own
/// words, `1 or 2`.
///
/// The first amount is written into the line where the parenthetical stood,
/// and the line is then read through every other TCB pre-recognizer and the
/// shared grammar, so the amount lands in whichever param that move reads it
/// into (`travel` for an allemande or a two-hand turn).
///
/// The amount is read in the move's own unit: `Circle left (1 or 2)` is once
/// around, 4 places. No move models a choice, so a line whose move does not
/// take the amount — it already states one, or it has no amount param (`C1
/// corner promenade counterclockwise (3/8 or 5/8)`) — goes to custom.
/// Structured with the choice only as a note, it would render the move's
/// default amount, one the source never offered (an allemande renders 1½).
///
/// Not subject- or move-specific. Only digit amounts are read; glyph, decimal
/// and word amounts (`1½ or 2`, `once or twice`) are not in the corpus and are
/// left alone. An annotation that merely contains `or` (`(or LLFB)`) does not
/// open with an amount and is unaffected.
FigureMatch? _amountAlternativeAnnotation(String scrubbed) {
  final hits = _amountAlternativeParenRe.allMatches(scrubbed).take(2).toList();
  if (hits.isEmpty) return null;
  // Two choices on one line: no single reading. Keep the words.
  if (hits.length > 1) return FigureMatch.customFallback();
  final hit = hits.single;
  final first = hit.group(2)!;
  final before = scrubbed.substring(0, hit.start).trimRight();
  final after = scrubbed.substring(hit.end).trimLeft();
  final withAmount = [
    before,
    first,
    after,
  ].where((s) => s.isNotEmpty).join(' ');

  final inner = _tcbReadWithout(withAmount, _amountAlternativeAnnotation);
  // A line with no place for the amount does not read with it written in —
  // `allemande left 1 1`, `swing 1`, `promenade 3/8` all fail the grammar —
  // so it stays text rather than take the move's default.
  if (inner == null || inner.forceCustom) return FigureMatch.customFallback();
  return _withAnnotationNote(inner, hit.group(1)!.trim());
}

/// Reads [text] through every TCB pre-recognizer except [skip] (and
/// [alsoSkip]), then the shared grammar, as [_tcbCast] does for its remainder.
FigureMatch? _tcbReadWithout(
  String text,
  FigureMatch? Function(String) skip, {
  FigureMatch? Function(String)? alsoSkip,
}) {
  for (final pre in tcbFigureFrontEnd.preRecognizers) {
    if (identical(pre, skip) || identical(pre, alsoSkip)) continue;
    final m = pre(text);
    if (m != null) return m;
  }
  return recognizeSharedFigureLine(
    text,
    recognitionNormalize: _tcbRecognitionNormalize,
  );
}

/// A `(…)` whose body opens with `<amount> or <amount>`, then either ends or
/// continues after a `,`/`;`. Group 1 is the body, group 2 the first amount.
/// An amount is a whole number, a fraction, or `<whole> & <fraction>`.
/// Anchored on the parenthesis, no unbounded nesting; the body is capped at
/// 120 characters like [_parenAnnotationRe].
final RegExp _amountAlternativeParenRe = RegExp(
  r'\((\s*((?:\d+\s*&\s*)?\d+(?:/\d+)?)\s+or\s+(?:\d+\s*&\s*)?\d+(?:/\d+)?\s*(?:[,;][^()]{0,100})?)\)',
);

/// Group 1 a figure, group 2 a whole trailing `<group> shift <direction>`
/// after a comma. Bounded, no nesting.
final RegExp _tcbCommaShiftRe = RegExp(
  r'^(.{1,200}?),\s+((?:role[12]s|men|women|ones|twos|threes)\s+shift\s+(?:left|right|up|down))$',
  caseSensitive: false,
);

/// Parses a compound figure line, splitting it on TOP-LEVEL `;` separators and
/// returning one [Figure] per clause. This is how CallersBox writes "do A; then
/// do B" compounds (e.g. `Pass through across (PR); turn alone`). A line with no
/// top-level `;` yields exactly what [parseFigureLine] would (a single-element
/// list, or an empty list when the line is empty after scrubbing), so callers
/// can route every line through this without changing single-line behaviour.
///
/// Fidelity guards (per the CallersBox dialect rulings):
/// - **All-or-nothing, with bounded named exceptions and a NOTE FALLBACK.** Every clause must
///   independently structure to a taxonomy move. When one does not, the line is
///   normally kept as a single custom figure carrying the original text — never
///   partially structured, because structuring the surviving moves alone would
///   drop what the failing clause said. The ONE exception is a clause the
///   dialect can preserve losslessly as prose: a **note-eligible** clause
///   ([_noteEligibleClause]) is dropped from the figure list and preserved
///   VERBATIM as a note on the nearest PRECEDING structured figure, so
///   `Circle left 3/4; face up` yields `circle` plus the note `face up` instead
///   of one custom figure. Nothing is lost and no move is fabricated — the same
///   trade #729 made for annotations. Every clause outside the allowlist still
///   collapses the whole line (`…; bend the line`, and every unapproved
///   `form <formation>` label) here; a relational trailer (`…; separate`,
///   `. Others follow`) on a line left custom is then the figure's note, and a
///   hall walk's bend its ender ([tcbFigureWithTrailerNote], S8). Exact approved formation labels
///   use the note fallback, and `fall back` is consumed only after an approved
///   parent move. The note is the
///   SCRUBBED clause, so it is canonical (`; face women` is stored as
///   `face role2s`) and the renderer re-expresses it in the reader's
///   dialect (#715/#717) — never a raw gendered term.
/// - **A LEADING clause never note-ifies.** A note belongs *to* a figure, so
///   when the FIRST clause fails there is nothing to hang it on without
///   reordering the dance: `Walk forward; form long wave in center` stays
///   whole-custom, and so does any line whose failing clause precedes every
///   structured one.
/// - **`||` (simultaneity) fans into a `meanwhile` container (#591/#572).** A
///   line containing a top-level `||` (`A || B`) is split into one side per
///   `||`-clause and wrapped in [Figure.meanwhile] — see
///   [meanwhileFromDoublePipe] for the fidelity rules (shared container
///   beats, prefer-custom sides, side-count bound). Falls back to the
///   pre-#591 whole-custom behaviour only for a malformed/degenerate `||` run
///   or a hostile over-separated line (see [meanwhileFromDoublePipe]).
/// - **`while` folds into a `modifier` only for a core + modifier pair (#1415).**
///   A top-level `while` line whose sides are a `long_lines`,
///   `forward_and_back` or `slice` core and a `roll_away`/`give_and_take`
///   modifier becomes a [Figure.modifier] — see
///   [modifierFromWhile]. Any other `while` line is custom here, unlike `||`,
///   which always builds a meanwhile; the Caller's Box import then reads one
///   whose sides both read ([readTcbWhileLine]).
/// - **Lossless beats.** [deriveSections] sums each figure's `beats`
///   cumulatively to place section labels, so a split MUST preserve the source
///   line's TOTAL beats exactly — no more (double-count) and no less (section
///   underflow/drift). The source states only one combined total for the whole
///   compound (never per-move beats), so that total rides on the FIRST clause
///   and the remaining clauses are beats-absent. With
///   `laterClausesShareLineCount` (an importer whose source states one count
///   for the whole line) a later clause of a counted line stores an explicit
///   `beats: 0` instead ([_laterClausesShareLineCount], #2602), so a reader can
///   tell it from a figure given no count. The cumulative beat total is
///   then byte-identical to the un-split compound, and nothing the source
///   actually stated is dropped or invented.
/// - **`Grand right and left (<pass list>)` and its `Weave the ring`
///   sibling become titled sequences (#295; maintainer's rulings
///   2026-12-11).** A line with NO top-level separator is offered to
///   [grandRightAndLeftFromPassList], which lowers TCB's compound shorthand
///   into a sequence titled "Grand right and left" of one canonical `pull_by`
///   per stated pass (past [kMaxSequenceFigures] passes, the flat run of
///   pull-bys it always was), and then to [weaveTheRingFromPassList], a
///   sequence titled "Weave the ring" of `pass_by`s. Both are attempted only
///   on that no-separator fall-through. A line of two `;` clauses whose
///   second is a facing (`Grand right and left (PR;C3L;C2R;C1L); face
///   opposite neighbor`) is the one sequence with the facing as its note
///   ([grandRightAndLeftWithFacingTail], T6 batch D, the coordinator's brief
///   2026-12-11); any other trailing clause keeps the line whole-custom
///   rather than silently dropping it.
/// - **T6 batch D (2026-12-11): a Caller's Box tail note on four moves.** On
///   [tcbFigureFrontEnd] only, a trailing clause outside the allowlist is
///   still a note when the figure before it is `contra_corners` (any clause:
///   the maintainer's ruling "recognize the semicolon split as two separate
///   figures when appropriate, otherwise parse to a note"), a `do_si_do`
///   (`finish back-to-back …`, `<dancer> face …`), a `star` (those two and
///   `form arches`) or an `allemande` (`form diagonal wave of four …`). The
///   do si do, star and allemande lists are the coordinator's proposed
///   readings, approved for the batch.
/// - **T6 batch D: `<role> balance while <move>` is a meanwhile** of the two
///   when both read ([balanceWhileMeanwhile], Caller's Box only).
/// - **A bare `walk forward` clause reads with the clause AFTER it (#733).**
///   TCB's `[<dancer>] walk forward; form <formation>` states the inbound
///   travel and its destination formation as two clauses of one figure, so the
///   pair is folded by [_walkForwardIntoFormation] rather than parsed
///   independently (which would leave the travel clause custom and, by the
///   all-or-nothing rule above, discard the formation clause with it). The fold
///   consumes both clauses and preserves the pair's beats budget; a bare
///   `walk forward` with no foldable follower still degrades to custom.
/// - **A centre wave with no subject takes the clause before it's (Caller's
///   Box only).** `Men allemande left 1 & 3/4; form long wave in center` is
///   the men's wave; see [_tcbCentreWaveTakesSubject].
List<Figure> parseFigureLines(
  String rawText, {
  int beats = 0,
  bool progression = false,
  Taxonomy? taxonomy,
  String Function(String)? scrub,
  FigureFrontEnd frontEnd = canonicalFigureFrontEnd,
  bool laterClausesShareLineCount = false,
}) {
  final lines = _parseFigureLinesUntrailed(
    rawText,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: frontEnd,
    laterClausesShareLineCount: laterClausesShareLineCount,
  );
  // S10: a broken hey is a hey and a turn ([tcbBrokenHey]). Not gated on
  // the batch D qualifier readings: its `;` are inside the pass list, which
  // no reading splits.
  if (identical(frontEnd, tcbFigureFrontEnd) &&
      lines.length == 1 &&
      lines.single.isCustom) {
    final broken = tcbBrokenHey(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
    );
    if (broken != null) return broken;
  }
  // S7 batch F: a heading the taxonomy knows, glossed after a colon
  // ([tcbGlossedHeading]). Its `;` is the gloss's, which no reading splits
  // into figures.
  if (identical(frontEnd, tcbFigureFrontEnd) &&
      lines.length == 1 &&
      lines.single.isCustom) {
    final glossed = tcbGlossedHeading(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
    );
    if (glossed != null) return [glossed];
    final heys = tcbTwoHeysForThree(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
    );
    if (heys != null) return [heys];
  }
  // S8 (the maintainer's request, 2026-12-12): a line that stays custom but
  // is one figure and a relational trailer is that figure, the trailer its
  // note, or a hall walk's ender ([tcbFigureWithTrailerNote]). Not with the batch D qualifier
  // readings off: that reading promises how a `;` line read before them.
  if (identical(frontEnd, tcbFigureFrontEnd) &&
      !_qualifierNotesOff &&
      lines.length == 1 &&
      lines.single.isCustom) {
    final trailed = tcbFigureWithTrailerNote(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
    );
    if (trailed != null) return [trailed];
  }
  return lines;
}

/// The Caller's Box's broken hey (survey family S10): a hey whose pass list
/// ends in a turn instead of a pass, `Broken hey 1/2 (WL;PR;men allemande
/// left 1)`. It is two figures: the hey until the turning pair meet, and the
/// turn (the maintainer's reading of TCB 17858, 2026-12-12: `hey {length:
/// lessThanHalf, meetTarget: role1s, pass1: role2s, shoulder: left, pass2:
/// partners}` in 4 beats, then `allemande {who: role1s, hand: left, travel:
/// 1}` in 4). The maintainer gave that one example and said the pass list
/// decides the who, the shoulder and the length case by case; the rules
/// below for the other lines are the agent's calls:
///
/// * The passes are plain codes (`(WL;N2R)`: `W`, `M`, `P*`, `N*`, `S*`, and
///   since taxonomy v41 `O`, `ON` and `TB`, each as [tcbPassPerson] reads
///   it), at least two, alternating between a centre pair (`W`, `M`,
///   alternating) and a pair at the ends (also alternating, by the dancers
///   each code names, so `O` then `ON` is one pair twice), with the
///   shoulder alternating. `pass1`, `shoulder`, `pass2` and `where` (and a
///   `with hands` note) are what the hey reader makes of the first two.
/// * The turn comes where the next centre pass would, by that pair (its
///   `who` is the `meetTarget`), and must read as an allemande or a shoulder
///   round that states its hand or shoulder (its own, not the hey's) and
///   carries no note (so no `// swing` alternative).
/// * The turn is the pair's first meeting in the centre (`lessThanHalf`,
///   "until they meet") on a `1/2` or `1/4` line, their second
///   (`betweenHalfAndFull`, "until they meet the second time") on a line
///   with no fraction, `1` or `3/4` (TCB writes both `Broken hey (…)` and
///   `Broken hey 3/4 (…)` for six passes and a turn). Any other pairing is
///   left as it was (rejected: the length from the pass count alone,
///   which would read a `1/2` line as a second meeting).
/// * Each pass takes 2 beats; the turn takes the rest of the line's count,
///   from 4 to 8 beats (rejected: any count, which gave `(9) Broken hey 1/2
///   with hands (NR;WL;PR;men allemande left 1)` a 3-beat allemande once
///   around, and a 32-beat line a 28-beat one). The corpus's turns take 4
///   or 6.
/// * A leading `Broken` is optional: `Hey 1/2 (ML;NR;women allemande left
///   1/2)` is the same shape. A ricochet, a pull by, a trailing clause or
///   `[with …]`, or anything else, is left as it was.
///
/// Returns null when the line is not that shape.
List<Figure>? tcbBrokenHey(
  String rawText, {
  int beats = 0,
  bool progression = false,
  Taxonomy? taxonomy,
  String Function(String)? scrub,
}) {
  if (rawText.length > _maxBrokenHeyLine) return null;
  final m = _brokenHeyRe.firstMatch(rawText.trim());
  if (m == null) return null;
  final diagonal = m[1];
  final fraction = m[2];
  final withHands = m[3] != null;
  final parts = m[4]!.split(';').map((t) => t.trim()).toList();
  final turnText = parts.removeLast();
  final passes = <(String, String)>[];
  for (final t in parts) {
    final pm = _brokenHeyPassRe.firstMatch(t);
    if (pm == null || tcbPassPerson(pm[1]!.toLowerCase()) == null) {
      return null;
    }
    passes.add((pm[1]!.toLowerCase(), pm[2]!.toLowerCase()));
  }
  if (passes.length < 2) return null;
  bool isCentre(String who) => who == 'w' || who == 'm';
  final centreFirst = isCentre(passes.first.$1);
  String? lastCentre;
  String? lastEnd;
  var meetings = 0;
  for (final (i, (who, shoulder)) in passes.indexed) {
    if (isCentre(who) != (centreFirst == i.isEven)) return null;
    if (i > 0 && shoulder == passes[i - 1].$2) return null;
    if (isCentre(who)) {
      if (who == lastCentre) return null;
      lastCentre = who;
    } else {
      // By the dancers the code names, not its spelling: `O` and `ON`, `N`
      // and `N1`, or `TB` and `S` outside a four-face-four dance are the
      // same pair, so they cannot alternate.
      final ends = tcbPassPerson(who);
      if (ends == lastEnd) return null;
      lastEnd = ends;
    }
  }
  // The turn takes the next pass, which must be a centre pass.
  if (centreFirst != passes.length.isEven) return null;
  final turner = lastCentre == 'w' ? 'm' : 'w';
  for (final (who, _) in passes) {
    if (who == turner) meetings++;
  }
  final length = switch ((meetings + 1, fraction?.toLowerCase())) {
    (1, '1/2' || '½' || '1/4' || '¼') => 'lessThanHalf',
    (2, null || '1' || '3/4' || '¾') => 'betweenHalfAndFull',
    _ => null,
  };
  if (length == null) return null;
  final heyBeats = 2 * passes.length;
  final turnBeats = beats - heyBeats;
  if (turnBeats < 4 || turnBeats > 8) return null;
  final first = passes[0], second = passes[1];
  final hey = parseFigureLine(
    '${diagonal == null ? '' : '$diagonal, '}hey 1/2'
    '${withHands ? ' with hands' : ''} '
    '(${first.$1}${first.$2};${second.$1}${second.$2})',
    beats: heyBeats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: tcbFigureFrontEnd,
  );
  // A backstop: every list that reaches here reads as a hey today.
  if (hey == null || hey.move != 'hey') return null;
  final turn = parseFigureLine(
    turnText,
    beats: turnBeats,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: tcbFigureFrontEnd,
  );
  if (turn == null ||
      !_brokenHeyTurns.contains(turn.move) ||
      turn.params['who'] != tcbPassPerson(turner) ||
      !(turn.params.containsKey('hand') ||
          turn.params.containsKey('shoulder')) ||
      turn.note != null) {
    return null;
  }
  return [
    hey.copyWith(
      params: {
        ...hey.params,
        'length': length,
        'meetTarget': tcbPassPerson(turner),
      },
    ),
    turn,
  ];
}

const int _maxBrokenHeyLine = 200;

/// The Caller's Box's heading glossed after a colon, where the heading is a
/// figure the contra taxonomy has and the gloss only describes it (survey
/// family S7; the maintainer approved both readings, 2026-12-12), or null:
///
/// * `Trade the wave: Trade places with partner in arc (PR); form new wave
///   (NL,MR), all facing other direction` is `trade_the_wave`. The dancers
///   who trade are the opposite of the new wave's `sides`, as the move's
///   display has it, so the wave's codes give `sides`, `center` and
///   `centerHand` and must agree with who trades. `without hands` becomes the
///   note. *Agent's calls*: the arc's code must be the traders' by the right
///   (the move has no left trade), so `Trade places with neighbor in arc
///   (PR)` stays custom; the two hands of the new wave must differ; a gloss
///   with no codes is read only when partners trade, giving `sides` neighbors
///   and the move's default centre, role1s by the right, which is The
///   Caller's Box glossary's sample for that trade (a neighbor trade with no
///   codes stays custom: the coded neighbor trades disagree on the centre,
///   19277 role2s by the left, 18443 and 18691 role1s by the right); a
///   stated balance is not read (none of the glosses states one).
/// * `Partner modified box the gnat: Trade places with joined right hands
///   (…)` is the box the gnat its heading reads as, with `modified: ` and
///   the gloss as its note. *Agent's calls*: the gloss must hold no `,` or
///   `;` outside parentheses and no `//`, `||` or `while`, so no second
///   figure or alternative hides in the note, and the heading's note must be
///   `modified` alone, so no other note is lost.
Figure? tcbGlossedHeading(
  String rawText, {
  required int beats,
  bool progression = false,
  Taxonomy? taxonomy,
  String Function(String)? scrub,
}) {
  // Bounded before the scrub too, as [tcbFigureWithTrailerNote] is.
  if (rawText.length > _maxGlossedHeadingLine * 2) return null;
  final text = (scrub ?? scrubFigureText)(rawText).trim();
  if (text.isEmpty || text.length > _maxGlossedHeadingLine) return null;
  final tx = taxonomy ?? contraTaxonomy;
  final trade = _tradeTheWaveGlossRe.firstMatch(text);
  if (trade != null) {
    final traders = trade[1]!.toLowerCase() == 'partner'
        ? 'partners'
        : 'neighbors';
    if (trade[2]!.toLowerCase() != traders[0]) return null;
    final String? sides;
    String? center;
    String? centerHand;
    if (trade[4] != null) {
      sides = tcbPassPerson(trade[4]!.toLowerCase());
      center = trade[6]!.toLowerCase() == 'm' ? 'role1s' : 'role2s';
      centerHand = trade[7]!.toLowerCase() == 'r' ? 'right' : 'left';
      final sideHand = trade[5]!.toLowerCase() == 'r' ? 'right' : 'left';
      if (sideHand == centerHand) return null;
      // A code with no token gives null, whose opposite is null.
      if (ParamOpposites.of(ParamKind.dancerSet, sides) != traders) {
        return null;
      }
    } else {
      // With no codes, only partners trading (whose new wave is the
      // glossary's sample, neighbors on the sides) is read.
      if (traders != 'partners') return null;
      sides = 'neighbors';
    }
    final figure = Figure(
      move: 'trade_the_wave',
      params: {
        'sides': sides,
        'center': ?center,
        'centerHand': ?centerHand,
        if (beats > 0) 'beats': beats,
      },
      note: trade[3] == null ? null : 'without hands',
      progression: progression,
    );
    // A backstop: every value read here is in the move's domain today.
    return _hasValidationError(tx, figure) ? null : figure;
  }
  final gnat = _modifiedBoxTheGnatGlossRe.firstMatch(text);
  if (gnat != null) {
    final gloss = gnat[2]!.trim();
    if (_glossHoldsAnotherClause(gloss)) return null;
    final head = parseFigureLine(
      gnat[1]!,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
      frontEnd: tcbFigureFrontEnd,
    );
    // The heading is a box the gnat whenever it reads (the pattern ends it
    // so), and a heading with another note too (`As couples, partner
    // modified box the gnat`) declines, so the gloss replaces no note.
    if (head == null || head.note != 'modified') return null;
    return head.copyWith(note: 'modified: $gloss');
  }
  return null;
}

const int _maxGlossedHeadingLine = 200;

/// The Caller's Box's two heys for three danced at once, as a meanwhile of
/// two `hey_for_three`s each taking the line's count (the maintainer,
/// 2026-12-12 survey row 8), or null:
///
/// * `Hey for three along (ones and twos pass right to begin)`: "[first lark
///   + second robin] and [first robin + second lark]", so the first couple's
///   role1 starts by passing the second couple's role2, and its role2 the
///   second couple's role1, `where` along.
/// * `Hey for three across (ones pass NL to begin) [M1+threes, W1+twos]`
///   (the bracket may come first): each bracketed dancer starts by passing
///   the named couple's dancer of the other role, or of the same role for
///   `SRNL`/`SRNR` ("match the role of the whom"), `where` across.
///
/// `L`/`R` is the shoulder of both heys ("NL means left shoulder for both").
/// *Agent's calls*: the two couples must differ; in a bracket the two
/// dancers are the passing couple's role1 and role2, heyed with two other
/// couples, different from each other; a fraction (`Hey for three 1/2 …`),
/// which `hey_for_three` has no place for, or anything else on the line,
/// keeps it custom.
Figure? tcbTwoHeysForThree(
  String rawText, {
  required int beats,
  bool progression = false,
  Taxonomy? taxonomy,
  String Function(String)? scrub,
}) {
  // Bounded before the scrub, for cost only: the patterns below admit no
  // free text but a bracket's 60 characters.
  if (rawText.length > _maxGlossedHeadingLine * 2) return null;
  final text = (scrub ?? scrubFigureText)(rawText).trim();
  final List<Figure> heys;
  final along = _heysForThreeAlongRe.firstMatch(text);
  if (along != null) {
    final first = along[1]!.toLowerCase();
    final second = along[2]!.toLowerCase();
    if (first == second) return null;
    final shoulder = along[3]!.toLowerCase();
    heys = [
      _heyForThree('${first}Role1', '${second}Role2', shoulder, 'along'),
      _heyForThree('${first}Role2', '${second}Role1', shoulder, 'along'),
    ];
  } else {
    final m = _heysForThreeBracketRe.firstMatch(text);
    if (m == null) return null;
    // Exactly one bracket, before or after.
    final bracket = m[1] ?? m[5];
    if (bracket == null || (m[1] != null && m[5] != null)) return null;
    final b = _heyForThreeBracketRe.firstMatch(bracket);
    if (b == null) return null;
    final couple = m[2]!.toLowerCase();
    final sameRole = m[3] != null;
    final shoulder = m[4]!.toLowerCase() == 'l' ? 'left' : 'right';
    final number = _coupleNumbers[couple]!;
    final starters = [
      (b[1]!.toLowerCase(), b[2]!, b[3]!.toLowerCase()),
      (b[4]!.toLowerCase(), b[5]!, b[6]!.toLowerCase()),
    ];
    if (starters[0].$1 == starters[1].$1) return null;
    if (starters[0].$3 == starters[1].$3) return null;
    heys = [];
    for (final (role, n, other) in starters) {
      if (n != number || other == couple) return null;
      final whoRole = role == 'm' ? 'Role1' : 'Role2';
      final whomRole = sameRole
          ? whoRole
          : (whoRole == 'Role1' ? 'Role2' : 'Role1');
      heys.add(
        _heyForThree('$couple$whoRole', '$other$whomRole', shoulder, 'across'),
      );
    }
  }
  final tx = taxonomy ?? contraTaxonomy;
  // A backstop: every dancer named here is in the move's domain today.
  if (heys.any((h) => _hasValidationError(tx, h))) return null;
  return Figure.meanwhile(
    figures: heys,
    beats: beats < 0 ? 0 : beats,
    progression: progression,
  );
}

// `across` is `where`'s default and is stored by its absence (the agent's
// call), so a bracket line's figure holds no param a v40 build lacks.
Figure _heyForThree(String who, String whom, String shoulder, String where) =>
    Figure(
      move: 'hey_for_three',
      params: {
        'who': who,
        'whom': whom,
        'shoulder': shoulder,
        if (where != 'across') 'where': where,
      },
    );

const Map<String, String> _coupleNumbers = {
  'ones': '1',
  'twos': '2',
  'threes': '3',
};

/// Group 1 and 2 the couples, group 3 the shoulder.
final RegExp _heysForThreeAlongRe = RegExp(
  r'^hey\s+for\s+three\s+along\s*\(\s*(ones|twos|threes)\s+and\s+'
  r'(ones|twos|threes)\s+pass\s+(right|left)\s+to\s+begin\s*\)$',
  caseSensitive: false,
);

/// Group 1 a bracket before, 2 the passing couple, 3 `SR`, 4 the shoulder,
/// 5 a bracket after.
final RegExp _heysForThreeBracketRe = RegExp(
  r'^(?:\[([^\[\]]{1,60})\]\s*)?hey\s+for\s+three\s+across\s*'
  r'\(\s*(ones|twos|threes)\s+pass\s+(sr)?n([lr])\s+to\s+begin\s*\)'
  r'(?:\s*\[([^\[\]]{1,60})\])?$',
  caseSensitive: false,
);

/// `M1+threes, W1+twos`: groups 1–3 and 4–6 each a role, a couple number
/// and the couple heyed with.
final RegExp _heyForThreeBracketRe = RegExp(
  r'^\s*([mw])([123])\s*\+\s*(ones|twos|threes)\s*,\s*'
  r'([mw])([123])\s*\+\s*(ones|twos|threes)\s*$',
  caseSensitive: false,
);

/// Whether [gloss] could hold a second figure or an alternative: a `,` or
/// `;` outside parentheses, or a `//`, `||` or `while` anywhere.
bool _glossHoldsAnotherClause(String gloss) {
  if (gloss.contains('//') ||
      gloss.contains('||') ||
      _whileWordRe.hasMatch(gloss)) {
    return true;
  }
  var depth = 0;
  for (final c in gloss.split('')) {
    if (c == '(' || c == '[') depth++;
    if ((c == ')' || c == ']') && depth > 0) depth--;
    if (depth == 0 && (c == ',' || c == ';')) return true;
  }
  return false;
}

final RegExp _whileWordRe = RegExp(r'\bwhile\b', caseSensitive: false);

/// Group 1 who trades, 2 the arc's code letter, 3 `without hands`, 4 and 5
/// the new wave's sides code and hand, 6 and 7 its centre role and hand.
final RegExp _tradeTheWaveGlossRe = RegExp(
  r'^trade\s+the\s+wave:\s*trade\s+places\s+with\s+(partner|neighbor)\s+in\s+'
  r'arc\s+\(([pn])r\);\s*form\s+new\s+wave(?:\s+of\s+four)?'
  r'(\s+without\s+hands)?'
  r'(?:\s+\(([a-z]\d?)([lr]),\s*([mw])([lr])\))?'
  r',\s*all\s+facing\s+(?:the\s+)?other\s+direction$',
  caseSensitive: false,
);

/// Group 1 the heading, through `modified box the gnat`; group 2 the gloss.
final RegExp _modifiedBoxTheGnatGlossRe = RegExp(
  r'^([^:]*\bmodified\s+box\s+the\s+gnat):\s*(\S.*)$',
  caseSensitive: false,
);

final RegExp _brokenHeyRe = RegExp(
  r'^(?:(on\s+(?:the\s+)?(?:left|right)\s+diagonal),\s*)?'
  r'(?:broken\s+)?hey(?:\s+(1/[24]|3/4|[½¼¾]|1))?(\s+with\s+hands)?\s*'
  r'\(([^()\[\]]*;[^()\[\]]*)\)$',
  caseSensitive: false,
);

final RegExp _brokenHeyPassRe = RegExp(
  r'^(tb|on?|[wmpns]\d?)([lr])$',
  caseSensitive: false,
);

const Set<String> _brokenHeyTurns = {'allemande', 'shoulder_round'};

/// [parseFigureLines] without the relational-trailer reading.
List<Figure> _parseFigureLinesUntrailed(
  String rawText, {
  int beats = 0,
  bool progression = false,
  Taxonomy? taxonomy,
  String Function(String)? scrub,
  FigureFrontEnd frontEnd = canonicalFigureFrontEnd,
  bool laterClausesShareLineCount = false,
}) {
  if (_eitherOrSpansClauses(rawText, frontEnd) &&
      (hasTopLevelSeparator(rawText, ';') ||
          hasTopLevelSeparator(rawText, '||') ||
          splitTopLevelOnWord(rawText, whileConnective) != null)) {
    return runZoned(
      () => _parseFigureLinesUntrailed(
        rawText,
        beats: beats,
        progression: progression,
        taxonomy: taxonomy,
        scrub: scrub,
        frontEnd: frontEnd,
        laterClausesShareLineCount: laterClausesShareLineCount,
      ),
      zoneValues: {_eitherOrOffKey: true},
    );
  }
  Figure? whole() => parseFigureLine(
    rawText,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: frontEnd,
  );

  List<Figure> wholeAsList() {
    final f = whole();
    return f == null ? const [] : [f];
  }

  // The Caller's Box's `Men allemande left 1 & 1/2, women shift right`: a
  // group shifting while the others dance is a meanwhile, as the same line
  // written with `||` reads (the maintainer, 2026-12-09). Only a whole second
  // half `<group> shift <direction>`, only for this front end, only on a line
  // with no other top-level separator, and only when both halves read.
  if (identical(frontEnd, tcbFigureFrontEnd) &&
      !hasTopLevelSeparator(rawText, '||') &&
      !hasTopLevelSeparator(rawText, ';')) {
    final shift = _tcbCommaShiftRe.firstMatch(rawText.trim());
    if (shift != null) {
      final meanwhile = meanwhileFromDoublePipe(
        '${shift[1]!} || ${shift[2]!}',
        beats: beats,
        progression: progression,
        taxonomy: taxonomy,
        scrub: scrub,
        frontEnd: frontEnd,
      );
      // Both halves must read: `Circulate 1/2: men walk forward, women shift
      // right` names the whole figure first, and splitting it would leave
      // the name on one half.
      if (meanwhile != null &&
          !meanwhile.isCustom &&
          meanwhile.subFigures.every((half) => !half.isCustom)) {
        return [meanwhile];
      }
    }
  }

  // Simultaneity (#591/#572): fan a top-level `||` line out into a
  // `meanwhile` container instead of keeping it whole-custom. Declines (falls
  // back to the pre-#591 whole-custom line) only for a malformed/degenerate
  // `||` run or an over-separated hostile line — see
  // `meanwhileFromDoublePipe` for the guards.
  if (hasTopLevelSeparator(rawText, '||')) {
    final fallBackLongWave = fallBackLongWaveFromDoublePipe(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
      frontEnd: frontEnd,
    );
    if (fallBackLongWave != null) return [fallBackLongWave];
    final meanwhile = meanwhileFromDoublePipe(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
      frontEnd: frontEnd,
    );
    return meanwhile == null ? wholeAsList() : [meanwhile];
  }

  // T6 batch E (the maintainer's rulings, 2026-12-12): a hole-in-the-wall
  // trade, and a slice with its `; … give-and-take`, are each one modifier.
  if (identical(frontEnd, tcbFigureFrontEnd)) {
    final named = tcbNamedModifier(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
    );
    if (named != null) return [named];
  }

  final clauses = _splitTopLevel(rawText, ';');
  if (clauses.length < 2) {
    // A `<whole-set move> while <modifier>` line (`long lines … while N2
    // neighbor roll away (…)`) becomes a `modifier` container. Declines (→ the
    // ordinary reading, custom for such a line) for every other `while` line.
    final whileModifier = modifierFromWhile(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
      frontEnd: frontEnd,
    );
    if (whileModifier != null) return [whileModifier];
    if (identical(frontEnd, tcbFigureFrontEnd)) {
      final balanceWhile = balanceWhileMeanwhile(
        rawText,
        beats: beats,
        progression: progression,
        taxonomy: taxonomy,
        scrub: scrub,
        frontEnd: frontEnd,
      );
      if (balanceWhile != null) return [balanceWhile];
    }
    // No top-level separator: TCB's `Grand right and left (<pass list>)`
    // shorthand (#295) becomes one titled sequence of pull-bys, or, past
    // [kMaxSequenceFigures] passes, the one place a single line still fans out
    // into several figures; `Weave the ring (<pass list>)` becomes a titled
    // sequence of pass-bys. Each declines (→ the ordinary whole-line reading)
    // for any line it cannot fully decode.
    final grandRightAndLeft = grandRightAndLeftFromPassList(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
    );
    if (grandRightAndLeft != null) return grandRightAndLeft;
    final weaveTheRing = weaveTheRingFromPassList(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
    );
    if (weaveTheRing != null) return [weaveTheRing];
    if (identical(frontEnd, tcbFigureFrontEnd)) {
      final split = _tcbHeyPastWhole(
        rawText,
        beats: beats,
        progression: progression,
        taxonomy: taxonomy,
        scrub: scrub,
        frontEnd: frontEnd,
      );
      if (split != null) return split;
    }
    return wholeAsList();
  }
  // An empty clause means a malformed / degenerate separator run (`A;;B`,
  // `A; ;B`) or a leading/trailing `;` (`A;`). We do NOT silently drop it — that
  // would be a lossy split. Instead we decline to split and re-parse the whole
  // line: `A;` structures via the normal edge-`;` strip, while a genuinely
  // malformed `A;;B` reaches no recognizer and stays honestly custom.
  if (clauses.any((c) => c.isEmpty)) return wholeAsList();
  if (identical(frontEnd, tcbFigureFrontEnd)) {
    final facingGrandRightAndLeft = grandRightAndLeftWithFacingTail(
      rawText,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
    );
    if (facingGrandRightAndLeft != null) return [facingGrandRightAndLeft];
  }
  final facingNote = _tcbShoulderRoundFacingNote(
    clauses,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: frontEnd,
  );
  if (facingNote != null) return [facingNote];
  final fallBackNote = _fallBackNoteCompound(
    clauses,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: frontEnd,
  );
  if (fallBackNote != null) return [fallBackNote];

  final parsed = <Figure>[];
  final scrubFn = scrub ?? scrubFigureText;
  // Indices into `clauses` that failed to structure, in source order. Kept
  // rather than bailing on the first failure so the note fallback below can see
  // the WHOLE line: all-or-nothing still applies unless EVERY failure is
  // note-eligible, which is only knowable once every clause has been tried.
  //
  // That reasoning only holds while the note fallback is REACHABLE. Above
  // [_maxNoteFallbackClauses] `_withClauseNotes` declines outright, so a failing
  // clause can no longer produce anything but the whole-custom line and there is
  // nothing left to learn from the remaining clauses. Bailing immediately is
  // therefore behaviour-identical AND bounds attacker-controlled work: this
  // parser sits behind an online import path, and without the early return a
  // crafted line of N junk `;` clauses costs N parses before the result is
  // discarded (OWASP; the corpus maximum is 5 clauses, so no real dance ever
  // takes this path).
  final noteFallbackReachable = clauses.length <= _maxNoteFallbackClauses;
  final declined = <_DeclinedClause>[];
  // The clause the last figure in `parsed` came from, for
  // [_tcbCentreWaveTakesSubject].
  var lastFigureClause = -1;
  for (var i = 0; i < clauses.length; i++) {
    // Option A beats distribution: the source's combined total rides on the
    // first clause; every later clause is parsed beats-absent (then, for an
    // importer that asks, stores an explicit 0: [_laterClausesShareLineCount])
    // so the cumulative total equals the original compound (no double-count,
    // no section drift). A
    // note-ified clause emits no figure at all, so it contributes 0 either way
    // and the line's total is unchanged by the fallback.
    final clauseBeats = i == 0 ? beats : 0;
    // #733: a bare `[<dancer>] walk forward` clause is TCB's inbound travel to
    // the formation the NEXT clause names, so the pair is read together rather
    // than clause-by-clause. Declines (→ the ordinary per-clause path, which
    // keeps a bare walk forward custom) for anything the fold cannot carry
    // faithfully; see [_walkForwardIntoFormation].
    final walk = _bareWalkForwardClause(scrubFn(clauses[i]));
    if (walk != null && i + 1 < clauses.length) {
      final folded = _walkForwardIntoFormation(
        walk,
        clauses[i + 1],
        beats: clauseBeats,
        // The wave clause is the LAST clause of the pair, so it carries the
        // whole-line progression marker when the pair ends the line.
        progression: progression && i + 2 == clauses.length,
        taxonomy: taxonomy,
        scrub: scrub,
        frontEnd: frontEnd,
      );
      if (folded != null) {
        parsed.addAll(folded);
        i++; // both clauses consumed
        lastFigureClause = i;
        continue;
      }
    }
    final f = parseFigureLine(
      clauses[i],
      beats: clauseBeats,
      taxonomy: taxonomy,
      scrub: scrub,
      frontEnd: frontEnd,
    );
    // A clause that fails to structure (null/empty or custom) is a candidate
    // for the note fallback; anything else is a figure.
    if (f == null || f.isCustom) {
      if (!noteFallbackReachable) return wholeAsList();
      // The host a note would hang on is the last figure emitted BEFORE this
      // clause, so it is read off `parsed` here — where it is known — not
      // reconstructed later from clause counts, which only agree while every
      // clause yields exactly one figure (the walk-forward fold consumes two
      // clauses for one).
      declined.add(_DeclinedClause(i, parsed.length - 1));
    } else {
      parsed.add(
        identical(frontEnd, tcbFigureFrontEnd) &&
                parsed.isNotEmpty &&
                lastFigureClause == i - 1
            ? _tcbCentreWaveTakesSubject(f, parsed.last)
            : f,
      );
      lastFigureClause = i;
    }
  }
  _moveTurnAloneWithNotes(parsed, declined);
  final split = declined.isEmpty
      ? parsed
      : _withClauseNotes(
          clauses,
          parsed,
          declined,
          scrub,
          tcb: identical(frontEnd, tcbFigureFrontEnd),
        );
  if (split == null) return wholeAsList();
  // Progression is a whole-line marker; the dance progresses at the end of the
  // line, so it rides on the last figure, which the last clause may be a note
  // of. (The Caller's Box never sets it.)
  if (progression) split.last = split.last.copyWith(progression: true);
  return laterClausesShareLineCount
      ? _laterClausesShareLineCount(split, beats, taxonomy)
      : split;
}

/// The Caller's Box's `Men allemande left 1 & 3/4; form long wave in center`
/// (dance 135): a centre wave whose clause names no dancers, straight after a
/// clause whose subject is one role or couple, is that subject's wave, when
/// that clause is an allemande or a do si do ([_centreWaveTurningMoves]). The
/// dancers who turned in the centre are the ones who form the wave there, so
/// [wave] takes [previous]'s role as `who` and its subject is no longer
/// assumed. After any other move (`Ones swing; form long wave in center`)
/// the wave keeps its default *(agent's call, 2026-12-11: the corpus
/// has this wording only after an allemande, a do si do or a walk forward,
/// and a swing or a chain does not leave its dancers in the centre; the
/// alternative, any move with a role subject, was rejected)*. Without it the wave keeps the move's default, `role2s`, and the
/// men's balance on the next line disagrees with it and stays text. *(Agent's
/// call, 2026-12-10: the alternative was leaving the default, which gives the
/// wave to the other role.)*
///
/// The subjects carried are [_centreWaveSubjects]: `role1s`, `role2s`,
/// `ones` and `twos` as they are, and `N2 men` (`nextRole1s`) as `role1s`.
/// The maintainer's ruling, 2026-12-11: "N2 men is the Callers Box wording
/// for next role1s. Yes, the long wave goes to the role1s." `N2 women`
/// (`nextRole2s`) as `role2s` is the same reading *(agent's call, not
/// ruled)*. Any other subject (`partners`) is not carried. A wave clause that
/// states its own subject (`…; men form long wave in center`) keeps it, and
/// the caller passes only the figure of the clause straight before the
/// wave's, so a clause kept as a note between the two (`…; face out; form
/// long wave in center`) stops it. A `walk forward` clause gives its subject
/// to the wave through [_walkForwardIntoFormation] instead.
///
/// Caller's Box front end only, which every reader that splits a line and
/// tries every front end (`parseFigureLinesFanOut`) also reaches: typing a
/// figure, call shorthands, CSV import, Caller's Companion import, and the
/// plain-text export's check that joined figures read back *(agent's call,
/// 2026-12-11: the wording means the same wave wherever it is read)*. Re-check
/// does not: a line this reads is two figures, which one stored line cannot
/// become.
Figure _tcbCentreWaveTakesSubject(Figure wave, Figure previous) {
  if (wave.move != 'form_a_long_wave' || wave.params.containsKey('who')) {
    return wave;
  }
  if (previous.isCustom) return wave;
  if (!_centreWaveTurningMoves.contains(previous.move)) return wave;
  final who = _centreWaveSubjects[previous.params['who']];
  if (who == null) return wave;
  return wave.copyWith(
    params: {...wave.params, 'who': who},
    assumedSubject: false,
  );
}

/// The moves after which [_tcbCentreWaveTakesSubject] gives a centre wave the
/// clause's subject: the ones that leave their dancers in the centre.
const Set<String> _centreWaveTurningMoves = {'allemande', 'do_si_do'};

/// The subjects [_tcbCentreWaveTakesSubject] carries onto a centre wave, and
/// the role each gives it.
const Map<String, String> _centreWaveSubjects = {
  'role1s': 'role1s',
  'role2s': 'role2s',
  'ones': 'ones',
  'twos': 'twos',
  'nextRole1s': 'role1s',
  'nextRole2s': 'role2s',
};

/// Stores an explicit `beats: 0` on every figure after the first of a `;`
/// line that states a count ([lineBeats] > 0) and leaves the count out, so a
/// reader can tell "this clause shares the line's count" from "no count was
/// given" (issue #2602). Only for an importer whose source states one count
/// for the whole line: free-text entry reads a count on a clause as that
/// clause's own (#1870), so a clause with none there means "no count given".
/// The program matrix gives a figure with no stored count its move's default
/// length; a stored 0 places the next figure where [deriveSections] does. A
/// line with no count leaves every clause beats-absent. A figure whose move
/// takes no `beats` would be left alone, as a `beats` key would be an unknown
/// parameter for it; every contra move takes one, so that check is defensive.
List<Figure> _laterClausesShareLineCount(
  List<Figure> figures,
  int lineBeats,
  Taxonomy? taxonomy,
) {
  if (lineBeats <= 0 || figures.length < 2) return figures;
  final tax = taxonomy ?? contraTaxonomy;
  return [
    for (final (i, figure) in figures.indexed)
      i == 0 ||
              figure.params.containsKey('beats') ||
              !(tax.resolve(figure.move)?.params.containsKey('beats') ?? false)
          ? figure
          : figure.copyWith(params: {...figure.params, 'beats': 0}),
  ];
}

/// Moves a `with …` note off a `turn_alone` clause onto the star before it.
///
/// The Caller's Box writes a line's `[with N2]` at its end, so in `Star right
/// 3/4; men turn around [with N3]` the bracket lands on the turn alone, though
/// it says which couples make the star: it was the star's note while the
/// whole `men turn around [with N3]` clause was one (before turn around became
/// `turn_alone`, 2026-11-27). The Caller's Box mirror has eleven such lines,
/// every one a star then a turn around. Only a star takes the note: after
/// another figure (`Partner swing; men turn around [with N2]`) the number
/// stays on the turn alone, as ruled on 2026-11-28. So does a note that is not
/// one `with N…` clause (`with a twirl` is how the turn is danced), one whose
/// star already says whom it is with, and one with a clause kept as a note
/// between the two, so the notes stay in source order. *(Agent's call, on the
/// maintainer's 2026-12-01 ask to keep the bracket on the clause it
/// describes.)*
void _moveTurnAloneWithNotes(
  List<Figure> parsed,
  List<_DeclinedClause> declined,
) {
  for (var i = 1; i < parsed.length; i++) {
    final figure = parsed[i];
    final note = figure.note;
    if (figure.move != 'turn_alone' || note == null) continue;
    if (parsed[i - 1].move != 'star') continue;
    if (declined.any((d) => d.host == i - 1)) continue;
    if (_withNoteRe.hasMatch(parsed[i - 1].note ?? '')) continue;
    if (!_withNoteRe.hasMatch(note)) continue;
    final host = parsed[i - 1];
    parsed[i - 1] = host.copyWith(note: combineFigureNotes(host.note, note));
    // `copyWith` cannot clear a note, so the turn alone is rebuilt without it.
    parsed[i] = Figure(
      schemaVersion: figure.schemaVersion,
      move: figure.move,
      params: figure.params,
      progression: figure.progression,
      customOrigin: figure.customOrigin,
      assumedSubject: figure.assumedSubject,
      walkthroughOverride: figure.walkthroughOverride,
      wordingOverride: figure.wordingOverride,
    );
  }
}

/// A note that is a single `with N…` clause, as a `[with N2]` or `[with N2,
/// partner]` bracket leaves.
final RegExp _withNoteRe = RegExp(r'^with\s+N[0-5]\b[^;]*$');

/// A `;` clause that failed to structure: its index in the clause list, and the
/// index in the parsed figures of the last figure emitted before it (its note's
/// host), or -1 when it precedes every figure.
class _DeclinedClause {
  const _DeclinedClause(this.clause, this.host);
  final int clause;
  final int host;
}

/// Applies the note fallback to a partially-structured `;` compound, or returns
/// `null` to decline it (the caller then keeps the pre-existing whole-custom
/// line). [parsed] holds the structured figures in source order and [declined]
/// the clauses that failed, each with the figure its note would hang on.
///
/// Declines — i.e. keeps today's all-or-nothing behaviour — when:
/// - **nothing structured**, or the FIRST failing clause precedes every
///   structured one. A note has no figure to belong to, and inventing an order
///   (hanging it on a LATER figure) would state that the dance does the note's
///   action after the figure, which the source did not say;
/// - **any** failing clause is not [_noteEligibleClause]. The allowlist is the
///   whole fidelity argument: an ineligible clause is one we cannot assert is
///   pure commentary, so the line keeps its honest unstructured reading;
/// - the line carries more than [_maxNoteFallbackClauses] clauses — a
///   **security bound** (OWASP), mirroring [kMaxMeanwhileSides]: a hostile line
///   with a long `;` run degrades to the unchanged whole-custom line instead of
///   accumulating notes. The corpus maximum is 5.
///
/// On success each failing clause's SCRUBBED text (the same text the custom
/// fallback would have carried, so canonical `role1`/`role2` tokens reach the
/// renderer and #717 re-expresses them in the reader's dialect) is combined
/// onto the nearest preceding structured figure via [combineFigureNotes] — the
/// figure's own recognizer note leads, so `Ladies chain to partner; face down`
/// reads `to partner; face down` and neither half is lost. On the Caller's
/// Box ([tcb]) a bare `face <x>` clause that the figure's `endFacing` holds
/// is that param instead of a note ([tcbWithEndFacing]): `Ones swing; face
/// up` is a swing with `endFacing: up`. So are a facing after a hey
/// ([_heyWithFacing]) and `form two-faced line` after a weave
/// ([_weaveIntoTwoFacedLine]), and a swing's `finish proper` fills its
/// `endFacing` beside the note ([_swingFinishingProper]).
List<Figure>? _withClauseNotes(
  List<String> clauses,
  List<Figure> parsed,
  List<_DeclinedClause> declined,
  String Function(String)? scrub, {
  bool tcb = false,
}) {
  if (parsed.isEmpty) return null;
  if (clauses.length > _maxNoteFallbackClauses) return null;
  final scrubFn = scrub ?? scrubFigureText;
  // Notes to add, keyed by the index in `parsed` they belong to.
  final notes = <int, String>{};
  final out = List<Figure>.of(parsed);
  final declinedAt = {for (final d in declined) d.clause};
  for (final d in declined) {
    final text = scrubFn(clauses[d.clause]).trim();
    // The host is the last structured figure emitted BEFORE this clause. -1
    // means the clause precedes every figure -> decline (the leading-clause
    // rule).
    final host = d.host;
    if (host < 0) return null;
    // The Caller's Box: a bare facing the host has a param for is that
    // param, not a note ([tcbWithEndFacing]).
    final faced = tcb ? tcbWithEndFacing(out[host], text) : null;
    if (faced != null) {
      out[host] = faced;
      continue;
    }
    if (tcb) {
      // The clause the host was read from: the last one before this that read.
      var from = d.clause - 1;
      while (from > 0 && declinedAt.contains(from)) {
        from--;
      }
      final hey = _heyWithFacing(out[host], clauses[from], text);
      if (hey != null) {
        out[host] = hey.hey;
        final rest = combineFigureNotes(notes[host], hey.rest);
        if (rest != null) notes[host] = rest;
        continue;
      }
      final weave = _weaveIntoTwoFacedLine(out[host], text);
      if (weave != null) {
        out[host] = weave;
        // `form two-faced line with N2` also says with whom, so it is kept.
        if (!text.toLowerCase().contains(' with ')) continue;
      }
    }
    if (!_noteEligibleClause(text) &&
        !(tcb && _tcbHostTailNote(parsed[host], text))) {
      return null;
    }
    final combined = combineFigureNotes(notes[host], text);
    if (combined == null) return null; // Unreachable: `text` is non-empty.
    notes[host] = combined;
  }
  for (final entry in notes.entries) {
    final figure = out[entry.key];
    final noted = figure.copyWith(
      note: combineFigureNotes(figure.note, entry.value),
    );
    out[entry.key] = tcb ? _swingFinishingProper(noted) : noted;
  }
  return out;
}

/// [host] with the facing [clause] after it (`face N3`, `face shadow (new
/// partner)`) as its `meetTarget`, and the bracket's words, if any, as `rest`
/// to note; or null when the clause stays a note. [hostText] is the clause
/// [host] was read from, whose pass list says how much of the hey is danced:
///
/// - a list of **every pass** of a half (4) or full (8) hey keeps its length,
///   and the target is whom the dancers face at the end. A last pass marked
///   partial (`~`) is a listed pass.
/// - a half hey listing only **three** and ending `face N2` stops short of the
///   fourth: `lessThanHalf`, until the next neighbors meet *(the maintainer,
///   2026-11-24, of this wording and no other)*. One with a ricochet is left
///   as it was *(agent's call: that ruling was not about one)*.
/// - any other count (`Hey (WR;PL;MR;N2L;WR;PL;MR); face N2`, seven) is left
///   as it was, the facing a note.
///
/// The maintainer approved filling the fields from these lines
/// (2026-12-29). `face next` is the next neighbors *(agent's call)*. A
/// facing that names no pair the param takes (`face out`) stays a note.
({Figure hey, String? rest})? _heyWithFacing(
  Figure host,
  String hostText,
  String clause,
) {
  if (host.move != 'hey' || host.params.containsKey('meetTarget')) return null;
  final m = _heyFacingRe.firstMatch(clause);
  if (m == null) return null;
  final words = m[1]!.toLowerCase();
  final target = words == 'next'
      ? 'nextNeighbors'
      : tcbPassPerson(words) ?? resolveDancerSetPhrase(words);
  final targets = contraTaxonomy.moves['hey']!.params['meetTarget']!.choices!;
  if (target == null || !targets.contains(target)) return null;
  final list = _heyPassListRe.firstMatch(hostText);
  if (list == null) return null;
  final passes = list[1]!.split(';');
  final length = host.params['length'];
  final full = switch (length) {
    'half' => 4,
    'full' => 8,
    _ => null,
  };
  if (passes.length == full) {
    return (
      hey: host.copyWith(params: {...host.params, 'meetTarget': target}),
      rest: m[2],
    );
  }
  if (length != 'half' ||
      passes.length != 3 ||
      words != 'n2' ||
      list[1]!.contains('~') ||
      list[1]!.toLowerCase().contains('ricochet')) {
    return null;
  }
  return (
    hey: host.copyWith(
      params: {...host.params, 'length': 'lessThanHalf', 'meetTarget': target},
    ),
    rest: m[2],
  );
}

/// `face <who>`, one word or two (group 1), with at most one bracket after it
/// (group 2, its words).
final RegExp _heyFacingRe = RegExp(
  r'^face\s+([a-z0-9]+(?:\s+[a-z0-9]+)?)(?:\s*\(([^()]{1,60})\))?$',
  caseSensitive: false,
);

/// The first bracket on a hey line that holds a `;`: its pass list.
final RegExp _heyPassListRe = RegExp(r'\(([^();]{1,40};[^()]{1,120})\)');

/// [host], a weave the line, with `ender: allemande` when [clause] says it
/// ends in a two-faced line, which is what that ender leaves *(the
/// maintainer, 2026-12-04, of TCB 13694, Boys from Brooklyn)*; else null.
Figure? _weaveIntoTwoFacedLine(Figure host, String clause) =>
    host.move == 'zig_zag' &&
        !host.params.containsKey('ender') &&
        _twoFacedLineRe.hasMatch(clause)
    ? host.copyWith(params: {...host.params, 'ender': 'allemande'})
    : null;

/// `form two-faced line`, with whom at most.
final RegExp _twoFacedLineRe = RegExp(
  r'^form\s+(?:a\s+)?two-faced\s+line(?:\s+with\s+[a-z0-9]+)?$',
  caseSensitive: false,
);

/// [figure], a swing whose note says `finish proper` and that states no
/// `endFacing`, finishing facing up; else [figure] itself. A couple facing up
/// is proper, and the words stay as the note *(the maintainer, 2026-12-29;
/// rejected: a `proper` value of its own)*. A facing the line states wins,
/// whichever order it writes the two in, also one the param cannot hold
/// (`Ones swing; finish proper; face partner`, TCB 16845), which leaves the
/// swing with its notes alone *(agent's call)*.
Figure _swingFinishingProper(Figure figure) {
  if (figure.move != 'swing' || figure.params.containsKey('endFacing')) {
    return figure;
  }
  final clauses = [
    for (final clause in (figure.note ?? '').split(';')) clause.trim(),
  ];
  return clauses.any((c) => c.toLowerCase() == 'finish proper') &&
          !clauses.any(isTcbFacingStatement)
      ? figure.copyWith(params: {...figure.params, 'endFacing': 'up'})
      : figure;
}

/// Clause-count bound for the note fallback (OWASP; see [_withClauseNotes]).
/// The Caller's Box mirror's longest top-level `;` compound is 5 clauses, so
/// this never bites real data. A longer line is not rejected outright — it
/// simply keeps the pre-existing whole-custom reading.
const int _maxNoteFallbackClauses = 8;

/// Whether a `;` clause that failed to structure may be preserved as a figure
/// NOTE instead of collapsing the whole line to custom.
///
/// [scrubbed] is the post-[scrubFigureText] clause. This is an explicit
/// ALLOWLIST, not "anything that failed": note-ifying a clause asserts that it
/// is commentary ON the preceding figure rather than an action of its own. That
/// is only defensible for wordings the maintainer has ruled on, and each entry
/// below is measured over the whole Caller's Box mirror (non-mixer,
/// `Permission: full`, top-level `;` clauses only):
///
/// - **`face …` — 1,814 clause occurrences across 98 distinct wordings.** All 98
///   were enumerated; every one is a facing statement (`face up` 351, `face N2`
///   293, `face next` 229, `face down` 211, `face partner` 209, `face across`
///   96, …) and none names a move the taxonomy models, so no figure is being
///   passed over. The word boundary matters: it keeps `facing star …` — a real
///   move with a real recognizer — out of this branch entirely. On the
///   Caller's Box a swing's, gate's or courtesy turn's facing is its
///   `endFacing` rather than a note ([tcbWithEndFacing], 2026-12-12).
/// - **`finish proper` — 137**, and **`return to place` — 235.** Matched as
///   EXACT phrases, not prefixes. That is what keeps out the neighbouring
///   wordings the maintainer did NOT rule on here (`finish across from shadow`,
///   and `finish improper` or `finish next to partner`, which are a note after a
///   swing only, [_swingRemarkRe]) and,
///   deliberately, the whole `cast up/down/back to place` family. `return
///   to original place` is not a clause note here; after a star, hey,
///   dolphin hey or swing it is the figure's note through
///   [tcbFigureWithTrailerNote] (S8, 2026-12-12), on a line this leaves
///   custom, and after a hey or a swing so is `finish progressed`. A cast is a
///   move, never commentary: since taxonomy v40 (#770) such a clause reads as
///   a `cast` figure of its own, so it must not be swept into a note.
/// - **`role2s turn around` (132) and `role1s turn around` (96) are NOT
///   notes** since 2026-11-27: the maintainer ruled that `turn around` is
///   turn alone, so such a clause is a `turn_alone` figure of its own, like a
///   cast. Eligibility is still evaluated on the **post-scrub** text, so the
///   rules here are stated once in the canonical role vocabulary.
///
/// Length-bounded first (OWASP: untrusted import text), so a pathological
/// clause cannot become an unbounded note. The longest eligible corpus clause is
/// 52 characters. Never throws.
bool _noteEligibleClause(String scrubbed) {
  if (scrubbed.isEmpty || scrubbed.length > kMaxClauseNote) return false;
  final normalized = scrubbed.toLowerCase();
  if (_facingClause.hasMatch(normalized)) return true;
  return _exactClauseNotes.contains(normalized);
}

/// Whether [scrubbed], a `;` clause that did not read, is kept as a note on
/// [host], the figure before it, by the Caller's Box's trailing-clause
/// readings (T6 batch D). [_noteEligibleClause] holds the clauses that are a
/// note after any figure; these are a note only after their own move:
///
/// - after **contra corners**, any clause (row 16, the maintainer: "recognize
///   the semicolon split as two separate figures when appropriate, otherwise
///   parse to a note"): `Ones turn contra corners; ones face first contra
///   corner`, `…; finish on other side`, `…; form long wave without hands
///   (twos face in)`. A clause that reads is its own figure, as before;
/// - after a **do si do**, `finish back-to-back …` and `<dancer> face …`
///   (`role2 one face out`, `ones face right diagonal`) (row 21, the
///   coordinator's proposed reading, which the maintainer let stand; that
///   `<dancer> face` takes any facing, not only `out`, is the agent's call);
/// - after a **star**, the same as after a do si do ("same tail split"), and
///   `form arches` (row 24, proposed reading let stand);
/// - after an **allemande**, `form diagonal wave of four …` (row 8, proposed
///   reading let stand): the wave the allemande leaves, with or without the
///   dancers it names;
/// - after **any** figure, `form facing star …`: the maintainer
///   (2026-12-11), "I imagine the next figure *is* the facing star, so
///   forming a facing star could just be a note on the preceding figure"
///   *(reading the `;` clause by it is the agent's call)*. A line of its own
///   is the Caller's Box importer's, and only with no count of its own: of a
///   counted one the maintainer said "Leave these custom".
///
/// - after **any** figure, a statement of the shape the dancers form or the
///   way they face ([isTcbFacingOrFormingStatement]): `form square`, `form
///   diamond (role2s in center)`, `ones face down, others face up`
///   (the maintainer, 2026-12-12: fold such a clause "into the figure note").
///
/// Length-bounded like [_noteEligibleClause]. Never throws.
bool _tcbHostTailNote(Figure host, String scrubbed) {
  if (_qualifierNotesOff ||
      host.isCustom ||
      scrubbed.isEmpty ||
      scrubbed.length > kMaxClauseNote) {
    return false;
  }
  if (_formFacingStarRe.hasMatch(scrubbed)) return true;
  if (isTcbFacingOrFormingStatement(scrubbed)) return true;
  switch (host.move) {
    case 'contra_corners':
      return true;
    case 'do_si_do':
      return _finishBackToBackRe.hasMatch(scrubbed) ||
          _dancerFacingRe.hasMatch(scrubbed);
    case 'star':
      return _finishBackToBackRe.hasMatch(scrubbed) ||
          _dancerFacingRe.hasMatch(scrubbed) ||
          _formArchesRe.hasMatch(scrubbed);
    case 'allemande':
      return _formDiagonalWaveRe.hasMatch(scrubbed);
  }
  return false;
}

/// Whether [scrubbed] (a scrubbed clause or line) only says what shape the
/// dancers form or which way they face, so that it is a note on the figure
/// before it (the maintainer, 2026-12-12, of the survey's T5 lines: "fold the
/// rest into the figure note"):
///
/// - `form <shape> …`: a square, diamond, ring, column, line or lines,
///   two-faced line, or a wave of some number of dancers, with whatever
///   follows (`form diamond with N2`, `form lines at sides (ones in center)`).
///   A wave of four is not one: it is the figure form short waves (the
///   maintainer, 2026-12-12), which `form wave of four` reads as on a clause
///   of its own, so a wave-of-four clause that does not read stays text
///   rather than becoming a note *(agent's call: the alternative, a note,
///   would hide a figure the maintainer named)*;
/// - `face …`, `all face …`, `individually, face …`;
/// - one or more `<dancers> face …` separated by commas (`ones face down,
///   others face up`, `role1s face down, role2s face up`). A clause with
///   `and` in it is not one (`twos face each other and fall back` is a move).
///
/// Length-bounded like [_noteEligibleClause]. Never throws.
bool isTcbFacingOrFormingStatement(String scrubbed) {
  final text = scrubbed.trim();
  if (text.isEmpty || text.length > kMaxClauseNote) return false;
  if (_formShapeRe.hasMatch(text)) return !_formWaveOfFourRe.hasMatch(text);
  return isTcbFacingStatement(text);
}

/// The facing half of [isTcbFacingOrFormingStatement]: `role1s face down`.
bool isTcbFacingStatement(String scrubbed) {
  final text = scrubbed.trim();
  return text.length <= kMaxClauseNote &&
      !_andWordRe.hasMatch(text) &&
      _facingStatementRe.hasMatch(text);
}

/// [text], a line or one side of a meanwhile or a part of a `while`
/// modifier, read the way the Caller's Box importer reads a `;` line
/// ([parseFigureLines]), when every clause after the first is a facing or a
/// shape ([isTcbFacingOrFormingStatement]) or a clause that is a note after
/// any figure ([_noteEligibleClause]: `finish proper`, `return to place`)
/// *(agent's call: `Ones swing; finish proper; face partner` is one line)*,
/// and that reading is ONE
/// structured, ordinary figure: `Twos swing; face up` is the twos' swing
/// with `endFacing: up`, and `Partner swing; form square` the swing with the
/// clause as its note (the maintainer, 2026-12-12, of the survey's T5
/// lines). Null for anything else: a line whose `;` the Caller's Box reads
/// some other way (`role2s walk forward; form long wave in center`, a walk
/// into a wave) is left to that reading, and one that reads as two figures
/// to the reader that splits it.
///
/// - [parseMeanwhileSide] tries it on a side the Caller's Box front end left
///   custom, so `Ones go up outside || Twos swing; face up` reads as a
///   meanwhile of two figures. A side holds one figure, so a side that would
///   read as two stays text *(agent's call: the alternative, splitting a
///   side, is a shape the container cannot hold)*;
/// - Re-check (`reparseImportGapFigures`) tries it first on every stored
///   custom line and side of a dance from anywhere but The Caller's Box, whose
///   own reader is used there, because its single-line reader never splits at
///   `;`, so that a line stored before this reads as an import now reads it
///   *(agent's call)*. Re-check passes [firstClauseReads], so the move must
///   read on its own as typed entry reads it (`demoteNoteTails`): `Partner
///   swing (and back); face up` stays custom there as it does when typed.
Figure? lineWithTrailingFacings(
  String text, {
  int beats = 0,
  bool progression = false,
  required Taxonomy? taxonomy,
  String Function(String)? scrub,
  bool Function(String firstClause)? firstClauseReads,
}) {
  if (!hasTopLevelSeparator(text, ';')) return null;
  final scrubFn = scrub ?? scrubFigureText;
  final clauses = _splitTopLevel(text, ';');
  if (clauses.length < 2 || clauses.length > _maxNoteFallbackClauses) {
    return null;
  }
  if (firstClauseReads != null && !firstClauseReads(clauses.first)) {
    return null;
  }
  for (final clause in clauses.skip(1)) {
    final scrubbed = scrubFn(clause).trim();
    if (!isTcbFacingOrFormingStatement(scrubbed) &&
        !_noteEligibleClause(scrubbed)) {
      return null;
    }
  }
  final read = parseFigureLines(
    text,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: tcbFigureFrontEnd,
  );
  if (read.length != 1) return null;
  final figure = read.single;
  return figure.isCustom || figure.isContainer ? null : figure;
}

final RegExp _andWordRe = RegExp(r'\band\b', caseSensitive: false);

final RegExp _formShapeRe = RegExp(
  r'^form\s+(?:a\s+)?(?:square|diamond|ring|column|lines?\b|two-faced\s+lines?|waves?\s+of\s)',
  caseSensitive: false,
);

/// `form wave of four`, not `form wave of four+` (a wave joined to others).
final RegExp _formWaveOfFourRe = RegExp(
  r'^form\s+(?:a\s+)?waves?\s+of\s+four(?![+\w])',
  caseSensitive: false,
);

/// Who a facing names: a numbered role, a role, a couple, a relationship,
/// `others`, or everyone.
const String _facer =
    r'(?:role[12]\s+(?:one|two|three|four)|role[12]s|ones|twos|threes|fours|partners?|neighbors?|others|all|everyone|individually,?)';

final RegExp _facingStatementRe = RegExp(
  '^(?:$_facer\\s+)?face\\s+[^,;]+(?:,\\s*$_facer\\s+face\\s+[^,;]+)*\$',
  caseSensitive: false,
);

/// [host] with [scrubbed], a bare `face <x>` clause or line, as its
/// `endFacing`, when [host]'s move has that param and `<x>` is a value it
/// holds; otherwise `null`, and the words stay a note. The maintainer
/// (2026-12-12): where the figure "already carr[ies] an endFacing … fold the
/// facing into those as a parameterized value".
///
/// - a **swing** or a **gate**: `up`, `down`, `out`, `in` and `along`, and
///   `across`, which is `in`: the maintainer (2026-12-12), "face across is a
///   swing with endfacing=in". `face in` and a gate's `across` follow the
///   same reading *(agent's call)*;
/// - a **courtesy turn**: a dancer, its param's domain (`face N2` →
///   `nextNeighbors`, `face partner` → `partners`). A cardinal facing stays a
///   note there: that param is a dancer, never a direction.
///
/// A [host] that already states an `endFacing` keeps it, and the clause stays
/// a note. Never throws.
Figure? tcbWithEndFacing(Figure host, String scrubbed) {
  if (host.isCustom || host.isContainer) return null;
  final m = _bareFacingRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final words = m[1]!.trim().toLowerCase();
  final String? value;
  switch (host.move) {
    case 'swing':
    case 'gate':
      // The maintainer (2026-12-12): `face across` is `endFacing: in`.
      value = words == 'across'
          ? 'in'
          : (gateFacings.contains(words) ? words : null);
    case 'courtesy_turn':
      value = tcbPassPerson(words) ?? resolveDancerSetPhrase(words);
    default:
      value = null;
  }
  if (value == null) return null;
  final stated = host.params['endFacing'];
  if (stated != null && stated != ParamVocab.unspecified) return null;
  return host.copyWith(params: {...host.params, 'endFacing': value});
}

final RegExp _bareFacingRe = RegExp(
  r'^face\s+([a-z0-9]+(?:\s+[a-z0-9]+)?)$',
  caseSensitive: false,
);

final RegExp _finishBackToBackRe = RegExp(
  r'^finish\s+back-to-back\b',
  caseSensitive: false,
);

/// `<dancer> face …`: a numbered role (`role2 one`), a role, a couple
/// (`ones`) or a relationship, then `face`.
final RegExp _dancerFacingRe = RegExp(
  r'^(?:role[12]\s+(?:one|two|three|four)|role[12]s|ones|twos|threes|partners?|neighbors?)\s+face\b',
  caseSensitive: false,
);

final RegExp _formArchesRe = RegExp(r'^form\s+arches$', caseSensitive: false);

/// A Caller's Box `Form facing star …` clause or line, which the maintainer
/// reads as a note on the figure before it (2026-12-11). The Caller's Box
/// importer moves such a line of its own, when it takes no count, onto the
/// figure before it (`CallersBoxAdapter._formFacingStarLine`).
final RegExp _formFacingStarRe = RegExp(
  r'^form\s+(?:a\s+)?facing\s+star\b',
  caseSensitive: false,
);

final RegExp _formDiagonalWaveRe = RegExp(
  r'^form\s+(?:a\s+)?diagonal\s+wave\s+of\s+four\b',
  caseSensitive: false,
);

const Set<String> _exactClauseNotes = {
  'finish proper',
  'return to place',
  'form line of four',
  'form diamond',
  'form wave of two',
  'form two-faced line',
  'merge into column',
};

/// Consumes CallersBox's exact two-clause `<parent>; fall back [annotation]`
/// idiom, preserving the accepted scrubbed clause as the parent's note. Other
/// qualifier wording remains custom.
Figure? _fallBackNoteCompound(
  List<String> clauses, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
  required FigureFrontEnd frontEnd,
}) {
  if (clauses.length != 2) return null;
  final scrubFn = scrub ?? scrubFigureText;
  final fallBackNote = scrubFn(clauses[1]).trim();
  if (!_trailingFallBack.hasMatch(fallBackNote)) return null;
  final parent = parseFigureLine(
    clauses.first,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: frontEnd,
  );
  if (parent == null ||
      parent.isCustom ||
      !_fallBackNoteParents.contains(parent.move)) {
    return null;
  }
  return parent.copyWith(note: combineFigureNotes(parent.note, fallBackNote));
}

const Set<String> _fallBackNoteParents = {'allemande', 'give_and_take', 'star'};

final RegExp _trailingFallBack = RegExp(
  r'^fall\s+back(?:\s*(?:\([^)]*\)|\[[^\]]*\]))?\s*$',
  caseSensitive: false,
);

/// Length bound on a single note-eligible `;` clause. Matches the per-run bound
/// `_annotationRe` puts on an annotation, the other free-text fragment this
/// dialect promotes into a note.
const int kMaxClauseNote = 120;

/// A bare facing statement. `\b` is load-bearing: without it this would also
/// claim `facing star …`, which is a structured move.
final RegExp _facingClause = RegExp(r'^face\b', caseSensitive: false);

/// Folds TCB's complementary `<who>` walk forward; form long wave ||
/// `<other who>` fall back pair into the existing long-wave move. Every other
/// simultaneity remains a generic [Figure.meanwhile], preserving its sides and
/// shared-beat contract.
Figure? fallBackLongWaveFromDoublePipe(
  String rawText, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
  required FigureFrontEnd frontEnd,
}) {
  final sides = _splitTopLevel(rawText, '||');
  if (sides.length != 2 || sides.any((side) => side.isEmpty)) return null;
  final scrubFn = scrub ?? scrubFigureText;
  for (var incomingIndex = 0; incomingIndex < sides.length; incomingIndex++) {
    final incoming = parseFigureLines(
      sides[incomingIndex],
      taxonomy: taxonomy,
      scrub: scrub,
      frontEnd: frontEnd,
    );
    if (incoming.length != 1 ||
        incoming.single.isCustom ||
        incoming.single.move != _walkForwardAbsorbingMove) {
      continue;
    }
    final fallingBack = _bareFallBackWho(
      scrubFn(sides[1 - incomingIndex]).trim(),
    );
    final incomingWho = incoming.single.params['who'];
    if (fallingBack == null ||
        incomingWho is! String ||
        !_areComplementaryRoles(incomingWho, fallingBack)) {
      continue;
    }
    final safeBeats = beats < 0 ? 0 : beats;
    return incoming.single.copyWith(
      params: {
        ...incoming.single.params,
        'out': true,
        if (safeBeats > 0) 'beats': safeBeats,
      },
      progression: progression,
    );
  }
  return null;
}

String? _bareFallBackWho(String scrubbedClause) {
  final match = _bareFallBackWithWho.firstMatch(scrubbedClause);
  if (match == null) return null;
  return resolveDancerSetPhrase(match.group(1)!.trim());
}

final RegExp _bareFallBackWithWho = RegExp(
  r'^(.{1,40}?)\s+fall\s+back[\s.,;:!]*$',
  caseSensitive: false,
);

/// Whether [incoming] and [fallingBack] are the two roles. The incoming side
/// may be a role among numbered neighbours (`prevRole2s`, typed as `prev
/// role2s …`; the Caller's Box's `N0 Women form long wave …` is the role
/// acting by itself, so it reads as `role2s` with the note `with N0`), which
/// counts as its role; the falling-back side must be a plain role, so a
/// numbered one is never folded away.
bool _areComplementaryRoles(String incoming, String fallingBack) {
  final a = _baseRole(incoming);
  return (a == 'role1s' && fallingBack == 'role2s') ||
      (a == 'role2s' && fallingBack == 'role1s');
}

/// The role [token] names (`nextRole1s` → `role1s`), or [token] itself.
String _baseRole(String token) => switch (_numberedRoleRe.firstMatch(token)) {
  final m? => 'role${m[1]}s',
  null => token,
};

/// A role among numbered neighbours (`nextRole1s`); group 1 is the role.
final RegExp _numberedRoleRe = RegExp(r'^(?:prev|next)Role([12])s$');

/// Fans a top-level `||` (simultaneity) line out into a [Figure.meanwhile]
/// container (#591, part of the #572 epic): one side per `||`-clause, each
/// parsed independently via [parseFigureLine] and assembled into the
/// container. Public (not `_`-private) because it is shared by both the
/// PLURAL entry point above ([parseFigureLines]) and the SINGULAR reparse/
/// free-text-entry fan-out (`figure_front_end_fan_out.dart`'s
/// `parseFigureLineFanOut`), so an old whole-custom `||` figure gets the same
/// upgrade path a freshly-imported one does. Returns `null` when the line
/// should NOT fan out — the caller then falls back to its pre-#591
/// whole-custom behaviour — for any of:
/// - a malformed/degenerate `||` run (`A||`, `A||||B`) or a leading/trailing
///   `||`, mirroring the `;`-splitter's identical guard just above;
/// - more sides than [kMaxMeanwhileSides] allows — a **security bound**
///   (OWASP #591): a hostile line with many `||` separators degrades safely
///   to the unchanged whole-custom line rather than fanning out unboundedly
///   or throwing;
/// - sides that all only say which way their dancers face ([everySideFaces]);
/// - a side that is empty after scrubbing (defensive; `_splitTopLevel`
///   already trims, so this is a residual guard against a side that is
///   entirely stripped by [scrubFigureText]'s sanitisation).
///
/// Fidelity rules for a successful fan-out:
/// - **Prefer-custom (locked #572 behaviour).** Each side is parsed via the
///   SAME per-side [parseFigureLine]/[frontEnd] used everywhere else, then,
///   if that leaves it custom, as a forward and back ([parseMeanwhileSide],
///   #2808), so a side that fails to structure becomes its own custom sub-figure (already
///   scrubbed/sanitised — parity with #444/#611 is automatic, since
///   [parseFigureLine] always scrubs first) — it is kept inside the
///   container beside a side that did. A line no side of which reads is one
///   whole-line custom in the end, which each caller sees to once nothing more
///   can read its sides ([withUnreadSidesWhole], [withUnreadPairsWhole]).
/// - **Shared container beats.** The source states ONE combined total for
///   the whole `||` line (never per-side), so that total rides on the
///   **container's** `beats` ([Figure.meanwhile]'s `beats` parameter); every
///   side is beats-absent. This keeps [deriveSections]' cumulative beat total
///   byte-identical to the pre-#591 whole-custom line (the container counts
///   once, exactly like the single custom figure it replaces).
/// - **Importer-specific ordinary sides.** Sides are ordinary
///   (non-container) figures from [parseFigureLine], so this importer path
///   cannot create a nested container and the direct factory call is safe.
///   The persisted model still permits one bounded other-kind nesting level.
Figure? meanwhileFromDoublePipe(
  String rawText, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
  required FigureFrontEnd frontEnd,
}) {
  if (_eitherOrSpansClauses(rawText, frontEnd)) {
    return runZoned(
      () => meanwhileFromDoublePipe(
        rawText,
        beats: beats,
        progression: progression,
        taxonomy: taxonomy,
        scrub: scrub,
        frontEnd: frontEnd,
      ),
      zoneValues: {_eitherOrOffKey: true},
    );
  }
  final sides = _splitTopLevel(rawText, '||');
  if (sides.length < 2 ||
      sides.length > kMaxMeanwhileSides ||
      sides.any((s) => s.isEmpty) ||
      everySideFaces(sides, scrub: scrub)) {
    return null;
  }
  final safeBeats = beats < 0 ? 0 : beats;
  final figures = <Figure>[];
  for (final side in sides) {
    final f = parseMeanwhileSide(
      side,
      taxonomy: taxonomy,
      scrub: scrub,
      frontEnd: frontEnd,
    );
    // `f` is only `null` when `side` is empty after scrubbing (defensive —
    // decline the fan-out rather than drop a side; the caller's whole-line
    // fallback still preserves the full source text).
    if (f == null) return null;
    figures.add(f);
  }
  // Progression is a whole-line marker; it rides on the container itself
  // (there is no "last clause" — every side happens at once).
  return Figure.meanwhile(
    figures: figures,
    beats: safeBeats,
    progression: progression,
  );
}

/// The Caller's Box's `Partner balance while men cross by left` (row 35,
/// T6 batch D): a balance danced while others dance something else is a
/// [Figure.meanwhile] of the two, when both halves read (the coordinator's
/// proposed reading). The split is on the first top-level `while`
/// ([splitTopLevelOnWord]); the first half must read as a `balance` and the
/// second as any structured figure, or `null` is returned and the line reads
/// as before (custom). A balance in a shape is read too (`Balance the star
/// while neighbors swing`: the maintainer's ruling on #2809's follow-ups,
/// 2026-12-12, that this is the same meanwhile pattern), as `everyone`, as
/// on a line of its own. The line's count rides on the container, as
/// on a `||` line. Shared by [parseFigureLines] and the single-line fan-out
/// (`parseFigureLineFanOut`), so typed entry, CSV import and Re-check read it
/// as the importer does.
Figure? balanceWhileMeanwhile(
  String rawText, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
  required FigureFrontEnd frontEnd,
}) {
  if (_qualifierNotesOff ||
      hasTopLevelSeparator(rawText, ';') ||
      hasTopLevelSeparator(rawText, '||')) {
    return null;
  }
  // A `//` in either half is left custom by [meanwhileFromDoublePipe], which
  // reads such a line with the either-or reader off.
  final sides = splitTopLevelOnWord(rawText, whileConnective);
  if (sides == null || sides.length != 2 || sides.any((s) => s.isEmpty)) {
    return null;
  }
  final first = parseFigureLine(
    sides.first,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: frontEnd,
  );
  if (first == null || first.isCustom || first.move != 'balance') return null;
  final meanwhile = meanwhileFromDoublePipe(
    '${sides[0]} || ${sides[1]}',
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: frontEnd,
  );
  if (meanwhile == null || meanwhile.subFigures.any((f) => f.isCustom)) {
    return null;
  }
  return meanwhile;
}

/// The Caller's Box's `Grand right and left (PR;C3L;C2R;C1L); face opposite
/// neighbor` (T6 batch D): the grand right and left's titled sequence
/// ([grandRightAndLeftFromPassList]) with the facing as the sequence's note,
/// rather than the whole line custom. Exactly two `;` clauses, the second a
/// `face …` clause ([_facingClause], a note after any figure), and the first
/// a grand right and left that reads as ONE sequence; a longer pass list (the
/// flat run) or one that does not read leaves the line as it read before
/// *(note on the sequence: the coordinator's instruction; reading it here and
/// in the single-line fan-out alike, so Re-check reads it too: agent's call)*.
/// `Grand right and left (R;L;R;L); face across` (dance 6940) stays custom:
/// its hand-only codes name no dancer outside `In columns across the hall`.
Figure? grandRightAndLeftWithFacingTail(
  String rawText, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
}) {
  if (_qualifierNotesOff) return null;
  final clauses = _splitTopLevel(rawText, ';');
  if (clauses.length != 2 || clauses.any((c) => c.isEmpty)) return null;
  final facing = (scrub ?? scrubFigureText)(clauses[1]).trim();
  if (!_facingClause.hasMatch(facing) || !_noteEligibleClause(facing)) {
    return null;
  }
  final read = grandRightAndLeftFromPassList(
    clauses.first,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
  );
  if (read == null || read.length != 1 || !read.single.isSequence) {
    return null;
  }
  final sequence = read.single;
  return sequence.copyWith(note: combineFigureNotes(sequence.note, facing));
}

/// Fans a top-level `while` line whose two sides are a whole-set core and a
/// modifier into a [Figure.modifier] container (#1415), or returns `null` so the
/// caller keeps its existing reading.
///
/// Unlike [meanwhileFromDoublePipe] this is deliberately narrow: TCB's `||` is
/// its own explicit simultaneity marker and always builds a meanwhile, whereas a
/// literal `while` only structures when [whileModifierContainer] recognizes the
/// pairing. Any other `while` line (`larks X while robins Y`, a reversed pair, a
/// side that stays custom) is left as it is, for [readTcbWhileLine] to read in
/// the Caller's Box import.
///
/// - The split is on the FIRST top-level `while` only ([splitTopLevelOnWord]),
///   so a `while` inside `(W roll L, M side-step R)` is never a boundary and
///   the work is linear in the line length.
/// - A named recognizer keeps first crack at the WHOLE line: a non-custom whole
///   parse whose note did not swallow the connective wins untouched, mirroring
///   `parseContraDbFigureLine`.
/// - The source's one beat total rides on the container; both sides are
///   beats-absent (the `||` fan-out's rule).
Figure? modifierFromWhile(
  String rawText, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
  required FigureFrontEnd frontEnd,
}) {
  if (_eitherOrSpansClauses(rawText, frontEnd)) {
    return runZoned(
      () => modifierFromWhile(
        rawText,
        beats: beats,
        progression: progression,
        taxonomy: taxonomy,
        scrub: scrub,
        frontEnd: frontEnd,
      ),
      zoneValues: {_eitherOrOffKey: true},
    );
  }
  final sides = splitTopLevelOnWord(rawText, whileConnective);
  if (sides == null || sides.any((s) => s.isEmpty)) return null;

  final whole = parseFigureLine(
    rawText,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: frontEnd,
  );
  if (whole != null &&
      !whole.isCustom &&
      !(whole.note != null &&
          splitTopLevelOnWord(whole.note!, whileConnective) != null)) {
    return null;
  }

  final figures = <Figure>[];
  for (final side in sides) {
    final f = parseMeanwhileSide(
      side,
      taxonomy: taxonomy,
      scrub: scrub,
      frontEnd: frontEnd,
    );
    if (f == null) return null;
    figures.add(f);
  }
  return whileModifierContainer(
    figures,
    beats: beats,
    progression: progression,
  );
}

// --- "Walk forward" clause folds (#733) -------------------------------------

/// A clause that is EXACTLY `[<dancer set>] walk forward` — TCB's inbound
/// travel clause — carrying the dancer set the clause names, or `null` when it
/// names none. Wrapping it distinguishes "no subject stated" from "not a bare
/// walk-forward clause at all" (which [_bareWalkForwardClause] reports as a
/// null result).
class _WalkForwardClause {
  const _WalkForwardClause(this.who, [this.lead]);

  /// The canonical dancer-set token the clause names, or `null` for a bare
  /// `Walk forward` that names nobody.
  final String? who;

  /// The words before `walk forward`, as the source wrote them (scrubbed and
  /// lowercased), or `null` when there are none. A pass through keeps them in
  /// its note rather than the token [who] resolves them to, which may not
  /// read as words (`nextNeighbors` for `N2`).
  final String? lead;
}

/// Recognises a clause that is EXACTLY `[<dancer set>] walk forward`, on
/// already-SCRUBBED text (so gendered terms have become `role1`/`role2`).
///
/// Anchored at BOTH ends, which is what keeps the genuinely bare and the
/// qualified lines custom (#733 group 3): `walk forward one step`, `walk
/// forward slowly (step; step)`, `walk forward on slight left diagonal`, `walk
/// forward (out)`, `walk forward until right shoulders are adjacent` and
/// `walk forward or loop left` all carry text after the anchor and are
/// declined. Annotations are deliberately NOT stripped first — a `(…)` after
/// the anchor is content the fold cannot carry, so it must decline rather than
/// silently drop it.
///
/// The leading dancer phrase is bounded at `{0,40}` (mirroring `_forwardRe`):
/// anything longer is prose, not a dancer set. Import text is untrusted
/// (OWASP), and the bound applies inside the regex, before any scan of the
/// captured text.
_WalkForwardClause? _bareWalkForwardClause(String scrubbedClause) {
  final m = _bareWalkForwardRe.firstMatch(scrubbedClause);
  if (m == null) return null;
  final lead = m.group(1)!.trim();
  if (lead.isEmpty) return const _WalkForwardClause(null);
  // `resolveDancerSetPhrase` is strict — it resolves ONLY a phrase that names
  // exactly one dancer set and nothing else — so a bracketed qualifier
  // (`[Sides] Women walk forward`) or any other lead declines the fold.
  final who = resolveDancerSetPhrase(lead);
  return who == null ? null : _WalkForwardClause(who, lead.toLowerCase());
}

final RegExp _bareWalkForwardRe = RegExp(
  r'^(.{0,40}?)\bwalk\s+forward\b[\s.,;:!]*$',
  caseSensitive: false,
);

/// The wave-formation move a bare `walk forward` clause is ABSORBED into
/// (#733 group 1a).
///
/// Only the SINGULAR `form_a_long_wave`. Its `who` means "which dancers dance
/// IN to the long wave in the centre", which is exactly what the walk-forward
/// clause states, so the subject transfers with its meaning intact. The PLURAL
/// `form_long_waves.who` means something else entirely (the pair that faces
/// IN, per its `MoveDef`), so a transfer there would fabricate a facing; no
/// corpus line pairs a bare walk forward with the plural anyway.
const String _walkForwardAbsorbingMove = 'form_a_long_wave';

/// The formation move a bare `walk forward` clause is a PASS THROUGH into
/// (#733 group 1b).
const String _walkForwardPassThroughMove = 'form_short_waves';

/// Folds TCB's `[<dancer>] walk forward; form <formation>` pair into the
/// figures the taxonomy already models, or returns `null` to leave both clauses
/// to the ordinary per-clause path (where a bare walk forward is custom and the
/// whole line therefore stays custom).
///
/// Two readings, decided by what the FORMATION clause resolves to. (Per-shape
/// line counts, and the population they are measured over, live in the
/// `walk forward` census in `docs/research/callersbox.md` rather than here —
/// an inline count drifts silently the next time the mirror is re-pulled and
/// cannot state its own population filter.)
///
/// - **`form long wave in center` → absorb (group 1a).** Emit ONLY
///   the wave figure and DROP the travel clause. That is not data loss:
///   `form_a_long_wave.in` defaults to `true` and the renderer's entry for the
///   move reads "`<who>` dance in to a long wave in the center", so the
///   INBOUND TRAVEL is already in the target move's rendered text — a separate
///   travel figure would state it twice. The clause's `who` is TRANSFERRED onto
///   the wave (and `assumedSubject` cleared): every subject-bearing line in
///   this group states the role on the WALK clause and NONE on the wave
///   clause, while `form_a_long_wave.who` defaults to `role2s` — so absorbing
///   without the transfer would render every `Men walk forward …` line as a
///   women's figure.
/// - **`form wave of four with <dancer>` → pass through, then the wave (group
///   1b).** Walking forward into a wave of four with the dancer you
///   are NOT currently facing is a pass through; the wave clause already
///   structures on its own today, so the pair emits two figures. A bare
///   `pass_through()` is emitted and `where`/`shoulder` are deliberately NOT
///   written — both are the move's own taxonomy defaults, and writing them
///   would assert a direction and a shoulder the source never stated. A
///   subject the walk clause names (`Women walk forward; form wave of four
///   with N2`) is the pass through's note (`role2s walk forward`), NOT its
///   `who`: The Caller's Box uses it too unevenly to say who passes whom (the
///   maintainer's ruling, 2026-11-26, after reviewing real lines), and as the
///   note the line keeps its words, in the source's own spelling.
///
/// Declines (→ `null`, never a partial structuring) when the formation clause
/// does not structure, or structures to any other move (`turn alone`, `face
/// across`, `form interlocking long waves`, `form wave of two`, `form ring of
/// four`, …).
///
/// **Beats.** The pair consumes two clauses but the source states ONE combined
/// total, which by the file's Option A convention rides on the FIRST clause —
/// so [beats] is exactly the pair's budget. The absorbing reading puts it on
/// the single emitted wave; the pass-through reading puts it on the
/// `pass_through` (the first figure) and leaves the wave beats-absent. Either
/// way [deriveSections]' cumulative total is byte-identical to the whole-custom
/// line this replaces.
///
/// A 4-beat `pass_through` is outside the move's `goodBeats` (`[2]`) and raises
/// an `atypical_beats` WARNING. That is correct and expected — a 4-beat pass
/// through is a leisurely pass through — and warnings never force the custom
/// fallback. No beats param is fabricated to suppress it.
List<Figure>? _walkForwardIntoFormation(
  _WalkForwardClause walk,
  String formationClause, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
  required FigureFrontEnd frontEnd,
}) {
  try {
    final safeBeats = beats < 0 ? 0 : beats;
    Figure? parse(int clauseBeats) => parseFigureLine(
      formationClause,
      beats: clauseBeats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
      frontEnd: frontEnd,
    );

    // Classify on a beats-absent parse so the same call serves both readings;
    // the absorbing one re-parses with the budget so the figure it emits is
    // validated with its real beats.
    final probe = parse(0);
    if (probe == null || probe.isCustom) return null;

    if (probe.move == _walkForwardAbsorbingMove) {
      final wave = safeBeats > 0 ? parse(safeBeats) : probe;
      if (wave == null || wave.isCustom) return null;
      final who = walk.who;
      // Never clobber a `who` the wave clause itself stated (no corpus line
      // states one on both clauses; this is the same defensive rule the gate
      // annotation applies to `whom`).
      if (who == null || wave.params.containsKey('who')) return [wave];
      return [
        wave.copyWith(
          params: {...wave.params, 'who': who},
          assumedSubject: false,
        ),
      ];
    }

    if (probe.move == _walkForwardPassThroughMove) {
      final tax = taxonomy ?? contraTaxonomy;
      // A stated subject is the note, never `who` (see above), with its verb,
      // so the note does not read as the subject of the pass through.
      final lead = walk.lead;
      final passThrough = Figure(
        move: 'pass_through',
        params: {if (safeBeats > 0) 'beats': safeBeats},
        note: lead == null ? null : '$lead walk forward',
      );
      final hasError = tax
          .validateFigure(passThrough)
          .any((issue) => issue.severity == ValidationSeverity.error);
      if (hasError) return null;
      return [passThrough, probe];
    }

    return null;
  } catch (e, st) {
    rethrowRecognizerError(e, st);
    // Parse-never-fails: any unexpected shape leaves both clauses to the
    // caller's ordinary per-clause reading. An Error is a bug, not a shape:
    // it was rethrown above while assertions are on (#2998).
    return null;
  }
}

/// Whether [sep] occurs at bracket depth 0 in [t] (outside any `()`/`[]`). Used
/// to find genuine clause separators while ignoring separators inside CallersBox
/// annotations like a hey's `(PR;WL;NR;ML)` pass list. Exposed so the CallersBox
/// adapter's compound reader can share the single implementation.
bool hasTopLevelSeparator(String t, String sep) {
  var depth = 0;
  for (var i = 0; i < t.length; i++) {
    final c = t.codeUnitAt(i);
    if (c == 0x28 || c == 0x5B) {
      depth++;
    } else if (c == 0x29 || c == 0x5D) {
      if (depth > 0) depth--;
    } else if (depth == 0 && t.startsWith(sep, i)) {
      return true;
    }
  }
  return false;
}

/// Splits [t] on top-level (bracket-depth-0) occurrences of [sep], trimming each
/// piece. Empty pieces are RETAINED (not dropped) so the caller can detect a
/// malformed/degenerate separator run and decline to split rather than lose a
/// clause. `(…)`/`[…]` annotations are treated as opaque so their internal
/// separators never split a line.
List<String> _splitTopLevel(String t, String sep) {
  final out = <String>[];
  var depth = 0;
  var start = 0;
  for (var i = 0; i < t.length; i++) {
    final c = t.codeUnitAt(i);
    if (c == 0x28 || c == 0x5B) {
      depth++;
    } else if (c == 0x29 || c == 0x5D) {
      if (depth > 0) depth--;
    } else if (depth == 0 && t.startsWith(sep, i)) {
      out.add(t.substring(start, i));
      start = i + sep.length;
      i += sep.length - 1;
    }
  }
  out.add(t.substring(start));
  return out.map((s) => s.trim()).toList();
}

/// [_splitTopLevel] for other readers: Caller's Companion's comma split
/// (#1975).
List<String> splitTopLevel(String t, String sep) => _splitTopLevel(t, sep);

// --- Recognition-only annotation strip --------------------------------------

/// Drops `()`/`[]` parenthetical annotations for RECOGNITION only (TCB appends
/// shoulder/param notes like `(NR)` or `(W1-M2-W2-M1)`). Applied inside the
/// shared `_normalize` via [FigureFrontEnd.recognitionNormalize], so a structured
/// match does NOT retain the bracketed text while the custom fallback — which
/// runs on the un-normalized scrubbed text — still keeps its annotation verbatim.
String _stripAnnotations(String lowercased) =>
    blankBracketedAnnotations(lowercased);

/// TCB's recognition-only normalization: the shared `()`/`[]` annotation strip
/// ([_stripAnnotations]) plus one TCB-specific idiom.
///
/// TCB appends **`around the major set`** as a path descriptor on directed
/// promenade lines — `Neighbor promenade counterclockwise around the major set`
/// (dance id 64). It carries no param (the standard promenade already travels
/// the major set), so the shared `_promenade` recognizer would reject the line
/// for the leftover words and drop it to custom. Strip it for RECOGNITION only,
/// scoped to lines that actually mention `promenade` so the same descriptor on
/// another move — a courtesy-turn `face clockwise around the major set` clause,
/// which must stay custom — is untouched. The custom fallback runs on the
/// un-normalized scrubbed text, so an unrecognised promenade line still keeps
/// the phrase verbatim. This idiom is TCB-specific and deliberately lives in
/// the TCB dialect, not in the source-neutral shared recognizer.
String _tcbRecognitionNormalize(String lowercased) {
  final stripped = _stripAnnotations(lowercased);
  if (!_promenadeAnchor.hasMatch(stripped)) return stripped;
  return stripped.replaceAll(_promenadeMajorSetTail, ' ');
}

final RegExp _promenadeMajorSetTail = RegExp(
  r'\baround\s+the\s+major\s+set\b',
  caseSensitive: false,
);

// --- Cast: the `(past …)` count (taxonomy v40, #770) --------------------------

/// The Caller's Box's `(past twos; threes)` on a cast: the couples the cast goes
/// past, which the glossary's "Cast down" entry gives as its distance. The count
/// fills `places` and the text is kept as a note (the maintainer's call,
/// 2026-11-19), on top of whatever the rest of this front end makes of the line.
///
/// Read only when every item, separated by `;` or `and`, is one dancer or group
/// the notation uses ([_castPastItemRe]: `twos`, `N2`, `W1`, `N2 twos`,
/// `shadow S1`, …) or a number of couples (`top couple`, `top two couples`), so
/// the count is the number of places those items make (`(past ones and
/// threes)` is 2; read since the 2026-12-09 re-survey, with the maintainer's
/// go-ahead). Anything else keeps the line custom rather than guessing a count:
/// `(past twos, threes)`, `(past S; to partner)` (an endpoint, not a dancer
/// passed), `(past two role2s)` (dancers, not couples), a second `(past …)` in
/// the same clause, or a count that disagrees with one the line states (`cast
/// off 2 (past twos)`). A trailing `, inverting lines` is kept as the note.
///
/// The run is removed and the remainder read through every other
/// pre-recognizer of [tcbFigureFrontEnd], then the shared recognizers, so a
/// `[with N2]` beside it is noted exactly as on any other cast. The remainder
/// no longer carries the run, and this entry is skipped, so it cannot recurse.
///
/// It also reads a `(cw)`/`(ccw)` annotation on a cast as its shoulder (right
/// and left, as "cast clockwise" and "cast counterclockwise" are), so a stated
/// rotation is never overridden by the adapter's assumed one: `Men cast back
/// (cw) || Women go forward`.
///
/// Returns null (the normal path) for a line with neither, and for one whose
/// remainder is not a cast.
FigureMatch? _tcbCast(String scrubbed) {
  if (!_castWordRe.hasMatch(scrubbed)) return null;
  final inverting = _castInvertingRe.firstMatch(scrubbed);
  final line = inverting == null
      ? scrubbed
      : scrubbed.substring(0, inverting.start);
  final runs = _castPastRe.allMatches(line).take(2).toList();
  final spins = _castSpinRe.allMatches(line).take(2).toList();
  if (runs.isEmpty && spins.isEmpty && inverting == null) return null;

  // Remove the runs this reads, back to front so earlier offsets hold.
  final removed = [...runs.take(1), ...spins.take(1)]
    ..sort((a, b) => b.start.compareTo(a.start));
  var text = line;
  for (final run in removed) {
    text = '${text.substring(0, run.start)} ${text.substring(run.end)}';
  }
  text = text.replaceAll(_castWhitespaceRe, ' ').trim();
  FigureMatch? inner;
  for (final pre in tcbFigureFrontEnd.preRecognizers) {
    if (identical(pre, _tcbCast)) continue;
    inner = pre(text);
    if (inner != null) break;
  }
  inner ??= recognizeSharedFigureLine(
    text,
    recognitionNormalize: _tcbRecognitionNormalize,
  );
  if (inner == null) return null;
  if (inner.forceCustom) return inner;
  if (inner.moveId != 'cast') return null;

  final params = <String, Object?>{...inner.params};
  // A bare shoulder reads as a loop, 0 places (taxonomy v41), only when the
  // line says nothing more: a `(past …)` run, a `(cw)` or `, inverting
  // lines` says the cast travels, so an inferred 0 is dropped here and the
  // count stays the run's, or unstated (the agent's call). A stated loop
  // (`loop`, `0 places`) keeps its 0, and a run then disagrees with it.
  if (params['places'] == 0 && !_castStatedZeroRe.hasMatch(text)) {
    params.remove('places');
  }
  var note = inner.note;
  if (spins.isNotEmpty) {
    // `(cw)` is the right shoulder and `(ccw)` the left, as "cast clockwise"
    // and "cast counterclockwise" are. A second one, or one that disagrees
    // with a direction the line states, keeps the line custom.
    final spin = spins.first.group(1)!.toLowerCase();
    final shoulder = spin == 'cw' || spin == 'clockwise' ? 'right' : 'left';
    final stated = params['direction'];
    if (spins.length > 1 ||
        (stated != null &&
            stated != ParamVocab.unspecified &&
            stated != shoulder)) {
      return const FigureMatch.customFallback();
    }
    params['direction'] = shoulder;
  }
  if (runs.isNotEmpty) {
    final body = runs.first.group(1)!.trim();
    final items = body
        .split(_castPastSeparatorRe)
        .map((item) => item.trim())
        .toList();
    final counts = items.map(_castPastItemCount).toList();
    final stated = params['places'];
    final places = counts.every((c) => c != null)
        ? counts.fold<int>(0, (sum, c) => sum + c!)
        : null;
    if (runs.length > 1 ||
        items.length > 10 ||
        places == null ||
        (stated is int && stated != places)) {
      return const FigureMatch.customFallback();
    }
    params['places'] = places;
    note = combineFigureNotes(note, 'past $body');
  }
  if (inverting != null) {
    note = combineFigureNotes(note, inverting.group(1)!.trim());
  }
  return FigureMatch(
    'cast',
    params: params,
    note: note,
    assumedSubject: inner.assumedSubject,
  );
}

/// A cast line that states its 0 places: `loop` or `0 places` ([_tcbCast]).
final RegExp _castStatedZeroRe = RegExp(
  r'\bloop\b|\b0\s+places\b',
  caseSensitive: false,
);

// --- `N2 Men allemande …`: a neighbour number before a same-role pair -------

/// The Caller's Box's `N2 Men allemande left 3/4`: the two men (the larks)
/// allemande, and `N2` says which two, the ones from neighbouring hands fours.
///
/// Which set the number lands in depends on who does the figure *(user-ruled
/// 2026-11-26, replacing the 2026-11-24 ruling that kept `who: role1s` with
/// the number as a note; the neighbour set is preferred where it can be
/// used)*:
///
/// * Done **with a neighbour** — the rest of the line, read with the role as
///   its subject, has a counterpart param (`whom`, `who2`) naming the current
///   neighbours, as written or by default (`N2 Men roll away neighbor`, a
///   bare `N2 Men cross trails`): the role stays `who` and that param
///   becomes the numbered neighbours (`whom: nextNeighbors`). Any number
///   `N0`–`N5` reads this way (`N5` since taxonomy v41, #2907).
/// * The counterpart **already names neighbours** — a numbered set (`N2 Men
///   roll away prev neighbor`) or the current ones by number (`… N1`, `… N`,
///   `… neighbor 1`): the same set as the number is read as written; another
///   set means the number names the role, which, the role acting by itself,
///   is noted in the source's notation (`N2 role1s`). No note contradicts
///   the counterpart.
/// * **The two role1s or role2s do it together** (`N2 Men allemande left
///   3/4`): the move is one of [_togetherMoves], and no dancer param besides
///   `who` is set or given a default by its move or alias, even
///   `unspecified`: `who` is that
///   role among those neighbours (`nextRole1s`; `N0 Women …` is
///   `prevRole2s`), with no note. The token comes from [seriesDancerWords],
///   so only a number the vocabulary has a role token for (`N0`, `N2`) reads
///   this way.
/// * Anything else (`N1`, `N3`, `N4` alone; the role acting by itself, such
///   as `N2 Men turn alone`; a figure another dancer takes part in, such as a
///   bare `N2 Men roll away`, done with partners; or a
///   remainder whose re-read does not put the token in `who`) is read as
///   `Men allemande left 3/4 [with N3]`: `who: role1s`, with the number kept
///   as the note in the source's words (`with N3`).
///
/// Only a role pair (`role1s`, `role2s`) follows the number, and the number is
/// one the notation resolves (`N0`–`N5`; `N5` since taxonomy v41, #2907). `N2 same-role neighbor …` is not
/// read here: it stays custom, as `callersbox_subject_vocabulary_test` already
/// records (no ordinal same-role token). A line that already carries a square
/// bracket is left alone, so two brackets never meet, and a remainder no entry
/// or shared recognizer reads stays custom.
///
/// A remainder with its own `(…)` annotation also stays custom: the readers of
/// those annotations do not all keep a square bracket beside them, so the
/// number could be dropped, and some drop the annotation itself. Two are
/// exceptions, since their readers take the annotation off before the rest of
/// the line reaches this entry: an amount choice (`N2 Women allemande right (1
/// or 2)`, `_amountAlternativeAnnotation`, which adds the choice to the note
/// this entry returns) and a balance's hand (`N3 Men balance (RH)`,
/// [_balanceBesideHand]). On the fallback reading the result must still carry
/// the number as its note, or the line stays custom rather than losing it.
/// *(User-ruled 2026-11-27: a bare `N2 Men roll away`, done with partners,
/// keeps the note reading; a counterpart's default counts, so a bare `N2 Men cross
/// trails` is `who2: nextNeighbors`. Which numbers, declining annotated
/// remainders, and falling back rather than going custom when neither
/// reading applies: agent's call. User-ruled 2026-11-28: the role token only
/// when the pair does the figure together — see [_togetherMoves].)*
FigureMatch? _tcbNumberedRolePair(String scrubbed) {
  final m = _numberedRolePairRe.firstMatch(scrubbed);
  if (m == null || scrubbed.contains('[') || scrubbed.contains('(')) {
    return null;
  }
  return _readNumberedRolePair(m[1]!, m[2]!, m[3]!.trim());
}

/// The Caller's Box's `Men allemande left 3/4 [with N2]`: the same line as
/// `N2 Men allemande left 3/4`, so it is read exactly as
/// [_tcbNumberedRolePair] reads that one (`who: nextRole1s`) *(user-ruled
/// 2026-11-27)*. Only a role pair opens the line and only a lone `[with
/// N0]`–`[with N5]` closes it; a line with any other `[`, or a `(…)`, is
/// left to the other entries, as is any other subject (`Star right 3/4
/// [with N2]`).
FigureMatch? _tcbBracketedRolePair(String scrubbed) {
  final m = _bracketedRolePairRe.firstMatch(scrubbed);
  if (m == null) return null;
  final rest = m[2]!.trim();
  if (rest.contains('[') || rest.contains(']') || rest.contains('(')) {
    return null;
  }
  return _readNumberedRolePair(m[3]!, m[1]!, rest);
}

/// `role1s … [with N2]`: the pair (group 1), the rest of the line (group 2)
/// and the number (group 3).
final RegExp _bracketedRolePairRe = RegExp(
  r'^\s*(role1s|role2s)\s+(\S.{0,200}?)\s*\[\s*with\s+(n[0-5])\s*\]\s*$',
  caseSensitive: false,
);

/// The shared reading of [_tcbNumberedRolePair] and [_tcbBracketedRolePair]:
/// the neighbour [rawNumber] (`N2`) with the role [rawPair] and the rest of
/// the line [rest]. Each re-read skips both entries, so the fallback's own
/// bracket form never comes back here.
FigureMatch? _readNumberedRolePair(
  String rawNumber,
  String rawPair,
  String rest,
) {
  FigureMatch? read(String text) => _tcbReadWithout(
    text,
    _tcbNumberedRolePair,
    alsoSkip: _tcbBracketedRolePair,
  );
  final number = rawNumber.toUpperCase();
  final numbered = resolveDancerSetPhrase(number);
  if (numbered == null) return null;
  final pair = rawPair.toLowerCase();
  // The figure is done with a neighbour (`N2 Men roll away neighbor`): the
  // number names which neighbours, and the role stays the subject.
  final withNeighbor = read('$pair $rest');
  // An explicit `N1` (or `N`, `neighbor 1`) already names its neighbours, so
  // it is not rewritten.
  if (withNeighbor != null &&
      !withNeighbor.forceCustom &&
      withNeighbor.params['who'] == pair &&
      !_explicitN1Re.hasMatch(rest)) {
    final numberedNeighbor = _withNumberedNeighbors(withNeighbor, numbered);
    if (numberedNeighbor != null) return numberedNeighbor;
  }
  // The rest already names the counterpart's neighbours (`N2 Men roll away
  // next neighbor`, `… prev neighbor`, `… N1`). The same set says the number
  // twice, so the line is read as written; another set cannot be the one the
  // number names, so the number names the role. A figure with a counterpart
  // is never one a same-role pair does together (no move in [_togetherMoves]
  // has one), so the role token never applies: the note names the role in
  // the source's own notation (`N2 role1s`), and no `with …` note
  // contradicts the counterpart. *(Agent's call, on the maintainer's
  // 2026-11-27 ask to fix the contradiction.)*
  final named =
      withNeighbor == null ||
          withNeighbor.forceCustom ||
          withNeighbor.params['who'] != pair
      ? null
      : _namedCounterpart(
          withNeighbor,
          explicitCurrent: _explicitN1Re.hasMatch(rest),
        );
  if (withNeighbor != null && named != null) {
    if (named.value == numbered) return withNeighbor;
    return _withLeadingNote(withNeighbor, '$number $pair');
  }
  if (_numberedRoleToken(numbered, pair) case (final ordinal, final token)) {
    final inner = read('$ordinal $pair $rest');
    if (inner != null &&
        !inner.forceCustom &&
        inner.params['who'] == token &&
        !_namesAnotherDancer(inner) &&
        _doneTogether(inner)) {
      return inner;
    }
  }
  final inner = read('$pair $rest [with $number]');
  if (inner == null || inner.forceCustom) return inner;
  // The number must survive as the note, as written (`with N2`, which the
  // bracket notes keep) or canonical (`with nextNeighbors`).
  final note = inner.note?.toLowerCase() ?? '';
  if (!note.contains('with $numbered'.toLowerCase()) &&
      !note.contains('with ${number.toLowerCase()}')) {
    return null;
  }
  return inner;
}

/// The moves in which the two dancers `who` names do something **together**,
/// meeting each other: only then does the role token name *which* pair meets
/// (`N2 Men allemande` is the next larks, `nextRole1s`). When the role acts by
/// itself (`N2 Men turn alone`, `… shift left`, `N0 Women form long wave`,
/// `… box circulate`) it is all the larks or robins acting, which pair does
/// not matter, and the line reads as the role with the number kept as the
/// note *(user-ruled 2026-11-28, replacing the 2026-11-27 ruling that a solo
/// move takes the token)*. Aliases count as their target (`see_saw` is a
/// `do_si_do`).
///
/// The list was the agent's proposal and the maintainer reviewed it move by
/// move on 2026-12-01: box circulate is the role acting by itself ("all
/// dancers of a role cross the set or loop, this is a corporate figure"), and
/// zig zag and contra corners are together, which the agent had proposed the
/// other way. Every other entry, and every move left off, is the proposal as
/// the maintainer reviewed it without change. This dialect reaches zig zag
/// through `weave the line` and contra corners through `turn contra corners`,
/// so `N2 Men weave the line` reads as `nextRole1s`.
const Set<String> _togetherMoves = {
  'swing',
  'allemande',
  'two_hand_turn',
  'do_si_do',
  'shoulder_round',
  'box_the_gnat',
  'pull_by',
  'pass_through',
  'chain',
  'california_twirl',
  // Taxonomy: star through mirrors california twirl; the `who` pair meets.
  'star_through',
  'balance',
  'zig_zag',
  'contra_corners',
};

/// Whether [match]'s move is one of [_togetherMoves], through its alias.
bool _doneTogether(FigureMatch match) => _togetherMoves.contains(
  contraTaxonomy.aliases[match.moveId]?.targetMove ?? match.moveId,
);

/// The one counterpart param ([_counterpartParams]) of [match] that names a
/// neighbour set the line wrote out, as (param, set), or `null`: a numbered
/// set (`prevNeighbors`), or the current `neighbors` when [explicitCurrent]
/// says the line named them by number (`N1`, `N`, `neighbor 1`).
MapEntry<String, String>? _namedCounterpart(
  FigureMatch match, {
  required bool explicitCurrent,
}) {
  final named = {
    ...?seriesDancerWords['neighbor']?.values,
    if (explicitCurrent) 'neighbors',
  };
  final found = [
    for (final key in _counterpartParams)
      if (match.params[key] case final String value when named.contains(value))
        MapEntry(key, value),
  ];
  return found.length == 1 ? found.single : null;
}

/// The params that name who a figure is done **with** (`roll away whom`,
/// `cross trails who2`). Only these take a numbered neighbour set: a
/// promenade's `destination` is a place, not a dancer the figure is done
/// with. *(Agent's call: the list is the counterpart params, not every
/// dancer param that accepts the set.)*
const Set<String> _counterpartParams = {'whom', 'who2'};

/// [match] with its one counterpart param ([_counterpartParams]) that holds
/// the current `neighbors` set changed to [numbered] (`nextNeighbors`), or
/// `null` when no such param holds it or that param does not take
/// [numbered].
FigureMatch? _withNumberedNeighbors(FigureMatch match, String numbered) {
  final specs = contraTaxonomy.resolve(match.moveId)?.params ?? const {};
  final keys = [
    for (final key in _counterpartParams)
      if (specs[key] != null && _effective(match, key) == 'neighbors') key,
  ];
  if (keys.length != 1 || !(specs[keys.single]!.validate(numbered))) {
    return null;
  }
  return FigureMatch(
    match.moveId,
    params: {...match.params, keys.single: numbered},
    note: match.note,
    assumedSubject: match.assumedSubject,
  );
}

/// [key]'s value on [match]: as the line set it, else as its alias pins or
/// defaults it (`hand_cast` is a `gate`), else as its move defaults it.
Object? _effective(FigureMatch match, String key) {
  final alias = contraTaxonomy.aliases[match.moveId];
  return match.params[key] ??
      alias?.pinnedParams[key] ??
      alias?.defaultParams[key] ??
      contraTaxonomy.resolve(match.moveId)?.params[key]?.defaultValue;
}

/// Whether [match] has another dancer than its `who` take part: a dancer
/// param besides `who` that the line set, or that its alias or move gives a
/// value (a bare `roll away` is done with partners; even an `unspecified`
/// default counts, since the move names that dancer). Then the figure is not
/// only the two role1s or role2s, so the role token does not apply. A
/// `destination` is not such a dancer: it is who the figure ends up facing,
/// not one it is done with (zig zag's, taxonomy v41, #2705, as
/// [_counterpartParams] says of a promenade's).
///
/// A mirror figure's `center` (v41) counts only when the line states it: its
/// `unspecified` default names no dancer of a figure that is not a mirror.
bool _namesAnotherDancer(FigureMatch match) {
  final def = contraTaxonomy.resolve(match.moveId);
  final specs = def?.params ?? const {};
  for (final MapEntry(key: key, value: spec) in specs.entries) {
    if (key == 'who' || key == 'destination') continue;
    if (key == mirrorCenterParam && mirrorSideParams.containsKey(def?.id)) {
      if (match.params[key] != null) return true;
      continue;
    }
    if (spec.kind != ParamKind.dancerSet && spec.kind != ParamKind.dancerPair) {
      continue;
    }
    if (_effective(match, key) != null) return true;
  }
  return false;
}

/// The current neighbours named by code (`N`, `N1`) or as `neighbor 1` in the
/// rest of the line: explicit, so not rewritten to the numbered set.
final RegExp _explicitN1Re = RegExp(
  r'\bn1?\b|\bneighbou?rs?\s*1\b',
  caseSensitive: false,
);

/// The ordinal word and role token [seriesDancerWords] gives the role [pair]
/// among the neighbours [numbered] names (`nextNeighbors`, `role1s` →
/// `next`, `nextRole1s`), or `null` when it has none.
(String, String)? _numberedRoleToken(String numbered, String pair) {
  final byOrdinal = seriesDancerWords['neighbor'] ?? const {};
  for (final MapEntry(key: ordinal, value: neighbors) in byOrdinal.entries) {
    if (neighbors != numbered) continue;
    final token = seriesDancerWords[pair]?[ordinal];
    if (token != null) return (ordinal, token);
  }
  return null;
}

/// `N2 role1s …`: the number (group 1), the pair (group 2) and the rest of
/// the line (group 3).
final RegExp _numberedRolePairRe = RegExp(
  r'^\s*(n[0-5])\s+(role1s|role2s)\s+(\S.{0,200})$',
  caseSensitive: false,
);

// --- `Hey 1/8 (WR)`, `As couples, … do si do`, `… Jersey twirl` -------------

/// [match] with [note] placed before any note it already carries.
FigureMatch _withLeadingNote(FigureMatch match, String note) => FigureMatch(
  match.moveId,
  params: match.params,
  note: combineFigureNotes(note, match.note),
  assumedSubject: match.assumedSubject,
);

/// The Caller's Box's `Hey 1/8 (WR)`: an eighth of a hey is one pass by, so
/// `(WR)` is the robins passing by the right shoulder *(user-ruled
/// 2026-11-24)*. It is read as `pass_by` with that pair and shoulder, and the
/// note `1/8 hey` keeps the caller's word.
///
/// Only a single cell the hey decoder can read is accepted. A `~` (the
/// progression mark) or a second cell leaves the line custom *(which cells
/// are accepted: agent's call)*. Two annotations a [_hey] line also takes are
/// read: a trailing `(along the set)`, `(across the set)` or `(across the
/// hall)` is the pass by's `where` (maintainer's ruling for a hey, 2026-12-10
/// survey row 6), and a `[with N2]` bracket naming dancers is kept as the
/// note, as on any hey *(applying both to the eighth hey: agent's call)*. Any
/// other annotation leaves the line custom.
FigureMatch? _eighthHey(String scrubbed) {
  var line = scrubbed.trim().toLowerCase();
  String? bracketNote;
  final bracket = _heyTrailingBracketRe.firstMatch(line);
  if (bracket != null) {
    final body = bracket[2]!.trim();
    final relation = _squareBracketRelationRe.firstMatch(body);
    if (relation == null || resolveDancerSetPhrase(relation[2]!) == null) {
      return null;
    }
    bracketNote = _canonicalSquareBracketNote(body);
    line = bracket[1]!.trim();
  }
  final stated = _heyTrailingWhere(line);
  if (stated != null) line = stated.rest;
  final m = _eighthHeyRe.firstMatch(line);
  if (m == null) return null;
  final who = _heyPassPeople(m[1]!);
  if (who == null) return null;
  return FigureMatch(
    'pass_by',
    params: {
      'who': who,
      'shoulder': m[2]! == 'r' ? 'right' : 'left',
      'where': ?stated?.where,
    },
    note: combineFigureNotes('1/8 hey', bracketNote),
  );
}

final RegExp _eighthHeyRe = RegExp(
  r'^hey\s+1/8\s*\(\s*([a-z0-9]{1,4}?)([rl])\s*\)$',
  caseSensitive: false,
);

/// The Caller's Box's `As couples, neighbor do si do`: each couple does a
/// do si do around the other couple. Every dancer ends where the same do si do
/// danced alone would leave them, so it is read as that do si do with the
/// note `as couples` *(user-ruled 2026-11-24)*. This recognizer declines when
/// the rest of the line does not read as a `do_si_do`; the line is then left
/// to [_tcbFormationPrefix], which keeps `as couples` as a note on a move with
/// no formation param and leaves the held moves (balance, balance the ring,
/// star, circle) custom.
FigureMatch? _asCouplesDoSiDo(String scrubbed) {
  final m = _asCouplesRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final inner = _tcbReadWithout(m[1]!, _asCouplesDoSiDo);
  if (inner == null || inner.forceCustom || inner.moveId != 'do_si_do') {
    return null;
  }
  return _withLeadingNote(inner, 'as couples');
}

final RegExp _asCouplesRe = RegExp(
  r'^as\s+couples,\s+(\S.{0,200})$',
  caseSensitive: false,
);

// --- T6 batch D: either-or, `Modified`, formation prefixes, trailing clauses -
//
// The Caller's Box lines of the 2026-12-10 survey's trailing-clause family
// (P11). Each reader here says who decided its reading. The four that rewrite
// a line (`_tcbModified`, `_tcbFormationPrefix`, `_tcbCentreWaveOfRole`,
// `_tcbTriangleRightLeftThrough`) first read the whole line through every
// other entry and keep that reading when there is one, so they only ever
// claim a line that would otherwise stay custom. `_tcbEitherOr` is not one
// of them: it is listed first and claims a `//` line before the others,
// reading its first alternative through them. The `;` tail notes,
// [balanceWhileMeanwhile] and [grandRightAndLeftWithFacingTail] each need a
// clause or side that does not read on its own, so they too only read lines
// that stayed custom before.
//
// Where a batch D note goes among a figure's notes: each reader puts its note
// before the notes of the reading it wraps. The batch D readers claim a line
// only after every other entry declines it, so another reader that claims
// the line wraps them and its note comes first (`Partner modified Jersey
// twirl` is `Jersey twirl; modified`). Between two of them the one listed
// first claims the line (`modified; in lines of three`). They are also switched off by
// [parseTcbFigureLineWithoutQualifierNotes], which the Caller's Box importer's
// compound reader uses to tell a named compound's parent that reads only
// through one of them, so a block whose children all read stays the titled
// sequence it was.

/// Zone key that switches the batch D qualifier readers off: see
/// [parseTcbFigureLineWithoutQualifierNotes].
final Object _qualifierNotesOffKey = Object();

bool get _qualifierNotesOff => Zone.current[_qualifierNotesOffKey] == true;

/// [parseFigureLine] through [tcbFigureFrontEnd] with the batch D readers
/// that read a line by keeping a qualifier as its note (`A // B`,
/// `Modified …`, a formation prefix, `form long wave of <role> in center`,
/// `Right and left through in a triangle`) switched off: how the line read
/// before them. The Caller's Box importer's compound reader uses it so a
/// parent such as `Modified right and left through with partner:` whose
/// children all read stays the sequence titled with its name, as before,
/// rather than becoming one right and left through with the children in its
/// note *(agent's call, 2026-12-11: the alternative, the known-parent
/// collapse, would drop the structured steps of 141 blocks)*.
Figure? parseTcbFigureLineWithoutQualifierNotes(String text, {int beats = 0}) =>
    runZoned(
      () => parseFigureLine(text, beats: beats, frontEnd: tcbFigureFrontEnd),
      zoneValues: {_qualifierNotesOffKey: true},
    );

/// [parseFigureLines] through [tcbFigureFrontEnd] with the batch D qualifier
/// readings off, as [parseTcbFigureLineWithoutQualifierNotes]: how a `;` line
/// read before them. The Caller's Box importer uses it to find a line whose
/// centre wave only these readings structure.
List<Figure> parseTcbFigureLinesWithoutQualifierNotes(
  String text, {
  int beats = 0,
}) => runZoned(
  () => parseFigureLines(
    text,
    beats: beats,
    frontEnd: tcbFigureFrontEnd,
    laterClausesShareLineCount: true,
  ),
  zoneValues: {_qualifierNotesOffKey: true},
);

/// Runs the batch D rewriting reader [read] on [scrubbed]: first the reading
/// of the whole line by every other TCB entry and the shared grammar, which
/// is returned when there is one (or an entry vetoes the line), so the reader
/// never changes a line something else already reads; else [read]'s own.
///
/// An entry that re-reads the same text through every entry
/// (`_tcbDiagonalPrefix` checks its whole line that way) would come back
/// here with that text, and two of these readers would call each other on it
/// without end, so a batch D reader already at work on [scrubbed] declines
/// it ([_qualifierReadsInProgress]).
FigureMatch? _qualifierReading(
  String scrubbed,
  FigureMatch? Function(String) self,
  FigureMatch? Function() read,
) {
  if (!_qualifierReadsInProgress.add(scrubbed)) return null;
  try {
    return _tcbReadWithout(scrubbed, self) ?? read();
  } finally {
    _qualifierReadsInProgress.remove(scrubbed);
  }
}

/// The lines a batch D rewriting reader is at work on: see
/// [_qualifierReading]. Parsing is synchronous, so this holds only the
/// current call chain's lines.
final Set<String> _qualifierReadsInProgress = {};

/// The Caller's Box's `A // B (dancer's choice)`: `//` is its either-or
/// (research/callersbox.md). The maintainer's ruling on the 2026-12-10
/// survey: "Read the first, second as a note" (the maintainer recorded that
/// this was not the agent's recommendation). The first alternative is read
/// through every other entry here and the shared grammar, and the rest is its
/// note, `or <B>` (`or <B> or <C>` for more), in the source's words with any
/// `(dancer's choice)` they carry *(the `or` wording: agent's call; keeping
/// the `//` was the alternative, rejected as notation a reader outside the
/// Caller's Box would not know)*.
///
/// Applied to every move, as the coordinator asked (turn alone, box the gnat
/// and circle carry it too), but only when the first alternative reads
/// cleanly: structured, with no note of its own *(agent's call: "cleanly" is
/// the fan-out's clean tier, so `Partner swing (in center) // …` and a rounded
/// `5/8` stay custom rather than stack two notes)*. A first alternative that
/// does not read (`Person one and person five …`, `P-1 partner …`, a hey pass
/// list with a `?` code) leaves the line custom. It is switched off for a
/// whole line whose `//` shares it with a `;`, `||` or `while` clause
/// ([_eitherOrSpansClauses]: `A // B || C // D`, `Partner swing // Neighbor
/// swing; face across`), so no clause or side of such a line reads by it.
/// It also declines more than [_maxEitherOrAlternatives] alternatives, an
/// empty one, a later one that opens with a bracket, and a note longer than
/// [kMaxClauseNote]. A line it declines reads exactly as it did before this
/// reader: every other entry reads it with this one switched off, and it
/// stays custom when none does. The Caller's Box importer folds no either-or
/// figure into a line beside it, nor any line a fold would consume with it
/// (`CallersBoxAdapter`).
FigureMatch? _tcbEitherOr(String scrubbed) {
  if (_qualifierNotesOff || Zone.current[_eitherOrOffKey] == true) {
    return null;
  }
  if (!hasTopLevelSeparator(scrubbed, '//')) return null;
  final read = _readEitherOr(scrubbed);
  if (read != null) return read;
  // Declined: the line reads as it did before this reader, with no entry
  // reading a `//` line inside another's rewrite of it (`N1 role2s … //
  // N1 role2s …` is rewritten whole by `_tcbNumberedRolePair`, which would
  // then hand this reader a line whose first alternative lost its `N1`).
  return runZoned(
        () => _tcbReadWithout(scrubbed, _tcbEitherOr),
        zoneValues: {_eitherOrOffKey: true},
      ) ??
      const FigureMatch.customFallback();
}

/// [_tcbEitherOr]'s reading, or `null` when it declines.
FigureMatch? _readEitherOr(String scrubbed) {
  if (hasTopLevelSeparator(scrubbed, ';') ||
      hasTopLevelSeparator(scrubbed, '||')) {
    return null;
  }
  final alternatives = _splitTopLevel(scrubbed, '//');
  if (alternatives.length < 2 ||
      alternatives.length > _maxEitherOrAlternatives ||
      alternatives.any((a) => a.isEmpty) ||
      // A later alternative that is only a bracket (`go down the hall
      // (M1-W2-M2-W1) // (M1-W1-M2-W2)`) is another order of the same
      // figure, not another figure.
      alternatives.skip(1).any((a) => !_opensWithLetter.hasMatch(a))) {
    return null;
  }
  // A group's note on the first alternative would decline the line, so a
  // balance in a shape is read here as it was before [_tcbBalanceShapeGroups].
  // One with a hand annotation keeps its note, and so stays text.
  final first = _tcbReadWithout(
    alternatives.first,
    _tcbEitherOr,
    alsoSkip: _tcbBalanceShapeGroups,
  );
  if (first == null || first.forceCustom || first.note != null) return null;
  final note = 'or ${alternatives.skip(1).join(' or ')}';
  if (note.length > kMaxClauseNote) return null;
  return _withAnnotationNote(first, note);
}

/// Zone key that switches [_tcbEitherOr] off while it reads a line it
/// declined the way the line read before it.
final Object _eitherOrOffKey = Object();

/// Whether [rawText] is a Caller's Box line whose top-level `//` shares the
/// line with clauses another reader splits it into (`;`, `||`, `while`). Its
/// alternatives' scope is then unclear (`A // B || C // D` does not mean the
/// first alternatives danced together; in `A // B; face across` the facing
/// may belong to either), so the line is read with [_tcbEitherOr] off, as it
/// read before that reader *(agent's call, from a review, 2026-12-11)*.
bool _eitherOrSpansClauses(String rawText, FigureFrontEnd frontEnd) =>
    identical(frontEnd, tcbFigureFrontEnd) &&
    Zone.current[_eitherOrOffKey] != true &&
    hasTopLevelSeparator(rawText, '//');

final RegExp _opensWithLetter = RegExp('^[A-Za-z]');

/// Bound on the alternatives of one `//` line (OWASP: untrusted import text).
/// The corpus's longest has four.
const int _maxEitherOrAlternatives = 4;

/// The Caller's Box's `Modified <move>` (`Modified role2s chain`, `Partner
/// modified right shoulder round`, `Ones modified turn contra corners`): the
/// maintainer's ruling 2 on the 2026-12-10 survey, "'Modified' on any move
/// … becomes a note, as on contra corners". The line is read without the one
/// word `modified` through every other entry here, and `modified` goes before
/// the notes of that reading (the batch D section comment says where it goes
/// when another reader claims the line). A line with the word twice, or one marked `(continued)` (the second
/// half of a modified contra corners split across phrases, which as a figure
/// of its own would state a second contra corners), stays as it read before
/// (the `(continued)` exclusion: the maintainer, 2026-12-12). So does a line whose
/// `modified` is not followed by a word (`Hey modified (WR;PL;MR;NL)`, not
/// corpus wording), where the word qualifies nothing the line goes on to name
/// *(agent's call; the rejected alternative read it as a note wherever it
/// stands)*. The hey already read its own `Modified` (batch A) and keeps that
/// reading.
FigureMatch? _tcbModified(String scrubbed) {
  if (_qualifierNotesOff) return null;
  final hits = _modifiedWordRe.allMatches(scrubbed).take(2).toList();
  if (hits.length != 1 || _continuedRe.hasMatch(scrubbed)) return null;
  final hit = hits.single;
  if (!_wordFollowsRe.hasMatch(scrubbed.substring(hit.end))) return null;
  return _qualifierReading(scrubbed, _tcbModified, () {
    final rest =
        '${scrubbed.substring(0, hit.start)} ${scrubbed.substring(hit.end)}'
            .replaceAll(_castWhitespaceRe, ' ')
            .trim();
    if (rest.isEmpty) return null;
    final inner = _tcbReadWithout(rest, _tcbModified);
    if (inner == null || inner.forceCustom) return null;
    return _withLeadingNote(inner, 'modified');
  });
}

final RegExp _modifiedWordRe = RegExp(r'\bmodified\b', caseSensitive: false);
final RegExp _continuedRe = RegExp(r'\bcontinued\b', caseSensitive: false);
final RegExp _wordFollowsRe = RegExp(r'^\s+[A-Za-z]');

/// The Caller's Box's formation prefix on a move that takes no formation
/// (`In lines of three, neighbor do si do`, `As couples, partner right
/// shoulder round`): the maintainer's ruling 1 on the 2026-12-10 survey, "keep
/// it as a note on the move". The rest of the line is read through every other
/// entry here, and the prefix, lower-cased, goes before the notes of that
/// reading (see the batch D section comment).
///
/// The prefixes are [_formationPrefixRe]'s, the group formations the corpus
/// writes before a comma *(which phrases count as a formation: agent's call; a
/// diagonal, `with <dancer>` and `In columns across the hall` are not among
/// them, and `In columns across the hall, grand right and left` keeps its own
/// reading)*. A move that takes a `formation` (forward and back) is left to
/// [_tcbGroupForwardAndBack], and so are [_formationPrefixHeldMoves], whose
/// shape with a group no param holds. A balance's `formation` (taxonomy v41,
/// #2809) names the whole set's shape, which a group is not, so a prefixed
/// balance stays custom on that test: its prefixes name lines and rings of a
/// size, which no balance formation is. `In long lines, balance`, which is
/// one, is not read here but by the shared grammar: its balance reader takes
/// the word `balance` wherever it stands, which leaves the app's own phrase
/// `in long lines`. A star's or circle's shape has no
/// issue, since taxonomy v41 gave a `custom` formation only to forward and
/// back (#2808) and a balance (#2809) *(agent's call: noting the shape there would settle what a
/// taxonomy change is open to decide)*.
FigureMatch? _tcbFormationPrefix(String scrubbed) {
  if (_qualifierNotesOff) return null;
  final m = _formationPrefixRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  return _qualifierReading(scrubbed, _tcbFormationPrefix, () {
    final inner = _tcbReadWithout(m[2]!, _tcbFormationPrefix);
    if (inner == null || inner.forceCustom) return null;
    final def = contraTaxonomy.resolve(inner.moveId);
    if (def == null ||
        def.params.containsKey('formation') ||
        _formationPrefixHeldMoves.contains(def.id) ||
        _formationPrefixHallMoves.contains(def.id)) {
      return null;
    }
    return _withLeadingNote(
      inner,
      m[1]!.toLowerCase().replaceAll(_castWhitespaceRe, ' '),
    );
  });
}

/// Group 1 the formation prefix, group 2 the rest of the line. Anchored and
/// bounded.
final RegExp _formationPrefixRe = RegExp(
  r'^(in\s+(?:a\s+)?lines?\s+of\s+(?:two|three|four|five|six|seven|eight)'
  r'|in\s+long\s+lines|in\s+(?:a\s+)?wave\s+of\s+four'
  r'|in\s+a\s+two-faced\s+line|in\s+(?:a\s+)?big\s+ring|in\s+two\s+big\s+rings'
  r'|in\s+a\s+ring(?:\s+of\s+(?:three|four|five|six|eight))?'
  r'|as\s+couples|as\s+a\s+couple|as\s+twosomes|as\s+threesomes'
  r'|as\s+long\s+lines),\s+(\S.{0,200})$',
  caseSensitive: false,
);

/// Moves [_tcbFormationPrefix] leaves alone: no param holds their shape with
/// a group (a star's or circle's has no issue). `balance` takes a `formation`
/// since taxonomy v41 (#2809), and `balance_the_ring` resolves to it, so the
/// `formation` test already leaves both alone; they stay listed so that
/// holds whichever test is changed.
const Set<String> _formationPrefixHeldMoves = {
  'balance',
  'balance_the_ring',
  'star',
  'circle',
};

/// Moves [_tcbFormationPrefix] leaves alone. `In a line of four, go down the
/// hall` already reads, without its prefix, which the maintainer confirmed
/// on 2026-12-11 ("Just drop the 'In a line of four' - it's understood and
/// standard for contra dance"). The other hall prefixes (`In a line of two`,
/// `In a line of three`, about 100 lines) stay custom, as before *(the
/// coordinator's call on that ruling's scope; reading them here would fold
/// the next line's ender into the hall differently)*.
const Set<String> _formationPrefixHallMoves = {'down_the_hall', 'up_the_hall'};

/// The Caller's Box's `form long wave of women in center`: the centre wave
/// those dancers form, read as `<role> form long wave in center` reads
/// (`form_a_long_wave` with that `who`), so `Hands-across star right 5/8;
/// form long wave of women in center` is the star and the women's wave *(the
/// coordinator's proposed reading for the star and do si do tails, which the
/// maintainer let stand; the rewrite is the agent's call)*. A role, `ones` or
/// `twos` only; anything after `center` (`…, holding left hands`) keeps the
/// clause custom.
FigureMatch? _tcbCentreWaveOfRole(String scrubbed) {
  if (_qualifierNotesOff) return null;
  final m = _centreWaveOfRoleRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  return _qualifierReading(scrubbed, _tcbCentreWaveOfRole, () {
    final inner = _tcbReadWithout(
      '${m[1]!.toLowerCase()} form long wave in center',
      _tcbCentreWaveOfRole,
    );
    if (inner == null ||
        inner.forceCustom ||
        inner.moveId != 'form_a_long_wave' ||
        inner.note != null) {
      return null;
    }
    return inner;
  });
}

final RegExp _centreWaveOfRoleRe = RegExp(
  r'^form\s+(?:a\s+)?long\s+wave\s+of\s+(role1s|role2s|ones|twos)\s+in\s+(?:the\s+)?center$',
  caseSensitive: false,
);

/// The Caller's Box's `Right and left through in a triangle (pull right by
/// current corner; courtesy turn next)`: a right and left through, the rest
/// of the line its note in the source's words (row 38 (c), the coordinator's
/// proposal, not objected to). Only `in a triangle`, with at most one
/// parenthetical after it.
FigureMatch? _tcbTriangleRightLeftThrough(String scrubbed) {
  if (_qualifierNotesOff) return null;
  final m = _triangleRightLeftThroughRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  return _qualifierReading(scrubbed, _tcbTriangleRightLeftThrough, () {
    final inner = _tcbReadWithout(
      'right and left through',
      _tcbTriangleRightLeftThrough,
    );
    if (inner == null ||
        inner.forceCustom ||
        inner.moveId != 'right_left_through') {
      return null;
    }
    return _withAnnotationNote(inner, m[1]!.trim());
  });
}

/// Group 1 the qualifier: `in a triangle` and at most one `(…)`.
final RegExp _triangleRightLeftThroughRe = RegExp(
  r'^right\s+and\s+left\s+through\s+(in\s+a\s+triangle(?:\s*\([^()]{1,120}\))?)$',
  caseSensitive: false,
);

// --- Five Caller's Box wordings the shared grammar did not read --------------
//
// Each was measured on the full-permission Caller's Box corpus (11,499 dances,
// 2026-12-08) as a line shape whose move and values the contra taxonomy
// already holds, so reading it needs no taxonomy change. Which wordings to take
// and the readings below are the agent's call in the session that wrote them;
// each says what it leaves custom and why.

/// The Caller's Box's `In lines of three, go forward and back`: a forward and
/// back in a named formation, `forward_and_back.formation` (taxonomy v39). The
/// shared grammar reads only long lines going forward and back, so every other
/// formation the corpus writes stayed custom, and so did every line that goes
/// forward without coming back.
///
/// The leading phrase must be one of [_tcbForwardAndBackFormations] or a sized
/// ring (`In a ring of six`), and the rest exactly `[go] forward [and back]`;
/// any other word keeps the line custom. `[go] forward` alone is the figure
/// with `goBack: false`, as the app shows it ("in a ring forward"). A sized
/// ring is `inARing`, with `ring of six` kept as the note: no param holds a
/// ring's size, and the note keeps it. Trailing `(…)`/`[…]` annotations
/// (`(along the set)`, `(facing neighbor)`, `[with square #2]`) are kept as the
/// note in the source's words, as [_proseAnnotation] keeps them elsewhere.
///
/// Long lines going forward and back is left to the shared grammar, which
/// already reads it as `long_lines`; going forward only, it is read here, under
/// the same `long_lines` id with `goBack: false`.
///
/// `In a line of three` is `linesOfThree` (a scatter mixer's groups of three),
/// `In lines of four at sides` is `inLinesAtSides`, and a quoted `"heads"` is
/// read as heads. `with two-step` is kept as the note, as `(two-step)` is, and
/// on long lines going forward and back the line is read here for it.
///
/// A shape no token names, or a subject in place of a formation, is the
/// `custom` formation (taxonomy v41, #2808) with the phrase as its words
/// ([_tcbCustomFormationRe] lists which): `In lines of eight`, `In diagonal
/// lines of four`, `In a double square`, `In two big rings`, `Ones go forward
/// and back`, `Top and bottom couple go forward and back`, `Individually, …`.
/// The words are the phrase as written, its first letter lowercased as the
/// app shows a formation ("in lines of eight forward & back"). One custom
/// formation stands for all of them, rather than a token or a `who` param
/// each (the maintainer's ruling, 2026-12-12, recorded in the description of
/// the PR that adds it). A role is stored as the scrub writes it (`role1s`
/// for `Men`), as custom text stores it, and shown in the dialect's words.
///
/// Left custom on purpose: a phrase [_tcbCustomFormationRe] does not list
/// (`In a ring of 6`, `Partners go forward`), so a line that is not a forward
/// and back is not read as one, and every `… while …` line as a whole, which
/// [modifierFromWhile] and the meanwhile readers split. Each side they split
/// off is read here too ([forwardAndBackSideFrontEnd], [parseMeanwhileSide]),
/// whatever front end read the line.
FigureMatch? _tcbGroupForwardAndBack(String scrubbed) {
  final m = _tcbGroupForwardAndBackRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final phrase = m[1]!
      .toLowerCase()
      .replaceAll('"', '')
      .replaceAll(_castWhitespaceRe, ' ');
  final goBack = m[2] != null;
  final twoStep = m[3] != null;
  final ring = _tcbSizedRingRe.firstMatch(phrase);
  final formation = ring != null
      ? 'inARing'
      : _tcbForwardAndBackFormations[phrase] ??
            (_tcbCustomFormationRe.hasMatch(phrase)
                ? forwardAndBackCustomFormation
                : null);
  if (formation == null) return null;
  final kept = [
    if (ring != null) 'ring of ${ring[1]}',
    if (twoStep) 'two-step',
    for (final a in _annotationRe.allMatches(m[4] ?? ''))
      (a[1] ?? a[2])!.trim(),
  ].where((s) => s.isNotEmpty).toList();
  if (formation == 'longLines') {
    // Forward and back is the shared grammar's `long_lines` reading, kept.
    // `with two-step` is not its words, so that line is read here, as the
    // shared grammar reads `(two-step)`: the step is the note.
    if (goBack && !twoStep) return null;
    if (goBack) return FigureMatch('long_lines', note: _joinAnnotations(kept));
    return FigureMatch(
      'long_lines',
      params: {'goBack': false},
      note: _joinAnnotations(kept),
    );
  }
  final words = m[1]!.replaceAll('"', '').replaceAll(_castWhitespaceRe, ' ');
  return FigureMatch(
    'forward_and_back',
    params: {
      'formation': formation,
      if (formation == forwardAndBackCustomFormation)
        forwardAndBackFormationTextParam:
            '${words[0].toLowerCase()}${words.substring(1)}',
      if (!goBack) 'goBack': false,
    },
    note: _joinAnnotations(kept),
  );
}

/// A front end of [_tcbGroupForwardAndBack] alone, for one side of a
/// meanwhile or a `while` line ([parseMeanwhileSide]), so a side reads a
/// Caller's Box forward and back (`Ones go forward and back`, `In lines of
/// eight, go forward and back`) as a line of its own does (#2808), and nothing
/// else the Caller's Box front end reads.
const FigureFrontEnd forwardAndBackSideFrontEnd = FigureFrontEnd(
  preRecognizers: [_tcbGroupForwardAndBack],
);

/// The phrases [_tcbGroupForwardAndBack] reads as a `custom` formation
/// (#2808), lowercased with single spaces: lines of a size or at a side no
/// token names (`in lines of eight`, `in a line of two`, `in lines of five at
/// sides`), diagonal lines (`in other diagonal lines of four`), a double
/// square, two rings (`in two big rings`, `in two concentric circles`), and a
/// subject with no formation: a numbered couple or a role (`ones`, and
/// `role2s`, which the scrub writes for the source's `Women` or `Ladies`),
/// `top and bottom couple`, or `individually`. Phrases
/// [_tcbForwardAndBackFormations] holds are looked up there first.
final RegExp _tcbCustomFormationRe = RegExp(
  r'^(?:in (?:a |other )?(?:diagonal )?lines? of '
  r'(?:two|three|four|five|six|seven|eight)(?: at (?:sides|heads))?'
  r'|in (?:a )?double squares?'
  r'|in two (?:big )?(?:rings|circles)'
  r'|in two concentric (?:rings|circles)'
  r'|(?:the )?(?:ones|twos|threes|fours|role1s|role2s)'
  r'|(?:the )?top and bottom couples?'
  r'|individually)$',
);

/// The formation phrases [_tcbGroupForwardAndBack] reads, lowercased with
/// single spaces. `In a big ring` is the whole set in one ring, which is what
/// `inARing` says; `In a square` and `As a square` are `inSquares`, which the
/// app shows as "in squares".
const Map<String, String> _tcbForwardAndBackFormations = {
  'in long lines': 'longLines',
  'long lines': 'longLines',
  'in lines of three': 'linesOfThree',
  'in a line of three': 'linesOfThree',
  'in lines of four': 'linesOfFour',
  'in lines of five': 'linesOfFive',
  'in lines of six': 'linesOfSix',
  'in a big ring': 'inARing',
  'in a ring': 'inARing',
  'in a square': 'inSquares',
  'as a square': 'inSquares',
  'in lines at sides': 'inLinesAtSides',
  'in lines at heads': 'inLinesAtHeads',
  'in lines of four at sides': 'inLinesAtSides',
  'in lines of four at heads': 'inLinesAtHeads',
  'as couples': 'asCouples',
  'heads': 'headCouples',
  'sides': 'sideCouples',
};

/// A ring with its size (`in a ring of six`, `in a big ring of eight`), group 1
/// the size as written. Only an even count of four to twelve dancers, in
/// words, is a size: the corpus never writes one in digits, and
/// [_tcbGroupForwardAndBackRe]'s phrase is words of letters (each may be
/// quoted, as `"cozy"`; only the first may end in a role's digit), so `In a
/// ring of 6` stays custom.
final RegExp _tcbSizedRingRe = RegExp(
  r'^in a (?:big )?ring of (four|six|eight|ten|twelve)$',
);

/// Group 1 the formation phrase (looked up in [_tcbForwardAndBackFormations],
/// or a [_tcbSizedRingRe] ring, or [_tcbCustomFormationRe]), whose first word
/// may end in a role's digit (`role2s`, as the scrub writes `Women`), group 2 `and back` when the dancers come back,
/// group 3 `with two-step`, group 4 the trailing annotations. Each annotation body is capped at 120
/// characters, as [_annotationRe]'s is.
final RegExp _tcbGroupForwardAndBackRe = RegExp(
  r'^((?:in\s+)?[a-z][a-z12]*(?:\s+"?[a-z]+"?){0,5}?)\s*,?\s+(?:go\s+)?forward(\s+and\s+back)?'
  r'(\s+with\s+two-step)?'
  r'((?:\s*(?:\([^()]{1,120}\)|\[[^\[\]]{1,120}\]))*)$',
  caseSensitive: false,
);

/// The Caller's Box's `Twos move up` and `Ones sashay down`: one group moving
/// up or down the set while the others stay, which is `shift` with a direction
/// of `up` or `down` (taxonomy v40, "Twos shift up"). The line is read as the
/// same line with `shift` in place of the verb, so the shift grammar's own
/// destination notes (`to bottom`, `behind ones`) and every annotation reader
/// apply unchanged; anything that does not read as a `shift` stays custom.
///
/// `sashay` names the step, which `shift` does not, so a sashay keeps the note
/// `sashay`; `move` adds nothing a shift does not say and takes no note.
/// `Others move up` stays custom: `others` is no dancer token.
FigureMatch? _tcbMoveUpOrDown(String scrubbed) {
  final m = _tcbMoveUpOrDownRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final inner = _tcbReadWithout(
    '${m[1]} shift ${m[3]}${m[4] ?? ''}',
    _tcbMoveUpOrDown,
  );
  if (inner == null || inner.forceCustom || inner.moveId != 'shift') {
    return null;
  }
  return m[2]!.toLowerCase() == 'sashay'
      ? _withLeadingNote(inner, 'sashay')
      : inner;
}

/// Group 1 the subject (one word, which the shift grammar then reads), group 2
/// the verb, group 3 the direction, group 4 the rest of the line.
final RegExp _tcbMoveUpOrDownRe = RegExp(
  r'^(\S+)\s+(move|sashay)\s+(up|down)\b(.{0,200})$',
  caseSensitive: false,
);

/// The Caller's Box's `Ones pass through across (1R)`: the two dancers of one
/// couple (or the two of one role) pass each other across or along the set,
/// and the pass code names that same couple or role with the shoulder. The
/// shared grammar reads no subject on a pass through, so these stayed custom.
///
/// Read only when the code names the subject's own couple or role (`Ones …
/// (1R)`, `Role2s … (WR)`), so `who` is exactly the pair passing. A code
/// naming anyone else (`Ones pass through across (NR)`: who passes the
/// neighbours?) keeps the line custom.
FigureMatch? _tcbCouplePassThrough(String scrubbed) {
  final m = _tcbCouplePassThroughRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final who = _tcbPassThroughSubjects[m[1]!.toLowerCase()];
  if (who == null || who.$2 != m[3]!.toLowerCase()) return null;
  return FigureMatch(
    'pass_through',
    params: {
      'who': who.$1,
      'where': m[2]!.toLowerCase(),
      'shoulder': m[4]!.toLowerCase() == 'r' ? 'right' : 'left',
    },
  );
}

/// Each subject [_tcbCouplePassThrough] reads, with its token and the pass
/// code that names the same dancers.
const Map<String, (String, String)> _tcbPassThroughSubjects = {
  'ones': ('ones', '1'),
  'twos': ('twos', '2'),
  'threes': ('threes', '3'),
  'fours': ('fours', '4'),
  'role1s': ('role1s', 'm'),
  'role2s': ('role2s', 'w'),
};

final RegExp _tcbCouplePassThroughRe = RegExp(
  r'^(\S+)\s+pass\s+through\s+(across|along)\s*\(\s*([1-4mw])([rl])\s*\)$',
  caseSensitive: false,
);

/// The Caller's Box's `Role2s chain to shadow S2` and `role1s orbit … to
/// corner C1`: a chain or an orbit whose target is a numbered shadow or a
/// square's numbered corner, and its glossary's `Grand ladies chain to
/// corner C2` (taxonomy v41, #2950). The shared grammar keeps a chain's `to
/// neighbor N2` as its note, but not a shadow or corner number, and an orbit
/// has no target at all, so these stayed custom.
///
/// The trailer is taken out and the rest read through every other entry of
/// [tcbFigureFrontEnd]; if that is a `chain`, a `grand_chain` or an `orbit`,
/// the trailer leads its note in the source's words (`to shadow S2; across
/// the set`), as `to partner` does on a chain. No param holds their target.
/// Any other move stays as it read before: a promenade's `to …` is its
/// destination, which has no numbered shadow.
FigureMatch? _tcbToNumberedTarget(String scrubbed) {
  final m = _tcbToNumberedTargetRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final rest = '${m[1]!} ${m[3]!}'.replaceAll(_castWhitespaceRe, ' ').trim();
  final inner = _tcbReadWithout(rest, _tcbToNumberedTarget);
  if (inner == null || inner.forceCustom) return null;
  if (!const {'chain', 'grand_chain', 'orbit'}.contains(inner.moveId)) {
    return null;
  }
  final target = m[2]!.replaceAll(_castWhitespaceRe, ' ');
  return FigureMatch(
    inner.moveId,
    params: inner.params,
    note: combineFigureNotes('to $target', inner.note),
    assumedSubject: inner.assumedSubject,
  );
}

/// The Caller's Box's grand chain with a comma tail: `Robins grand chain,
/// form ring of 8` and `Robins grand chain (leave current Lark, skip one Lark,
/// courtesy turn next Lark), with New Partner`. The tail says how the ring
/// forms or whom the chain leaves you with; no param holds it, so it is kept
/// as the note in the source's words, less a closing full stop, after any
/// note the rest carries (a target or bracketed annotations); a count of
/// places before the comma is still read as `places`.
///
/// Only a tail of those two shapes is read ([_tcbGrandChainNoteTail]):
/// `form (a) ring (of <n>)` and `with (new|next|original) <partner,
/// neighbor, corner or opposite>`. Any other tail keeps the line custom,
/// because a comma joins a second figure elsewhere in the Caller's Box's
/// text (`, slide Right`, `, make wave of 4`, `, Larks alle L 1/2`) and no
/// list of figure words is complete enough to tell one from a note. The
/// text before the comma is read through every other entry of
/// [tcbFigureFrontEnd], and only a `grand_chain` takes the tail.
FigureMatch? _tcbGrandChainTail(String scrubbed) {
  final m = _tcbGrandChainTailRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final tail = m[2]!.trim().replaceFirst(_tcbTrailingStop, '');
  if (!_tcbGrandChainNoteTail.hasMatch(tail)) return null;
  final inner = _tcbReadWithout(m[1]!, _tcbGrandChainTail);
  if (inner == null || inner.forceCustom || inner.moveId != 'grand_chain') {
    return null;
  }
  return FigureMatch(
    inner.moveId,
    params: inner.params,
    note: combineFigureNotes(inner.note, tail),
    assumedSubject: inner.assumedSubject,
  );
}

/// Group 1 a line naming `grand chain`, with up to four words (a target or
/// a count of places) and any bracketed annotations after it; group 2 the
/// tail after its comma, which has no comma or bracket.
final RegExp _tcbGrandChainTailRe = RegExp(
  r'^(.{0,40}\bgrand\s+\S{0,20}\s*chain\b(?:\s+[^\s,;()\[\]]{1,20}){0,4}'
  r'(?:\s*(?:\([^()]{1,120}\)|\[[^\[\]]{1,120}\]))*)'
  r'\s*,\s*([^,;()\[\]]{1,80})$',
  caseSensitive: false,
);

/// A full stop closing a tail, which the note leaves out.
final RegExp _tcbTrailingStop = RegExp(r'\.$');

/// The comma tails a grand chain keeps as its note: how the ring forms, or
/// whom it leaves you with. Nothing else.
final RegExp _tcbGrandChainNoteTail = RegExp(
  r'^(?:form\s+(?:a\s+)?ring(?:\s+of\s+\d{1,2})?'
  r'|with\s+(?:(?:new|next|original)\s+)?'
  r'(?:partner|neighbou?r|corner|opposite)s?)$',
  caseSensitive: false,
);

/// Group 1 the line before `to`, group 2 the target (`shadow S2`, `shadow
/// S-1`, `corner C1`), group 3 what follows it, which must be annotations only.
final RegExp _tcbToNumberedTargetRe = RegExp(
  r'^(.{1,200}?)\s+to\s+(shadow\s+S-?\d|corner\s+C[1-3])\b'
  r'((?:\s*(?:\([^()]{1,120}\)|\[[^\[\]]{1,120}\]))*)$',
  caseSensitive: false,
);

/// The Caller's Box's `Do nothing`, and a bare `Stand still`: the contra
/// `stand_still`, which no Caller's Box reader produced.
FigureMatch? _tcbStandStill(String scrubbed) =>
    _tcbStandStillRe.hasMatch(scrubbed.trim())
    ? const FigureMatch('stand_still')
    : null;

final RegExp _tcbStandStillRe = RegExp(
  r'^(?:do\s+nothing|stand\s+still)$',
  caseSensitive: false,
);

// --- Dancer forms from the 2026-12-10 survey --------------------------------
//
// Wordings the maintainer marked "Parser fix" on the 2026-12-10 custom-figure
// survey: the move, its dancers and its values are all in the contra taxonomy,
// and only the way the line names them kept it free text. Each entry reads the
// rest of its line through every other entry of [tcbFigureFrontEnd], so the
// rest must read on its own, or the line stays custom.

/// The Caller's Box's `All four right shoulder round 1` and `First contra
/// corner right shoulder round 1`: a shoulder round whose dancers the shared
/// grammar does not name. `All four` is `everyone`; the first and second
/// contra corners are `firstCorners` and `secondCorners`. Read only when the
/// rest is a shoulder round that names no dancer of its own: in `First
/// contra corner left shoulder round partner` the group would overwrite the
/// line's `partner`, so it stays custom.
FigureMatch? _tcbShoulderRoundGroup(String scrubbed) {
  final m = _tcbShoulderRoundGroupRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final who =
      _tcbShoulderRoundGroups[m[1]!.toLowerCase().replaceAll(
        _castWhitespaceRe,
        ' ',
      )];
  if (who == null) return null;
  final inner = _tcbReadWithout(m[2]!, _tcbShoulderRoundGroup);
  if (inner == null ||
      inner.forceCustom ||
      inner.moveId != 'shoulder_round' ||
      !inner.assumedSubject) {
    return null;
  }
  return FigureMatch(
    inner.moveId,
    params: {...inner.params, 'who': who},
    note: inner.note,
  );
}

const Map<String, String> _tcbShoulderRoundGroups = {
  'all four': 'everyone',
  'first contra corner': 'firstCorners',
  'second contra corner': 'secondCorners',
};

/// Group 1 the dancers, group 2 the shoulder round from its shoulder on.
final RegExp _tcbShoulderRoundGroupRe = RegExp(
  r'^(all\s+four|(?:first|second)\s+contra\s+corner)\s+'
  r'((?:right|left)\s+shoulder\s+round\b.{0,200})$',
  caseSensitive: false,
);

/// The Caller's Box's `Women chain to partner, shifting right to N2`: a
/// chain followed by the shift that takes the dancers on to their next
/// neighbours. No param holds the shift, so it is kept as the note after
/// the chain's own (`to partner; shifting right to N2`), as the bracketed
/// `(shifting right to N2)` already reads. Read only when the rest is a
/// chain.
FigureMatch? _tcbChainShifting(String scrubbed) {
  final m = _tcbChainShiftingRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final inner = _tcbReadWithout(m[1]!, _tcbChainShifting);
  if (inner == null || inner.forceCustom || inner.moveId != 'chain') {
    return null;
  }
  return FigureMatch(
    inner.moveId,
    params: inner.params,
    note: combineFigureNotes(inner.note, m[2]!.trim()),
    assumedSubject: inner.assumedSubject,
  );
}

/// Group 1 the line before the comma, group 2 the shift.
final RegExp _tcbChainShiftingRe = RegExp(
  r'^(.{1,200}?),\s+(shifting\s+(?:right|left)(?:\s+to\s+[a-z0-9]{1,3})?)$',
  caseSensitive: false,
);

/// The Caller's Box's `Partner twirl to swap (ML,WR) (arky star through)`:
/// the maintainer reads a twirl to swap as `turn_as_couples` (2026-12-10).
/// The line is read as the same subject with `turn as couples`, so the
/// subject is read as that move reads it (`N2 neighbor` is `nextNeighbors`),
/// and the brackets after it are kept as the note in the source's words. A
/// subject that does not read keeps the line custom here. (`Partner modified
/// twirl to swap` reads, through `_tcbModified`, which removes the word and
/// reads the rest here: T6 batch D.)
FigureMatch? _tcbTwirlToSwap(String scrubbed) {
  final m = _tcbTwirlToSwapRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final inner = _tcbReadWithout('${m[1]} turn as couples', _tcbTwirlToSwap);
  if (inner == null ||
      inner.forceCustom ||
      inner.moveId != 'turn_as_couples' ||
      inner.note != null) {
    return null;
  }
  return FigureMatch(
    inner.moveId,
    params: inner.params,
    note: _joinAnnotations([
      for (final a in _parenAnnotationRe.allMatches(m[2] ?? ''))
        if (a[1]!.trim().isNotEmpty) a[1]!.trim(),
    ]),
    assumedSubject: inner.assumedSubject,
  );
}

/// Group 1 the subject, group 2 the trailing `(…)` brackets.
final RegExp _tcbTwirlToSwapRe = RegExp(
  r'^(\S.{0,120}?)\s+twirl\s+to\s+swap((?:\s*\([^()]{1,120}\)){0,4})$',
  caseSensitive: false,
);

/// The Caller's Box's `Men give-and-take neighbor N2` and `Partner P2 pass
/// right`: a numbered neighbour or partner written after the word, where the
/// shared grammar reads it before (`N2 neighbor` is `nextNeighbors`, `P2
/// partner` is `nextPartners`). The line is read with the code moved before
/// the word, and only for a give and take or a pass by: the maintainer
/// (2026-12-10) reads these two, and other moves that write a code after the
/// word (`chain to neighbor N2`) already keep it as their note. A code with
/// no token (`P-1`, `N?`) does not match, and one of the other relationship
/// (`neighbor P2`) does not read once moved (`P2 neighbor`), so such a line
/// stays custom.
FigureMatch? _tcbTrailingPairCode(String scrubbed) {
  final m = _tcbTrailingPairCodeRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final word = m[2]!.toLowerCase();
  final code = m[3]!;
  final inner = _tcbReadWithout(
    '${m[1]}$code $word${m[4]}',
    _tcbTrailingPairCode,
  );
  if (inner == null ||
      inner.forceCustom ||
      !_tcbTrailingPairCodeMoves.contains(inner.moveId)) {
    return null;
  }
  return inner;
}

const Set<String> _tcbTrailingPairCodeMoves = {'give_and_take', 'pass_by'};

/// Group 1 the line before the word, group 2 the word, group 3 the code,
/// group 4 the rest.
final RegExp _tcbTrailingPairCodeRe = RegExp(
  r'^(.{0,200}?)\b(neighbor|partner)\s+([NP][0-9])\b(.{0,200})$',
  caseSensitive: false,
);

/// The Caller's Box's `Arky right and left through with neighbor`, `Neighbor
/// arky promenade across`: the move danced with the roles on each other's
/// sides. The maintainer reads `arky` as the note "robin on the left, lark on
/// the right" on the move (2026-12-10). The note is stored in canonical role
/// words, `role2 on the left, role1 on the right`, as every note is, so each
/// dialect shows its own role names. The rest of the line, without `arky`,
/// must read on its own, or the line stays custom. A right and left through
/// has no `who`, so its `with neighbor` / `with partner` is kept in the note
/// (`with N2` already is), and the line loses nothing it held as text.
FigureMatch? _tcbArky(String scrubbed) {
  final m = _tcbArkyRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final rest = '${m[1] ?? ''}${m[2]!}';
  var inner = _tcbReadWithout(rest, _tcbArky);
  if (inner == null || inner.forceCustom) return null;
  final withWhom = _tcbArkyWithRe.firstMatch(rest);
  if (inner.moveId == 'right_left_through' &&
      withWhom != null &&
      !(inner.note ?? '').contains('with ')) {
    inner = FigureMatch(
      inner.moveId,
      params: inner.params,
      note: combineFigureNotes(
        inner.note,
        'with ${withWhom[1]!.toLowerCase()}',
      ),
      assumedSubject: inner.assumedSubject,
    );
  }
  return _withLeadingNote(inner, _tcbArkyNote);
}

/// A right and left through's `with neighbor` or `with partner`, group 1 the
/// dancers.
final RegExp _tcbArkyWithRe = RegExp(
  r'\bwith\s+(neighbor|partner)\s*$',
  caseSensitive: false,
);

/// `robin on the left, lark on the right`, in canonical role words.
const String _tcbArkyNote = 'role2 on the left, role1 on the right';

/// `arky` as the line's first word, or its second after one subject word.
/// Group 1 the subject with its space, group 2 the rest.
final RegExp _tcbArkyRe = RegExp(
  r'^(\S+\s+)?arky\s+(\S.{0,200})$',
  caseSensitive: false,
);

/// The Caller's Box's `Starburst counterclockwise 1 (arc past N1)`: the
/// starburst's direction and the number of couples it arcs past, which is its
/// `travel`, with the bracket kept as the note. The line names nobody, so
/// the figure takes the move's `who` and `whom` defaults and marks them
/// assumed. Only a whole number of couples is read: `1/2 (arc past N1)` is
/// not a count of couples passed, and stays custom *(agent's call)*.
///
/// One trailing square bracket naming dancers, `[with shadow]`, is kept as a
/// second note (maintainer, 2026-12-10), in the words [_circulate] gives the
/// same bracket; one that names no dancer [resolveDancerSetPhrase] knows
/// (`[with phantom]`), or has text after it, leaves the line custom.
FigureMatch? _tcbStarburst(String scrubbed) {
  final m = _tcbStarburstRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final travel = int.tryParse(m[2]!);
  if (travel == null || travel < 1) return null;
  String? bracketNote;
  final bracket = m[4]?.trim();
  if (bracket != null) {
    final relation = _squareBracketRelationRe.firstMatch(bracket);
    if (relation == null || resolveDancerSetPhrase(relation[2]!) == null) {
      return null;
    }
    bracketNote = _canonicalSquareBracketNote(bracket);
  }
  return FigureMatch(
    'starburst',
    params: {'direction': m[1]!.toLowerCase(), 'travel': travel},
    note: combineFigureNotes(m[3]!.trim(), bracketNote),
    assumedSubject: true,
  );
}

/// Group 1 the direction, group 2 the count, group 3 the round bracket's
/// body, group 4 a trailing square bracket's body.
final RegExp _tcbStarburstRe = RegExp(
  r'^starburst\s+(clockwise|counterclockwise)\s+(\d{1,2})\s*'
  r'\(\s*(arc\s+past\s+[^()]{1,100})\)'
  r'(?:\s*\[([^\[\]]{1,60})\])?$',
  caseSensitive: false,
);

/// The Caller's Box's `Ones right shoulder round 1; woman one face out`: the
/// facing of one dancer after a shoulder round, kept as the shoulder round's
/// note in canonical role words (`role2 one face out`). Only a two-clause
/// line whose first clause is a shoulder round, and whose second is exactly a
/// numbered role facing in or out; anything else reads as before. A whole
/// `; face …` clause is already a note everywhere ([_noteEligibleClause]).
Figure? _tcbShoulderRoundFacingNote(
  List<String> clauses, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
  required FigureFrontEnd frontEnd,
}) {
  if (!identical(frontEnd, tcbFigureFrontEnd) || clauses.length != 2) {
    return null;
  }
  final scrubFn = scrub ?? scrubFigureText;
  final facing = scrubFn(clauses[1]).trim();
  if (!_tcbNumberedRoleFacingRe.hasMatch(facing)) return null;
  final parent = parseFigureLine(
    clauses.first,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: frontEnd,
  );
  if (parent == null || parent.isCustom || parent.move != 'shoulder_round') {
    return null;
  }
  return parent.copyWith(note: combineFigureNotes(parent.note, facing));
}

final RegExp _tcbNumberedRoleFacingRe = RegExp(
  r'^role[12]\s+(?:one|two|three|four)\s+face\s+(?:in|out)$',
  caseSensitive: false,
);

/// The Caller's Box's `C1 corner swing` and `C2 corner promenade`: a square's
/// numbered corner named in words, where the shared grammar reads `Corner 1`
/// (`#corner1` → `firstCorners`; `C2` is the `opposites`, `C3` the
/// `thirdCorners`, as [tcbPassPeople] maps them since taxonomy v38). The line
/// is read with `corner <n>` in place of the code; a line that does not read
/// that way stays custom.
FigureMatch? _tcbNumberedCorner(String scrubbed) {
  if (!_tcbNumberedCornerRe.hasMatch(scrubbed)) return null;
  final text = scrubbed.replaceAllMapped(
    _tcbNumberedCornerRe,
    (m) => 'corner ${m[1] ?? m[2]}',
  );
  final inner = _tcbReadWithout(text, _tcbNumberedCorner);
  if (inner == null || inner.forceCustom) return null;
  return inner;
}

/// `C1 corner` (group 1) or `corner C1` (group 2), for corners 1 to 3.
final RegExp _tcbNumberedCornerRe = RegExp(
  r'\bc([1-3])\s+corners?\b|\bcorners?\s+c([1-3])\b',
  caseSensitive: false,
);

/// The Caller's Box's `On right diagonal, …` before any move that reads on its
/// own.
///
/// A move with a diagonal `where` — looked up through its alias, so a
/// `pass_by` takes `pass_through`'s — gets the diagonal as its `where`. The
/// shared grammar already read `On left diagonal, …` for some of these
/// (chain, right and left through, pull by, hey, the last through `_hey`);
/// this entry steps aside for those lines, so they read byte for byte as
/// before. `slight`, which no reader took, adds the note `slight
/// right diagonal`. A rest that states a different `where` is not this
/// entry's (null), so the shared reading decides.
///
/// A move with no diagonal `where` (allemande, do si do, swing, balance) keeps
/// the move and notes `on right diagonal`: nothing is dropped and nothing is
/// asserted the line did not say. The rest of the line must read on its own,
/// or the line stays custom. `On right diagonal within minor set, …` is not
/// read.
FigureMatch? _tcbDiagonalPrefix(String scrubbed) {
  final m = _tcbDiagonalPrefixRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final slight = m[1] != null;
  final side = m[2]!.toLowerCase();
  final inner = _tcbReadWithout(m[3]!, _tcbDiagonalPrefix);
  if (inner == null || inner.forceCustom) return null;
  final where = contraTaxonomy.resolve(inner.moveId)?.params['where'];
  final diagonal = '${side}Diagonal';
  final takesDiagonal =
      where != null &&
      (where.choices == null || where.choices!.contains(diagonal));
  if (!takesDiagonal) {
    return _withLeadingNote(
      inner,
      'on ${slight ? 'slight ' : ''}$side diagonal',
    );
  }
  final stated = inner.params['where'];
  if (stated != null &&
      stated != ParamVocab.unspecified &&
      stated != diagonal) {
    return null;
  }
  // A line another entry or the shared grammar reads whole, diagonal and all,
  // keeps that reading byte for byte (its params' order included).
  if (!slight) {
    final whole = _tcbReadWithout(scrubbed, _tcbDiagonalPrefix);
    if (whole != null && !whole.forceCustom) return null;
  }
  return _withAnnotationNote(
    inner,
    slight ? 'slight $side diagonal' : null,
    extraParams: {'where': diagonal},
  );
}

/// Group 1 `slight`, group 2 the side, group 3 the rest of the line.
final RegExp _tcbDiagonalPrefixRe = RegExp(
  r'^on\s+(?:the\s+)?(slight\s+)?(right|left)\s+diagonal\s*,\s*(\S.{0,200})$',
  caseSensitive: false,
);

/// The Caller's Box's `Partner Jersey twirl`: a California twirl for dancers
/// particular about who starts on which side *(user-ruled 2026-11-24)*. The
/// pair ends where a California twirl leaves them, so the line is read as the
/// same line with `California twirl`, plus the note `Jersey twirl`. The
/// rewritten line must read as a `california_twirl`, or it stays custom.
FigureMatch? _jerseyTwirl(String scrubbed) {
  final m = _jerseyTwirlRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final inner = _tcbReadWithout(
    '${m[1]} california twirl${m[2] ?? ""}',
    _jerseyTwirl,
  );
  if (inner == null ||
      inner.forceCustom ||
      inner.moveId != 'california_twirl') {
    return null;
  }
  return _withLeadingNote(inner, 'Jersey twirl');
}

final RegExp _jerseyTwirlRe = RegExp(
  r'^(\S.{0,120}?)\s+jersey\s+twirl(\s*\[[^\[\]]{1,120}\])?$',
  caseSensitive: false,
);

// --- `Pass the ocean (to wave of four (NR,WL))` -------------------------------

/// The Caller's Box's `Pass the ocean (to wave of four (NR,WL))`: a pass the
/// ocean whose wave is stated in a nested bracket. Read as the wave the inner
/// codes name, as `Balance wave of four (NR,WL)` is read: the relationship
/// code is the `sides`, the role or couple code the `center`, and its hand the
/// `centerHand`. The two hands must differ (the shape of a wave of four).
/// Anything else in or around the brackets leaves the line custom.
FigureMatch? _passTheOceanToWave(String scrubbed) {
  final m = _passTheOceanToWaveRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final parts = m[1]!.split(',').map((p) => p.trim().toLowerCase()).toList();
  if (parts.length != 2) return null;
  ({String who, String hand})? code(String cell, bool role) {
    if (cell.length < 2) return null;
    final side = cell[cell.length - 1];
    final hand = side == 'r'
        ? 'right'
        : side == 'l'
        ? 'left'
        : null;
    if (hand == null) return null;
    final people = cell.substring(0, cell.length - 1);
    final isRole = _waveCentreCodes.containsKey(people);
    if (isRole != role) return null;
    final who = role ? _waveCentreCodes[people] : tcbPassPerson(people);
    return who == null ? null : (who: who, hand: hand);
  }

  final sides = code(parts[0], false);
  final center = code(parts[1], true);
  if (sides == null || center == null || sides.hand == center.hand) {
    return null;
  }
  return FigureMatch(
    'pass_the_ocean',
    params: {
      'sides': sides.who,
      'center': center.who,
      'centerHand': center.hand,
    },
  );
}

final RegExp _passTheOceanToWaveRe = RegExp(
  r'^pass\s+the\s+ocean\s*\(\s*to\s+(?:a\s+)?wave\s+of\s+four\s*\(([^()]{1,40})\)\s*\)$',
  caseSensitive: false,
);

/// The people codes that name a wave's centre pair, as the balance-wave
/// decoder reads them ([tcbWaveRoleCodes] in `callersbox_wave_balance`).
const Map<String, String> _waveCentreCodes = {
  'm': 'role1s',
  'w': 'role2s',
  '1': 'ones',
  '2': 'twos',
};

/// A cast's `(cw)`/`(ccw)` annotation (also spelled out): its shoulder.
final RegExp _castSpinRe = RegExp(
  r'\(\s*(cw|ccw|clockwise|counterclockwise)\s*\)',
  caseSensitive: false,
);

/// The word `cast`, but not `hand cast` (the `hand_cast` alias of gate).
final RegExp _castWordRe = RegExp(
  r'(?<!\bhand\s)\bcast\b',
  caseSensitive: false,
);

final RegExp _castWhitespaceRe = RegExp(r'\s+');

/// `(past …)`. Bounded like [_annotationRe], so a pathological parenthetical
/// simply does not match.
final RegExp _castPastRe = RegExp(
  r'\(\s*past\s+([^()]{1,120})\)',
  caseSensitive: false,
);

/// How many places one `(past …)` item counts for: one for a dancer or group
/// ([_castPastItemRe]), or the number of couples a `top couple` / `top two
/// couples` item names. `null` for anything else, which keeps the line custom.
int? _castPastItemCount(String item) {
  if (_castPastItemRe.hasMatch(item)) return 1;
  final couples = _castPastCouplesRe.firstMatch(item);
  if (couples == null) return null;
  final count = couples.group(1);
  return count == null ? 1 : _castCoupleCounts[count.toLowerCase()];
}

/// `top couple`, `one couple`, `top two couples`, `2 couples`: group 1 the
/// count of a plural. A singular is one couple; a plural must state its count,
/// so a bare `couples` keeps the line custom.
final RegExp _castPastCouplesRe = RegExp(
  r'^(?:top\s+)?(?:(?:one\s+|1\s+)?couple|(two|three|four|2|3|4)\s+couples)$',
  caseSensitive: false,
);

const Map<String, int> _castCoupleCounts = {
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  '1': 1,
  '2': 2,
  '3': 3,
  '4': 4,
};

/// A `(past …)` list's separators: `;`, or `and` between two items (`past
/// twos and threes`).
final RegExp _castPastSeparatorRe = RegExp(
  r';|\s+and\s+',
  caseSensitive: false,
);

/// A cast line's trailing `, inverting lines` (group 1), kept as its note.
final RegExp _castInvertingRe = RegExp(
  r',\s*(inverting\s+lines)\s*$',
  caseSensitive: false,
);

/// One item of a `(past …)` list: a numbered dancer code (`N2`, `W1`, `M3`,
/// `S1`, `C1`, `P2`), a group (`ones` … `fives`, `partner`, `shadow`,
/// `neighbor`), or a code and a group together in either order (`N2 twos`,
/// `shadow S1`). Every form the 1,563 public dances that mention a cast write,
/// except the ones [_tcbCast] deliberately leaves custom.
final RegExp _castPastItemRe = RegExp(
  r'^(?:(?:[mwnpsc]\d\s+)?(?:ones|twos|threes|fours|fives|partners?|shadows?|neighbors?)(?:\s+[mwnpsc]\d)?|[mwnpsc]\d)$',
  caseSensitive: false,
);

// --- Balance hand annotation extraction (#870) --------------------------------

/// Pre-recognizer that extracts `(RH)` / `(LH)` hand annotations from TCB
/// balance lines before [_stripAnnotations] drops them.
///
/// TCB writes `Neighbor balance (RH)` or `Partner balance (LH)` on ~1,066
/// corpus lines. Without this, the `(RH)` parenthetical is stripped by
/// [_stripAnnotations] before the shared `_balance` recognizer runs, and the
/// hand is silently lost — the structured figure carries no hand while the
/// custom fallback (which reads the un-normalized text) would have kept it.
///
/// The annotation is **consumed** into the `hand` param, not preserved as a
/// note: the parenthetical states a hand the taxonomy now models (#870), and
/// duplicating parsed data into prose is the outcome #744's triage rules out.
///
/// Returns `null` (→ the normal path) unless the line contains a `balance`
/// anchor AND a `(RH)` or `(LH)` annotation AND the line without it reads as the
/// `balance` move ([_balanceBesideHand]).
FigureMatch? _balanceHandAnnotation(String scrubbed) {
  if (!_balanceAnchor.hasMatch(scrubbed)) return null;
  final handMatch = _balanceHandRe.firstMatch(scrubbed);
  if (handMatch == null) return null;
  final handCode = handMatch.group(1)!.toUpperCase();
  final hand = handCode == 'RH' ? 'right' : 'left';

  // Read without the hand, to confirm this is a `balance` line (not, say,
  // "balance the ring" or a custom balance-wave form).
  final match = _balanceBesideHand(
    scrubbed.replaceFirst(handMatch.group(0)!, ' ').trim(),
    _balanceHandAnnotation,
  );
  if (match == null || match.forceCustom) return match;

  return FigureMatch(
    'balance',
    params: {...match.params, 'hand': hand},
    note: match.note,
    assumedSubject: match.assumedSubject,
  );
}

/// The balance [line] reads as, its hand annotation taken off by [reader]: read
/// through every other entry, so what else the line says beside the hand (`[Ones
/// and threes]`, `(facing out)`) is the note it is on a line with no hand (the
/// maintainer, 27 December 2026: "This detail should not be lost"). Null when it
/// reads as anything else.
///
/// A line with a second hand annotation is text: the figure has one hand, and
/// the two hand readers taking turns on a line of many would read it again and
/// again (OWASP: untrusted import text). No corpus line has two.
FigureMatch? _balanceBesideHand(
  String line,
  FigureMatch? Function(String) reader,
) {
  if (_balanceHandRe.hasMatch(line) || _balancePairHandRe.hasMatch(line)) {
    return const FigureMatch.customFallback();
  }
  final match = _tcbReadWithout(line, reader);
  return match == null || match.forceCustom || match.moveId != 'balance'
      ? null
      : match;
}

final RegExp _balanceAnchor = RegExp(r'\bbalance\b', caseSensitive: false);

/// A balance in a shape no `balance.formation` token names (taxonomy v41,
/// #2809: `Balance wave of six (PR,NL)`), or a subset's balance whose shape
/// is its note (`Partner balance diamond (facing in)`, #2809's follow-ups),
/// with every `(…)` annotation kept as its note, codes included. The codes
/// say who holds which hand in that shape, and a custom shape is the only place they can still be read, so
/// they are not dropped as shorthand on other structured figures is
/// ([_proseAnnotation]) *(agent's call)*. A `[…]` group before the word
/// `balance` is [_tcbBalanceShapeGroups]'s, which reads the rest of the line
/// through this; one after it (`Balance two-faced line (WR) [with N2]`) follows
/// the codes. Null unless the line reads as such a balance and carries an
/// annotation.
FigureMatch? _balanceCustomShapeAnnotation(String scrubbed) {
  if (!_balanceAnchor.hasMatch(scrubbed)) return null;
  final annotations = _parenAnnotations(scrubbed);
  if (annotations.isEmpty) return null;
  final match = recognizeSharedFigureLine(
    scrubbed,
    recognitionNormalize: _stripAnnotations,
  );
  if (match == null ||
      match.moveId != 'balance' ||
      (match.params[balanceFormationParam] != balanceFormationCustom &&
          !isBalanceSubsetShapeNote(match.note))) {
    return null;
  }
  return _withAnnotationNote(
    match,
    _joinAnnotations([
      ...annotations,
      for (final annotation in _typedAnnotations(scrubbed))
        if (annotation.isSquare)
          _isSquareRoleSetDescriptor(annotation.body)
              ? annotation.body
              : _canonicalSquareBracketNote(annotation.body),
    ]),
  );
}

/// A balance in a shape (`formation` stated, `balance_the_ring`, or a
/// subset's shape as its note) with `[…]` groups before the word `balance`:
/// the rest of the line is read without them, through every other entry
/// here, and the groups lead its note, in source order (after a subset's
/// shape, which must head it: [_groupsInNote]). The maintainer
/// ruled on #2809's follow-ups that the group goes in a note (2026-12-12),
/// and so does a role-set descriptor such as `[Heads (ones+fours)]`, as the
/// source writes it (2026-12-13). A role-set descriptor before a balance in no
/// shape (`[Second corners (W1+M2, W3+M4)] Neighbor balance (RH)`) is its note
/// too (the maintainer, 27 December 2026, on who dances a balance: "This detail
/// should not be lost"). A dancer group's note keeps the source's
/// words ([_canonicalSquareBracketNote]). The balance's `who` is what the
/// rest of the line says (`everyone` for a whole-set shape), not the
/// group's (the maintainer's ruling, 2026-12-13). Null on any other line, so
/// a group with no parentheses before a balance in no shape (`[Ones and
/// threes] Partner balance`) is [_bracketAnnotation]'s, and so is a line whose
/// group names a dancer that fills a `who` the rest leaves open (a `Ones`
/// group before `balance ring` is `who: ones`); a bare number is dropped, as
/// there. An
/// either-or line's first alternative is read without this entry
/// ([_readEitherOr]), as before, but beside a hand annotation, whose reader
/// reads the rest through it ([_balanceBesideHand]).
FigureMatch? _tcbBalanceShapeGroups(String scrubbed) {
  final anchor = _balanceAnchor.firstMatch(scrubbed);
  if (anchor == null) return null;
  final groups = [
    for (final m in _squareBracketRe.allMatches(scrubbed))
      if (m.end <= anchor.start) m,
  ];
  if (groups.isEmpty || groups.length > _maxAnnotations) return null;
  final notes = <String>[];
  final rest = StringBuffer();
  var at = 0;
  var leadingDancer = false;
  var roleSet = false;
  for (final m in groups) {
    rest.write(scrubbed.substring(at, m.start));
    at = m.end;
    final body = scrubbed.substring(m.start + 1, m.end - 1).trim();
    if (body.isEmpty) return null;
    // A bare number is dropped, as [_bracketAnnotation] drops it.
    if (_numericOnly.hasMatch(body)) continue;
    // A dancer the group names fills a `who` the line leaves open
    // (a `Ones` group before `balance ring`), as [_bracketAnnotation] reads
    // it: left to it.
    if (resolveDancerSetPhrase(body) != null) leadingDancer = true;
    final descriptor = _isSquareRoleSetDescriptor(body);
    if (descriptor) roleSet = true;
    notes.add(descriptor ? body : _canonicalSquareBracketNote(body));
  }
  rest.write(scrubbed.substring(at));
  final text = rest.toString().replaceAll(_bracketPhraseSpace, ' ').trim();
  final match = _tcbReadWithout(text, _tcbBalanceShapeGroups);
  if (match == null || match.forceCustom) return null;
  if (!_balanceInShape(match) && !(roleSet && match.moveId == 'balance')) {
    return null;
  }
  final who = match.params['who'];
  if (leadingDancer && (who == null || who == ParamVocab.unspecified)) {
    return null;
  }
  if (notes.isEmpty) return null;
  return FigureMatch(
    match.moveId,
    params: match.params,
    note: _groupsInNote(_joinAnnotations(notes), match.note),
    assumedSubject: match.assumedSubject,
  );
}

/// [note] with [groups] leading it, or, when [note] opens with a subset's
/// shape (`diamond; facing in`), straight after that shape, which must stay
/// at the head of the note ([isBalanceSubsetShapeNote]).
String? _groupsInNote(String? groups, String? note) {
  if (!isBalanceSubsetShapeNote(note)) return combineFigureNotes(groups, note);
  final shape = balanceSubsetShapes.firstWhere(
    (p) => note == p || note!.startsWith('$p; '),
  );
  final rest = note!.length > shape.length
      ? note.substring(shape.length + 2)
      : null;
  return combineFigureNotes(combineFigureNotes(shape, groups), rest);
}

/// Whether [match] is a balance in a stated shape: see
/// [_tcbBalanceShapeGroups].
bool _balanceInShape(FigureMatch match) {
  if (match.moveId == 'balance_the_ring') return true;
  if (match.moveId != 'balance') return false;
  final formation = match.params[balanceFormationParam];
  return (formation != null && formation != ParamVocab.unspecified) ||
      isBalanceSubsetShapeNote(match.note);
}

/// Matches `(RH)` or `(LH)` — the TCB hand annotation on balance lines.
/// Case-insensitive, bounded to exactly two characters inside the parens.
final RegExp _balanceHandRe = RegExp(r'\(\s*([RrLl][Hh])\s*\)');

// --- Gate annotation preservation (taxonomy v22) -----------------------------

/// TCB states which side of a gate MOVES in a trailing parenthetical —
/// `(ones forward)`, `(twos forward)`, `(men stay put)`, `(women are posts)`,
/// `(M1+W2 forward)` — on 82 of the 186 gate lines in the 24,107-dance corpus.
/// It is load-bearing choreography, and it is the same fact ContraDB stores in
/// its `who`/`whom` split (`figure.js:844`: "twos walk forward, ones back up").
/// But [_stripAnnotations] drops it for recognition, so before v22 a structured
/// gate SILENTLY LOST it — only an unrecognised line kept it, via the custom
/// fallback's un-normalized text.
///
/// This pre-recognizer closes that gap. It runs ahead of the shared
/// recognizers, delegates the actual grammar to [recognizeSharedFigureLine] (no
/// duplicated gate parsing, no recursion back into a front-end), and then:
///
///   * **structures a "`<dancers>` forward" annotation onto `whom`** — the
///     merged move's `whom` means precisely "the side that walks forward", so
///     this is source-verified, not inferred; and
///   * **preserves every OTHER annotation verbatim as the figure's note.**
///
/// The split is deliberate and conservative — prefer-custom applied at param
/// granularity:
///
///   * `(men stay put)`, `(women are posts)`, `(centers are posts)` state that
///     dancers are STATIONARY. That is neither `whom` ("walks forward") nor
///     `who` ("extends a hand and backs up" — a moving role: it backs up).
///     Mapping them to either slot would fabricate, so they stay note-only.
///   * `(M1+W2 forward)`, `(ends forward)`, `(twos and fours forward)`,
///     `(ones and threes forward)`, `(threes forward)` DO say "forward", but
///     name no dancer set our vocabulary models. [resolveDancerSetPhrase]
///     returns null for them and they stay note-only rather than being
///     approximated onto a token that means something else.
///   * A line with several annotations keeps the unconsumed ones:
///     `[Ones and twos] Neighbor mirror gate 3/4 (twos forward)` yields
///     `whom: twos` plus the note `Ones and twos`.
///
/// An annotation that IS consumed into `whom` does not also become a note:
/// notes render as their own row next to the figure line, so duplicating the
/// same words in both would read as a bug. Nothing is lost either way — the
/// structured slot carries the fact, and the display renderer states it.
///
/// Fires only for a line that (a) contains the `gate` anchor, (b) carries at
/// least one non-numeric annotation, and (c) the shared recognizers resolve to
/// the `gate` move. Anything else returns null and takes the normal path.
FigureMatch? _gateAnnotation(String scrubbed) {
  final base = _annotatedMatch(scrubbed, _gateAnchor, 'gate');
  if (base == null) return null;
  final match = base.match;

  String? whom;
  final kept = <String>[];
  for (final body in base.annotations) {
    // Only the FIRST resolvable "<dancers> forward" is consumed; a second one
    // would mean the line names two forward-walking sides, which no source
    // does — so it is kept verbatim rather than silently overwriting.
    final forward = whom == null ? _forwardDancers(body) : null;
    if (forward != null) {
      whom = forward;
    } else {
      kept.add(body);
    }
  }
  if (whom == null && kept.isEmpty) return null;

  return _withAnnotationNote(
    match,
    _joinAnnotations(kept),
    // Never clobber a `whom` the grammar itself resolved.
    extraParams: (whom != null && !match.params.containsKey('whom'))
        ? {'whom': whom}
        : const {},
  );
}

/// A [FigureMatch] the shared recognizers produced for an ANNOTATED line, plus
/// the annotation bodies that were stripped before they saw it.
class _AnnotatedMatch {
  const _AnnotatedMatch(this.match, this.annotations);
  final FigureMatch match;
  final List<String> annotations;
}

/// The one shared entry point for every annotation-preserving pre-recognizer
/// (`gate` since v22, `courtesy_turn` since v23).
///
/// [_stripAnnotations] drops `()`/`[]` for RECOGNITION, so without this a
/// structured match silently loses text the custom fallback keeps. Each caller
/// supplies its own [anchor] and expected [moveId]; this does the common work
/// once — cheap anchor test, BOUNDED annotation extraction, then delegation to
/// [recognizeSharedFigureLine] so no move's grammar is ever duplicated here and
/// no pre-recognizer can recurse back into a front-end.
///
/// Returns null (→ the normal path) unless the line has the anchor, carries at
/// least one non-numeric annotation, AND actually resolves to [moveId]. That
/// last condition is what stops, say, an annotated chain line that merely
/// mentions a courtesy turn from being claimed.
///
/// All bounding lives in [_annotations] / [_joinAnnotations] — `_maxAnnotations`,
/// `_maxAnnotationNote`, the per-run length cap inside `_annotationRe`, and
/// rune-safe truncation. Import text is untrusted (OWASP), and keeping the caps
/// in ONE place is why a new caller cannot accidentally introduce an unbounded
/// note.
_AnnotatedMatch? _annotatedMatch(
  String scrubbed,
  RegExp anchor,
  String moveId,
) {
  if (!anchor.hasMatch(scrubbed)) return null;
  final annotations = _annotations(scrubbed);
  if (annotations.isEmpty) return null;
  final match = recognizeSharedFigureLine(
    scrubbed,
    recognitionNormalize: _stripAnnotations,
  );
  if (match == null || match.moveId != moveId) return null;
  return _AnnotatedMatch(match, annotations);
}

/// Rebuilds [match] with [note] attached (and any [extraParams] merged in).
/// [subjectStated] says the extra params name the subject the recognizer
/// assumed, so the result no longer assumes it.
///
/// Notes COMBINE ([combineFigureNotes]) rather than one winning: resolving this
/// with `match.note ?? note` silently discarded the annotation whenever the
/// shared recognizer had already set its own note. That was a no-op for `gate`
/// and `courtesy_turn` (neither shared match carries a note of its own), but it
/// is live on 40 corpus lines through the `;`-clause note path — and, since
/// #733, on the `walk forward to <dancer>` lines too, where the recognizer's
/// own `to n2` destination note must not be displaced by a trailing
/// parenthetical. All three paths use the one combiner.
FigureMatch _withAnnotationNote(
  FigureMatch match,
  String? note, {
  Map<String, Object?> extraParams = const {},
  bool subjectStated = false,
}) => FigureMatch(
  match.moveId,
  params: <String, Object?>{...match.params, ...extraParams},
  note: combineFigureNotes(match.note, note),
  assumedSubject: match.assumedSubject && !subjectStated,
);

/// The dancer set an annotation names as walking FORWARD, or `null` when the
/// annotation is not a "`<dancers>` forward" statement or names a set we do not
/// model. The trailing `forward` is REQUIRED — it is the word that makes the
/// annotation mean the same thing as the merged move's `whom`.
String? _forwardDancers(String body) {
  final trimmed = body.trim();
  final m = _forwardRe.firstMatch(trimmed);
  if (m == null) return null;
  return resolveDancerSetPhrase(m.group(1)!);
}

/// `{1,40}` bounds the dancer phrase; anything longer is prose, not a dancer
/// set, and falls through to note-only.
final RegExp _forwardRe = RegExp(
  r'^(.{1,40}?)\s+forward$',
  caseSensitive: false,
);

final RegExp _gateAnchor = RegExp(r'\bgates?\b', caseSensitive: false);

// --- Mirror figures (taxonomy v41, #2829) -------------------------------------

/// The Caller's Box writes who splits whom in a mirror figure as an
/// annotation: `Neighbor mirror allemande 1 & 1/2 (ones split twos)`, on 273
/// of the corpus's split lines (#2829). [_stripAnnotations] drops it for
/// recognition, so, as for the gate's `(twos forward)`, this reads the line
/// through the shared recognizers and then:
///
///   * **structures the first `<pair> split <pair>` annotation onto
///     `center`** when the second pair is the first one's inverse
///     ([invertPairDancerSet]); the split pair is derived from it, never
///     stored (the maintainer's ruling, 2026-12-12);
///   * **declines the line to custom** when a split names two pairs that are
///     not each other's inverse (`(ones split threes)`): storing the center
///     alone would render the wrong split pair (the agent's call, recorded on
///     the issue); and
///   * **keeps every other annotation verbatim as the note**, so a per-group
///     hand list (`(Ones R, Twos L, Threes R, Fours L)`), a split the
///     vocabulary cannot name (`(right-end pair split left-end pair)`) or one
///     that changes during the figure (`(twos split ones to begin)`) is not
///     lost.
///
/// Fires only when the line holds the word `mirror`, carries an annotation,
/// and the shared recognizers read it as a mirrored figure of one of
/// [mirrorSideParams]' moves. Anything else takes the normal path.
FigureMatch? _mirrorSplitAnnotation(String scrubbed) {
  if (!_mirrorAnchor.hasMatch(scrubbed)) return null;
  final annotations = _annotations(scrubbed);
  if (annotations.isEmpty) return null;
  final match = recognizeSharedFigureLine(
    scrubbed,
    recognitionNormalize: _stripAnnotations,
  );
  if (match == null) return null;
  final side = mirrorSideParams[contraTaxonomy.resolve(match.moveId)?.id];
  if (side == null || match.params[side] != mirrorSide) return null;
  String? center;
  final kept = <String>[];
  for (final body in annotations) {
    // Only the first split is read; a second would name two splits, which
    // no line does, so it is kept as written.
    final pair = center == null ? _splitPair(body) : null;
    if (pair == null) {
      kept.add(body);
      continue;
    }
    if (invertPairDancerSet(pair.center) != pair.split) {
      return const FigureMatch.customFallback();
    }
    center = pair.center;
  }
  return _withAnnotationNote(
    match,
    _joinAnnotations(kept),
    // Never clobber a center the line's own words stated.
    extraParams: center != null && !match.params.containsKey(mirrorCenterParam)
        ? {mirrorCenterParam: center}
        : const {},
  );
}

/// The two dancer sets of a `<pair> split <pair>` annotation, or null when
/// [body] is not one or either side names no set the vocabulary models.
({String center, String split})? _splitPair(String body) {
  final m = _splitRe.firstMatch(body.trim());
  if (m == null) return null;
  final center = resolveDancerSetPhrase(m[1]!);
  final split = resolveDancerSetPhrase(m[2]!);
  if (center == null || split == null) return null;
  return (center: center, split: split);
}

/// `{1,40}` bounds each dancer phrase, as [_forwardRe] does.
final RegExp _splitRe = RegExp(
  r'^(.{1,40}?)\s+split\s+(.{1,40})$',
  caseSensitive: false,
);

final RegExp _mirrorAnchor = RegExp(r'\bmirror\b', caseSensitive: false);

// --- Courtesy-turn annotation preservation (taxonomy v23) --------------------

/// The same gap [_gateAnnotation] closes, for `courtesy_turn`: TCB writes
/// annotations on 7 of the corpus's courtesy-turn lines — `Partner courtesy
/// turn (in center)` (x4), `[Ones and threes] Partner courtesy turn
/// (continued)` (x2), `[Sides] Partner courtesy turn (continued)` — and
/// [_stripAnnotations] drops them for recognition. Without this, adding the
/// move would make those lines structure while SILENTLY LOSING "in center",
/// "continued" and the bracketed subject, all of which the custom fallback
/// preserves today. Structuring a line must never cost information the
/// unstructured reading kept.
///
/// Simpler than the gate's counterpart, deliberately: `courtesy_turn` has no
/// slot any of these annotations could faithfully fill. "(in center)" is a
/// spatial staging note, not a dancer; "(continued)" is TCB's marker for a
/// figure that spans two phrases; "[Ones and threes]" names a set the taxonomy
/// does not model. So EVERY annotation is preserved verbatim as the note and
/// none is structured — prefer-custom applied at param granularity, the same
/// discipline that keeps `(men stay put)` note-only on a gate.
///
/// Shares [_annotatedMatch] with the gate path, so the OWASP caps
/// (`_maxAnnotations`, `_maxAnnotationNote`, the per-run length bound in
/// `_annotationRe`, rune-safe truncation) are the SAME ones — a hostile line
/// with thousands of parentheticals cannot inflate a note, and this adds no new
/// bound of its own.
///
/// Fires only for a line that (a) contains the `courtesy turn` anchor,
/// (b) carries at least one non-numeric annotation, and (c) resolves to the
/// `courtesy_turn` move through the shared recognizers. Anything else returns
/// null and takes the normal path — including, importantly, every
/// chain-embedded courtesy turn, which never resolves to this move.
FigureMatch? _courtesyTurnAnnotation(String scrubbed) {
  final base = _annotatedMatch(scrubbed, _courtesyTurnAnchor, 'courtesy_turn');
  if (base == null) return null;
  final note = _joinAnnotations(base.annotations);
  if (note == null) return null;
  return _withAnnotationNote(base.match, note);
}

final RegExp _courtesyTurnAnchor = RegExp(
  r'\bcourtesy\s+turns?\b',
  caseSensitive: false,
);

// --- Walk-forward annotation preservation (#733) -----------------------------

/// The same gap [_gateAnnotation] and [_courtesyTurnAnnotation] close, for the
/// `walk forward to <dancer>` lines #733 maps onto `pass_through`.
///
/// Exactly TWO lines of the `Permission: full` corpus spell the travel out in
/// a parenthetical — `Walk forward to N2 (women going on slight right
/// diagonal, men on slight left diagonal)` and its N3 mirror. That count is
/// stated inline because it is the whole justification for this
/// pre-recognizer's existence: at zero lines the code would be dead, and the
/// same population basis the `walk forward` census uses applies. Without it,
/// [_stripAnnotations] drops the parenthetical for recognition, so teaching
/// the recognizer those lines would make them structure while SILENTLY LOSING
/// the per-role diagonals the custom fallback preserves today. Structuring a
/// line must never cost information the unstructured reading kept.
///
/// `pass_through` has no slot any of this could faithfully fill, so EVERY
/// annotation is preserved verbatim as the note and none is structured — and
/// the recognizer's own `to <dancer>` destination note LEADS it (see
/// [_withAnnotationNote]), never being displaced by it.
///
/// Shares [_annotatedMatch] with the gate and courtesy-turn paths, so the OWASP
/// caps (`_maxAnnotations`, `_maxAnnotationNote`, the per-run length bound in
/// `_annotationRe`, rune-safe truncation) are the SAME ones; this adds no new
/// bound of its own.
///
/// Anchored on `walk forward` specifically, not on `pass_through` as a move, so
/// it claims ONLY the lines this change makes structurable: an ordinary
/// `Pass through across (PR)` line keeps its existing (annotation-stripped)
/// reading untouched.
FigureMatch? _walkForwardAnnotation(String scrubbed) {
  final base = _annotatedMatch(scrubbed, _walkForwardAnchor, 'pass_through');
  if (base == null) return null;
  final note = _joinAnnotations(base.annotations);
  if (note == null) return null;
  return _withAnnotationNote(base.match, note);
}

final RegExp _walkForwardAnchor = RegExp(
  r'\bwalk\s+forward\b',
  caseSensitive: false,
);

// --- Chain / promenade / right-and-left-through annotation preservation
// (#729) --------------------------------------------------------------------

/// The same gap [_gateAnnotation], [_courtesyTurnAnnotation] and
/// [_walkForwardAnnotation] close, for `chain`, `promenade` and
/// `right_left_through`.
///
/// TCB pairs these three high-frequency moves with a courtesy-turn
/// qualifier IN A PARENTHETICAL far more often than the moves this issue's
/// predecessors touched — `Ladies chain to partner (optional double
/// courtesy turn)`, `Partner promenade across (without courtesy turn)`,
/// `[Ones and twos] Same-role right and left through with neighbor`. Because
/// [_stripAnnotations] drops `()`/`[]` for recognition, all three used to
/// structure while SILENTLY LOSING the qualifier — and, for the negating
/// wordings ("without courtesy turn"), the structured figure was left
/// asserting the OPPOSITE of what the source said. That is the shape #295
/// declined to fix inline (chain/promenade are two of the highest-frequency
/// moves in the corpus, so blast radius had to be measured first, not
/// assumed) and #729 measures and closes it.
///
/// **Locked design ruling (owner, #729): preserve-as-note for EVERY
/// qualifier, additive or negating — never decline these lines to custom.**
/// A `courtesyTurn` taxonomy flag was raised and explicitly declined: adding
/// one would mean the taxonomy needs to know a courtesy turn *could* have
/// happened on a chain/promenade/right-and-left-through, which is a much
/// bigger and more speculative modeling question than "preserve the words
/// the source actually wrote". The consequence, adopted deliberately: the
/// structured figure still asserts the un-negated choreography (a `chain`
/// still IS a chain; nothing marks it "no courtesy turn"), while the
/// contradicting words live in the note, readable by a caller/dancer but not
/// machine-checkable against the figure's own params. A future modeler who
/// wants that checkable is welcome to add the flag additively (as
/// `promenade.singleFile` did, #634) — this pre-recognizer does not foreclose
/// it, it just does not attempt it.
///
/// `chain` and `right_left_through` already emit their OWN note
/// (`` `to <dancer>` `` / `` `same-role` `` or `` `with N2` ``), so without
/// [_withAnnotationNote]'s combine fix a naive `existing ?? added` would make
/// these two pre-recognizers silent no-ops whenever that note already fired —
/// invisible, because *a* note is still present, just not the annotation.
/// That combine fix already landed (motivated by this exact collision,
/// foreseen while #733 wired up its own annotation-preserving pre-recognizer)
/// — this PR only adds the three new pre-recognizers that actually exercise
/// it for these moves. `promenade` carries no note of its own, so it never
/// collides; it is still wired in here so all three moves share one mechanism
/// rather than two being "fixed" and one being left with the original silent
/// drop.
///
/// Measured over the `Permission: full` Caller's Box corpus (see
/// `docs/research/callersbox.md`'s figure-line census for #729): of
/// 117,981 lines across 12,001 dances, **0 move IDs, 0 beat totals and 0
/// custom/structured flips change** — this pre-recognizer only ever adds or
/// extends a `note`. **1,061** figures gain or change a note:
/// `right_left_through` 594 (mostly a bracketed subject group — `[Ones and
/// twos]`, `[Twos and threes]` — combining with the move's own
/// `` `same-role` `` note), `chain` 416 (mostly `(along the set)`/`(across
/// the set)`/`[those who can]`/`[Groups of four]` combining with the move's
/// own `` `to <dancer>` `` note), and `promenade` 51 (no collision — a
/// straightforward add, including this issue's own two example lines).
FigureMatch? _chainAnnotation(String scrubbed) {
  final base = _annotatedMatch(scrubbed, _chainAnchor, 'chain');
  if (base == null) return null;
  final note = _joinAnnotations(base.annotations);
  if (note == null) return null;
  return _withAnnotationNote(base.match, note);
}

/// See [_chainAnnotation]. `promenade` has no note of its own (no collision),
/// but shares the same mechanism for consistency — plus two TCB whole-set
/// idioms the shared recognizer cannot read:
///
/// * **`around the major set`**, anywhere on the line — at the end, before an
///   annotation (`… around the major set (backwards)`), or before a
///   destination (`… around the major set to N2`). It is kept as the note
///   `around the major set`. Before this, the phrase was only recognised at
///   the very END of the line; anywhere else, this pre-recognizer declined and
///   the normal path's [_tcbRecognitionNormalize] stripped the phrase AND
///   every annotation for recognition, so the line structured with no note at
///   all — `Neighbor promenade clockwise around the major set (backwards)`
///   silently became a bare `neighbors promenade clockwise`.
/// * **A destination** — a bare `to <dancer>` tail
///   (`… around the major set to N2`, `… to partner`) or a whole-annotation
///   `(to <dancer>)`. A tail that
///   names exactly one dancer set ([resolveDancerSetPhrase]) fills
///   `promenade.destination` (taxonomy v29); a tail that does not (`to next`,
///   `to place`, `to shadow S4`) is left as leftover words, so the shared
///   recognizer rejects the line and it stays custom.
///
/// **The destination's words are ALSO kept in the note** unless the line states
/// a `where` other than `across`. The renderer shows the destination clause
/// only when the effective `where != 'across'` (the v30 gate, see
/// `promenade.destination` in `contra_taxonomy.dart`), and TCB's whole-set
/// lines never state a `where`, so the effective `where` is the `across`
/// default and the structured destination does not render. Dropping the words
/// from the note would make the destination invisible on every such line. The
/// param still earns its place: it is the filterable fact, the same one the
/// ContraDB dialect fills. On a line that DOES state `along`, the clause
/// renders, so the words are consumed rather than printed twice.
///
/// Single-file lines never resolve to `promenade` here: the shared recognizer
/// does not read `single file`. A `clockwise`/`counterclockwise` one around
/// the major set is [_singleFileWholeSetPromenade]'s (#2331, listed first); a
/// counter-rotating one (`Single file promenade around the major set to N3
/// (role1s cw in center, …)`) stays custom.
FigureMatch? _promenadeAnnotation(String scrubbed) {
  if (!_promenadeAnchor.hasMatch(scrubbed)) return null;
  final annotations = _annotations(scrubbed);
  var bare = blankBracketedAnnotations(scrubbed);
  final wholeSet = _aroundMajorSetRe.hasMatch(bare);
  bare = bare.replaceFirst(_aroundMajorSetRe, ' ').trim();

  String? destination;
  String? destinationNote;
  final tail = _promenadeDestinationTailRe.firstMatch(bare);
  if (tail != null) {
    destination = resolveDancerSetPhrase(tail.group(1)!);
    // An unresolvable tail is left in place: the shared recognizer then
    // rejects the leftover words and the line stays custom.
    if (destination != null) {
      destinationNote = tail.group(0)!.trim();
      bare = bare.substring(0, tail.start);
    }
  }
  // `(to N2)`: an annotation that is ENTIRELY a destination. A bare tail, when
  // present, wins, and this annotation is then kept as an ordinary one.
  int? destinationAnnotation;
  if (destination == null) {
    for (var i = 0; i < annotations.length; i++) {
      final m = _promenadeDestinationAnnotationRe.firstMatch(annotations[i]);
      final d = m == null ? null : resolveDancerSetPhrase(m.group(1)!);
      if (d != null) {
        destination = d;
        destinationAnnotation = i;
        break;
      }
    }
  }

  final match = recognizeSharedFigureLine(
    bare,
    recognitionNormalize: _stripAnnotations,
  );
  if (match == null || match.moveId != 'promenade') return null;
  // Only when the line itself states a `where` other than `across` does the
  // renderer show the destination clause; then the param carries the words and
  // repeating them in the note would print them twice.
  final where = match.params['where'];
  final destinationRenders = where != null && where != 'across';
  final notes = [
    ?_joinAnnotations([
      for (var i = 0; i < annotations.length; i++)
        if (!(destinationRenders && i == destinationAnnotation)) annotations[i],
    ]),
    if (wholeSet) 'around the major set',
    if (!destinationRenders) ?destinationNote,
  ];
  if (notes.isEmpty && destination == null) return null;
  return _withAnnotationNote(
    match,
    notes.isEmpty ? null : notes.join('; '),
    extraParams: destination == null ? const {} : {'destination': destination},
  );
}

/// A trailing `to <dancer>` destination on a promenade line, after annotations
/// and `around the major set` are removed. `{1,40}` bounds the dancer phrase.
final RegExp _promenadeDestinationTailRe = RegExp(
  r'\s+to\s+(\S.{0,39}?)\s*$',
  caseSensitive: false,
);

/// An annotation body that is entirely a destination: `to N2`.
final RegExp _promenadeDestinationAnnotationRe = RegExp(
  r'^to\s+(\S.{0,39}?)$',
  caseSensitive: false,
);

/// See [_chainAnnotation]. The anchor accepts both `right and left through`
/// and `right left through`, matching the `and` being optional in the shared
/// recognizer's own grammar (`figure_parser.dart`), so the pre-recognizer's
/// cheap anchor test never rejects a line the delegated grammar would go on
/// to accept.
FigureMatch? _rightLeftThroughAnnotation(String scrubbed) {
  final base = _annotatedMatch(
    scrubbed,
    _rightLeftThroughAnchor,
    'right_left_through',
  );
  if (base == null) return null;
  final note = _joinAnnotations(base.annotations);
  if (note == null) return null;
  return _withAnnotationNote(base.match, note);
}

final RegExp _chainAnchor = RegExp(r'\bchains?\b', caseSensitive: false);
final RegExp _rightLeftThroughAnchor = RegExp(
  r'\bright\s+(and\s+)?left\s+through\b',
  caseSensitive: false,
);

// --- Star-promenade center annotation (taxonomy v26 #843, v41 #2789) --------

/// TCB states the CENTER of a star promenade in a trailing parenthetical —
/// `Neighbor star promenade 1/2 (WR)`, `Partner star promenade 3/4 (ML)` — and
/// [_stripAnnotations] drops it for recognition. Since taxonomy v41 (#2789) a
/// single mapped `<people-code><R|L>` cell fills `center` and `centerHand`:
/// `(ML)` is `center: role1s, centerHand: left`. Until then the cell was kept
/// as the note `role1s by the left in the center`, which the one-time
/// `starPromenadeCenterNoteMigrationDoneKey` pass moves into the params.
///
/// **The parenthetical does NOT qualify `who`.** `(WR)` notates *"the women
/// have right hands in the center"*, while `who` names the dancer you PICK UP
/// on the side (#843). The two facts coexist, and TCB's own flutterwheel
/// decomposition shows both in one figure:
///
/// ```
/// (8) Neighbor flutterwheel  ->  (4) Women allemande right 1/2
///                            +  (4) Neighbor star promenade 1/2 (WR)
/// ```
///
/// `who` is `neighbors`; `(WR)` names the women. Different sets, so **`who` is
/// never written or overwritten here**: it comes from the prose subject via
/// the shared recognizer. The center is stored as a canonical token
/// (`role2s`), never `W`/`M`, so it renders in the active dialect.
///
/// Conservative, and shares [_annotatedMatch] with the gate / courtesy-turn /
/// walk-forward / chain paths — so the OWASP caps (`_maxAnnotations`,
/// `_maxAnnotationNote`, the per-run length bound in `_annotationRe`, rune-safe
/// truncation) are the SAME ones and this adds no new bound. Only the FIRST
/// annotation that is exactly one mapped `<people-code><R|L>` cell is read, as
/// `_gateAnnotation` reads only its first `<dancers> forward`; and not when the
/// line's own words state a different hand. A second mapped cell, or one
/// whose hand the line contradicts, stays in the note as the pre-v41 phrase
/// (`role1s by the left in the center`). Everything else — a multi-cell run,
/// an unmapped people code (`Ph`, `SRN`, …), a missing or non-`R`/`L`
/// tail — is PRESERVED VERBATIM as the note rather than approximated onto a
/// token that means something else.
FigureMatch? _starPromenadeAnnotation(String scrubbed) {
  final base = _annotatedMatch(
    scrubbed,
    _starPromenadeAnchor,
    'star_promenade',
  );
  if (base == null) return null;
  final match = base.match;
  final statedHand = match.params['centerHand'];

  ({String center, String hand})? read;
  final kept = <String>[];
  for (final body in base.annotations) {
    final cell = _centerHandCell(body);
    if (cell != null &&
        read == null &&
        !match.params.containsKey('center') &&
        ParamVocab.dancerSets.contains(cell.center) &&
        (statedHand == null || statedHand == cell.hand)) {
      read = cell;
    } else {
      // A cell not read into the params keeps the canonical phrase it was
      // written as until v41, so it renders in the active dialect rather than
      // as a gendered `W`/`M`.
      kept.add(
        cell == null
            ? body
            : '${cell.center} by the ${cell.hand} in the center',
      );
    }
  }
  if (read == null && kept.isEmpty) return null;
  return _withAnnotationNote(
    match,
    _joinAnnotations(kept),
    extraParams: read == null
        ? const {}
        : {'center': read.center, 'centerHand': read.hand},
  );
}

/// `<people-code><R|L>` → the center's canonical dancer token and its hand,
/// or `null` when the body is not exactly one such cell (the caller then keeps
/// it verbatim). The caller fills the params only with a token `center`
/// offers: another would fail validation and send the whole line to custom.
///
/// Deliberately STRICTER than the pass-list decoders: a star promenade has one
/// center, so a `;`-run states something this phrasing cannot express, and is
/// left verbatim rather than being collapsed onto its first cell.
({String center, String hand})? _centerHandCell(String body) {
  final cell = body.trim().toLowerCase();
  if (cell.length < 2 || cell.contains(';')) return null;
  final handChar = cell[cell.length - 1];
  final hand = handChar == 'r'
      ? 'right'
      : handChar == 'l'
      ? 'left'
      : null;
  if (hand == null) return null;
  final center = tcbPassPerson(cell.substring(0, cell.length - 1));
  if (center == null) return null;
  return (center: center, hand: hand);
}

final RegExp _starPromenadeAnchor = RegExp(
  r'\bstar\s+promenades?\b',
  caseSensitive: false,
);

final RegExp _promenadeAnchor = RegExp(
  r'\bpromenades?\b',
  caseSensitive: false,
);

// --- Bare long wave (#2331) -------------------------------------------------

/// TCB's bare `form long wave` (no `in center`, no article): the long waves
/// along the sides of the set, so `form_long_waves`, with `who` the
/// [ParamVocab.unspecified] sentinel because the line does not say who faces
/// in. Maintainer ruling (#2331): forming a long wave IN THE CENTRE is a
/// different figure (`form_a_long_wave`), and the two must not be conflated —
/// the shared `_formLongWave` reads both spellings as the centre wave, which
/// is right for `form long wave in center` and for ContraDB's own `form a long
/// wave`, so this lives in the TCB dialect only.
///
/// A balance line after it supplies the facing and the hands (the adapter's
/// trailing-balance fold), and a balance that says `in center` turns it back
/// into the centre wave (the adapter's in-centre follower rule).
///
/// Annotations: prose (`(release right hands)`) is kept as the note, by the
/// same lowercase shape rule as [_proseAnnotation]. A people-code annotation
/// states the holds, and reads exactly as on a long-wave balance (#2331
/// follow-up, maintainer: "we just talked about what the annotations mean"):
/// `(P2L, P3R, women face in)` → partners by the left, next partners by the
/// right, role2s facing in ([tcbLongWaveHolds]). A code annotation that does
/// not decode, or a square bracket (`[M1 with N2, W1 with N1]`, which names no
/// hand), keeps the line custom rather than lose it.
FigureMatch? _tcbBareLongWave(String scrubbed) {
  final words = _stripAnnotations(
    scrubbed.toLowerCase(),
  ).split(_wsRe).where((w) => w.isNotEmpty).toList();
  if (words.length != 3 ||
      words[0] != 'form' ||
      words[1] != 'long' ||
      words[2] != 'wave') {
    return null;
  }
  if (scrubbed.contains('[') || scrubbed.contains(']')) {
    return const FigureMatch.customFallback();
  }
  final annotations = _parenAnnotations(scrubbed);
  final notes = <String>[];
  Map<String, Object?>? holds;
  for (final body in annotations) {
    final codeShaped = body
        .split(',')
        .map((f) => f.trim())
        .any(_bareLongWaveCodeField.hasMatch);
    if (codeShaped) {
      // One hold annotation, decoded whole, or the line stays custom.
      if (holds != null) return const FigureMatch.customFallback();
      holds = tcbLongWaveHolds(body, facingRequired: false);
      if (holds == null) return const FigureMatch.customFallback();
      continue;
    }
    if (!_annotationBodyHasLowercase(body) || _looksLikePerRoleBody(body)) {
      return const FigureMatch.customFallback();
    }
    notes.add(body);
  }
  return FigureMatch(
    'form_long_waves',
    params: holds ?? const {'who': ParamVocab.unspecified},
    note: _joinAnnotations(notes),
  );
}

/// The long-wave holds a TCB annotation states, as `form_long_waves` params,
/// or null when it is not exactly that shape (#2331):
///
/// * `<pair><H>` — the pair held by hand H: `whom`, `whomHand`;
/// * `<pair><H>, <pair'><H'>` — the pair held by the other hand too, `whom2`:
///   the hands must be opposite and the pairs different;
/// * either, then `<role> face in` — who faces in, `who`.
///
/// Fields in source order: the first pair is `whom`. A pair is a relationship
/// people code [tcbPassPerson] reads (`N`, `N2`, `P3`, `S`, …), never a role or
/// couple code (`M`, `W`, `1`, `2`), which names a wave's centre, not a hold
/// along the side. Roles reach here already scrubbed (`women face in` →
/// `role2s face in`). With [facingRequired] false (a forming line) a missing
/// facing is `who: unspecified`; a balance line must state it.
///
/// [balanceReading] is the wider reading of a BALANCE line (#3023), which a
/// forming line does not share (its `form long wave (twos face in)` keeps the
/// facing as a note, and `(1R)` stays text):
///
/// * the facing alone is a reading, `who` only: `(twos face in)`;
/// * a couple code is a hold, `1` the ones and `2` the twos, as the maintainer
///   ruled (2026-12-14): `(1R)` is the ones holding right hands in the wave.
///   It needs no facing, whose `who` is then `unspecified`. It stands alone
///   or before the facing; a couple code beside a second hold, `M` and `W` are
///   not read here.
///
/// A balance line this declines is read field by field instead
/// (`tcbBalanceWaveInPart`).
Map<String, Object?>? tcbLongWaveHolds(
  String annotation, {
  bool facingRequired = true,
  bool balanceReading = false,
}) {
  final parts = annotation
      .toLowerCase()
      .split(',')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty || parts.length > 3) return null;
  final facing = _longWaveFacingRe.firstMatch(parts.last);
  final codes = facing == null ? parts : parts.sublist(0, parts.length - 1);
  if (codes.isEmpty) {
    // A facing alone: no hold to read (`facing` is set, as `parts` is not
    // empty and `codes` is every part but the facing).
    return balanceReading ? {'who': facing!.group(1)!} : null;
  }
  if (codes.length > 2) return null;
  final first = _longWaveHold(
    codes.first,
    coupleCodes: balanceReading && codes.length == 1,
  );
  if (first == null) return null;
  if (facing == null && facingRequired && !(balanceReading && first.couple)) {
    return null;
  }
  String? whom2;
  if (codes.length == 2) {
    final second = _longWaveHold(codes.last);
    if (second == null ||
        second.hand == first.hand ||
        second.who == first.who) {
      return null;
    }
    whom2 = second.who;
  }
  return {
    'whom': first.who,
    'whomHand': first.hand,
    'whom2': ?whom2,
    'who': facing?.group(1) ?? ParamVocab.unspecified,
  };
}

({String who, String hand, bool couple})? _longWaveHold(
  String field, {
  bool coupleCodes = false,
}) {
  final m = _longWaveHoldRe.firstMatch(field);
  if (m == null) return null;
  final code = m.group(1)!;
  final hand = m.group(2) == 'r' ? 'right' : 'left';
  final couple = coupleCodes ? _longWaveCoupleCodes[code] : null;
  if (couple != null) return (who: couple, hand: hand, couple: true);
  if (_longWaveRoleCodes.contains(code)) return null;
  final who = tcbPassPerson(code);
  if (who == null) return null;
  return (who: who, hand: hand, couple: false);
}

/// The couple codes of a balance line's hold (#3023): `1` the ones, `2` the twos.
const Map<String, String> _longWaveCoupleCodes = {'1': 'ones', '2': 'twos'};

/// The role and couple codes: a wave's centre, never a long wave's hold.
const Set<String> _longWaveRoleCodes = {'m', 'w', '1', '2'};

/// A people code plus a trailing `r`/`l` hand (lowercased). Anchored, bounded.
final RegExp _longWaveHoldRe = RegExp(r'^([a-z0-9]{1,3})([rl])$');

/// `<role> face in`, roles already scrubbed. Anchored.
final RegExp _longWaveFacingRe = RegExp(r'^(role1s|role2s|ones|twos) face in$');

/// One people-code-plus-hand field of a TCB annotation (P2L, N1R, SR, P-1R),
/// the shape that names a hold. Anchored and bounded.
final RegExp _bareLongWaveCodeField = RegExp(r'^[A-Za-z]{1,2}-?\d{0,2}[RL]$');

// --- Single-file promenade around the major set (#2331) ---------------------

/// TCB's `Single file promenade counterclockwise around the major set to N2`:
/// the whole set travels single file to the next neighbors — a promenade
/// around the major set (maintainer ruling, #2331), not the single-file
/// circle [_singleFileCircleRecognizer] reads for `Single file promenade
/// clockwise 3/4`, whose unstated `places` would read as a three-place circle
/// in the hands four.
///
/// The figure is `promenade{singleFile: true, where: along, direction,
/// destination}`, the shape the ContraDB dialect gives its own whole-set
/// single-file promenade except for `who`: `along` because the single-file
/// display always shows `where`, and the `across` default would state a
/// direction the source never did. `direction` is the spin word as written (a
/// promenade's `direction` is a rotation, unlike a circle's left/right). No
/// `who` is written: TCB's promenade path never writes an unstated subject,
/// and the single-file display drops it anyway. So the two differ there:
/// ContraDB's writes `who: everyone`, while this one's subject is assumed and
/// its effective `who` is the promenade's default, `partners`, which the
/// editor shows and a walkthrough snippet or an Advanced search by dancers
/// matches on (pre-release audit finding C-11; the maintainer ruled to correct
/// this sentence and leave the figure as it is). `around the major set` and any other
/// annotation stay in the note; the destination's words do not, because
/// `where: along` renders the destination clause (the rule
/// [_promenadeAnnotation] applies).
///
/// A whole-set line it cannot read whole — a destination that names no dancer
/// set (`to shadow S4`), a places amount, or an annotation describing two
/// rings turning opposite ways (`(inner ring ccw, outer ring cw)`) — stays
/// custom rather than fall through to the circle. A line with no rotation word
/// is not this shape (the counter-rotating `Single file promenade around the
/// major set (… cw in center, …)` lines) and is left to the existing path.
FigureMatch? _singleFileWholeSetPromenade(String scrubbed) {
  final head = _singleFileSpinRe.firstMatch(scrubbed);
  if (head == null) return null;
  var rest = scrubbed.substring(head.end).trimLeft();
  final places = _placesRe.firstMatch(rest);
  final hadPlaces = places != null && places.end > 0;
  if (hadPlaces) rest = rest.substring(places.end).trimLeft();
  final around = _aroundMajorSetLeadRe.firstMatch(rest);
  if (around == null) return null;
  if (hadPlaces) return const FigureMatch.customFallback();
  rest = rest.substring(around.end);

  final annotations = _annotations(rest);
  if (annotations.any(_counterRotationRe.hasMatch)) {
    return const FigureMatch.customFallback();
  }
  final bare = blankBracketedAnnotations(rest).trim();

  String? destination;
  if (bare.isNotEmpty) {
    final tail = _promenadeDestinationTailRe.firstMatch(' $bare');
    if (tail == null || tail.start != 0) {
      return const FigureMatch.customFallback();
    }
    destination = resolveDancerSetPhrase(tail.group(1)!);
    if (destination == null) return const FigureMatch.customFallback();
  }
  final notes = <String>[];
  for (final body in annotations) {
    final m = _promenadeDestinationAnnotationRe.firstMatch(body);
    final d = m == null ? null : resolveDancerSetPhrase(m.group(1)!);
    if (d != null && destination == null) {
      destination = d;
      continue;
    }
    notes.add(body);
  }
  final note = [?_joinAnnotations(notes), 'around the major set'].join('; ');
  return FigureMatch(
    'promenade',
    params: {
      'singleFile': true,
      'where': 'along',
      'direction': head.group(1)!.toLowerCase(),
      'destination': ?destination,
    },
    note: note,
    assumedSubject: true,
  );
}

/// `single file promenade clockwise|counterclockwise` at the start of a line.
final RegExp _singleFileSpinRe = RegExp(
  r'^\s*single\s+file\s+promenade\s+(clockwise|counterclockwise)\b',
  caseSensitive: false,
);

/// `around [the] [major] set` at the start of what follows the spin word.
final RegExp _aroundMajorSetLeadRe = RegExp(
  r'^around\s+(?:the\s+)?(?:major\s+)?set\b',
  caseSensitive: false,
);

/// An annotation describing counter-rotating rings: `cw`/`ccw`, `ring`,
/// `in center`, `on outside`.
final RegExp _counterRotationRe = RegExp(
  r'\b(?:cw|ccw|rings?|in\s+(?:the\s+)?center|on\s+(?:the\s+)?outside)\b',
  caseSensitive: false,
);

// --- Single-file circle recognition (taxonomy v27, issue #840 / #749) --------

/// TCB writes a single-file circulation around the ring as a promenade with a
/// rotation direction: `Single file promenade clockwise` (= circle left) and
/// `Single file promenade counterclockwise` (= circle right). The same words
/// followed by `around the major set` are a whole-set travel, not a ring, and
/// are [_singleFileWholeSetPromenade]'s (#2331), listed before this one.
///
/// **Mapping to taxonomy.** These map to `circle` with `direction: 'left'` /
/// `direction: 'right'` and `singleFile: true`. The choice of `circle` (not
/// `promenade`) is consistent with the taxonomy's own reasoning for the flag
/// (`contra_taxonomy.dart`: a single-file circulation around the ring is a
/// single-file CIRCLE; `direction` already covers left/right).
///
/// **Clockwise = left** (counter-intuitive, but correct for contra): a circle
/// left travels clockwise when viewed from above. This mapping is documented
/// here explicitly because a future reader will otherwise assume it is inverted.
///
/// An optional fractional count or whole-number `N places` after the direction
/// word is recognised as `places` (tolerant-decode). Supported forms:
/// - Whole numbers of places: `4 places`, `3 places`
/// - A bare whole number counts times around, as `Circle left 1` does: `1` →
///   4 (Hudson's failure-sheet note on Frannie's Alarm Clock, #12216,
///   2026-12-04: "the 1 here means once around, not one place"), and a whole
///   number and a fraction more, however joined: `1 & 1/4`, `1 and 1/4`,
///   `1-1/4`, `1 1/4` → 5, `1 & ½` → 6 (a non-quarter part rounds, below)
/// - Slash fractions (N/4 or N/2 notation): `3/4` → 3, `1/2` → 2, `1/4` → 1
/// - Glyph fractions: `¾` → 3, `½` → 2, `¼` → 1
/// - Mixed-number glyphs: `1½` → 6, `1¼` → 5, `1¾` → 7
/// - Non-quarter fractions (`5/8`, `2/3`, `⅔`, `1⅛`), ROUNDED to the nearest
///   quarter place by [roundFractionToQuarters] (maintainer ruling; ties
///   round half up, so `5/8` → 3). The source amount leads the note (`5/8`),
///   so the figure never silently claims ¾ where the source said ⅝.
/// An explicit `place`/`places` unit accepts only whole numbers: fractional
/// places decline to custom rather than being read as fractions of a turn.
/// Anything else the decoder can't resolve is left in the note as source text.
/// An amount that matches [_placesRe] but is not a decodable fraction at all
/// (`5/3`, `1/32`), fractional `places`, or a bare or mixed number that comes
/// to more than 10 places (`3` times around, `2 & 3/4`; `N places` is not
/// bounded), declines to custom rather than landing in the note — see
/// [_declineSingleFileCircle].
/// The regex places slash/glyph alternatives before the bare-integer
/// alternative so that `3/4` is never mis-parsed as `3` with `/4` orphaned.
///
/// A trailing `(…)` annotation is NOT stripped before this recognizer fires —
/// pre-recognizers run on the raw scrubbed text, before `_normalize` applies
/// [_stripAnnotations] (`figure_parser.dart:116`). If the annotation survives
/// the direction+places parse it lands in the note, which is correct: `(NL)`
/// in `Single file promenade clockwise (NL)` is a caller's annotation and
/// belongs in the note field.

/// Vetoes TCB "Single file promenade clockwise/counterclockwise {fraction}"
/// lines where the places fraction is present but not decodable as a quarter
/// count, so they reach the custom fallback rather than being structured.
///
/// **Why this veto is necessary.** The pre-recognizer list runs in declaration
/// order and `_promenadeAnnotation` fires before `_singleFileCircleRecognizer`.
/// Its anchor (`\bpromenades?\b`) matches this phrase, so returning `null` from
/// the circle recognizer would hand the line to `_promenadeAnnotation` and
/// structure it as a `promenade` — wrong move, wrong count. The veto runs
/// BEFORE every pre-recognizer (`figure_parser.dart:241`), so it intercepts
/// the line first and forces custom. The pattern mirrors
/// [_declineStarPromenade] in `contradb_figure_dialect.dart`.
///
/// Only fires when `_placesRe` matches a token that `_parsePlaces` cannot
/// decode — a slash amount that is neither a quarter nor a proper fraction
/// [roundFractionToQuarters] accepts (`5/3`, `1/32`), or an amount past 10
/// places (a bare `3` or more times around, `2 & 3/4`). Quarter fractions
/// (¼ ½ ¾ 1¼ 1½ 1¾, 1/4 3/4 etc.), non-quarter fractions (⅓ ⅔ ⅛ ⅜ ⅝ ⅞, 1/3,
/// 5/8, `1 & 1/3` — rounded to the nearest quarter, with the source amount
/// kept in the note), integer `N places` and smaller whole numbers pass through
/// and are structured. A fractional amount with an explicit `place`/`places`
/// unit declines instead.
bool _declineSingleFileCircle(String scrubbed) {
  final lower = scrubbed.toLowerCase().trim();
  const prefix = 'single file promenade ';
  if (!lower.startsWith(prefix)) return false;
  final rest = lower.substring(prefix.length).trimLeft();

  final String tail;
  if (rest.startsWith('clockwise')) {
    tail = rest.substring('clockwise'.length).trimLeft();
  } else if (rest.startsWith('counterclockwise')) {
    tail = rest.substring('counterclockwise'.length).trimLeft();
  } else {
    return false;
  }

  if (tail.isEmpty) return false;
  final m = _placesRe.firstMatch(tail);
  if (m == null) return false;
  return _parsePlaces(m.group(0)!) == null; // matched but undecodable
}

FigureMatch? _singleFileCircleRecognizer(String scrubbed) {
  // `source` and `lower` are always the same length: both trim the same text,
  // so suffix arithmetic `source.substring(source.length - tail.length)`
  // recovers source casing without a length-mismatch risk.
  final source = scrubbed.trim();
  final lower = source.toLowerCase();
  const prefix = 'single file promenade ';
  if (!lower.startsWith(prefix)) return null;
  final rest = lower.substring(prefix.length).trimLeft();

  String turn;
  String tail;
  if (rest.startsWith('clockwise')) {
    turn = 'left'; // circle left = clockwise
    tail = rest.substring('clockwise'.length).trimLeft();
  } else if (rest.startsWith('counterclockwise')) {
    turn = 'right'; // circle right = counterclockwise
    tail = rest.substring('counterclockwise'.length).trimLeft();
  } else {
    return null;
  }

  final params = <String, Object?>{'direction': turn, 'singleFile': true};

  // Optionally consume a places count. The regex is ordered so that slash
  // fractions (3/4) and glyph fractions (¾) match as units before the
  // bare-integer alternative. Lines with a matched-but-undecodable fraction
  // are intercepted by [_declineSingleFileCircle] before this recognizer
  // fires, so the null branch here is unreachable in production — but it is
  // kept as a defensive guard in case the veto and the recognizer ever drift
  // (e.g. one is widened without updating the other's prefix/direction logic).
  // A rounded amount's source spelling (`5/8`) leads the note, so the figure
  // never silently claims the rounded quarter count.
  String? roundedAmount;
  final placesMatch = _placesRe.firstMatch(tail);
  if (placesMatch != null) {
    final p = _parsePlaces(placesMatch.group(0)!);
    if (p != null) {
      params['places'] = p.places;
      if (p.rounded) {
        roundedAmount = placesMatch
            .group(0)!
            .replaceAll(_placesTailRe, '')
            .trim();
      }
      tail = tail.substring(placesMatch.end).trimLeft();
    }
    // p == null: veto should have caught this; fall through with no places
    // rather than structuring incorrectly.
  }

  // Recover original source casing: `source` and `lower` are trimmed from the
  // same string and thus equal in length, so `source.length - tail.length`
  // gives the correct offset into the untransformed text.
  final String note;
  if (tail.isEmpty) {
    note = '';
  } else {
    note = source.substring(source.length - tail.length).trim();
  }

  return FigureMatch(
    'circle',
    params: params,
    note: combineFigureNotes(roundedAmount, note),
  );
}

// Matches a mixed number joined by `&`, `and`, `-` or a space (`1 & 1/4`,
// `1 1/4`, `1 & ½`), a slash fraction (N/4 notation), a fraction glyph, a
// mixed-number glyph (e.g. 1½), or a whole number, bare (times around) or as
// `N places`, at the START of a string. The mixed, slash and glyph
// alternatives are placed BEFORE the bare-integer alternative so that `3/4`
// or `1 & 1/4` matches as a unit rather than an integer arm claiming `3` or
// `1` and leaving the rest as an orphan in the note.
// The slash arm is general (`N/M`) so any denominator matches as a unit;
// _parsePlaces decides which fractions it knows (quarters exactly, other
// proper fractions rounded to the nearest quarter).
// Used by both _declineSingleFileCircle and _singleFileCircleRecognizer.
final RegExp _placesRe = RegExp(
  r'^(?:[0-9]+(?:\s*(?:&|and|-)\s*|\s+)(?:[0-9]+\s*/\s*[0-9]+|[½¾¼⅓⅔⅛⅜⅝⅞])|[0-9]+\s*/\s*[0-9]+|[½¾¼⅓⅔⅛⅜⅝⅞]|[0-9]+\s*[½¾¼⅓⅔⅛⅜⅝⅞]|[0-9]+)\s*(?:places?)?',
  caseSensitive: false,
);

/// Decodes a [_placesRe] match to a quarter-place count, flagging whether a
/// non-quarter fraction was [rounded] to get there (the caller then keeps the
/// source amount in the note). Returns `null` for an amount that is not a
/// decodable fraction at all, or a fractional count of explicit places.
({int places, bool rounded})? _parsePlaces(String raw) {
  final amount = raw.replaceAll(_placesTailRe, '').trim();
  if (_placesTailRe.hasMatch(raw)) {
    final places = int.tryParse(amount);
    return places == null ? null : (places: places, rounded: false);
  }
  final trimmed = amount.replaceAll(_wsRe, '');
  // A whole number of times around and a fraction more, however it is
  // joined (`1 & 1/4`, `1 and 1/4`, `1-1/4`, `1 1/4`, `1 & ½`): the whole
  // number is times around, as a bare one is below, and a non-quarter
  // fraction rounds to the nearest quarter, as everywhere else.
  final mixed = _mixedPlacesRe.firstMatch(amount);
  if (mixed != null) {
    final fraction = mixed[2]!.replaceAll(_wsRe, '');
    final parts = fraction.split('/');
    final (int, int)? glyph =
        _quarterGlyphFractions[fraction] ?? _nonQuarterGlyphs[fraction];
    final num = glyph?.$1 ?? int.tryParse(parts.first);
    final den = glyph?.$2 ?? int.tryParse(parts.last);
    final whole = int.tryParse(mixed[1]!);
    if (num == null || den == null || whole == null || whole > 10) {
      return null;
    }
    final exact = num >= 1 && num < den && (num * 4) % den == 0;
    final quarters = exact ? num * 4 ~/ den : roundFractionToQuarters(num, den);
    if (quarters == null) return null;
    final places = whole * 4 + quarters;
    if (places > 10) return null;
    return (places: places, rounded: !exact);
  }
  // Slash fractions: N/4 and N/2 exactly (quarter-place resolution).
  const slashMap = {'1/4': 1, '2/4': 2, '3/4': 3, '4/4': 4, '1/2': 2};
  final slash = slashMap[trimmed];
  if (slash != null) return (places: slash, rounded: false);
  // Whole integer only. Decimals are not present in the TCB corpus (verified
  // across 396 "Single file promenade" lines) so the decimal alternative was
  // dropped from _placesRe; double.tryParse is therefore unreachable here.
  // Without an explicit `places` unit a whole number counts times around
  // (`1` is once around, four places), as `Circle left 1` is (Hudson's
  // failure-sheet note on
  // Frannie's Alarm Clock, #12216, 2026-12-04: "the 1 here means once
  // around, not one place").
  final n = int.tryParse(trimmed);
  if (n != null) {
    final places = n * 4;
    // Times around past the param's domain (past 10 places) declines, as a
    // rounded amount does.
    if (places > 10) return null;
    return (places: places, rounded: false);
  }
  // Quarter glyphs and mixed-number quarter glyphs decode exactly.
  final quarterGlyph = const {
    '½': 2,
    '¾': 3,
    '¼': 1,
    '1½': 6,
    '1¼': 5,
    '1¾': 7,
  }[trimmed];
  if (quarterGlyph != null) return (places: quarterGlyph, rounded: false);
  // Non-quarter fractions (slash or glyph, optionally after a whole number)
  // round to the nearest quarter place — maintainer ruling, superseding the
  // 2026-08-11 decline-to-custom rule; same rounding as figure_parser.dart's
  // _takePlaces, via the shared [roundFractionToQuarters].
  final m = _nonQuarterPlacesRe.firstMatch(trimmed);
  if (m == null) return null;
  final glyph = m[2];
  final whole = glyph == null || m[1]!.isEmpty ? 0 : int.parse(m[1]!);
  final fraction = glyph != null
      ? _nonQuarterGlyphs[glyph]!
      : (int.parse(m[3]!), int.parse(m[4]!));
  final quarters = roundFractionToQuarters(fraction.$1, fraction.$2);
  if (quarters == null) return null;
  final places = whole * 4 + quarters;
  if (places < 1 || places > 10) return null;
  return (places: places, rounded: true);
}

/// A whole number, a joiner (`&`, `and`, `-` or a space) and a fraction,
/// slash or glyph: the mixed numbers [_parsePlaces] reads as times around
/// and a part more.
final RegExp _mixedPlacesRe = RegExp(
  r'^([0-9]+)(?:\s*(?:&|and|-)\s*|\s+)([0-9]+\s*/\s*[0-9]+|[½¾¼⅓⅔⅛⅜⅝⅞])$',
  caseSensitive: false,
);

/// The quarter glyphs as fractions, for a mixed number's part.
const Map<String, (int, int)> _quarterGlyphFractions = {
  '¼': (1, 4),
  '½': (1, 2),
  '¾': (3, 4),
};

/// The whitespace-stripped non-quarter shapes [_placesRe] admits: an optional
/// whole number then a non-quarter glyph (`⅝`, `1⅔`), or a bare slash
/// fraction (`5/8`).
final RegExp _nonQuarterPlacesRe = RegExp(
  r'^(?:([0-9]*)([⅓⅔⅛⅜⅝⅞])|([0-9]{1,2})/([0-9]{1,2}))$',
);

const Map<String, (int, int)> _nonQuarterGlyphs = {
  '⅓': (1, 3),
  '⅔': (2, 3),
  '⅛': (1, 8),
  '⅜': (3, 8),
  '⅝': (5, 8),
  '⅞': (7, 8),
};

// --- Balance role-hand pair annotation (#744) ---------------------------------

/// Synthesises a note from TCB's paired-hand balance annotation —
/// `(MRH,WLH)` or `(MLH,WRH)` — recording which set holds which hand in
/// a balanced wave. [_stripAnnotations] drops the parenthetical for
/// recognition; this pre-recognizer preserves it as a canonical note so the
/// handedness survives structuring and renders in the reader's dialect.
///
/// **Pattern.** Each cell is `<people-code><hand-letter>H`
/// (e.g. `MRH` = role1s by the right, `WLH` = role2s by the left). Two cells
/// joined by a comma, inside one pair of parens. Each cell is decoded through
/// [tcbPassPerson] (the same lookup the hey and star-promenade decoders use),
/// producing canonical `role1s`/`role2s` tokens that [renderFreeText] maps to
/// the reader's active dialect.
///
/// **Note template:** `'$who by the $hand'` per cell, joined `', '` —
/// e.g. `MRH,WLH` → `role1s by the right, role2s by the left`. The
/// wave formation is deliberately NOT stated: the source annotates handedness
/// only and asserting a formation would fabricate.
///
/// Fires only when (a) the line has a `balance` anchor, (b) it carries a
/// comma-joined two-cell H-annotation, AND (c) the line without it reads as the
/// `balance` move ([_balanceBesideHand]).
FigureMatch? _balancePairHandAnnotation(String scrubbed) {
  if (!_balanceAnchor.hasMatch(scrubbed)) return null;
  final pairMatch = _balancePairHandRe.firstMatch(scrubbed);
  if (pairMatch == null) return null;

  // Each cell: people_code + hand_letter + 'h' (case-folded below).
  final cell1 = pairMatch.group(1)!.toLowerCase(); // e.g. 'mrh'
  final cell2 = pairMatch.group(2)!.toLowerCase(); // e.g. 'wlh'
  if (!cell1.endsWith('h') || !cell2.endsWith('h')) return null;

  // Strip the trailing 'h'; last remaining char is the hand letter (r/l).
  final ph1 = cell1.substring(0, cell1.length - 1); // e.g. 'mr'
  final ph2 = cell2.substring(0, cell2.length - 1); // e.g. 'wl'
  // Require at least two chars so bare 'r'/'l' (single-hand codes already
  // handled by [_balanceHandAnnotation]) are excluded.
  if (ph1.length < 2 || ph2.length < 2) return null;

  final handChar1 = ph1[ph1.length - 1];
  final handChar2 = ph2[ph2.length - 1];
  if ((handChar1 != 'r' && handChar1 != 'l') ||
      (handChar2 != 'r' && handChar2 != 'l')) {
    return null;
  }

  final who1 = tcbPassPerson(ph1.substring(0, ph1.length - 1));
  final who2 = tcbPassPerson(ph2.substring(0, ph2.length - 1));
  if (who1 == null || who2 == null) return null;

  final hand1 = handChar1 == 'r' ? 'right' : 'left';
  final hand2 = handChar2 == 'r' ? 'right' : 'left';
  // Strip the pair annotation and confirm the base resolves to `balance`.
  final match = _balanceBesideHand(
    scrubbed.replaceFirst(pairMatch.group(0)!, ' ').trim(),
    _balancePairHandAnnotation,
  );
  if (match == null || match.forceCustom) return match;

  return _withAnnotationNote(
    match,
    '${tcbHoldNote(who1, hand1)}, ${tcbHoldNote(who2, hand2)}',
  );
}

/// A hold of the dancers [who] by the [hand], as a note's words: `neighbors by the
/// right`. A role token stays a token, for the reader's dialect to name; any other
/// set is written as words, since the note is free text and a two-word token
/// (`oppositeNeighbors`, v41) would otherwise show as it is stored.
String tcbHoldNote(String who, String hand) {
  final words = who.replaceAllMapped(
    _tokenWordStart,
    (m) => ' ${m[0]!.toLowerCase()}',
  );
  return '$words by the $hand';
}

/// Where a dancer token's next word starts (`oppositeNeighbors`).
final RegExp _tokenWordStart = RegExp('[A-Z]');

/// Matches a two-cell comma-joined hand annotation: each cell is 2–3
/// alphanumeric characters total, ending in `H` (`MRH`, `WLH`, `MLH`,
/// `WRH`). The `{1,2}H` quantifier (before the trailing `H`) is an OWASP
/// import-hygiene cap — every full-permission corpus cell is exactly 3 chars;
/// cells outside 2–3 total chars do not match and the line takes the normal
/// path. Case-insensitive.
final RegExp _balancePairHandRe = RegExp(
  r'\(\s*([A-Za-z0-9]{1,2}h)\s*,\s*([A-Za-z0-9]{1,2}h)\s*\)',
  caseSensitive: false,
);

// --- Per-role choreography annotation (#744) ----------------------------------

/// Synthesises a note from TCB's per-role choreography annotation —
/// `(W roll R, M side-step L)`, `(W roll L, M side-step R)`, etc. — which
/// records which dancer set performs which action in a roll-away figure.
/// [_stripAnnotations] drops it for recognition; this pre-recognizer
/// preserves it as a canonical note with role tokens so it renders in the
/// reader's dialect rather than freezing as gendered shorthand.
///
/// **Pattern.** Two comma-separated clauses, each: an uppercase role letter
/// (`W` or `M`), an optional digit, a lowercase action phrase (`roll`,
/// `side-step`, `step aside`, `stay put`), and an optional uppercase direction
/// (`R`/`L`). A `stay put` clause also says the roll away has no half sashay
/// ([_rollAwayAnnotationParams], #2736).
/// The role letter is decoded through [tcbPassPerson] (`w`→`role2s`,
/// `m`→`role1s`); direction `R`/`L` maps to `right`/`left`; the action
/// phrase is preserved verbatim.
///
/// No move anchor is required — the annotation pattern is specific enough
/// that false positives are essentially zero, and the 796 corpus instances
/// span a small number of moves.
///
/// Fires when (a) at least one annotation matches the two-clause pattern AND
/// (b) the annotation-stripped text resolves to any structured move. Prose
/// annotations on the same line are preserved verbatim alongside the
/// synthesised note; all-uppercase/code-like annotations are skipped by the
/// shape rule (see [_proseAnnotation]).
FigureMatch? _perRoleChoreoAnnotation(String scrubbed) {
  final annotations = _parenAnnotations(scrubbed);
  if (annotations.isEmpty) return null;

  var hasSynthesized = false;
  final notes = <String>[];
  final roleAssignments = <_PerRoleChoreo>[];

  for (final body in annotations) {
    final synthesized = _synthesizePerRoleChoreo(body);
    if (synthesized != null) {
      hasSynthesized = true;
      notes.add(synthesized.note);
      if (synthesized.supportsRollAwayRoleAssignment) {
        roleAssignments.add(synthesized);
      }
    } else if (_annotationBodyHasLowercase(body) &&
        !_looksLikePerRoleBody(body)) {
      // Genuine prose (not a per-role body that failed to synthesise): preserve
      // verbatim alongside any synthesised notes on the same line.
      //
      // `_looksLikePerRoleBody` blocks digit-bearing forms like
      // `M1 past M3, W1 past W2` that match the structural pattern but have
      // couple-specific people codes, which the per-role synthesis (it writes
      // `role1s`/`role2s`) cannot represent.  Those decline here rather than
      // freezing gendered shorthand in a note.
      notes.add(body);
    }
    // All-uppercase / code-like: shape rule skips.
    // Per-role pattern that failed to synthesise: blocked above — declines.
  }

  // Delegation guard: only claim this line if at least one per-role annotation
  // was successfully synthesised.  Without this, a line with only prose
  // annotations (e.g. `(in center)` on a swing) would be claimed here and
  // produce a note identical to what `_proseAnnotation` — which fires next —
  // would produce anyway.  The guard is structural (not note-content): removing
  // it does not change what note is stored, only which function "claims" the
  // line.  The shape discrimination that keeps shorthand out of notes is tested
  // by the `_proseAnnotation` red-run in callersbox_prose_annotations_test.dart.
  if (!hasSynthesized) return null;

  final match = recognizeSharedFigureLine(
    scrubbed,
    recognitionNormalize: _stripAnnotations,
  );
  if (match == null) return null;

  final rollAway = _rollAwayAnnotationParams(match, roleAssignments);
  return _withAnnotationNote(
    match,
    _joinAnnotations(notes),
    extraParams: rollAway,
    subjectStated: rollAway.containsKey('who'),
  );
}

/// The params a roll away's per-role annotation states: `who`, from
/// [_rollAwayRoller], and, for a `(W roll R, M stay put)` clause, `halfSashay`
/// false (taxonomy v41, #2736: the Caller's Box is the one source whose
/// annotation is read for the flag, maintainer decision 3). The stay-put
/// role is `who`, so a line that states a different roller says nothing
/// about the flag. A `side-step` clause leaves the flag to its default, a
/// half sashay.
Map<String, Object?> _rollAwayAnnotationParams(
  FigureMatch match,
  List<_PerRoleChoreo> roleAssignments,
) {
  final roller = _rollAwayRoller(match, roleAssignments);
  if (match.moveId != 'roll_away' || roleAssignments.length != 1) {
    return {'who': ?roller};
  }
  final assignment = roleAssignments.single;
  final who = roller ?? match.params['who'];
  final staysPut = assignment.staysPut && who == assignment.nonRollingRole;
  return {'who': ?roller, if (staysPut) 'halfSashay': false};
}

/// The role a "Neighbor roll away (W roll R, M side-step L)" annotation names
/// as rolling the others away: the one that does not roll. The shared
/// recognizer reads the relationship as `whom` and leaves `who` assumed
/// (#1975); the annotation states it, so it is no longer assumed.
String? _rollAwayRoller(
  FigureMatch match,
  List<_PerRoleChoreo> roleAssignments,
) {
  if (match.moveId != 'roll_away' ||
      !match.assumedSubject ||
      roleAssignments.length != 1 ||
      match.params.containsKey('who') ||
      !rollAwayRelationships.contains(match.params['whom'])) {
    return null;
  }
  return roleAssignments.single.nonRollingRole;
}

/// Parses a two-clause per-role choreography body and returns the canonical
/// note plus any unambiguous roll-away role assignment, or `null` when the body
/// does not match the pattern.
_PerRoleChoreo? _synthesizePerRoleChoreo(String body) {
  final commaIdx = body.indexOf(',');
  if (commaIdx < 0) return null;
  final clause1 = _parsePerRoleClause(body.substring(0, commaIdx));
  final clause2 = _parsePerRoleClause(body.substring(commaIdx + 1));
  if (clause1 == null || clause2 == null) return null;
  final clauses = [clause1, clause2];
  final note = '${clause1.render()}, ${clause2.render()}';
  final roles = clauses.map((clause) => clause.who).toSet();
  final rolling = clauses.where((clause) => clause.action == 'roll').toList();
  final nonRolling = clauses
      .where(
        (clause) =>
            clause.action == 'side-step' ||
            clause.action == 'step aside' ||
            _stayPutActions.contains(clause.action),
      )
      .toList();
  final supportsRoleAssignment =
      roles.length == 2 &&
      roles.contains('role1s') &&
      roles.contains('role2s') &&
      rolling.length == 1 &&
      nonRolling.length == 1;
  return _PerRoleChoreo(
    note: note,
    nonRollingRole: supportsRoleAssignment ? nonRolling.single.who : null,
    staysPut:
        supportsRoleAssignment &&
        _stayPutActions.contains(nonRolling.single.action),
  );
}

/// The Caller's Box clause for a guiding dancer who does not move:
/// `(W roll R, M stay put)` (#2736), or `stays put`.
const Set<String> _stayPutActions = {'stay put', 'stays put'};

/// Parses a single per-role clause: `[WM]\d? <action> [RL]?`.
_PerRoleClause? _parsePerRoleClause(String clause) {
  clause = clause.trim();
  final m = _perRoleClauseRe.firstMatch(clause);
  if (m == null) return null;
  final who = tcbPassPerson((m.group(1)! + (m.group(2) ?? '')).toLowerCase());
  if (who == null) return null;

  var rest = m.group(3)!.trim();
  if (rest.isEmpty) return null;

  // Strip optional uppercase direction from the end.
  String? dir;
  if (rest.length >= 3 && rest[rest.length - 2] == ' ') {
    final last = rest[rest.length - 1];
    if (last == 'R') {
      dir = 'right';
      rest = rest.substring(0, rest.length - 2).trim();
    } else if (last == 'L') {
      dir = 'left';
      rest = rest.substring(0, rest.length - 2).trim();
    }
  }

  if (rest.isEmpty) return null;
  // Action must start with a lowercase letter (excludes all-caps codes).
  final firstCode = rest.codeUnitAt(0);
  if (firstCode < 97 || firstCode > 122) return null; // 'a'..'z'

  return _PerRoleClause(who: who, action: rest, dir: dir);
}

class _PerRoleClause {
  const _PerRoleClause({required this.who, required this.action, this.dir});
  final String who;
  final String action;
  final String? dir;

  String render() => dir == null ? '$who $action' : '$who $action $dir';
}

class _PerRoleChoreo {
  const _PerRoleChoreo({
    required this.note,
    this.nonRollingRole,
    this.staysPut = false,
  });

  final String note;
  final String? nonRollingRole;

  /// Whether [nonRollingRole] stays put rather than side-stepping: the roll
  /// away has no half sashay (#2736).
  final bool staysPut;

  bool get supportsRollAwayRoleAssignment => nonRollingRole != null;
}

/// Matches `[WM]` (optional digit) followed by the rest of the clause.
final RegExp _perRoleClauseRe = RegExp(r'^([WM])(\d?)\s+(.+)$');

/// True iff [body] looks structurally like a two-clause per-role annotation
/// (e.g. `W roll R, M side-step L`) even when the people codes are unmapped.
///
/// Used in [_perRoleChoreoAnnotation] to prevent verbatim preservation of
/// digit-bearing forms like `M1 past M3, W1 past W2` whose couple-specific
/// codes (`M1`, `W2`) name one dancer, not the role group (`role1s`/`role2s`)
/// the per-role synthesis writes.  Such bodies decline rather than freezing
/// gendered shorthand in a note.
bool _looksLikePerRoleBody(String body) {
  final commaIdx = body.indexOf(',');
  if (commaIdx < 0) return false;
  return _perRoleClauseRe.hasMatch(body.substring(0, commaIdx).trim()) &&
      _perRoleClauseRe.hasMatch(body.substring(commaIdx + 1).trim());
}

// --- General prose annotation preservation (#744) ----------------------------

/// Preserves TCB `(prose)` annotations as notes on structured figures
/// (#744 prose remainder). Fires for any structured figure that carries at
/// least one annotation whose body contains a lowercase ASCII letter.
///
/// **Scope: `(…)` only.** Uses [_parenAnnotations] — [_annotationRe] would
/// also match `[…]` bodies (TCB's formation/who-performs context markers),
/// which have a different payload and must not become prose notes.
///
/// **Shape rule.** Shorthand is all-uppercase / code-like (`OR;PL`, `SRNR`);
/// prose has lowercase words (`in center`, `along the set`). The rule has
/// been measured over the full #744 corpus (4,318 dropped annotations):
///   - **0 false-preserves**: no shorthand annotation carries a lowercase
///     letter, so the rule never preserves code-like annotations as prose.
///   - **132 false-skips**: annotations in the census catch-all (`free_prose`)
///     that the rule skips — `2H`, `R`, `L`, `M1+W2 3/4, W1+M2 1 & 1/4` —
///     are all uppercase/numeric shorthand. The shape rule is MORE accurate
///     than the census catch-all for these 132 cases: they should be skipped.
///
/// Annotations that are handled by more specific pre-recognizers (balance
/// hand, star-promenade center, per-role choreo) never reach this path
/// because those pre-recognizers fire first and claim the whole line.
///
/// Returns null (→ the normal path) unless (a) at least one annotation passes
/// the shape rule AND (b) the annotation-stripped text resolves to any
/// structured move.
FigureMatch? _proseAnnotation(String scrubbed) {
  final annotations = _parenAnnotations(scrubbed);
  // Shape gate: lowercase-containing bodies are prose.
  // `_looksLikePerRoleBody` additionally excludes per-role bodies that failed
  // synthesis (e.g. digit-bearing `M1 past M3, W1 past W2`) so they are never
  // frozen as gendered shorthand in a verbatim note.
  final prose = annotations
      .where(
        (b) =>
            (_annotationBodyHasLowercase(b) && !_looksLikePerRoleBody(b)) ||
            _isDancerTagBody(b),
      )
      .toList();
  if (prose.isEmpty) return null;
  // A side run beside the prose is [_decodeSideRunAnnotation]'s when it
  // decodes the line, keeping both; reading the line here would drop the run
  // (#1971). When it declines, the prose is kept here as before.
  if (_sideRunAndProse(scrubbed) != null &&
      _decodeSideRunAnnotation(scrubbed) != null) {
    return null;
  }

  final match = recognizeSharedFigureLine(
    scrubbed,
    recognitionNormalize: _stripAnnotations,
  );
  if (match == null) return null;

  final roller = _rollAwayRoller(match, [
    for (final body in prose)
      if (_namedRoleRoller(body) case final role?)
        _PerRoleChoreo(note: body, nonRollingRole: role),
  ]);
  return _withAnnotationNote(
    match,
    _joinAnnotations(prose),
    extraParams: {'who': ?roller},
    subjectStated: roller != null,
  );
}

/// The role that does not roll in a Caller's Companion roll-away note,
/// `Robins roll R, Larks step L` (scrubbed to `role2s roll R, role1s step L`),
/// or null: the same reading as the `W roll R, M side-step L` annotation, which
/// the maintainer asked to extend to it (#1975). Exactly one role rolls and the
/// other steps; any other wording stays a note only.
String? _namedRoleRoller(String body) {
  final clauses = body.split(',');
  if (clauses.length != 2) return null;
  final first = _namedRoleClause(clauses[0]);
  final second = _namedRoleClause(clauses[1]);
  if (first == null || second == null) return null;
  if (first.role == second.role) return null;
  if (first.rolls == second.rolls) return null;
  return first.rolls ? second.role : first.role;
}

({String role, bool rolls})? _namedRoleClause(String clause) {
  final m = _namedRoleClauseRe.firstMatch(clause.trim());
  if (m == null) return null;
  return (
    role: m.group(1)!.toLowerCase(),
    rolls: m.group(2)!.toLowerCase() == 'roll',
  );
}

final RegExp _namedRoleClauseRe = RegExp(
  r'^(role1s|role2s) (roll|step|side-step|step aside)(?: (?:r|l|right|left))?$',
  caseSensitive: false,
);

/// Whether [body] is just a dancer tag (`N2`, `P`, `S1`): shorthand the shape
/// rule would drop, though it names who the figure is with, so it is kept as
/// the note (maintainer decision on #1971). The gendered `M`/`W` codes are
/// not, so no gendered shorthand is frozen into a note.
bool _isDancerTagBody(String body) {
  final tag = body.trim().toLowerCase();
  return _dancerTagRe.hasMatch(tag) && tcbPassPerson(tag) != null;
}

// `O`/`ON`, the opposite neighbor, and `TB`, the trail buddy where the
// dance's formation names one, since taxonomy v41 (#2907).
final RegExp _dancerTagRe = RegExp(r'^(?:[nps][0-9]?|on?|tb)$');

/// True iff [body] contains at least one lowercase ASCII letter (`a`–`z`).
/// Used as the shape-rule discriminant: prose has lowercase words; shorthand
/// is all-uppercase / code-like.
bool _annotationBodyHasLowercase(String body) =>
    body.codeUnits.any((c) => c >= 97 && c <= 122); // 'a'..'z'

// --- Weave-the-line slide direction (#1415) ---------------------------------

/// TCB writes `Weave the line with partner (R;L to N2)`. The bracket is the
/// weave's path of SLIDES, not a pass list: `R;L` slides right, then left, so
/// the line is `zig_zag` with `slide: right` (`L;R` → `left`). The shared
/// [_weaveTheLine] recognizer cannot read it because `_normalize` drops the
/// bracket first, so `slide` fell back to the taxonomy default `left` and
/// `(R;L …)` and `(L;R …)` imported identically.
///
/// Since taxonomy v41 (#2705) a bracket that is only a path, [_weavePath]'s
/// alternating sides with `to <code>` at each leg's end, also fills `places`
/// and `destination`: `(L;R to N2; R;L to N3)` is `slide: left`, `places: 2`,
/// `destination: thirdNeighbors`, and `(R;L;R)` is two places.
///
/// Declines (→ today's reading, `slide` defaulted, bracket kept as a note when
/// it has prose) unless EXACTLY ONE bracket is such a path or starts `R;L` or
/// `L;R`, optionally followed by whitespace and more text. A
/// non-mirrored pair (`R;R`) cannot be shown faithfully — the renderer always
/// derives the zag as the mirror of the zig (`renderer.dart`) — nor can a
/// second leg that does not start where the first ended (`L;R to N2; L;R to
/// N3`), and a line that is not `zig_zag` after annotation stripping is not a
/// weave.
///
/// `with neighbor N2` (`N0`–`N5`) is read as `with N2 neighbor`, so the
/// subject is the `who` (the maintainer's ruling, 2026-12-11: "weave the line
/// is a zigzag", with `who` from the subject and the codes as the note, which
/// since v41 holds only a bracket that is not a whole path).
///
/// A bracket read whole as a path is not kept as a note: what it states now
/// lives in the params. Any other annotation is kept as the note whenever it
/// carries prose (`R;L to new neighbors`, whose destination is not a code),
/// through the same lowercase shape gate [_proseAnnotation] applies. A bare
/// `(R;L)` is all-uppercase shorthand that gate never preserves, and it is a
/// path besides, so it gets no note.
FigureMatch? _weaveSlideAnnotation(String scrubbed) {
  if (!_weaveAnchor.hasMatch(scrubbed)) return null;
  final annotations = _parenAnnotations(scrubbed);
  String? slide;
  _WeavePath? path;
  String? pathBody;
  var slideShaped = 0;
  for (final body in annotations) {
    final whole = _weavePath(body);
    if (whole != null) {
      slideShaped++;
      slide = whole.slide;
      path = whole;
      pathBody = body;
      continue;
    }
    final m = _weaveSlideRe.firstMatch(body);
    if (m == null) continue;
    final first = m.group(1)!.toUpperCase();
    final second = m.group(2)!.toUpperCase();
    slideShaped++;
    // A next leg that does not start where the last one ended (`L;R to N2;
    // L;R to N3`) is not this figure either (decision 6 on #2705). One that
    // does but that [_weavePath] cannot read whole (`R;L to N2; L`, a leg
    // begun and not finished) keeps the first pair's slide, as before v41.
    if (first == second || _weaveLegsBreakChain(body)) return null;
    slide = first == 'R' ? 'right' : 'left';
    path = null;
  }
  if (slideShaped != 1 || slide == null) return null;

  // `with neighbor N2` names the same dancers as `with N2 neighbor`, the order
  // the shared dancer reader takes.
  final match = recognizeSharedFigureLine(
    scrubbed.replaceFirstMapped(
      _weaveNeighborCodeRe,
      (m) => 'with ${m[2]} ${m[1]}',
    ),
    recognitionNormalize: _stripAnnotations,
  );
  if (match == null || match.moveId != 'zig_zag') return null;

  // A body that is ONLY the slide pair (`R;L`, `r;l`) is fully consumed by
  // `slide`; the case-insensitive match must not let a lowercase spelling pass
  // the lowercase prose gate and duplicate it as a note.
  // A body read whole as a path is fully consumed by the params too, midpoint
  // included (see [_weavePath]).
  final prose = annotations
      .where(
        (b) =>
            b != pathBody &&
            _annotationBodyHasLowercase(b) &&
            !_looksLikePerRoleBody(b) &&
            !_weaveBareSlideRe.hasMatch(b),
      )
      .toList();
  return _withAnnotationNote(
    match,
    _joinAnnotations(prose),
    extraParams: {
      'slide': slide,
      if (path != null && path.places > 1) 'places': path.places,
      'destination': ?path?.destination,
    },
  );
}

/// A weave's bracket read whole by [_weavePath].
typedef _WeavePath = ({String slide, int places, String? destination});

/// Reads a weave's whole bracket body as the path it travels (taxonomy v41,
/// #2705), or null when the body is not only that.
///
/// The body is `;`-separated sides, `R` or `L`, alternating, one more than
/// the places travelled: `R;L` is one place, `R;L;R` two. A side may end a
/// leg with `to <code>`, the dancers met there, and The Caller's Box writes
/// the next leg starting on the side the last one ended on: `L;R to N2; R;L to
/// N3`. That repeated side is one continuous slide (the maintainer's decision
/// 6 on #2705), so it is read once and the body is `left`, two places, to
/// `thirdNeighbors`. A leg that does not chain (`L;R to N2; L;R to N3`), a
/// repeated side anywhere else (`R;R`), a code [tcbPassPerson] does not map, a
/// stated midpoint with no final destination, or more places than
/// `zig_zag.places` holds (5) is not this figure, and the caller falls back to
/// reading the first pair alone.
///
/// Only the final destination is kept. A midpoint (`to S1` in `L;R to S1; R;L
/// to S2`) is dropped rather than noted: it is the dancers met one place
/// before the destination, which the places and the destination already say.
_WeavePath? _weavePath(String body) {
  final sides = <String>[];
  String? destination;
  var legEnded = false;
  final segments = body.split(';');
  for (final segment in segments) {
    final m = _weaveSideRe.firstMatch(segment.trim());
    if (m == null) return null;
    final side = m.group(1)!.toUpperCase();
    final code = m.group(2)?.toLowerCase();
    if (legEnded) {
      // The next leg's first side repeats the last leg's last: one slide.
      if (side != sides.last || code != null) return null;
      legEnded = false;
      continue;
    }
    if (sides.isNotEmpty && side == sides.last) return null;
    sides.add(side);
    if (code != null) {
      destination = switch (code) {
        'partner' => 'partners',
        'shadow' => 'shadows',
        // `shadow S1` names the shadow by its code.
        _ => tcbPassPerson(code.substring(code.lastIndexOf(' ') + 1)),
      };
      if (destination == null) return null;
      legEnded = true;
    }
  }
  // A body ending on a chained side (`L;R to N2; R`) states a leg it never
  // travels, and one whose last side states no `to` after an earlier one did
  // gives only a midpoint.
  if (!legEnded && destination != null) return null;
  final places = sides.length - 1;
  if (places < 1 || places > _zigZagMaxPlaces) return null;
  return (
    slide: sides.first == 'R' ? 'right' : 'left',
    places: places,
    destination: destination,
  );
}

/// Whether a leg of [body] after a `to <code>` starts on a side other than
/// the one the leg before it ended on: `L;R to N2; L;R to N3`. A segment that
/// is not a side ([_weaveSideRe]) is not judged.
bool _weaveLegsBreakChain(String body) {
  String? legEnd;
  for (final segment in body.split(';')) {
    final m = _weaveSideRe.firstMatch(segment.trim());
    if (m == null) return false;
    final side = m.group(1)!.toUpperCase();
    if (legEnd != null && side != legEnd) return true;
    legEnd = m.group(2) == null ? null : side;
  }
  return false;
}

/// One side of a weave's path, `R` or `L`, optionally ending a leg with `to
/// <code>` (`N2`, `S1`, `P`) or the word for one (`to partner`, `to shadow`,
/// `to shadow S1`): group 1 the side, group 2 the code or word.
final RegExp _weaveSideRe = RegExp(
  r'^([RL])(?:\s+to\s+([a-z][0-9]?|partner|shadow(?:\s+s[12])?))?$',
  caseSensitive: false,
);

/// `zig_zag.places`'s largest value, read from the taxonomy so this reader
/// cannot drift from it.
final int _zigZagMaxPlaces =
    contraTaxonomy.moves['zig_zag']!.params['places']!.placesMax;

final RegExp _weaveAnchor = RegExp(r'\bweave\b', caseSensitive: false);

/// `with neighbor N2`: group 1 the word, group 2 the neighbor code. Only
/// `N0`–`N5`, the codes the shared reader maps (`N5` since taxonomy v41,
/// #2907); `with neighbor N6` stays unread, and so custom.
final RegExp _weaveNeighborCodeRe = RegExp(
  r'\bwith\s+(neighbors?)\s+(n[0-5])\b',
  caseSensitive: false,
);

/// `R;L`/`L;R` at the start of a bracket body, then end or whitespace (so
/// `R;L2`, `R;Lx` and a longer pass list `R;L;R` are not slide-shaped; since
/// v41 [_weavePath] reads `R;L;R` whole before this is tried).
/// Bounded: the body is already capped at 120 characters by
/// [_parenAnnotationRe].
final RegExp _weaveBareSlideRe = RegExp(
  r'^[RL]\s*;\s*[RL]$',
  caseSensitive: false,
);

final RegExp _weaveSlideRe = RegExp(
  r'^([RL])\s*;\s*([RL])(?=\s|$)',
  caseSensitive: false,
);

// --- Square-bracket annotation classifier (#744) ----------------------------

/// Classifies Caller's Box `[…]` annotations without letting the recognition
/// normalizer silently erase them.
///
/// A leading bracket is a potential dancer context. A strictly resolved dancer
/// fills `who` only if the resolved move declares that slot and the grammar left
/// it empty. Explicit grammar wins: `[All four] Men do si do` retains `role1s`
/// and records `All four` as a note. A leading non-duple or unrecognised dancer
/// phrase instead takes the ordinary custom fallback, because stripping it would
/// assert a subject the source did not state.
///
/// Clause-final brackets are commentary. In particular `with <dancer>` and
/// `around <dancer>` must name a dancer [resolveDancerSetPhrase] resolves, and
/// the note keeps the source's words (`with N2`). The classifier also processes adjacent parentheticals with the same
/// synthesis and prose gates as [_perRoleChoreoAnnotation]/[_proseAnnotation],
/// retaining source order without broadening either handler's no-bracket path.
FigureMatch? _bracketAnnotation(String scrubbed) {
  final annotations = _typedAnnotations(scrubbed);
  if (!annotations.any((annotation) => annotation.isSquare)) return null;

  // A code-like `()` side run remains structured data even when the line also
  // carries a bracket note. Reuse its complete decoder rather than claiming the
  // line first and discarding the side/hand it would have supplied.
  final match =
      _decodeSideRunAnnotation(scrubbed) ??
      recognizeSharedFigureLine(
        scrubbed,
        recognitionNormalize: _stripAnnotations,
      );
  if (match == null) return null;

  final def = contraTaxonomy.resolve(match.moveId);
  if (def == null) return null;
  bool isLeading(_TypedAnnotation annotation) =>
      scrubbed.substring(0, annotation.start).trim().isEmpty;
  // One before a balance is [_tcbBalanceShapeGroups]'s, and the first of two
  // alternatives (`[Heads (ones+fours)] balance ring // Balance star`) must read
  // with no note.
  bool leftToBalance(_TypedAnnotation annotation) =>
      (match.moveId == 'balance' || match.moveId == 'balance_the_ring') &&
      isLeading(annotation) &&
      _isSquareRoleSetDescriptor(annotation.body);
  if (!annotations.any(
    (annotation) => annotation.isSquare && !leftToBalance(annotation),
  )) {
    return null;
  }

  final notes = <String>[];
  final extraParams = <String, Object?>{};
  // A roll away's roller named by a `()` annotation is read first, so a leading
  // bracket naming the women cannot claim `who` against it; the bracket then
  // stays a note.
  final rollerAssignments = [
    for (final annotation in annotations)
      if (!annotation.isSquare) ...[
        if (_synthesizePerRoleChoreo(annotation.body) case final synthesized?
            when synthesized.supportsRollAwayRoleAssignment)
          synthesized,
        if (_namedRoleRoller(annotation.body) case final role?)
          _PerRoleChoreo(note: annotation.body, nonRollingRole: role),
      ],
  ];
  final roller = _rollAwayRoller(match, rollerAssignments);

  for (final annotation in annotations) {
    final body = annotation.body;
    if (!annotation.isSquare) {
      final synthesized = _synthesizePerRoleChoreo(body);
      if (synthesized != null) {
        notes.add(synthesized.note);
      } else if (_annotationBodyHasLowercase(body) &&
          !_looksLikePerRoleBody(body)) {
        notes.add(body);
      }
      continue;
    }
    if (leftToBalance(annotation)) continue;
    final leading = isLeading(annotation);
    final who = resolveDancerSetPhrase(body);
    final matchWho = match.params['who'];
    final whoIsUnspecified = matchWho == ParamVocab.unspecified;
    if (_isSquareRoleSetDescriptor(body)) {
      // `[End two (W2,M3)] Orbit clockwise 1/2` (dance 1583), whose reading has
      // the ones orbit: as below.
      if (leading && match.assumedSubject && roller == null) {
        return const FigureMatch.customFallback();
      }
      notes.add(body);
      continue;
    }

    if (leading &&
        roller == null &&
        who != null &&
        def.params.containsKey('who') &&
        (!match.params.containsKey('who') || whoIsUnspecified) &&
        !extraParams.containsKey('who')) {
      extraParams['who'] = who;
      continue;
    }

    if (leading &&
        who == null &&
        ((match.assumedSubject && roller == null) || whoIsUnspecified)) {
      // The bracket supplies an unmodelled (often non-duple) subject while the
      // grammar would otherwise default one. Preserve fidelity by staying custom.
      return const FigureMatch.customFallback();
    }

    notes.add(_canonicalSquareBracketNote(body));
  }

  if (roller != null) extraParams['who'] = roller;
  final rollAway = _rollAwayAnnotationParams(match, rollerAssignments)
    ..remove('who');
  extraParams.addAll(rollAway);
  if (notes.isEmpty && extraParams.isEmpty) {
    // A square bracket with only code-like parentheses belongs to a later
    // specialist or the normal recognition path; do not claim it here.
    return null;
  }
  return _withAnnotationNote(
    match,
    _joinAnnotations(notes),
    extraParams: extraParams,
    // A leading bracket naming the larks states the subject the grammar
    // assumed, as a roller annotation does.
    subjectStated: extraParams.containsKey('who'),
  );
}

/// A source-order annotation body with the bracket kind needed by the shared
/// square-bracket classifier.
class _TypedAnnotation {
  const _TypedAnnotation({
    required this.body,
    required this.start,
    required this.isSquare,
  });

  final String body;
  final int start;
  final bool isSquare;
}

/// Bounded `()`/`[]` extraction in source order for [_bracketAnnotation].
///
/// Mirrors [_annotations]' import-input limits while retaining bracket kind and
/// location so leading dancer context and clause-final commentary stay distinct.
List<_TypedAnnotation> _typedAnnotations(String scrubbed) {
  final out = <_TypedAnnotation>[];
  for (final m in _annotationRe.allMatches(scrubbed)) {
    if (out.length >= _maxAnnotations) break;
    final isSquare = m.group(2) != null;
    final body = (m.group(1) ?? m.group(2) ?? '').trim();
    if (body.isEmpty || _numericOnly.hasMatch(body)) continue;
    out.add(_TypedAnnotation(body: body, start: m.start, isSquare: isSquare));
  }
  return out;
}

/// The note for a clause-final `with`/`around` bracket: its relation word
/// lower-cased and its dancer phrase in the source's own words (`with N2`).
/// The note is shown as written, with only role words put in the reader's
/// terms, so a dancer-set token (`nextNeighbors`) would reach the screen raw
/// (the maintainer's ruling on pre-release audit finding C-07). A phrase the
/// strict resolver cannot account for is kept as the whole bracket's text.
String _canonicalSquareBracketNote(String body) {
  final m = _squareBracketRelationRe.firstMatch(body.trim());
  if (m == null) return body;
  final phrase = m.group(2)!;
  final who = resolveDancerSetPhrase(phrase);
  return who == null
      ? body
      : '${m.group(1)!.toLowerCase()} ${_bracketDancerWords(phrase)}';
}

/// A bracket's dancer phrase as the source writes it, for a note: trimmed,
/// spaces collapsed, and a dancer code (`n2`, `m1`) in capitals as The
/// Caller's Box prints it, since some readers see the line lower-cased. The
/// adapter's balance-wave bracket note writes the same words.
String _bracketDancerWords(String phrase) {
  final words = phrase.trim().split(_bracketPhraseSpace).join(' ');
  return _bracketDancerCode.hasMatch(words) ? words.toUpperCase() : words;
}

final RegExp _bracketPhraseSpace = RegExp(r'\s+');

/// A dancer code alone: a letter and a digit (`N2`, `m1`).
final RegExp _bracketDancerCode = RegExp(r'^[a-z][0-9]$', caseSensitive: false);

final RegExp _squareBracketRelationRe = RegExp(
  r'^(with|around)\s+(.+)$',
  caseSensitive: false,
);

/// Whether [body] is a role-set descriptor, TCB's `[Heads (ones+fours)]`. It is the
/// figure's note in the source's words, since nothing else says who dances it
/// (`[Groups of three (W1+twos, M1+threes)] Star right 1`, dance 12856): before a
/// balance by [_tcbBalanceShapeGroups] (the maintainer's rulings of 13 and 27
/// December 2026), and elsewhere by [_bracketAnnotation]. The maintainer asked for
/// that on 27 December 2026 for a star and a circle and on 28 December for the
/// last four lines known to lose one (dances 1583, 5684, 8166 and 19805), reversing
/// the ruling of 13 December that left it out. A rule for every move, and one after
/// the figure (`Circle left 3/4 [with shadow (M1+W2 with N2, M2+W1 with N1)]`,
/// dance 10134), are the agent's calls.
bool _isSquareRoleSetDescriptor(String body) =>
    body.contains('(') || body.contains(')');

// --- `;`-run handedness / dancer consume (#843 Parts B and C) ----------------

/// Consumes TCB's `;`-run shorthand — `(ML)`, `(NR;PL)`, `(WR;PL;MR;N2L~)` —
/// into the resolved move's OWN slots, instead of letting [_stripAnnotations]
/// drop it and the taxonomy fill a default that may contradict the source.
///
/// **Why a general decoder rather than another per-move pre-recognizer.** Four
/// consume paths already exist ([_hey], [grandRightAndLeftFromPassList],
/// [_squareThroughPassList], and the adapter's balance-a-wave decoder), each
/// tied to one move because each LOWERS the run onto a bespoke structure — a
/// hey's ricochet slots, a sequence of one canonical `pull_by` per pass. This
/// one does not
/// lower anything: it reads the same notation and fills whatever slots the
/// move it landed on happens to declare. Writing eleven more pre-recognizers
/// for the eleven remaining move keys would duplicate one cell walk eleven
/// times and still miss the twelfth move somebody adds later.
///
/// **The slot lookup asks the TAXONOMY, keyed on `ParamKind`.** #870 introduced
/// the pattern (query the resolved `MoveDef` rather than maintain a hardcoded
/// move list that drifts whenever a move gains or loses a slot) but keyed on the
/// literal param NAME `hand`. That is not portable here: many of the moves
/// with a side slot name it `shoulder`, `centerHand` or `whomHand`, so a name
/// check would silently miss them. [_sideSlot] therefore looks
/// for the single param whose kind is `handedness` or `shoulder`.
///
/// **Values are written even when they equal the taxonomy default** (owner
/// ruling). The decode either fires on a run or it does not; `if (decoded !=
/// default) apply` is a strange thing to write, and storing what the source
/// SAID rather than what we assumed means the value survives a future change of
/// default. This is byte-identical at both identity layers — `renderCanonical`
/// and `figureCanonicalKey` both build from `Taxonomy.effectiveParams`, which
/// fills defaults — so it raises no spurious #686 "Variation?" prompt. The
/// INVERSE value does change the key, but it should: the stored choreography
/// contradicted its source.
///
/// **Dancer identity (Part C).** The same cells name dancers, so `who`/`who2`
/// are filled too, on the moves that declare them. Two-pass moves alternate:
/// odd 1-based positions name `who`, even positions name `who2`. `pass_through`
/// has declared a `who` since taxonomy v40 (one figure with pass by), so
/// `Pass through along (NR)` is neighbors passing right shoulders; before, its
/// dancer code had nowhere to go and was dropped.
///
/// **Declines (returns `null` → the ordinary annotation-stripped path) when:**
///   * the line has no `(...)` annotation, or more than one unless exactly one
///     is a side run and the others are prose, which becomes the note
///     (`Pass through along (NR) (optional)`, #1971);
///   * the annotation is not entirely `<people-code><R|L>` cells, or any
///     people code names no set by [tcbPassPerson] (`Ph`, `SRN`, `C4`+,
///     out-of-range neighbors/shadows, `TB` with no formation) — never approximated onto a token that
///     means something else. A dancer the slot it would fill does not accept
///     (`Form long waves (C2R)`: opposites are not an invertible pair) is not
///     written either; the side still reads and the run is kept as the note;
///   * the sides do not alternate by position parity, which is the model both
///     two-pass renderers implement;
///   * a `square_through` 4-code list is not periodic (`code[2] == code[0]`,
///     `code[3] == code[1]`), or the run states MORE passes than the move
///     models — a `square_through` cell count that disagrees with `places`, a
///     run past two cells on a move declaring `who2`, or any multi-cell run on
///     a single-pass move. See [_runShapeIsModelled], which is authoritative
///     for the exact rule.
///
///     **A `cross_trails` run of ONE cell is accepted, not declined.** The
///     corpus shape is `?R;?L`, but the rule implemented is "at most two
///     cells", deliberately — declining a one-cell run would replace the pass
///     the source DID state with a taxonomy default, which is strictly worse
///     than leaving the unstated pass defaulted. The reasoning, with the
///     measured render comparison, is on [_runShapeIsModelled]; this list
///     previously described the stricter rule that was considered and rejected;
///   * the resolved move declares no side slot at all;
///   * the shared recognizer ALREADY resolved the side from prose and the
///     annotation CONTRADICTS it — `Neighbor allemande left 1 (NR)`. The line
///     then keeps today's reading: the PROSE value stands and the annotation is
///     dropped, because prose is the authoritative statement and the fall-
///     through is exactly what happens now. Note this is a fall-through, NOT a
///     decline to custom: forcing custom here would regress a line that
///     structures today, which is a bigger loss than not consuming one
///     contradictory annotation.
///
/// Runs LAST among the pre-recognizers, so every bespoke decoder above keeps
/// the lines it already claims. Bounding is [_boundedPassListCells]'s, shared
/// with every other pass-list path (OWASP: imported text is untrusted, and the
/// cap runs before the split allocates).
FigureMatch? _decodeSideRunAnnotation(String scrubbed) {
  final lower = scrubbed.toLowerCase();
  final open = lower.indexOf('(');
  if (open == -1) return null;
  final close = lower.indexOf(')', open + 1);
  if (close == -1) return null;
  final List<_SideCell> decoded;
  final String sideBase;
  final String runText;
  String? prose;
  if (lower.indexOf('(', close + 1) == -1) {
    final run = _decodeSideCells(_boundedPassListCellsIn(lower, open, close));
    if (run == null) return null;
    (cells: decoded, base: sideBase) = run;
    runText = scrubbed.substring(open + 1, close).trim();
  } else {
    // More than one parenthetical: one side run plus prose, which becomes the
    // note (`Pass through along (NR) (optional)`, #1971). Anything else is
    // extra structure we do not model -> decline.
    final split = _sideRunAndProse(scrubbed);
    if (split == null) return null;
    (cells: decoded, base: sideBase) = split.run;
    runText = split.runText.trim();
    prose = _joinAnnotations(split.prose);
  }

  final match = recognizeSharedFigureLine(
    scrubbed,
    recognitionNormalize: _stripAnnotations,
  );
  if (match == null) return null;
  final def = contraTaxonomy.resolve(match.moveId);
  if (def == null) return null;

  final slot = _sideSlot(def);
  if (slot == null) return null;

  // Structural invariants (Part C). A violation is an unmodeled variant:
  // decline rather than structure something the renderer cannot say.
  if (!_runShapeIsModelled(match.moveId, def, match.params, decoded)) {
    return null;
  }

  // Never silently overwrite a side the grammar itself resolved from prose. If
  // they agree, keep it; if they contradict, decline the RUN — the line then
  // falls through to the ordinary reading and keeps its prose-stated side. It
  // does NOT become custom.
  final stated = match.params[slot];
  if (stated is String && stated != sideBase) return null;

  final params = <String, Object?>{...match.params, slot: sideBase};

  // Dancer identity (Part C), only into slots the move actually declares.
  // Odd 1-based positions name `who`, even positions `who2` — the alternation
  // both two-pass renderers implement.
  final who1 = _consistentWho(decoded, odd: true);
  final who2 = _consistentWho(decoded, odd: false);
  if (who1 == null) return null; // positions disagree -> ambiguous -> decline.
  final writesWho =
      def.params.containsKey('who') && !match.params.containsKey('who');
  final writesWho2 =
      who2 != null &&
      def.params.containsKey('who2') &&
      !match.params.containsKey('who2');
  // A dancer the slot it would fill does not accept is not approximated:
  // since taxonomy v38 (#1975) a square corner decodes to `opposites`, which a
  // `form_long_waves.who` (an invertible pair) cannot hold. The side still
  // reads, and the run is kept as the note so the dancer it names is not lost.
  bool fits(String slotName, String who) =>
      def.params[slotName]?.validate(who) ?? true;
  if ((writesWho && !fits('who', who1)) ||
      (writesWho2 && !fits('who2', who2))) {
    return FigureMatch(
      match.moveId,
      params: params,
      note: combineFigureNotes(combineFigureNotes(match.note, prose), runText),
      assumedSubject: match.assumedSubject,
    );
  }
  if (writesWho) params['who'] = who1;
  if (writesWho2) params['who2'] = who2;

  return FigureMatch(
    match.moveId,
    params: params,
    note: combineFigureNotes(match.note, prose),
    assumedSubject: match.assumedSubject,
  );
}

/// Decodes a side run's [cells] (lowercased) into the dancers and sides they
/// name, and the side of position 1, or `null` when any cell is not
/// `<people-code><R|L>` with a code [tcbPassPerson] names a set for, or the
/// sides do not alternate. A run is decoded whole, never partially.
({List<_SideCell> cells, String base})? _decodeSideCells(List<String>? cells) {
  if (cells == null || cells.isEmpty || cells.length > kMaxPassListCells) {
    return null;
  }
  final decoded = <_SideCell>[];
  String? sideBase;
  for (var i = 0; i < cells.length; i++) {
    // The `~` partial-last-pass marker is dropped here: no side-run param
    // represents it. (The hey decoder keeps a last-pass `~` as a note.)
    final cell = cells[i].endsWith('~')
        ? cells[i].substring(0, cells[i].length - 1)
        : cells[i];
    if (cell.length < 2) return null;
    final sideChar = cell[cell.length - 1];
    final side = sideChar == 'r'
        ? 'right'
        : sideChar == 'l'
        ? 'left'
        : null;
    if (side == null) return null;
    final who = tcbPassPerson(cell.substring(0, cell.length - 1));
    if (who == null) return null;

    // Sides alternate by parity; derive the base (position-1) side and require
    // every later cell to agree — a run that does not alternate is malformed.
    final position = i + 1;
    final impliedBase = position.isOdd ? side : _otherShoulder(side);
    if (sideBase == null) {
      sideBase = impliedBase;
    } else if (sideBase != impliedBase) {
      return null;
    }
    decoded.add(_SideCell(who, side));
  }
  if (sideBase == null) return null;
  return (cells: decoded, base: sideBase);
}

/// Splits [scrubbed]'s parentheticals into exactly one decodable side run and
/// one or more prose annotations, or returns `null` when they are anything
/// else. Lets a side run share its line with prose (#1971).
({
  ({List<_SideCell> cells, String base}) run,
  String runText,
  List<String> prose,
})?
_sideRunAndProse(String scrubbed) {
  final annotations = _parenAnnotations(scrubbed);
  final prose = <String>[];
  String? shorthand;
  for (final body in annotations) {
    if ((_annotationBodyHasLowercase(body) && !_looksLikePerRoleBody(body)) ||
        _isDancerTagBody(body)) {
      prose.add(body);
    } else if (shorthand == null) {
      shorthand = body;
    } else {
      return null;
    }
  }
  if (shorthand == null || prose.isEmpty) return null;
  final run = _decodeSideCells(_boundedPassListCells(shorthand.toLowerCase()));
  return run == null ? null : (run: run, runText: shorthand, prose: prose);
}

/// One decoded `<people-code><R|L>` cell: the dancer it names and the side.
class _SideCell {
  const _SideCell(this.who, this.side);
  final String who;
  final String side;
}

/// The name of [def]'s single side param — the one whose kind is
/// `handedness` or `shoulder` — or `null` when it has none, or more than one.
///
/// Keyed on `ParamKind` rather than the literal name `hand`, because many of
/// the moves with a side slot call it `shoulder`, `centerHand` or `whomHand`.
///
/// **More than one is treated as "no slot", and the consequence is a SILENT
/// fall-through — not a loud failure and not a custom figure.** Returning null
/// here makes [_decodeSideRunAnnotation] decline, so the line is handed to the shared
/// recognizer and still structures; it simply keeps the taxonomy's default for
/// the side instead of the value the run stated. Nothing is logged, nothing
/// throws, and no test fails.
///
/// That is deliberate, and it is the same disposition every other decline in
/// this decoder has: an unmapped people code, a non-alternating run and an
/// unmodelled cell count all fall through the same way. Consuming a run into an
/// arbitrarily-chosen one of two side params would assert a fact about the
/// wrong axis of the figure, which is worse than not consuming it — and a move
/// with two side slots is a taxonomy shape nothing here can interpret, so
/// declining is the honest answer rather than a stopgap.
///
/// The cost, stated plainly because it is a real one: if such a move is ever
/// added, every run on it stops being consumed and nobody finds out. If that
/// becomes undesirable the fix belongs in the taxonomy's own validation, where
/// a two-side-slot MoveDef could be rejected at the source, not here — this
/// function sees one move at a time and has no standing to declare a taxonomy
/// shape illegal.
///
/// (An earlier version of this comment claimed the line "stays custom" and that
/// the failure is "loud". Both were false: it structures, and it is silent.)
String? _sideSlot(MoveDef def) {
  String? found;
  for (final entry in def.params.entries) {
    final kind = entry.value.kind;
    if (kind != ParamKind.handedness && kind != ParamKind.shoulder) continue;
    if (found != null) return null;
    found = entry.key;
  }
  return found;
}

/// The dancer named at every odd (or even) 1-based position, or `null` when
/// those positions disagree — or, for the even case, when there are none.
String? _consistentWho(List<_SideCell> cells, {required bool odd}) {
  String? who;
  for (var i = 0; i < cells.length; i++) {
    if ((i + 1).isOdd != odd) continue;
    if (who == null) {
      who = cells[i].who;
    } else if (who != cells[i].who) {
      return null;
    }
  }
  return who;
}

/// Whether a decoded run matches the structural model the resolved move's
/// renderer implements. A cell is a PASS, so a run states as many passes as it
/// has cells, and a move that models fewer cannot carry it.
///
/// - **`square_through`**: the cell count must equal `places`. `Square through
///   3 (N2R;SL)` names two passes for a three-pass figure, so the third pass's
///   dancer would have to be inferred — which is precisely what #799 declined
///   to guess, and this decoder must not undo that ruling by the side door.
///   The 4-code lists are additionally required to be periodic (`code[2] ==
///   code[0]`, `code[3] == code[1]`), matching the renderer's "then repeat"
///   model; the parity check upstream forces the SIDES to alternate but would
///   let a list whose DANCERS break the period through.
/// - **A move declaring `who2`** models two passes, so AT MOST two cells —
///   `<= 2`, deliberately, not `== 2`.
///
///   The asymmetry with `square_through` above is real and worth stating,
///   because "at most" otherwise reads as an unconsidered `<=`. The difference
///   is whether the source CONTRADICTS itself. `Square through 3` states its
///   pass count in prose, so a two-cell list disagrees with the line's own
///   arity and the missing pass would have to be invented — decline. A
///   `cross_trails` line states no count anywhere, so a one-cell run is merely
///   INCOMPLETE, and consuming what the source did state is strictly better
///   than discarding it.
///
///   Measured, because the reverse is easy to assume. For
///   `Cross trail through (NR)`:
///     consumed (`<= 2`): "neighbors cross trails across neighbors"
///     declined (`== 2`): "partners cross trails across neighbors"
///   `who2` renders from its `neighbors` default EITHER WAY — declining does
///   not suppress it, because a bare `Cross trails` renders the same default
///   already. What declining changes is pass ONE, from the `neighbors` the
///   source stated to the `partners` default. So `== 2` would introduce a
///   falsehood about the pass the source DID state, in order to avoid
///   defaulting the pass it did not. That is a worse trade, not a safer one.
///
///   The residual hazard is honest and unfixed here: nothing downstream
///   distinguishes a source-stated `who2` from a defaulted one. That is a
///   property of the taxonomy's defaults, not of this decoder, and it predates
///   it. **Latent in the corpus**: of the cell-shaped annotations on
///   cross-trail lines, ZERO are single-cell (verified directly against the
///   mirror), so no imported dance takes this path today.
/// - **A move with no `who2`** (e.g. `pass_through`, `allemande`) models ONE
///   pass. A multi-cell run on such a line describes choreography the move
///   cannot express, so it declines rather than collapsing onto its first cell.
bool _runShapeIsModelled(
  String moveId,
  MoveDef def,
  Map<String, Object?> params,
  List<_SideCell> cells,
) {
  if (moveId == 'square_through') {
    final places = params['places'] ?? def.params['places']?.defaultValue;
    if (places is! int || cells.length != places) return false;
    for (var i = 2; i < cells.length; i++) {
      if (cells[i].who != cells[i - 2].who) return false;
    }
    return true;
  }
  return def.params.containsKey('who2') ? cells.length <= 2 : cells.length == 1;
}

/// Bounded extractor for `()`/`[]` annotation contents, in source order.
///
/// Import text is untrusted (OWASP): the match count is capped, each captured
/// run is length-capped by the regex itself, and [_joinAnnotations] truncates
/// the result — so a hostile line with thousands of parentheticals cannot
/// inflate a note. Purely-numeric annotations (a stray beat marker) are skipped:
/// they carry no choreography and would be noise on every figure.
List<String> _annotations(String scrubbed) {
  final out = <String>[];
  for (final m in _annotationRe.allMatches(scrubbed)) {
    if (out.length >= _maxAnnotations) break;
    final body = (m.group(1) ?? m.group(2) ?? '').trim();
    if (body.isEmpty || _numericOnly.hasMatch(body)) continue;
    out.add(body);
  }
  return out;
}

/// Joins the annotations kept for the note, or `null` when none remain.
String? _joinAnnotations(List<String> kept) {
  if (kept.isEmpty) return null;
  return truncateOnRuneBoundary(kept.join('; '), _maxAnnotationNote);
}

/// `{0,120}` bounds each captured run so a pathological line cannot produce an
/// unbounded capture; a longer parenthetical simply doesn't match and the line
/// takes the normal (annotation-stripped or custom) path.
final RegExp _annotationRe = RegExp(r'\(([^()]{0,120})\)|\[([^\[\]]{0,120})\]');

/// Round-paren-only variant of [_annotationRe]: captures `(…)` bodies only.
///
/// The three new #744 pre-recognizers ([_balancePairHandAnnotation],
/// [_perRoleChoreoAnnotation], [_proseAnnotation]) use this instead of
/// [_annotationRe] so that `[…]` annotations — TCB's "who performs" / formation
/// context markers, handled separately by [callersbox_adapter.dart] — are never
/// mistakenly preserved as prose notes.  [_annotationRe] (which matches both
/// bracket kinds) is retained for [_annotatedMatch], whose existing callers were
/// designed with both kinds in mind.
final RegExp _parenAnnotationRe = RegExp(r'\(([^()]{0,120})\)');

/// Matches a `[…]` square-bracket span (non-nested), used to strip `[…]`
/// content before extracting `(…)` bodies — otherwise a `(…)` nested inside
/// a `[…]` (e.g. `[Heads (ones+fours)]`) would be wrongly extracted as prose.
final RegExp _squareBracketRe = RegExp(r'\[[^\[\]]*\]');

/// Like [_annotations] but restricted to round-paren `(…)` bodies only.
/// Used by the #744 prose-preservation pre-recognizers.
///
/// `[…]` spans are stripped first so that `(…)` bodies nested inside a `[…]`
/// (e.g. `[Heads (ones+fours)]`, `[Groups of three (twos+M1, threes+W1)]`) are
/// not mistakenly extracted as prose annotations. Measured: 89 such occurrences
/// in the Permission:full corpus.
List<String> _parenAnnotations(String scrubbed) {
  final noSquare = scrubbed.replaceAll(_squareBracketRe, ' ');
  final out = <String>[];
  for (final m in _parenAnnotationRe.allMatches(noSquare)) {
    if (out.length >= _maxAnnotations) break;
    final body = m.group(1)!.trim();
    if (body.isEmpty || _numericOnly.hasMatch(body)) continue;
    out.add(body);
  }
  return out;
}

final RegExp _numericOnly = RegExp(r'^\d+$');
const int _maxAnnotations = 8;
const int _maxAnnotationNote = 200;

// --- Shared primitives the hey decoder needs --------------------------------
//
// Local copies of two trivial, stable primitives from `figure_parser.dart`
// (`_stripEdgePunct`, the filler set): duplicated here so the shared core need
// not widen its public surface for this source-specific decoder. Kept
// byte-identical to the core's definitions.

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

const Set<String> _filler = {'your', 'the', 'a', 'an'};

// --- Hey (TCB pass-list) recognizer ------------------------------------------
//
// TCB writes heys as an optional fraction plus a `;`-separated pass list inside
// parentheses: "Hey 1/2 (WR;PL;MR;N2L~)", "Full hey (ML;PR)". This is the ONE
// recognizer that reads parenthetical content, because the pass list is the
// hey's structured payload rather than a droppable annotation. It runs as the
// front-end's pre-recognizer (BEFORE the shared `_normalize` strips the
// parentheses) and decodes onto the existing `hey` MoveDef:
//   * length   <- the fraction (default `full` when unspecified),
//   * pass1     <- the *who* of the 1st pass code,
//   * shoulder  <- the initial-pass shoulder (position-parity base; see below),
//   * pass2     <- the *who* of the 2nd pass code (else the MoveDef default
//                  `unspecified`),
//   * rico1..4  <- ricochet flags, assigned SEQUENTIALLY to the 1st/2nd/3rd/4th
//                  center pass (the odd pass-list positions, or the even ones
//                  when only the 2nd pass is by a center pair), capped by what
//                  the hey length can physically reach; a ricochet must name
//                  the pair the display names for its slot,
//   * where     <- a leading diagonal or a trailing `(along the set)`.
// A pass `N pull by L` is read as `NL` and noted; a leading `Modified` is
// noted.
// The `~` partial-last-pass marker on the LAST pass is kept only as the note
// clause [_partialLastPassNote] (the glossary's "partial hey pass"); the hey's
// params cannot represent it, so a `~` elsewhere is still dropped. Any token the decoder cannot fully account for
// forces `null` -> the custom fallback (parse-never-fails / prefer-custom).

/// TCB pass-list people codes -> canonical dancer set (TCB glossary, see
/// docs/research/callersbox.md). Post-scrub these compact codes survive intact
/// (they are not word-boundary role terms), so map them here. Shared by the hey
/// decoder ([_hey]), the grand-right-and-left decoder
/// ([grandRightAndLeftFromPassList]) and the weave-the-ring decoder
/// ([weaveTheRingFromPassList]) — TCB uses ONE people-code notation for
/// all three — and by the CallersBox adapter's balance-a-wave decoder (#295), which
/// reads the SAME codes out of a `(NR,WL)` wave annotation — so there is
/// exactly one map. Public for that cross-file reuse; treat it as read-only.
///
/// A code with no entry here is NOT approximated — every decoder that reads
/// this map declines the run rather than guessing a token (prefer-custom /
/// never fabricate). **What "declines" then costs depends on the decoder**, and
/// the distinction is worth stating because it used to be described here as
/// always meaning "custom", which was never quite true and is now broadly
/// untrue:
///
/// - **The run IS the figure's structure** — [_hey],
///   [grandRightAndLeftFromPassList], [weaveTheRingFromPassList], and
///   [_squareThroughPassList]'s
///   `without hands` form (a circular hey). Without the pass list there is
///   nothing to build, so the line goes to the custom fallback.
///   `Hey 1/2 (P6R;P7L)` and `Square through 3 without hands (Ph1R;Ph2L;Ph1R)`
///   are custom.
/// - **The run only ADDS params** — plain [_squareThroughPassList] (#799) and the
///   general [_decodeSideRunAnnotation] (#843). The line still structures through the
///   shared recognizer; it simply keeps the taxonomy's defaults instead of the
///   values the run states. `Square through 2 (Ph1R;Ph2L)` stays a
///   `square_through`, and `Pass through along (PhR)` stays a `pass_through`.
///
/// Either way no token is invented, which is the property that matters. The
/// second bullet already applied to `square_through` before #843; that issue's
/// general decoder widened the population it covers to every move with a side
/// slot.
///
/// Notable mappings and the deliberate omissions, per `Glossary.htm`:
/// - `C1`/`C2`/`C3` — the glossary's *"Corners (square)"*: C1 is "the
///   non-partner next to you", C2 "the person across from you", C3 "the
///   remaining person". Since taxonomy v38 (#1975, maintainer decisions) they
///   map to `firstCorners`, `opposites` and `thirdCorners`: a square's corner
///   is a contra first corner. Before that they were declined as a concept the
///   taxonomy had no token for.
/// - `P0`, `P2`–`P5` — a mixer's previous/future partners (taxonomy v24,
///   issue #732). These map to `prevPartners`, `nextPartners`, `thirdPartners`,
///   `fourthPartners`, `fifthPartners` respectively (see entries below).
///   `P6`+ and every `P-n` are absent from this map; the decoder that reads
///   them declines the run (see the bucket list above for what declining costs
///   per decoder — custom for some, still-structures for others).
/// - `N5` (taxonomy v41, #2907) maps to `fifthNeighbors`; `N6`+, `N-1`,
///   `N-2`, `S3`+, `S-n` are beyond the modelled neighbor/shadow depth, by
///   the maintainer's ruling on that issue. A line's SUBJECT reads `S-1 shadow` as the bare shadow, by
///   maintainer ruling (`dancerWords` in `taxonomy/dance_vocabulary.dart`).
///   This map was not extended to match: pass codes like `S-1R` (about ten
///   corpus dances) still decline the run, as they did before that ruling.
/// - `TB` (trail buddy) is not in this map: it names a set by the dance's
///   formation (taxonomy v41, #2907), so every decoder reads codes through
///   [tcbPassPerson], which asks [trailBuddyDancerSet]. With no formation it
///   declines, as an absent code does.
/// - `Ph*` (phantoms), `SR*` (same-role, `SRTB` included), and bare `R`/`L`
///   (states a hand but no dancer at all; [grandRightAndLeftFromPassList]
///   reads a whole list of them after `In columns across the hall,`, with no
///   `who`, by the maintainer's ruling of 2026-12-11). Two exceptions sit
///   outside this map: the hey decoders ([_hey], and [_eighthHey] for its
///   single cell) read `SRN`/`SRN1` as `sameRoles`, and `1C`/`2C` as
///   `firstCorners`/`secondCorners` (see [_heyPassPeople]), and
///   the Caller's Box adapter reads `SRN` as `sameRoles` on a wave of four's
///   sides (#3023, `_wavePairFor` in `callersbox_wave_balance`). Every other
///   `SR*` code, and every other decoder, still declines.
/// - `O` and `ON` — the glossary's *"opposite"* in a three-face-three or
///   four-face-four and *"opposite neighbor"* (`docs/research/callersbox.md`).
///   `O` was the most common unmapped prefix in the corpus (72 cells, ahead of
///   `Ph` 21 and `SRN` 17), declined until taxonomy v41, when the maintainer
///   ruled on #2907 that both name `oppositeNeighbors`, the neighbor you
///   begin facing, not the square's `opposites` `C2` names. The ruling covers
///   the side runs such as `Neighbor do si do (OR)` that had kept it waiting.
const Map<String, String> tcbPassPeople = {
  // Glossary (Corners (square)), mapped since taxonomy v38 (#1975).
  'c1': 'firstCorners',
  'c2': 'opposites',
  'c3': 'thirdCorners',
  'm': 'role1s',
  'w': 'role2s',
  'p': 'partners',
  // Glossary (Partners (mixers)): "Your current partner is P1." So `P1` is the
  // same person the bare `P` names.
  'p1': 'partners',
  // Glossary (Partners (mixers)): "Your previous partner is P0."
  'p0': 'prevPartners',
  // Glossary (Partners (mixers)): "The next partner in your direction of
  // progression is P2, then P3, and so forth." Taxonomy v24 (issue #732) adds
  // tokens for P0 and P2–P5. P6+ and every P-n have no token and are absent
  // from this map, so the decoder that reads them declines the run (see the
  // doc above for what declining costs per decoder — it is not always custom).
  'p2': 'nextPartners',
  'p3': 'thirdPartners',
  'p4': 'fourthPartners',
  'p5': 'fifthPartners',
  'n': 'neighbors',
  'n0': 'prevNeighbors',
  // N1 is the current neighbor (glossary: callersbox.md L51; mirrors the
  // general Tier-B role map's `'n1': 'neighbors'`). Without it, a pass code
  // like `N1L` fails to decode and drops the whole hey to custom (#308).
  'n1': 'neighbors',
  'n2': 'nextNeighbors',
  'n3': 'thirdNeighbors',
  'n4': 'fourthNeighbors',
  // v41 (#2907, the maintainer's ruling): `N5`. `N6`+ and every `N-n` are
  // still absent.
  'n5': 'fifthNeighbors',
  // Glossary: "O Opposite in a 3-face-3/4-face-4", "ON Opposite neighbor",
  // "the neighbor you're facing". v41 (#2907, the maintainer's ruling): both
  // are the opposite neighbors, not the `opposites` `C2` names above.
  'o': 'oppositeNeighbors',
  'on': 'oppositeNeighbors',
  's': 'shadows',
  // Glossary (Shadows): "Shadow S1 is the first shadow you encounter one
  // hands-four away from your partner. S2 is one hands-four beyond that" — so
  // `S1` is the bare `S`, and `S2` is the taxonomy's `secondShadows`.
  's1': 'shadows',
  's2': 'secondShadows',
  '1': 'ones',
  '2': 'twos',
};

/// The dancer set The Caller's Box's people code [code] (lower case, no hand)
/// names: [tcbPassPeople], or `TB`, the trail buddy, which names a different
/// dancer by the dance's formation ([trailBuddyDancerSet], v41, #2907), or
/// `null`. Every decoder reads codes through this, so they cannot disagree
/// about `TB`.
String? tcbPassPerson(String code) =>
    tcbPassPeople[code] ??
    (code == 'tb' ? trailBuddyDancerSet(code: true) : null);

/// A hey fraction token -> `length`. Absent => `full` (TCB's default for a
/// full, 16-beat hey). The length is read from the FRACTION, not the pass count.
const Map<String, String> _heyLength = {
  '1/4': 'lessThanHalf',
  '1/2': 'half',
  '3/4': 'betweenHalfAndFull',
  // `Hey 1 (WR;N2L;MR;PL)`: once through, as a fraction of a whole hey.
  '1': 'full',
  'full': 'full',
  'whole': 'full',
};

/// The Caller's Box's `Ricochet hey 1 & 1/4 (<nine passes>)`: a hey past one
/// whole hey, which `length` cannot hold. The maintainer's ruling
/// (2026-12-10): two heys, the first full, the second the rest. The first
/// [_heyFullPasses] passes are the full hey, and the passes after them a
/// hey of the fraction after `1 &`, each read as its own line with the same
/// head (`Ricochet hey`). The first must read, or the whole line stays custom
/// as before; the second is kept even if it stays custom, so the line's
/// passes are not lost. A list with no pass left for the second hey, or with
/// a whole hey's passes or more left (sixteen passes are two whole heys),
/// stays custom *(the upper bound: agent's call)*; the second hey's length
/// is the fraction's, not checked against its pass count. Beats are shared
/// by the passes each hey has, rounded, and on a line of two beats or more
/// the second keeps at least one: the corpus writes these lines as 16 beats, the
/// tail overlapping the next figure, so a full hey of 16 would leave the
/// second none (`(16) … 1 & 1/4 (<nine passes>)` is 14 and 2) *(agent's
/// call)*. The progression mark goes on the second.
List<Figure>? _tcbHeyPastWhole(
  String rawText, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
  required FigureFrontEnd frontEnd,
}) {
  final m = _tcbHeyPastWholeRe.firstMatch(rawText.trim());
  if (m == null || m[1]!.toLowerCase().contains('dolphin')) return null;
  final cells = _splitTopLevel(m[3]!, ';');
  if (cells.length <= _heyFullPasses || cells.length >= 2 * _heyFullPasses) {
    return null;
  }
  final head = m[1]!.trim();
  final firstText = '$head (${cells.take(_heyFullPasses).join(';')})';
  final restText = '$head ${m[2]} (${cells.skip(_heyFullPasses).join(';')})';
  final byPasses = (beats * _heyFullPasses / cells.length).round();
  final firstBeats = beats <= 1
      ? beats
      : byPasses < beats
      ? byPasses
      : beats - 1;
  final first = parseFigureLine(
    firstText,
    beats: firstBeats,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: frontEnd,
  );
  if (first == null || first.isCustom || first.move != 'hey') return null;
  final rest = parseFigureLine(
    restText,
    beats: beats - firstBeats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: frontEnd,
  );
  if (rest == null) return null;
  return [first, rest];
}

/// The passes of one whole hey in the Caller's Box's pass lists.
const int _heyFullPasses = 8;

/// Group 1 the head up to `hey`, group 2 the fraction after `1 &`, group 3
/// the pass list's body. Nothing may follow the list. Bounded, as imported
/// text is untrusted.
final RegExp _tcbHeyPastWholeRe = RegExp(
  r'^([a-z ]{0,40}\bhey)\s+1\s*&\s*(\d{1,2}/\d{1,2})\s*\(([^()]{1,400})\)$',
  caseSensitive: false,
);

/// Fractions of a hey between a half and a whole other than `3/4`, read as
/// `betweenHalfAndFull` with the fraction kept as the note (maintainer's
/// ruling, 2026-12-10).
const Set<String> _heyBetweenHalfAndFullFractions = {'5/8', '7/8'};

/// The highest reachable ricochet slot for a hey [length]. Ricochets fall on
/// the centre passes (by a pair in [_heyRicochetPairs]), and how far a hey progresses caps which ones
/// can occur: each named length reaches one more slot than the previous —
/// `lessThanHalf` → rico1, `half` → rico2, `betweenHalfAndFull` → rico3,
/// `full` → rico4 (the "whole" input token is decoded to `full` before it
/// reaches here). A ricochet whose positional slot exceeds this cap is an
/// internal contradiction (e.g. a rico3 in a half hey) and forces the custom
/// fallback — we never infer length from the pass count, so the
/// stated/default length is authoritative.
int _heyMaxRicoSlot(String length) {
  switch (length) {
    case 'lessThanHalf':
      return 1;
    case 'betweenHalfAndFull':
      return 3;
    case 'full':
      return 4;
    case 'half':
    default:
      return 2;
  }
}

String _otherShoulder(String s) => s == 'right' ? 'left' : 'right';

/// TCB writes a single circulate as a colon-headed line whose definition is the
/// component cross/loop path: `Circulate: women cross, men loop right`. TCB
/// never emits the literal "box circulate" and, in the corpus, ~95% of these
/// lines are immediately preceded by a balance (`Balance ring` / `Balance wave
/// of four`), i.e. the balance-and-box-circulate figure. This pre-recognizer
/// maps such a line onto [box_circulate]; the crossing subject becomes `who`,
/// an explicit loop direction becomes `hand`, and the scrubbed/canonicalized
/// definition is retained in the figure `note` (unless a trailing bracket
/// replaces it, below). The CallersBox cross-line merge
/// then folds a preceding balance line into `balance: true` (box_circulate is
/// a balance-merge target), and adds the pair it holds to the note.
///
/// Conservative guards: the head before the colon must be EXACTLY `circulate`
/// (so `box circulate`, `diagonal circulate`, `column circulate 2`, … all
/// decline here and fall through), and the definition must exactly contain a
/// resolvable `<subject> cross, <inverse subject> loop [left|right]` clause.
/// Unknown, non-inverse, or malformed subjects decline here and fall through to
/// custom. Runs on the scrubbed text (roles already canonicalized) like the
/// other pre-recognizers.
///
/// One trailing square bracket is allowed after the loop clause (#2160): `…
/// loop right [with N2]`, `[with shadow]`, `[around N2]`. It must be the last
/// thing on the line, the only bracket on it, and say `with` or `around` and a
/// dancer [resolveDancerSetPhrase] resolves; anything else (`[with phantom]`,
/// another head, a second bracket, text after it) declines to custom, as the
/// guards above do. The bracket is read as commentary, as
/// [_bracketAnnotation] reads one (#744): the figure's `note` is then just its
/// text in the source's words (`with N2`), not the definition, which `who` and
/// `hand` already carry. A line with no bracket keeps the definition as its
/// note.
FigureMatch? _circulate(String scrubbed) {
  final colon = scrubbed.indexOf(':');
  if (colon == -1) return null;
  final head = scrubbed.substring(0, colon).trim().toLowerCase();
  var def = scrubbed.substring(colon + 1).trim();
  if (def.isEmpty || head != 'circulate') return null;

  String? bracketNote;
  final bracket = _circulateTrailingBracketRe.firstMatch(def);
  if (bracket != null) {
    final body = bracket[2]!.trim();
    final relation = _squareBracketRelationRe.firstMatch(body);
    if (relation == null || resolveDancerSetPhrase(relation[2]!) == null) {
      return null;
    }
    bracketNote = _canonicalSquareBracketNote(body);
    def = bracket[1]!.trim();
  }
  // Any bracket text left in [def] (a second bracket, an unbalanced one, one
  // with text after it, one before the loop) is rejected below: the cross and
  // loop clauses must match their anchored regexes and resolve to dancers.
  final comma = def.indexOf(',');
  if (comma == -1 || def.indexOf(',', comma + 1) != -1) return null;

  final cross = _crossRe.firstMatch(def.substring(0, comma).trim());
  final loop = _loopRe.firstMatch(def.substring(comma + 1).trim());
  if (cross == null || loop == null) return null;

  final who = resolveDancerSetPhrase(cross.group(1)!);
  final loopWho = resolveDancerSetPhrase(loop.group(1)!);
  if (who == null || loopWho == null || loopWho != invertPairDancerSet(who)) {
    return null;
  }

  final hand = loop.group(2)?.toLowerCase();
  return FigureMatch(
    'box_circulate',
    params: {'who': who, 'hand': ?hand},
    note: bracketNote ?? def,
  );
}

/// The one `[…]` that ends a Caller's Box circulate definition (#2160): group 1
/// is the definition before it, group 2 the bracket's body. The body holds no
/// bracket and is at most the 120 characters [_annotationRe] allows.
final RegExp _circulateTrailingBracketRe = RegExp(
  r'^(.*?)\s*\[([^\[\]]{1,120})\]$',
);

/// Caller's Companion's `Wave balance, circulate` is one box circulate with
/// its balance (maintainer decision 2 on #1975), and so is `Wave balance, box
/// circulate`. Reading `Balance the wave, circulate` the same way is the
/// author's call. The whole line must be the balance then the circulate, so
/// `Box circulate, balance the wave` is not read here (#2089 keeps it text; see
/// `_balanceAfterCirculate` in the fan-out).
///
/// A bracket after it must say who crosses ([_crossLoopBracket]). Any other
/// bracket keeps the line text, so `Wave balance, Circulate 8 (… around the
/// set)`, which the maintainer decided is no box circulate, stays text however
/// the count is written.
FigureMatch? _waveBalanceCirculate(String scrubbed) {
  final m = _waveBalanceThenCirculate.firstMatch(scrubbed);
  if (m == null) return null;
  final body = m[1]?.trim();
  if (body == null) {
    return const FigureMatch('box_circulate', params: {'balance': true});
  }
  final read = _crossLoopBracket(body);
  if (read == null) return null;
  return FigureMatch(
    'box_circulate',
    params: {'balance': true, 'who': read.who, 'hand': ?read.hand},
  );
}

/// Caller's Companion's `Box circulate (Larks cross)` and bare `Circulate
/// (Larks cross, Robins loop R)`: a box circulate whose bracket says who
/// crosses ([_crossLoopBracket]), with no balance stated, so the line's beats
/// decide it (`withBeatImpliedBalance`). Maintainer decisions on #2089: both
/// heads are read, and any other bracket leaves the line as it read before, a
/// box circulate noting it or, after a bare `Circulate`, text.
FigureMatch? _circulateCrossBracket(String scrubbed) {
  final m = _circulateThenBracket.firstMatch(scrubbed);
  if (m == null) return null;
  final read = _crossLoopBracket(m[1]!.trim());
  if (read == null) return null;
  return FigureMatch(
    'box_circulate',
    params: {'who': read.who, 'hand': ?read.hand},
  );
}

/// A Caller's Companion bracket saying who crosses in a box circulate, as
/// [_circulate] reads The Caller's Box's definition: `Larks cross`, or `Larks
/// cross, Robins loop R`. The crossers are `who` and a stated loop side is
/// `hand`. The bracket leaves no note, since the box circulate's display says
/// who crosses and who loops (maintainer decision on #2089). Null unless the
/// crossers are one of a pair and the loopers, when named, are the other.
({String who, String? hand})? _crossLoopBracket(String body) {
  final clauses = body.split(',').map((c) => c.trim()).toList();
  if (clauses.length > 2) return null;
  final cross = _crossRe.firstMatch(clauses.first);
  if (cross == null) return null;
  final who = resolveDancerSetPhrase(cross[1]!);
  // The crossers are one of a pair, the others looping (`neighbors` names no
  // such pair).
  if (who == null || invertPairDancerSet(who) == null) return null;
  String? hand;
  if (clauses.length == 2) {
    final loop = _ccLoopRe.firstMatch(clauses[1]);
    if (loop == null) return null;
    final loopWho = resolveDancerSetPhrase(loop[1]!);
    if (loopWho == null || loopWho != invertPairDancerSet(who)) return null;
    final side = loop[2]?.toLowerCase();
    hand = side == null ? null : (side.startsWith('r') ? 'right' : 'left');
  }
  return (who: who, hand: hand);
}

/// `(box) circulate`, then one bracket, and nothing else.
final RegExp _circulateThenBracket = RegExp(
  r'^\s*(?:box\s+)?circulate\s*\(([^()\[\]]{1,120})\)\s*$',
  caseSensitive: false,
);

/// The balance, then `,` or `and`, then the (box) circulate, then at most one
/// bracket, and nothing else.
final RegExp _waveBalanceThenCirculate = RegExp(
  r'^\s*(?:wave\s+balance|balance\s+(?:the\s+)?wave)\s*(?:,\s*(?:and\s+)?|and\s+)'
  r'(?:box\s+)?circulate\s*(?:\(([^()\[\]]{1,120})\))?\s*$',
  caseSensitive: false,
);

/// [_loopRe] with Caller's Companion's bare `R`/`L` side too.
final RegExp _ccLoopRe = RegExp(
  r'^(.+?)\s+loop(?:\s+(left|right|l|r))?$',
  caseSensitive: false,
);

/// Caller's Companion's square through with its balance stated:
/// `Partner R-hand balance, square through 2`, `Neighbor Right-hand balance
/// and square through two` (#1975).
///
/// The line is one square through with `balance: true`; the pair that
/// balances is the first pull, so it is `who`, and the balance's hand is
/// `hand` (maintainer decision on #1975). The count is a digit or `two` to
/// `four`, as the tester's file writes both; the author chose that range.
///
/// What follows the count:
///   * a comma pass list (`(PR, N2L)`, `(Neighbor R, Partner L)`) gives
///     `who2` when it decodes and agrees with the balance's pair and hand;
///     otherwise it is kept as the note rather than dropped (maintainer
///     decision on #1975);
///   * any other bracket is a note: `(to new Neighbor)`, `(twice)`; reading
///     every such bracket as a note was the author's call;
///   * a trailing `, to <whom>` naming one dancer set is a note: `, to New
///     Neighbors`.
///
/// Anything else after the count keeps the line custom, as does a lead that
/// is not one dancer set.
FigureMatch? _handBalanceSquareThrough(String scrubbed) {
  final m = _handBalanceThenSquareThrough.firstMatch(scrubbed);
  if (m == null) return null;
  final who = resolveDancerSetPhrase(m[1]!);
  if (who == null) return null;
  final hand = m[2]!.toLowerCase().startsWith('r') ? 'right' : 'left';
  final count = m[3]!.toLowerCase();
  final places = _countWords[count] ?? int.tryParse(count);
  if (places == null || places < 2 || places > 10) return null;

  var rest = m[4]!.trim();
  String? listNote;
  String? who2;
  final bracket = _leadingBracket.firstMatch(rest);
  if (bracket != null) {
    final body = bracket[1]!.trim();
    rest = bracket[2]!.trim();
    final passes = body.contains(',')
        ? _decodeSquareThroughPasses(_ccPassCells(body.toLowerCase()), places)
        : null;
    if (passes != null && passes.who == who && passes.hand == hand) {
      who2 = passes.who2;
    } else {
      listNote = body;
    }
  }
  if (rest.startsWith(',')) rest = rest.substring(1).trim();
  if (rest.isNotEmpty) {
    // Only where it ends: `to <whom>`. Another clause (`to new neighbors and
    // swing`) keeps the line custom.
    final whom = _toWhomTail.firstMatch(rest);
    if (whom == null || resolveDancerSetPhrase(whom[1]!) == null) return null;
  }

  return FigureMatch(
    'square_through',
    params: {
      'places': places,
      'who': who,
      'who2': ?who2,
      'hand': hand,
      'balance': true,
    },
    note: combineFigureNotes(listNote, rest.isEmpty ? null : rest),
  );
}

/// `<who> <side>-hand balance`, then `,` or `and`, then `square through <n>`
/// and the rest of the line. The lead is bounded, so the scan stays linear.
final RegExp _handBalanceThenSquareThrough = RegExp(
  r'^\s*([a-z][a-z0-9 ]{0,39}?)\s+(right|left|r|l)[\s-]*hand\s+balance'
  r'\s*(?:,\s*(?:and\s+)?|and\s+)square\s+thr(?:ough|u)\s+'
  r'(\d{1,2}|two|three|four)\b(.{0,160})$',
  caseSensitive: false,
);

/// A bracket opening the text after a square through's count, and the rest.
final RegExp _leadingBracket = RegExp(r'^\(([^()\[\]]{0,120})\)(.*)$');

/// A trailing `to <whom>` clause, kept as the note when `<whom>` is one
/// dancer set.
final RegExp _toWhomTail = RegExp(
  r'^to\s+([a-z0-9 ]{1,40})$',
  caseSensitive: false,
);

/// The count words a stated-balance square through may use.
const Map<String, int> _countWords = {'two': 2, 'three': 3, 'four': 4};

/// Decodes TCB's `Square through <n> (<pass list>)` shorthand into a structured
/// `square_through`, reading the parenthetical pass codes that
/// [_stripAnnotations] would otherwise drop before recognition (#799).
///
/// **Why a dedicated pre-recognizer.** The pass list is the STRUCTURED payload
/// of the line, not a droppable prose qualifier — exactly like the `hey` pass
/// list ([_hey]) and `grand right and left` ([grandRightAndLeftFromPassList]),
/// and unlike the note-preserving `()`/`[]` qualifiers #729/#733/#744 handle.
/// Without it, `Square through 2 (N2R;SL)` reaches the shared recognizer as a
/// bare `square through 2`, which sets only `places` and lets `who`/`who2`/
/// `hand`/`balance` fall to their taxonomy defaults (`partners`/`neighbors`/
/// `right`/**`true`**). That does not merely lose the pass detail: the default
/// `who`/`who2` assert the WRONG dancers and the default `balance: true` renders
/// a balance the line never states (and, inside the `interrupted square
/// through` compound this issue reports, DOUBLES the balance the sibling
/// sub-figure already carries). This is a fidelity bug across the whole class of
/// `Square through <n> (<pass list>)` lines, not only the reported "2".
///
/// **Mapping (see the `square_through` renderer).** A square through's passes
/// alternate between two dancer sets and two hands: odd passes name `who` at the
/// base `hand`, even passes name `who2` at the opposite hand. So the pass list
/// is decoded as `<people-code><R|L>` cells whose:
///   * odd 1-based positions must all name the SAME dancer → `who`;
///   * even positions must all name the same dancer → `who2`;
///   * hands strictly alternate by position parity → the base `hand` (position
///     1's hand).
///
/// **`balance: false` explicitly.** TCB writes the balance as a SEPARATE
/// preceding line, never inline on a square-through line, so the line itself
/// states none. `square_through`'s MoveDef defaults `balance: true`, so —
/// mirroring [_roryOMore] — we emit `false` rather than inheriting a balance
/// the source never stated. On a standalone line the beat rule then replaces
/// it (`withBeatImpliedBalance`, maintainer decision on #1975): square through
/// 2 in 8 beats is balanced. Inside a compound it stands, and a preceding
/// `<who> balance` child folds in. (This pre-recognizer does not itself fold a
/// preceding balance line in.)
///
/// **Conservative / prefer-custom (returns `null` → shared/custom path) when:**
///   * there is no single `(...)` pass list (a second parenthetical also
///     declines — extra structure we do not model);
///   * the text OUTSIDE the pass list is not exactly `square through <n>`
///     or `square through <n> without hands` (modulo filler), `n` in
///     2..10, or a bare `square through` straight before a pass list, `;` or
///     comma, whose `n` is its cell count (TCB 15115, user-ruled 2026-12-05) —
///     so an `interrupted`/`modified` qualifier, a trailing `-`
///     clause, an inline `balance`, or any other prose stays out. The one
///     exception is Caller's Companion's comma-separated list (`(NR, PL, NR)`,
///     #1971): the words after it become the note (`… to new Neighbor`), and
///     its cells may be spaced or spelled out ([_ccPassCells]). On a square
///     through with hands, a comma list of pass codes that does not decode
///     (`(NR, PR)`) is kept as the note instead of declining (#1975); any
///     other comma bracket still declines, so the per-role and prose readers
///     after this one get it (#744);
///   * the cell count does not equal `n` (a square through of `n` has `n`
///     passes; a mismatch is an unmodeled variant);
///   * any cell is not `<people-code><R|L>` with a people code
///     [tcbPassPerson] names a set for (square corners past `C3`, mixer
///     partners past `P5`, out-of-range neighbors/shadows, phantoms and bare
///     `R`/`L` therefore decline rather than being approximated onto a token
///     that means something else);
///   * the odd/even dancers are not internally consistent, or the hands do not
///     alternate (an ambiguous list is never partially structured).
///
/// [_boundedPassListCells] bounds the decode pre-split (OWASP: figure text is
/// untrusted, so the cell list must be capped before it is allocated, not
/// after); the `n <= 10` cap then keeps the accepted cell count small. Both
/// are shared with the hey and grand-right-and-left decoders.
///
/// **`Square through <n> without hands (<pass list>)` is a circular hey.** TCB
/// has no circular hey of its own and writes one this way (dances 20273, 527),
/// so with `without hands` between the count and the pass list the same decode
/// yields a `circular_hey` instead: `who` from the odd cells, `who2` from the
/// even cells (v37), `changes` from `n`, and the first cell's side as the
/// `shoulder`. See [_circularHeyFromPasses] for what it declines. A `without
/// hands` line with a pass list that does not decode stays custom
/// ([FigureMatch.customFallback]); without a pass list the shared recognizer
/// reads it as a `square_through` noting "without hands" (#1971).
FigureMatch? _squareThroughPassList(String scrubbed) {
  final decoded = _decodeSquareThroughPassList(scrubbed);
  if (decoded != null) return decoded;
  // A square through `without hands` with a pass list is a circular hey. One
  // whose list does not decode stays custom: the shared reader would otherwise
  // drop the list and save a square through with a "without hands" note
  // (#1971), which only a line with no pass list gets. Any other bracket
  // (`(optional)`, `(8 beats)`) is not a pass list and is left to the later
  // readers.
  final lower = scrubbed.toLowerCase();
  if (!lower.contains('without hands') || !_squareThroughWord.hasMatch(lower)) {
    return null;
  }
  for (final m in _bracketBody.allMatches(lower)) {
    if (_passListShape.hasMatch(m.group(1)!)) {
      return const FigureMatch.customFallback();
    }
  }
  return null;
}

/// A bare `square through` and nothing else before a pass list with no count.
final RegExp _squareThroughBefore = RegExp(r'^\s*square\s+through\s*$');

/// Words that open another clause rather than a note on this one.
final RegExp _nextClause = RegExp(
  r'^(?:[,;:]|(?:and|then|while)\b)',
  caseSensitive: false,
);

final RegExp _squareThroughWord = RegExp(r'\bsquare\s+thr(?:ough|u)\b');

/// A `(...)` or `[...]` body, bounded like [_parenAnnotationRe].
final RegExp _bracketBody = RegExp(r'[(\[]([^()\[\]]{0,120})[)\]]');

/// A body made only of pass cells (`NR;PL;NR`, `NR, PL, NR`, `N1R;P1L~`),
/// whether or not each code is one this file can decode (such as P6R, P-1L
/// or PhL). A cell is shaped like a TCB people code, one letter or one of
/// the multi-letter prefixes `Ph`, `TB`, `SR`, `SRN` (see [tcbPassPeople]),
/// with an optional number, or a bare number, then the side. So a word such
/// as `(all)` or `(over)` is not a pass list (#1971 review).
final RegExp _passListShape = RegExp(
  r'^\s*' + _passCellShape + r'\s*(?:[;,]\s*' + _passCellShape + r'\s*)*$',
);

const String _passCellShape =
    r'(?:(?:ph|tb|srn?|[a-z])-?[0-9]{0,2}|[0-9]{1,2})[rl]~?';

/// One whole cell shaped like [_passCellShape].
final RegExp _passCell = RegExp('^$_passCellShape\$');

/// Decodes a square through's pass [cells] (`nr`, `pl`, `n2r`, …) of a
/// square through of [places], or `null` when they do not decode.
///
/// Odd 1-based passes must all name `who` and even ones `who2`, and the hands
/// must alternate; `hand` is the first pass's. The cell count must equal
/// [places] (a square through of `n` is `n` passes; a mismatch is an
/// unmodeled variant). The OWASP cell bound is enforced pre-split by the
/// callers; here `== places` (places <= 10) already constrains the count.
({String who, String? who2, String hand})? _decodeSquareThroughPasses(
  List<String>? cells,
  int places,
) {
  if (cells == null || cells.length != places) return null;
  String? who;
  String? who2;
  String? handBase;
  for (var i = 0; i < cells.length; i++) {
    final position = i + 1; // 1-based pass position.
    final cell = cells[i];
    if (cell.isEmpty) return null;
    final handChar = cell[cell.length - 1];
    final hand = handChar == 'r'
        ? 'right'
        : handChar == 'l'
        ? 'left'
        : null;
    if (hand == null) return null;
    final person = tcbPassPerson(cell.substring(0, cell.length - 1));
    if (person == null) return null;

    // Hands alternate by parity; derive the base (position-1) hand and require
    // every cell to agree — a list that does not alternate is malformed -> null.
    final impliedBase = position.isOdd ? hand : _otherShoulder(hand);
    if (handBase == null) {
      handBase = impliedBase;
    } else if (handBase != impliedBase) {
      return null;
    }

    // Odd positions all name `who`, even positions all name `who2`.
    if (position.isOdd) {
      if (who == null) {
        who = person;
      } else if (who != person) {
        return null;
      }
    } else {
      if (who2 == null) {
        who2 = person;
      } else if (who2 != person) {
        return null;
      }
    }
  }
  if (who == null || handBase == null) return null;
  return (who: who, who2: who2, hand: handBase);
}

/// The cells of a Caller's Companion comma pass list, each as a TCB code:
/// `NR`, `P R` and `N1 L` as written, and `Neighbor R` / `Partner L` with the
/// relationship spelled out (#1975). A cell that is none of these is kept as
/// written, so it does not decode. The list's length is bounded by the caller.
List<String> _ccPassCells(String passText) => [
  for (final cell in passText.split(',')) _ccPassCode(cell.trim()),
];

String _ccPassCode(String cell) {
  final m = _ccPassCell.firstMatch(cell);
  if (m == null) return cell;
  return '${_ccPassPerson[m[1]!] ?? m[1]!}${m[2] ?? ''}${m[3]![0]}';
}

/// One comma-list cell: a code or a spelled relationship, an optional number,
/// then the side. Matched against the lowercased cell.
final RegExp _ccPassCell = RegExp(
  r'^(neighbou?rs?|partners?|shadows?|[a-z]{1,3}?)\s*(\d{1,2})?\s*(right|left|r|l)$',
);

/// The spelled relationships a comma-list cell may name, as TCB codes.
const Map<String, String> _ccPassPerson = {
  'neighbor': 'n',
  'neighbors': 'n',
  'neighbour': 'n',
  'neighbours': 'n',
  'partner': 'p',
  'partners': 'p',
  'shadow': 's',
  'shadows': 's',
};

FigureMatch? _decodeSquareThroughPassList(String scrubbed) {
  final lower = scrubbed.toLowerCase();
  final open = lower.indexOf('(');
  if (open == -1) return null;
  final close = lower.indexOf(')', open + 1);
  if (close == -1) return null;
  // A second parenthetical means extra structure we do not model -> decline.
  if (lower.indexOf('(', close + 1) != -1) return null;
  // Measure the span before taking the substring — see
  // [_boundedPassListCellsIn]. `passText` is used for more than the cell split
  // here, so the same O(1) bound is applied inline rather than via that helper.
  if (close - open - 1 > _maxPassListChars) return null;
  final passText = lower.substring(open + 1, close);
  // Caller's Companion writes the pass list with commas (`(NR, PL, NR)`) and
  // its own words after it (`… (NR, PL, NR) to new Neighbor`), which become
  // the note (#1971). A TCB list never has a comma, and keeps its exact rule.
  final ccList = !passText.contains(';') && passText.contains(',');
  final after = scrubbed.substring(close + 1).trim();
  final outside = ccList
      ? lower.substring(0, open)
      : '${lower.substring(0, open)} ${lower.substring(close + 1)}';

  // Outside the pass list must be EXACTLY "square through <n>", optionally
  // followed by "without hands" (+ filler), or a bare "square through"
  // straight before a pass list (`uncounted`, below).
  final outWords = outside
      .split(_wsRe)
      .map(_stripEdgePunct)
      .where((w) => w.isNotEmpty && !_filler.contains(w))
      .toList();
  final withoutHands =
      outWords.length == 5 &&
      outWords[3] == 'without' &&
      outWords[4] == 'hands';
  // A Caller's Box list with no count ("Square through (NR;PL;NR)") is
  // counted by its passes: three cells are a square through three (Hudson's
  // failure-sheet note on Out of Bounds, TCB 15115, 2026-12-05). A Caller's
  // Companion comma list is counted the same way (Hudson, 2026-12-05). Only a
  // list with hands; one without hands still needs its count (agent's call).
  final uncounted =
      outWords.length == 2 &&
      _squareThroughBefore.hasMatch(lower.substring(0, open));
  if (outWords.length != 3 && !withoutHands && !uncounted) return null;
  // Words after a comma list that open another clause (`, then balance`,
  // `and swing`) are a second figure, not a note, so the line stays custom.
  if (ccList && _nextClause.hasMatch(after)) return null;
  // A comma list with no count and `without hands` after it is not read as a
  // square through with hands (the count is still required without hands);
  // the caller keeps the line custom.
  if (ccList && uncounted && after.toLowerCase().contains('without hands')) {
    return null;
  }
  if (outWords[0] != 'square' || outWords[1] != 'through') return null;
  final places = uncounted
      ? (ccList ? _ccPassCells(passText) : _boundedPassListCells(passText))
            ?.length
      : int.tryParse(outWords[2]);
  // A square through has at least 2 passes; the upper bound mirrors the shared
  // recognizer's 1..10 places domain.
  if (places == null || places < 2 || places > 10) return null;

  final passes = _decodeSquareThroughPasses(
    ccList ? _ccPassCells(passText) : _boundedPassListCells(passText),
    places,
  );
  if (passes == null) {
    // A comma list on a square through with hands that does not decode is
    // kept as the note, not dropped (maintainer decision on #1975). Without
    // hands, an undecoded list keeps the line custom (#1971). A comma bracket
    // that is not a pass list at all (`(W roll R, M side-step L)`, `(optional,
    // slow)`) is left to the per-role and prose readers after this one, which
    // turn gendered shorthand into role tokens (#744). A comma list with no
    // count that does not decode is kept as the note too, but its cells are
    // not counted (agent's call).
    if (!ccList || withoutHands) return null;
    if (!_ccPassCells(passText).every(_passCell.hasMatch)) return null;
    return FigureMatch(
      'square_through',
      params: {if (!uncounted) 'places': places},
      note: combineFigureNotes(
        scrubbed.substring(open + 1, close).trim(),
        after.isEmpty ? null : after,
      ),
    );
  }
  final (:who, :who2, :hand) = passes;
  final handBase = hand;

  final note = ccList && after.isNotEmpty ? after : null;
  if (withoutHands) {
    final hey = _circularHeyFromPasses(
      changes: places,
      who: who,
      who2: who2,
      shoulder: handBase,
    );
    return hey == null ? null : _withAnnotationNote(hey, note);
  }

  return FigureMatch(
    'square_through',
    params: {
      'places': places,
      'who': who,
      'who2': ?who2,
      'hand': handBase,
      // A Caller's Box line states no balance; the beat rule may give one (see
      // above). A Caller's Companion comma list says nothing either way, so it
      // is left to the beat rule like a square through with no list, unless
      // the list stands in for the count: then its passes are the whole
      // figure, as for a `;` list.
      if (!ccList || uncounted) 'balance': false,
    },
    note: note,
  );
}

/// Builds the `circular_hey` for a decoded `Square through <n> without hands`
/// pass list, or `null` (the line stays custom) when the move cannot hold it.
///
/// The even cells' dancers become `who2` (taxonomy v37), the group passed
/// second by the other shoulder, so `(NR;SL)` keeps its shadows. The list
/// declines when there is no second pass, when the second group is the first
/// one again (a ring of four never passes the same group twice running), or
/// when that group is outside `who2`'s vocabulary.
///
/// `where` is not set: the pass list names who passes and by which shoulder,
/// not whether the first pass runs across or along the set. As for TCB heys,
/// that unstated axis is left to the taxonomy default rather than asserted.
FigureMatch? _circularHeyFromPasses({
  required int changes,
  required String who,
  required String? who2,
  required String shoulder,
}) {
  if (who2 == null || who2 == who) return null;
  final who2Choices =
      contraTaxonomy.moves['circular_hey']!.params['who2']!.choices;
  if (who2Choices != null && !who2Choices.contains(who2)) return null;
  return FigureMatch(
    'circular_hey',
    params: {
      'who': who,
      'changes': changes,
      'shoulder': shoulder,
      'who2': who2,
    },
  );
}

FigureMatch? _hey(String scrubbed) {
  var lower = scrubbed.toLowerCase();
  // dolphin_hey is a DIFFERENT move; never match it here.
  if (lower.contains('dolphin')) return null;

  // `Modified hey (…)`: "Modified" on any move is a note (maintainer's ruling,
  // 2026-12-10 survey). The hey reads its own leading `Modified` here, with
  // its pass list; every other move's is read by `_tcbModified` (T6 batch D).
  String? modifiedNote;
  final modified = _heyModifiedRe.firstMatch(lower);
  if (modified != null) {
    modifiedNote = 'modified';
    lower = modified[1]!;
  }

  // One clause-final `[with …]` / `[around …]` bracket naming dancers the
  // notation resolves (`Hey 1/2 (WL;PR;ML) [with N1]`) is commentary on the
  // hey, read as [_bracketAnnotation] reads one on any other line: it becomes
  // the figure's note (`with N1`) and the pass list still decodes. Any
  // other bracket, or one that does not resolve, leaves the line as it read
  // before (custom). *(User-ruled 2026-11-24.)*
  String? bracketNote;
  final bracket = _heyTrailingBracketRe.firstMatch(lower);
  if (bracket != null) {
    final body = bracket[2]!.trim();
    final relation = _squareBracketRelationRe.firstMatch(body);
    if (relation == null || resolveDancerSetPhrase(relation[2]!) == null) {
      return null;
    }
    bracketNote = _canonicalSquareBracketNote(body);
    lower = bracket[1]!.trim();
  }

  // A trailing `(along the set)` or `(across the set)` after the pass list is
  // the hey's `where` (maintainer's ruling, 2026-12-10 survey row 6), and
  // `(across the hall)` is read as across ([_heyTrailingWhere], the agent's
  // call, which the maintainer confirmed on 2026-12-10). Any other second
  // parenthetical still leaves the line custom.
  final statedWhere = _heyTrailingWhere(lower);
  if (statedWhere != null) lower = statedWhere.rest;

  // A hey is only structured when it carries a parenthetical pass list — that
  // is the sole source of pass1/shoulder. No pass list -> custom.
  final open = lower.indexOf('(');
  if (open == -1) return null;
  final close = lower.indexOf(')', open + 1);
  if (close == -1) return null;
  // Measure the span before taking the substring — see
  // [_boundedPassListCellsIn]. `passText` is used for more than the cell split
  // here, so the same O(1) bound is applied inline rather than via that helper.
  if (close - open - 1 > _maxPassListChars) return null;
  final passText = lower.substring(open + 1, close);
  final outside = '${lower.substring(0, open)} ${lower.substring(close + 1)}';

  // The non-paren remainder must be exactly {hey, optional fraction,
  // optional leading "on left/right diagonal", filler}; anything else (a
  // trailing move, a second parenthetical, ...) -> custom.
  final outWords = outside
      .replaceAll('½', ' 1/2 ')
      .replaceAll('¼', ' 1/4 ')
      .replaceAll('¾', ' 3/4 ')
      .split(_wsRe)
      .map(_stripEdgePunct)
      .where((w) => w.isNotEmpty)
      .toList();

  // A leading "on [the] left/right diagonal" sets the hey's `where` (the taxonomy
  // direction domain carries leftDiagonal/rightDiagonal). Consumed up front so
  // its tokens don't trip the strict remainder check below.
  String? dir;
  if (outWords.isNotEmpty && outWords.first == 'on') {
    var i = 1;
    if (i < outWords.length && outWords[i] == 'the') i++;
    if (i + 1 < outWords.length &&
        (outWords[i] == 'left' || outWords[i] == 'right') &&
        outWords[i + 1] == 'diagonal') {
      dir = outWords[i] == 'left' ? 'leftDiagonal' : 'rightDiagonal';
      outWords.removeRange(0, i + 2);
    }
  }
  if (statedWhere != null) {
    // A diagonal and a stated direction on one hey contradict each other.
    if (dir != null) return null;
    dir = statedWhere.where;
  }

  // "Hey … with hands": the dancers take hands as they pass. It changes
  // nothing about who passes whom, so it is the hey the pass list describes
  // with the wording kept as a note. *(User-ruled 2026-11-24.)*
  var withHands = false;
  for (var i = 0; i + 1 < outWords.length; i++) {
    if (outWords[i] == 'with' && outWords[i + 1] == 'hands') {
      if (withHands) return null; // said twice -> not a shape we know.
      withHands = true;
      outWords.removeRange(i, i + 2);
      i--;
    }
  }

  // A trailing `, straightening out` (`Hey (MR;N2L;WR;PL), straightening
  // out`) says how the dancers finish, which no hey param holds: it is kept as
  // the note. Only those two words, last on the line.
  var straightening = false;
  if (outWords.length >= 2 &&
      outWords[outWords.length - 2] == 'straightening' &&
      outWords.last == 'out') {
    straightening = true;
    outWords.removeRange(outWords.length - 2, outWords.length);
  }

  var sawHey = false;
  var length = 'full';
  var sawFraction = false;
  String? lengthNote;
  for (final word in outWords) {
    if (word == 'hey') {
      sawHey = true;
      continue;
    }
    // "Ricochet hey" names the variant; the actual ricochet flags are decoded
    // from the pass list, so a leading/standalone "ricochet" word here carries
    // no extra structure and is ignored.
    if (word == 'ricochet') continue;
    if (_filler.contains(word)) continue;
    final len = _heyLength[word];
    if (len != null) {
      if (sawFraction) return null; // two fractions -> ambiguous
      length = len;
      sawFraction = true;
      continue;
    }
    // `Hey 5/8 (…)`, `Hey 7/8 (…)`: between half and full, the fraction kept
    // as the note (maintainer's ruling, 2026-12-10).
    if (_heyBetweenHalfAndFullFractions.contains(word)) {
      if (sawFraction) return null;
      length = 'betweenHalfAndFull';
      lengthNote = word;
      sawFraction = true;
      continue;
    }
    return null; // unexplained token -> custom
  }
  if (!sawHey) return null;

  final cells = _boundedPassListCells(passText);
  if (cells == null || cells.isEmpty || cells.any((c) => c.isEmpty)) {
    return null;
  }

  final params = <String, Object?>{'length': length, 'where': ?dir};
  final maxRicoSlot = _heyMaxRicoSlot(length);
  String? shoulderBase; // the shoulder implied at ODD positions.
  String? pass1;
  String? pass2;
  String? pullByNote;

  // Which positions are the centre passes, where a ricochet can fall: the
  // odd ones when the first pass is by a pair that can ricochet, else the even
  // ones when the second is (`Ricochet hey (NR;2 ricochet;NR;1L)`, a list
  // that opens with the ends pass). Counting the even positions was the
  // agent's call, matching how the display names a hey's ricochets (the
  // first pair-token pass is the centre pair), and the maintainer confirmed
  // it on 2026-12-10; the rejected alternative left every such line custom.
  // `null` when neither pass is such a pair.
  final firstCenter = _heyRicochetPair(cells[0])
      ? 1
      : cells.length > 1 && _heyRicochetPair(cells[1])
      ? 2
      : null;
  final centerPair = firstCenter == null
      ? null
      : _heyCellPeople(cells[firstCenter - 1]);

  for (var i = 0; i < cells.length; i++) {
    final position = i + 1; // 1-based pass position.
    var cell = cells[i].replaceAll('~', '').trim(); // drop the `~` marker.
    if (cell.isEmpty) return null;

    if (cell.endsWith('ricochet')) {
      final people = cell.substring(0, cell.length - 'ricochet'.length).trim();
      final who = _heyPassPeople(people);
      // Only a centre pair ricochets — the roles, the ones and twos
      // (`2 ricochet`, maintainer's ruling, 2026-12-10 survey row 12), or the
      // first and second corners (`1C ricochet`, agent's call) — never
      // neighbor/partner/etc.
      if (!_heyRicochetPairs.contains(who)) return null;
      // Only a centre pass can ricochet; enumerate them in order (the 1st,
      // 2nd, ... centre pass) to pick the ricochet slot.
      if (firstCenter == null || position.isOdd != firstCenter.isOdd) {
        return null;
      }
      final slotIndex = (position - firstCenter) ~/ 2 + 1;
      // The length must physically reach this slot (e.g. a half hey has at
      // most two centre passes, so rico3/rico4 are unreachable → custom).
      if (slotIndex > maxRicoSlot) return null;
      // The centre pairs alternate, and the display names an odd slot's
      // ricochet for the first centre pair and an even slot's for the other:
      // a ricochet naming any other dancers would be shown as someone else's
      // *(agent's call)*.
      final expected = slotIndex.isOdd ? centerPair : _heyOtherPair[centerPair];
      if (who != expected) return null;
      params['rico$slotIndex'] = true;
      if (position == 1) pass1 = who;
      if (position == 2) pass2 = who;
      continue;
    }

    // `N pull by L`: the pass is a pull by, which passes the shoulder of the
    // hand it pulls by. Read as that pass, with the pull by kept as the note
    // (maintainer's ruling, 2026-12-10 survey row 6).
    final pullBy = _heyPullByCellRe.firstMatch(cell);
    if (pullBy != null) {
      cell = '${pullBy[1]}${pullBy[2]}';
      pullByNote = combineFigureNotes(
        pullByNote,
        '${pullBy[1]!.toUpperCase()} pull by ${pullBy[2]!.toUpperCase()}',
      );
    }

    // Normal pass code: a trailing R/L shoulder plus a people-code prefix.
    final shoulderChar = cell[cell.length - 1];
    final shoulder = shoulderChar == 'r'
        ? 'right'
        : shoulderChar == 'l'
        ? 'left'
        : null;
    if (shoulder == null) return null;
    final who = _heyPassPeople(cell.substring(0, cell.length - 1));
    if (who == null) return null;

    // Shoulders alternate by position parity: odd positions share the base
    // shoulder, even positions the opposite. Derive the base from the first
    // shouldered code, then require every later code to agree — a pass list
    // that does not alternate is malformed/ambiguous -> custom.
    final impliedBase = position.isOdd ? shoulder : _otherShoulder(shoulder);
    if (shoulderBase == null) {
      shoulderBase = impliedBase;
    } else if (shoulderBase != impliedBase) {
      return null;
    }

    if (position == 1) pass1 = who;
    if (position == 2) pass2 = who;
  }

  if (shoulderBase == null) return null; // no shouldered code -> can't decode.
  if (pass1 == null) return null;

  params['pass1'] = pass1;
  params['shoulder'] = shoulderBase;
  if (pass2 != null) params['pass2'] = pass2;
  return FigureMatch(
    'hey',
    params: params,
    note: [
      modifiedNote,
      lengthNote,
      pullByNote,
      withHands ? 'with hands' : null,
      bracketNote,
      cells.last.trim().endsWith('~') ? _partialLastPassNote : null,
      straightening ? 'straightening out' : null,
    ].fold<String?>(null, combineFigureNotes),
  );
}

/// The pairs whose pass through the centre of a hey can be a ricochet: every
/// pair a pass code names that the hey's display takes as the centre pair.
const Set<String> _heyRicochetPairs = {
  'role1s',
  'role2s',
  'ones',
  'twos',
  'firstCorners',
  'secondCorners',
};

/// The other centre pair of a hey's [_heyRicochetPairs].
const Map<String, String> _heyOtherPair = {
  'role1s': 'role2s',
  'role2s': 'role1s',
  'ones': 'twos',
  'twos': 'ones',
  'firstCorners': 'secondCorners',
  'secondCorners': 'firstCorners',
};

/// The dancers a pass-list [cell] names, whatever its marker: a shoulder, a
/// `ricochet`, a `~`. `null` when it names none the hey reads.
String? _heyCellPeople(String cell) {
  final c = cell.replaceAll('~', '').trim();
  if (c.endsWith('ricochet')) {
    return _heyPassPeople(c.substring(0, c.length - 'ricochet'.length).trim());
  }
  final pullBy = _heyPullByCellRe.firstMatch(c);
  if (pullBy != null) return _heyPassPeople(pullBy[1]!);
  if (c.isEmpty) return null;
  return _heyPassPeople(c.substring(0, c.length - 1));
}

/// Whether a pass-list [cell] is a pass by one of [_heyRicochetPairs].
bool _heyRicochetPair(String cell) =>
    _heyRicochetPairs.contains(_heyCellPeople(cell));

/// A `<code> pull by <r|l>` pass-list cell, lower-cased: group 1 the people
/// code, group 2 the hand.
final RegExp _heyPullByCellRe = RegExp(
  r'^([a-z0-9]{1,4})\s+pull\s+by\s+([rl])$',
);

/// `modified ` before the rest of a hey line (group 1).
final RegExp _heyModifiedRe = RegExp(r'^\s*modified\s+(\S.*)$');

/// A hey line's trailing `(along the set)`, `(across the set)` or `(across the
/// hall)`, after a pass list's `)`: the [where] it states and the line before
/// it. `null` when the line has no such trailer.
({String where, String rest})? _heyTrailingWhere(String lower) {
  final m = _heyTrailingWhereRe.firstMatch(lower);
  if (m == null) return null;
  return (
    where: m[2]!.startsWith('along') ? 'along' : 'across',
    rest: m[1]!.trim(),
  );
}

/// Group 1 the line through the pass list's `)`, group 2 the direction words.
/// "Across the hall" is read as across the set *(the agent's call, confirmed
/// by the maintainer on 2026-12-10: the only across a hey runs is across the
/// set)*.
final RegExp _heyTrailingWhereRe = RegExp(
  r'^(.{1,400}\))\s*\(\s*(along\s+the\s+set|across\s+the\s+(?:set|hall))\s*\)$',
);

/// The note a hey carries when its pass list marks the last pass partial
/// (`Hey 1/2 (ML;PR;WL;N0R~)`), Caller's Box's `~` ("partial hey pass").
/// Kept as prose because no hey param represents it, so the mark is not lost
/// on import *(user-ruled 2026-11-24: a `~` on a hey pass marks that last pass
/// as the progression; keeping it as this note is the agent's call)*.
const String _partialLastPassNote = 'last pass partial';

/// The hey's whole line before one clause-final square bracket (group 1) and
/// that bracket's body (group 2). Bounded like [_circulateTrailingBracketRe].
final RegExp _heyTrailingBracketRe = RegExp(r'^(.*?)\s*\[([^\[\]]{1,120})\]$');

/// A hey pass-list people code: [tcbPassPerson], plus the same-role neighbour
/// and contra corner codes only a hey reads through this map.
///
/// `SRN` (and `SRN1`, the same dancer) is "same-role neighbours", so
/// `Hey (1R;SRNL;2R;NL)` is "ones pass right, same-role neighbours pass left,
/// twos pass right, neighbours pass left" *(user-ruled 2026-11-24)*. It is kept
/// out of [tcbPassPeople] on purpose: that map also feeds the grand right and
/// left and wave decoders, and nobody has said what the code means there.
/// *(Agent's call.)*
///
/// `1C` and `2C` are the first and second corners, as the maintainer ruled on
/// 2026-12-14 of the same codes on a wave of four: `Hey (1CR;SRNL;2CR;PL;…)`
/// (dance 10692) is danced with first corners passing right in the centre,
/// then second corners. *(Reading a hey's by it is the agent's call.)*
String? _heyPassPeople(String code) =>
    tcbPassPerson(code) ?? _heyOnlyPassPeople[code];

const Map<String, String> _heyOnlyPassPeople = {
  'srn': 'sameRoles',
  'srn1': 'sameRoles',
  '1c': 'firstCorners',
  '2c': 'secondCorners',
};

// --- `Dolphin hey (ones pass W2L to begin)` ----------------------------------

/// The Caller's Box's `Dolphin hey 1 & 1/6 (twos pass W1R to begin) [with
/// N2]`: a `dolphin_hey` that starts with `who` (the ones, twos, men or
/// women) passing `whom`, one dancer (`W2` is `twosRole2`), by `shoulder`
/// (maintainer's ruling, 2026-12-10 survey row 26).
///
/// `dolphin_hey` has no length, so a fraction (`1/2`, `1`, `1 & 1/6`) is kept
/// as the note, as is one clause-final `[with …]` bracket naming dancers the
/// notation resolves (`[with N2]`) or the first or second contra corners
/// (`[with second contra corners]`, maintainer's ruling). A bracket
/// whose dancers are followed by their codes (`[with first contra corners
/// (W1+W3)]`) is kept whole in the note when the words before the codes
/// resolve *(agent's call: the codes restate the corners; the alternative,
/// custom, was rejected)*. A diagonal before the line is noted by
/// [_tcbDiagonalPrefix], since `dolphin_hey` has no `where`.
///
/// Anything else stays custom: a start by dancers other than those four (`center
/// two`), a dancer past the fourth couple, a dancer among those who start, no
/// shoulder, a second parenthetical, or other words (`Double dolphin hey`).
FigureMatch? _tcbDolphinHey(String scrubbed) {
  var line = scrubbed.trim().toLowerCase();
  String? bracketNote;
  final bracket = _heyTrailingBracketRe.firstMatch(line);
  if (bracket != null) {
    final body = bracket[2]!.trim();
    final codes = _dolphinBracketCodesRe.firstMatch(body);
    final words = codes == null ? body : codes[1]!.trim();
    final relation = _squareBracketRelationRe.firstMatch(words);
    if (relation == null ||
        (resolveDancerSetPhrase(relation[2]!) == null &&
            !_dolphinContraCornersRe.hasMatch(relation[2]!))) {
      return null;
    }
    bracketNote = codes == null
        ? _canonicalSquareBracketNote(body)
        : '${_canonicalSquareBracketNote(words)} '
              '(${codes[2]!.replaceAll(_wsRe, '').toUpperCase()})';
    line = bracket[1]!.trim();
  }
  final m = _dolphinHeyRe.firstMatch(line);
  if (m == null) return null;
  final who = m[2]!;
  final whom = _dolphinSingleDancer[m[3]];
  if (whom == null) return null;
  // `twos pass M2R to begin` (dance 19319) has the twos pass one of
  // themselves; which of them passes is not said, so it stays custom
  // *(the agent's call; the maintainer agreed on 2026-12-10, reading it as
  // likely a transcription error)*.
  final whomIsWho = switch (who) {
    'ones' => whom.startsWith('ones'),
    'twos' => whom.startsWith('twos'),
    'role1s' => whom.endsWith('Role1'),
    _ => whom.endsWith('Role2'),
  };
  if (whomIsWho) return null;
  final fraction = m[1]?.replaceAll(_wsRe, ' ');
  return FigureMatch(
    'dolphin_hey',
    params: {
      'who': who,
      'whom': whom,
      'shoulder': m[4] == 'r' ? 'right' : 'left',
    },
    note: combineFigureNotes(fraction, bracketNote),
  );
}

/// Group 1 the fraction, if any (`1/2`, `1`, `1 & 1/6`); group 2 who starts;
/// group 3 the dancer they pass (`w2`); group 4 the shoulder. Lower-cased,
/// bounded, no nesting.
final RegExp _dolphinHeyRe = RegExp(
  r'^dolphin\s+hey(?:\s+(\d{1,2}(?:/\d{1,2})?(?:\s*&\s*\d{1,2}/\d{1,2})?))?'
  r'\s*\(\s*(ones|twos|role1s|role2s)\s+pass\s+([mw][1-9])([rl])\s+to\s+begin'
  r'\s*\)$',
);

/// A dolphin hey bracket's dancer words (group 1) followed by their codes in
/// parentheses (group 2): `with first contra corners (w1+w3)`.
final RegExp _dolphinBracketCodesRe = RegExp(
  r'^(.{1,100}?)\s*\(\s*([mw][1-4]\s*\+\s*[mw][1-4])\s*\)$',
);

/// `first contra corners` / `second contra corners`, which the shared
/// dancer words do not read (they read `second corners`).
final RegExp _dolphinContraCornersRe = RegExp(
  r'^(?:first|second)\s+contra\s+corners?$',
);

/// A dolphin hey's lead dancer code -> [ParamVocab.singleDancers]. `M5` and
/// beyond have no token, so the line stays custom.
const Map<String, String> _dolphinSingleDancer = {
  'm1': 'onesRole1',
  'w1': 'onesRole2',
  'm2': 'twosRole1',
  'w2': 'twosRole2',
  'm3': 'threesRole1',
  'w3': 'threesRole2',
  'm4': 'foursRole1',
  'w4': 'foursRole2',
};

// --- T6 batch E: pull by turning, mad robin around, slice, couple hey ------

/// The Caller's Box's `Partner pull by right, individually turning
/// counterclockwise 1/2`: the turn that ends a pull by is its note (the
/// maintainer, 2026-12-12 survey row 41: "turning kept as note on the pull
/// by"). The words before the comma are read through every other entry here
/// and the shared grammar; the line is read only when that is a pull by
/// *(agent's call: the ruling names the pull by, and no other move in the
/// corpus ends this way)*.
FigureMatch? _tcbPullByTurning(String scrubbed) {
  if (_qualifierNotesOff) return null;
  final m = _pullByTurningRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  return _qualifierReading(scrubbed, _tcbPullByTurning, () {
    final inner = _tcbReadWithout(m[1]!, _tcbPullByTurning);
    if (inner == null || inner.forceCustom || inner.moveId != 'pull_by') {
      return null;
    }
    return _withTrailingNote(inner, m[2]!.toLowerCase());
  });
}

/// Group 1 the figure, group 2 its `[individually] turning [counter]clockwise
/// [<amount>]` tail. Bounded, no nesting.
final RegExp _pullByTurningRe = RegExp(
  r'^(.{1,120}?),\s*((?:individually\s+)?turning\s+(?:counter)?clockwise'
  r'(?:\s+(?:\d+\s*&\s*)?\d+(?:/\d+)?)?)$',
  caseSensitive: false,
);

/// [match] with [note] placed after any note it already carries.
FigureMatch _withTrailingNote(FigureMatch match, String note) => FigureMatch(
  match.moveId,
  params: match.params,
  note: combineFigureNotes(match.note, note),
  assumedSubject: match.assumedSubject,
);

/// The Caller's Box's mad robin around a numbered dancer, with a subject or a
/// `stationary` (survey row 53: the maintainer, 2026-12-12, "mad robin `whom`
/// can carry shadows, second shadows"):
///
/// - `around shadow S1` / `shadow S2` / `partner P1` / `neighbor N2` is
///   read as the shared grammar reads `around S2 shadow`, which names the
///   dancer by the code and refuses one of another kind (`around N2
///   shadow`), so `around shadow N2` stays custom;
/// - `Ones mad robin …` names who moves, which no param holds: `who` is the
///   pair that steps in front first, which the direction already fixes and
///   the parser leaves `unspecified` for The Caller's Box, so the subject is
///   the note *(agent's call, from a review)*;
/// - `around stationary neighbor` keeps `stationary` as the note *(agent's
///   call: the word says the neighbors stand while the ones move, which no
///   param holds)*.
FigureMatch? _tcbMadRobinAround(String scrubbed) {
  if (_qualifierNotesOff) return null;
  final m = _madRobinAroundRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final subject = m[1]?.toLowerCase();
  final stationary = m[3] != null;
  final word = m[4]!.toLowerCase();
  final code = m[5]?.toLowerCase();
  if (subject == null && !stationary && code == null) return null;
  return _qualifierReading(scrubbed, _tcbMadRobinAround, () {
    final target = code == null ? word : '$code $word';
    final rest = '${m[2]!} around $target${m[6] ?? ''}';
    final inner = _tcbReadWithout(rest, _tcbMadRobinAround);
    if (inner == null || inner.forceCustom || inner.moveId != 'mad_robin') {
      return null;
    }
    var read = inner;
    if (stationary) read = _withLeadingNote(read, 'stationary');
    if (subject != null) read = _withLeadingNote(read, subject);
    return read;
  });
}

/// Group 1 a subject, group 2 `mad robin <direction> [<amount>]`, group 3
/// `stationary`, group 4 the dancer word, group 5 its code, group 6 the rest
/// (a bracket). Bounded, no nesting.
final RegExp _madRobinAroundRe = RegExp(
  r'^(?:(ones|twos|role1s|role2s)\s+)?'
  r'(mad\s+robin\s+(?:counter)?clockwise(?:\s+(?:\d+\s*&\s*)?\d+(?:/\d+)?)?)'
  r'\s+around\s+(stationary\s+)?(partner|neighbor|shadow)(?:\s+([pns]\d))?'
  r'(\s*\[[^\[\]]{1,80}\])?$',
  caseSensitive: false,
);

/// The Caller's Box's slice with a qualifier: `Reverse-order slice left`,
/// `Half slice left`, `Slice left with neighbor`. Each is the slice with the
/// qualifier as its note (the maintainer, 2026-12-12 survey row 50: "the
/// rest are just standard slices with notes"). `Double slice left` is not
/// among them: as a compound's header it is a slice with a diagonal return
/// only when its steps say so, and stays custom otherwise, so a line of its
/// own stays custom too *(agent's call)*.
FigureMatch? _tcbSliceQualifier(String scrubbed) {
  if (_qualifierNotesOff) return null;
  final m = _sliceQualifierRe.firstMatch(scrubbed.trim());
  if (m == null || (m[1] == null && m[3] == null)) return null;
  return _qualifierReading(scrubbed, _tcbSliceQualifier, () {
    final inner = _tcbReadWithout(m[2]!, _tcbSliceQualifier);
    if (inner == null || inner.forceCustom || inner.moveId != 'slice') {
      return null;
    }
    var read = inner;
    if (m[3] != null) read = _withLeadingNote(read, m[3]!.toLowerCase());
    if (m[1] != null) read = _withLeadingNote(read, m[1]!.toLowerCase());
    return read;
  });
}

/// The Caller's Box's `Threes arch, fours dive`: an `arch_and_dive` by the
/// group that arches (the maintainer, 25 December 2026). The move has no slot
/// for the group that dives, so it is the note, except where it is the other
/// role. The ones and twos are left to [recognizeSharedFigureLine], which reads
/// them with no note for the same reason. Only two whole groups are read: a dive
/// by one dancer or to a stated place (`Ones arch, role2 two dive to original
/// place`) says more than the move does *(agent's call)*.
FigureMatch? _tcbArchAndDive(String scrubbed) {
  if (_qualifierNotesOff) return null;
  final m = _archAndDiveRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final archers = m[1]!.toLowerCase();
  final divers = m[2]!.toLowerCase();
  if (const {'ones', 'twos'}.containsAll({archers, divers})) return null;
  final roles = archers.startsWith('role') && divers.startsWith('role');
  return FigureMatch(
    'arch_and_dive',
    params: {'who': archers},
    note: combineFigureNotes(roles ? null : '$divers dive', m[3]),
  );
}

/// Group 1 the group that arches, group 2 the group that dives, group 3 the
/// words of a bracket after them. Bounded, no nesting.
final RegExp _archAndDiveRe = RegExp(
  r'^(role1s|role2s|ones|twos|threes|fours|fives|centers)\s+arch,\s+'
  r'(role1s|role2s|ones|twos|threes|fours|fives|ends)\s+dive'
  r'(?:\s*\(([^()]{1,80})\))?$',
  caseSensitive: false,
);

/// Group 1 the qualifier before, group 2 `slice left` or `slice right`, group 3 the `with
/// …` after. Bounded, no nesting.
final RegExp _sliceQualifierRe = RegExp(
  r'^(?:(reverse-order|half)\s+)?(slice\s+(?:left|right))'
  r'(?:\s+(with\s+(?:partner|neighbor|shadow)(?:\s+[pns]\d)?))?$',
  caseSensitive: false,
);

/// The Caller's Box's `As a couple, ones hey for three with twos (ones pass
/// M2R to begin)`: a couple weaving the hey together is a dolphin hey (the
/// maintainer, 2026-12-12). It is read as [_tcbDolphinHey] reads `Dolphin hey
/// (ones pass M2R to begin)`, with the couple named after `As a couple,` the
/// one that passes, and `with <dancers>`, a fraction, an `(across)` and a
/// closing parenthetical (`(ones in tandem, role1 one follow role2 one
/// closely)`) kept as the note, since `dolphin_hey` has no place for them *(agent's call:
/// the dancers woven through restate the code's, but are the caller's
/// words)*. The couple must be the one in the pass code, and the dancers
/// woven through must include the one passed first, so `As a couple, ones …
/// (twos pass …)` and `… with threes (ones pass M2R …)` stay custom.
FigureMatch? _tcbCoupleHeyForThree(String scrubbed) {
  final m = _coupleHeyForThreeRe.firstMatch(scrubbed.trim());
  if (m == null) return null;
  final couple = m[1]!.toLowerCase();
  // The dancers woven through must include the one passed first: `with
  // twos` and `M2`, `with role1s` and `M3`.
  final code = m[6]!.toLowerCase();
  final heyedWith = m[3]!.toLowerCase();
  final consistent = switch (heyedWith) {
    'ones' => code[1] == '1',
    'twos' => code[1] == '2',
    'threes' => code[1] == '3',
    'role1s' => code[0] == 'm',
    _ => code[0] == 'w',
  };
  if (!consistent) return null;
  final read = _tcbDolphinHey('Dolphin hey (${m[5]} pass ${m[6]} to begin)');
  if (read == null || read.params['who'] != couple) return null;
  final note = combineFigureNotes(
    m[2]?.replaceAll(_wsRe, ' '),
    combineFigureNotes(
      'with ${m[3]!.toLowerCase()}',
      combineFigureNotes(m[4] == null ? null : 'across', m[7]?.trim()),
    ),
  );
  return FigureMatch(read.moveId, params: read.params, note: note);
}

/// Group 1 the couple, group 2 a fraction, group 3 the dancers heyed with,
/// group 4 `(across)`, group 5 who passes first, group 6 the pass code,
/// group 7 a closing parenthetical (`ones in tandem, …`).
/// Bounded, no nesting.
final RegExp _coupleHeyForThreeRe = RegExp(
  r'^as\s+a\s+couple,\s*(ones|twos)\s+hey\s+for\s+three'
  r'(?:\s+((?:\d{1,2}\s*&\s*)?\d{1,2}/\d{1,2}))?'
  r'\s+with\s+(ones|twos|threes|role1s|role2s)'
  r'(\s*\(\s*across\s*\))?'
  r'\s*\(\s*(ones|twos)\s+pass\s+([mw][1-9][rl])\s+to\s+begin\s*\)'
  r'(?:\s*\(([^()]{1,100})\))?$',
  caseSensitive: false,
);

// --- T6 batch E: hole-in-the-wall, and a slice and its give and take -------

/// The title of a hole-in-the-wall trade ([tcbHoleInTheWall]).
const String _holeInTheWallTitle = 'Hole-in-the-wall trade';

/// A Caller's Box hole-in-the-wall trade as the maintainer defines it
/// (2026-12-12, survey row 33): a [Figure.modifier] titled "Hole-in-the-wall
/// trade" of a pass through across by the pair named and a turn alone
/// ("hole-in-the-wall - partner pass through across, turning alone"; "dancers
/// pass their partner or neighbor by the right shoulder across, turning
/// alone while doing so to face back into the set"). `null` for any other
/// [rawText].
///
/// - The pair is `with partner`, `with neighbor N3`, or a subject (`Twos …
///   with partner`, `Ones …`), who trade with each other. A subject together
///   with `with neighbor`, or with a code (`Twos … with partner P2`), names
///   two pairs, and a code that is not the word's (`with neighbor S2`) is a
///   mistake; all stay custom *(agent's call)*.
/// - `on right diagonal` is the pass through's `where`.
/// - A leading `Modified` reads only when [steps] says how it was modified
///   ([HoleInTheWallSteps.modifiedReads]): a heading whose steps end in a
///   give and take (TCB 10007, 205, 221, 312, 9972) ends the neighbors side by side,
///   which a pass through and a turn alone do not, so it is left to the
///   reading it had (a sequence of its steps); one whose steps are the
///   ruling's (16953) is the trade with the note `modified`. Typed entry and
///   Re-check, which see no steps, leave a `Modified` line custom. The
///   maintainer confirmed the five headings' reading on 2026-12-12; the
///   typed and Re-checked line is the agent's call.
/// - [steps], when the caller has the heading's own steps: a step round by
///   the left makes the pass through's shoulder left, not the ruling's right
///   *(agent's call)*.
///
/// The children carry no beats; the container carries [beats]. The Caller's
/// Box writes this as a heading over its own steps (a go forward, a shoulder
/// round 1/2 and a fall back); the adapter reads the heading here and keeps
/// the steps as the note.
Figure? tcbHoleInTheWall(
  String rawText, {
  required int beats,
  bool progression = false,
  Taxonomy? taxonomy,
  String Function(String)? scrub,
  HoleInTheWallSteps? steps,
}) {
  final text = (scrub ?? scrubFigureText)(rawText).trim();
  if (text.length > kMaxClauseNote) return null;
  final m = _holeInTheWallRe.firstMatch(text);
  if (m == null) return null;
  if (m[1] != null && !(steps?.modifiedReads ?? false)) return null;
  final shoulder = (steps?.leftShoulder ?? false) ? 'left' : null;
  final subject = m[2]?.toLowerCase();
  final word = m[3]?.toLowerCase();
  final code = m[4]?.toLowerCase();
  final String? who;
  if (subject != null) {
    // `Twos … with partner`: the twos trade with each other. A code there
    // (`with partner P2`, `with partner S2`) names another pair.
    if (word != null && (word != 'partner' || code != null)) return null;
    who = subject;
  } else if (word != null) {
    if (code != null && code[0] != word[0]) return null;
    who = code == null ? resolveDancerSetPhrase(word) : tcbPassPerson(code);
  } else {
    who = null;
  }
  if (who == null) return null;
  final side = m[5]?.toLowerCase();
  final pass = Figure(
    move: 'pass_through',
    params: {
      'who': who,
      'where': side == null ? 'across' : '${side}Diagonal',
      if (shoulder != null && shoulder != 'right') 'shoulder': shoulder,
    },
  );
  final turn = Figure(move: 'turn_alone', params: const {});
  final tx = taxonomy ?? contraTaxonomy;
  if (_hasValidationError(tx, pass) || _hasValidationError(tx, turn)) {
    return null;
  }
  try {
    return Figure.modifier(
      figures: [pass, turn],
      beats: beats < 0 ? 0 : beats,
      title: _holeInTheWallTitle,
      note: m[1] == null ? null : 'modified',
      progression: progression,
    );
  } on ArgumentError {
    return null;
  }
}

/// What a hole-in-the-wall heading's own steps say ([tcbHoleInTheWall]).
class HoleInTheWallSteps {
  /// Reads [stepTexts], the heading's indented step lines.
  factory HoleInTheWallSteps.read(List<String> stepTexts) {
    var left = false;
    var giveAndTake = false;
    for (final text in stepTexts) {
      final step = parseFigureLine(text, frontEnd: tcbFigureFrontEnd);
      if (step == null || step.isCustom) continue;
      if (step.move == 'shoulder_round' && step.params['shoulder'] == 'left') {
        left = true;
      }
      if (step.move == 'give_and_take') giveAndTake = true;
    }
    return HoleInTheWallSteps._(
      leftShoulder: left,
      modifiedReads: !giveAndTake,
    );
  }

  const HoleInTheWallSteps._({
    required this.leftShoulder,
    required this.modifiedReads,
  });

  /// A step goes round by the left.
  final bool leftShoulder;

  /// No step is a give and take, so a `Modified` heading is the ruling's
  /// trade.
  final bool modifiedReads;
}

/// Group 1 `modified`, group 2 a subject, group 3 the dancer traded with,
/// group 4 its code, group 5 a diagonal. Bounded, no nesting.
final RegExp _holeInTheWallRe = RegExp(
  r'^(modified\s+)?(?:(ones|twos|role1s|role2s)\s+)?'
  r'hole-in-the-wall\s+trade'
  r'(?:\s+with\s+(partner|neighbor|shadow)(?:\s+([pns]\d))?)?'
  r'(?:\s+on\s+(left|right)\s+diagonal)?$',
  caseSensitive: false,
);

/// A Caller's Box hole-in-the-wall trade ([tcbHoleInTheWall]), or a `Slice
/// right; role2s give-and-take neighbor N2`: one [Figure.modifier] of the
/// slice and the give and take (the maintainer,
/// 2026-12-12 survey row 50: "This is a modifier, slice + take"), as `Slice
/// left while … give and take` already is ([modifierFromWhile]). `null` for
/// any other line. The children carry no beats; the container carries the
/// line's ([whileModifierContainer]'s rule).
Figure? tcbNamedModifier(
  String rawText, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
}) {
  final hole = tcbHoleInTheWall(
    rawText,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
  );
  if (hole != null) return hole;
  final safeBeats = beats < 0 ? 0 : beats;
  final clauses = _splitTopLevel(rawText, ';');
  if (clauses.length != 2) return null;
  final sides = <Figure>[];
  for (final clause in clauses) {
    final f = parseMeanwhileSide(
      clause,
      taxonomy: taxonomy,
      scrub: scrub,
      frontEnd: tcbFigureFrontEnd,
    );
    if (f == null) return null;
    sides.add(f);
  }
  if (sides[0].move != 'slice' || sides[1].move != 'give_and_take') {
    return null;
  }
  return whileModifierContainer(
    sides,
    beats: safeBeats,
    progression: progression,
  );
}

// --- S8: a figure with a relational trailer --------------------------------

/// The longest Caller's Box line [tcbFigureWithTrailerNote] reads. Twice a
/// clause note's cap: a figure and its trailer.
const int _maxTrailerLine = kMaxClauseNote * 2;

/// A dancer or group a trailer clause names: `others`, `twos`, `role1 one`,
/// `W2+M3`. Bounded, no nesting.
const String _trailerDancer =
    r'(?:the\s+)?(?:others|everyone|ones|twos|threes|fours|fives|sixes|'
    r'role[12]s?(?:\s+(?:one|two|three|four))?|partners?|neighbors?|'
    r'centers|ends|heads|sides|[MWN][1-4](?:\+[MW][1-4])?)';

/// Dancers named together: `Threes and fours`, `Threes through sixes`.
const String _trailerDancers =
    '$_trailerDancer(?:\\s+(?:and|through)\\s+$_trailerDancer)?';

/// A place a relational clause ends at: `to place`, `to original places`,
/// `to starting place of 2A1`, `to middle`, `to second place`.
const String _trailerPlace =
    r'to\s+(?:(?:original|starting|progressed|home|second|first|next)\s+)?'
    r'(?:place|places|middle|position)(?:\s+of\s+\w+)?';

/// A trailer clause in which dancers follow (`Others follow`, `following
/// twos`, `role2s follow partner`, `Ones follow to second place`): read only
/// after a figure in [_followHeads], whose path they follow. Not `follows`:
/// The Caller's Box writes the verb `follow` or `following`, and `Follows` is
/// the Leads/Follows dialect's role2 (`Follows chain`), a figure's subject.
final RegExp _followClauseRe = RegExp(
  '^(?:$_trailerDancers\\s+)?(?:follow|following)'
  '(?:\\s+$_trailerDancers)?(?:\\s+$_trailerPlace)?\$',
  caseSensitive: false,
);

/// A trailer clause in which dancers separate, with no destination: `twos
/// separate`, `separate`.
final RegExp _separateClauseRe = RegExp(
  '^(?:$_trailerDancers\\s+)?separate\$',
  caseSensitive: false,
);

/// A trailer clause that returns to where the dancers began, with no
/// dancers of its own: `return to original places`, `return to starting
/// place of A1 [with N2]`. Not to a progressed, next or other place: that
/// is a trip.
/// Read only as the whole trailer, after a figure in [_returnHeads].
final RegExp _returnClauseRe = RegExp(
  r'^return\s+to\s+(?:(?:original|starting|home)\s+)?places?'
  r'(?:\s+of\s+\w+)?'
  '(?:\\s*\\[with\\s+(?:$_trailerDancers|square\\s+#\\d)\\])?\$',
  caseSensitive: false,
);

/// A trailer clause that says how a hey begins or where it leaves the
/// dancers, and names no figure: `role1s begin by looping left`, `finish
/// progressed`, `finish in column of four`, `stay with N2`, `form left
/// diagonal wave of four`. Read only after a hey. A plain `form wave of four`
/// is the figure form short waves, so it is not one, and neither is what one
/// dancer does next (`role2 one go down between twos`).
final RegExp _heyRemarkRe = RegExp(
  '^(?:$_trailerDancers\\s+begin\\s+by\\s+looping\\s+(?:left|right)|'
  r'finish\s+(?:progressed|in\s+column\s+of\s+four)|'
  '(?:stay\\s+with\\s+$_trailerDancers)|'
  r'form\s+left\s+diagonal\s+wave\s+of\s+four)$',
  caseSensitive: false,
);

/// A trailer clause that says where a swing leaves the dancers: `finish next
/// to partner`, `finish improper`, `finish with ones on right`. Read only after
/// a swing.
final RegExp _swingRemarkRe = RegExp(
  r'^finish\s+(?:next\s+to\s+partner|improper|progressed|'
  r'with\s+(?:ones|twos|role[12])\s+on\s+(?:left|right)|'
  r"in\s+other\s+person's\s+starting\s+place)$",
  caseSensitive: false,
);

/// A trailer clause that only says whom a dancer passes or what the lines
/// do: `past threes`, `in center`, `inverting lines`, `next empty
/// position`, `polka step`.
final RegExp _positionClauseRe = RegExp(
  '^(?:past\\s+$_trailerDancers|in\\s+(?:the\\s+)?center|'
  r'inverting\s+lines|next\s+empty\s+position|polka\s+step)$',
  caseSensitive: false,
);

/// The clauses of a trailer: split at its top-level `; `, `. `, `, ` and
/// ` (`, each without wrapping parentheses.
List<String> _trailerClauses(String trailer) {
  final out = <String>[];
  var start = 0;
  void add(String part) {
    var p = part.trim();
    if (p.startsWith('(') && p.endsWith(')')) {
      p = p.substring(1, p.length - 1).trim();
    }
    if (p.isEmpty) return;
    final inner = _topLevelTrailerCuts(p);
    if (inner.isNotEmpty && p != part.trim()) {
      out.addAll(_trailerClauses(p));
      return;
    }
    out.add(p);
  }

  for (final (s, e) in _topLevelTrailerCuts(trailer)) {
    // `, (` is two cuts that overlap: the second starts inside the first.
    if (s < start) continue;
    add(trailer.substring(start, s));
    start = e;
  }
  add(trailer.substring(start));
  return out;
}

/// A Caller's Box line that reads as one figure and then a relational
/// trailer that reads as nothing: `Ones cast down to bottom, inverting
/// lines. Others follow`, `Twos lead up. Ones follow`, `Partner swing (in
/// center); twos separate`. The figure with the trailer as its note (the maintainer's
/// request, 2026-12-12: "accept those lines with the declined trailer passed
/// through to a note on the recognized figure"), or `null`.
///
/// The figure is the longest part before a top-level `; `, `. `, `, ` or
/// ` (` that [parseFigureLine] reads, and the trailer everything after it
/// (a trailer that is one `( … )` is already a note before this reader:
/// `Partner swing (twos separate)`). *Agent's calls*:
/// - every clause of the trailer must be one of a few relational or
///   position shapes ([_trailerIsRelational]), an allowlist, so any other
///   trailing clause keeps its line as it was and no figure is buried in a
///   note (`role1s go forward; turn alone; return` declines);
/// - a swing with a manner is read first ([_swingWithManner]), and a hall walk
///   that ends with the bend or a word on how it goes ([_hallWithTail]);
/// - a line with `continued` declines: it marks the rest of a figure begun
///   in the phrase before (the maintainer confirmed, 2026-12-12).
///
/// [parseFigureLines] and Re-check (`_attemptLine`) try it only on a line
/// that otherwise stays custom.
Figure? tcbFigureWithTrailerNote(
  String rawText, {
  required int beats,
  bool progression = false,
  Taxonomy? taxonomy,
  String Function(String)? scrub,
}) {
  // Bounded before the scrub too, so a hostile line costs nothing here
  // (scrubbing only ever shortens a line by its markup).
  if (rawText.length > _maxTrailerLine * 2) return null;
  final text = (scrub ?? scrubFigureText)(rawText).trim();
  if (text.isEmpty || text.length > _maxTrailerLine) return null;
  if (_continuedRe.hasMatch(text)) return null;
  for (final reader in const [_swingWithManner, _hallWithTail]) {
    final read = reader(
      text,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
    );
    if (read != null) return read;
  }
  final cuts = _topLevelTrailerCuts(text);
  for (final (start, end) in cuts.reversed) {
    final head = text.substring(0, start).trim();
    if (head.isEmpty) continue;
    final read = parseFigureLine(
      head,
      beats: beats,
      progression: progression,
      taxonomy: taxonomy,
      scrub: scrub,
      frontEnd: tcbFigureFrontEnd,
    );
    if (read == null || read.isCustom) continue;
    final trailer = text.substring(end).trim();
    if (!_trailerIsRelational(trailer, head: read, taxonomy: taxonomy)) {
      return null;
    }
    return read.copyWith(note: combineFigureNotes(read.note, trailer));
  }
  return null;
}

/// A Caller's Box swing with a manner, `Women swing cross-armed`, `Partner swing
/// counterclockwise (in center)`, `Ones swing, shifting down to bottom`: the
/// swing with the manner as its note (the maintainer, 25 December 2026), or null.
/// The line without the manner is read as any line is, and must be one swing: a
/// swing that forms a wave (`Neighbor swing cross-armed; form wave of four`)
/// stays text *(agent's call: that wave would be a step with no beats)*.
Figure? _swingWithManner(
  String text, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
}) {
  final m = _swingMannerRe.firstMatch(text);
  if (m == null) return null;
  final read = parseFigureLines(
    text.replaceRange(m.start, m.end, m[1]!),
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: tcbFigureFrontEnd,
  );
  if (read.length != 1 || read.single.move != 'swing') return null;
  final swing = read.single;
  return swing.copyWith(
    note: combineFigureNotes(m[2]!.toLowerCase(), swing.note),
  );
}

/// A walk up or down the hall whose line ends with the bend, `In a line of four,
/// go up the hall (backwards); bend the line`: the walk with that ender, as when
/// the bend is a line of its own. Or whose last words say how or how far it goes
/// (`to new neighbors`, `, hopping`): the walk with those words as its note. The
/// maintainer, 25 December 2026: "Lines of four up or down the hall are the
/// standard down/up the hall. Lines of three stay custom", which no walk reads.
Figure? _hallWithTail(
  String text, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
}) {
  final m = _hallTailRe.firstMatch(text);
  if (m == null) return null;
  final read = parseFigureLines(
    m[1]!,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: tcbFigureFrontEnd,
  );
  if (read.length != 1) return null;
  final hall = read.single;
  if (!_formationPrefixHallMoves.contains(hall.move)) return null;
  return hall.copyWith(
    params: {...hall.params, if (m[2] == null) 'ender': 'bendTheLine'},
    note: combineFigureNotes(hall.note, m[2]),
  );
}

/// What a bracket on a walk up or down the hall says that the app words itself:
///
/// - The order the dancers stand in, `In a line of four, go down the hall
///   (W2-M1-W1-M2)`, is the start of the walk's note, in role words every dialect
///   shows as its own: `second role2, first role1, first role2, second role1` is
///   "second robin, first lark, first robin, second lark". The maintainer asked on
///   27 December 2026 for the gendered letters to be put so, with no new field.
/// - `(backwards)` is the walk's `facing: backward` (dance 1013), which a note only
///   repeated. Other words about going backwards, `(ones backwards, twos
///   forwards)`, have no field and stay the note.
///
/// One reader takes every one of both off, then reads the rest through every
/// other entry of [tcbFigureFrontEnd]. Those read their own rest through this one,
/// so a bracket left for them, or for a second reader here, would multiply the
/// work each time.
FigureMatch? _tcbHallBrackets(String scrubbed) {
  final orders = <String>[];
  var backwards = false;
  var text = scrubbed;
  // Taking one off can leave another, `(back(M1-W1)wards)`.
  for (var before = ''; before != text;) {
    before = text;
    text = text
        .replaceAllMapped(_hallOrderRe, (order) {
          orders.add(_dancerOrderWords(order[1]!));
          return '';
        })
        .replaceAllMapped(_backwardsRe, (_) {
          backwards = true;
          return '';
        });
  }
  if (text == scrubbed) return null;
  text = text.trim();
  FigureMatch? walk;
  for (final pre in tcbFigureFrontEnd.preRecognizers) {
    if (identical(pre, _tcbHallBrackets)) continue;
    walk = pre(text);
    if (walk != null) break;
  }
  walk ??= recognizeSharedFigureLine(
    text,
    recognitionNormalize: _tcbRecognitionNormalize,
  );
  if (walk == null || !_formationPrefixHallMoves.contains(walk.moveId)) {
    return null;
  }
  return FigureMatch(
    walk.moveId,
    params: {...walk.params, if (backwards) 'facing': 'backward'},
    note: combineFigureNotes(orders.join('; '), walk.note),
    assumedSubject: walk.assumedSubject,
  );
}

/// `W2-M1` as `second role2, first role1`.
String _dancerOrderWords(String order) => [
  for (final dancer in order.split('-'))
    '${_coupleOrdinals[int.parse(dancer[1]) - 1]} '
        '${dancer[0] == 'M' ? 'role1' : 'role2'}',
].join(', ');

/// The couple number of a dancer code, 1 to 9, as a word.
const List<String> _coupleOrdinals = [
  'first',
  'second',
  'third',
  'fourth',
  'fifth',
  'sixth',
  'seventh',
  'eighth',
  'ninth',
];

final RegExp _backwardsRe = RegExp(r'\s*\(backwards\)', caseSensitive: false);

/// The order the dancers stand in, `(M1-W1-M2-W2)`. Couple 3 is in one of ones and
/// threes (dance 10802).
final RegExp _hallOrderRe = RegExp(r'\s*\(([MW][1-9](?:-[MW][1-9]){1,7})\)');

/// Group 1 the walk with its brackets, group 2 its last words where they are not
/// the bend. Bounded, no nesting.
final RegExp _hallTailRe = RegExp(
  r'^(.{0,60}\bgo\s+(?:up|down)\s+the\s+hall'
  r'(?:\s*(?:\([^()]{1,80}\)|\[[^\[\]]{1,80}\])){0,3})'
  r'(?:;\s*bend\s+the\s+line|'
  r',?\s+(to\s+new\s+neighbors|to\s+bottom|hopping|'
  r'in\s+shoulder/waist\s+position\s+with\s+partner))$',
  caseSensitive: false,
);

/// Group 1 the word `swing`, group 2 the manner after it, up to a bracket, a `;`
/// or the end of the line.
final RegExp _swingMannerRe = RegExp(
  r'\b(swing),?\s+'
  r'(cross-armed(?:\s+counterclockwise|\s+to\s+place)?|counterclockwise|'
  r'trading\s+places|shifting\s+(?:up|down|left|right)(?:\s+to\s+bottom)?|'
  r'shifting\s+to\s+bottom)(?=\s*(?:$|[;(\[]))',
  caseSensitive: false,
);

/// The figures dancers can follow, along their path: a cast, a lead up or
/// down the hall, a figure eight *(agent's call)*.
const Set<String> _followHeads = {
  'cast',
  'up_the_hall',
  'down_the_hall',
  'figure_8',
};

/// The figures after which `return to <place>` says where they leave the
/// dancers, not a trip of its own: each ends where it began or in a known
/// place (a star, a hey, a dolphin hey, a swing). After any other figure (a
/// lead, a cast, a forward and back, a promenade) the return is the trip
/// back, so the line declines *(agent's call)*.
const Set<String> _returnHeads = {'star', 'hey', 'dolphin_hey', 'swing'};

/// Whether [trailer] is relational and holds no figure or trip: either the
/// whole trailer is one return to a place after a figure in [_returnHeads]
/// ([_returnClauseRe]), or every clause is a follow after a figure in
/// [_followHeads] ([_followClauseRe]), a separate ([_separateClauseRe]) or a
/// position ([_positionClauseRe]), with at least one follow or separate, or,
/// after a hey or a swing, every clause is a remark on it ([_heyRemarkRe],
/// [_swingRemarkRe]). A
/// clause the reader takes as a figure declines however it is worded: a
/// backstop, as no clause on the allowlist reads as one today.
bool _trailerIsRelational(
  String trailer, {
  required Figure head,
  Taxonomy? taxonomy,
}) {
  final clauses = _trailerClauses(trailer);
  if (clauses.isEmpty) return false;
  for (final c in clauses) {
    final f = parseFigureLine(
      c,
      taxonomy: taxonomy,
      frontEnd: tcbFigureFrontEnd,
    );
    if (f != null && !f.isCustom) return false;
  }
  if (clauses.length == 1 && _returnClauseRe.hasMatch(clauses.single)) {
    return _returnHeads.contains(head.move);
  }
  if (head.move == 'hey' && clauses.every(_heyRemarkRe.hasMatch)) return true;
  if (head.move == 'swing' && clauses.every(_swingRemarkRe.hasMatch)) {
    return true;
  }
  var relational = false;
  for (final c in clauses) {
    if (_followClauseRe.hasMatch(c)) {
      if (!_followHeads.contains(head.move)) return false;
      relational = true;
    } else if (_separateClauseRe.hasMatch(c)) {
      relational = true;
    } else if (!_positionClauseRe.hasMatch(c)) {
      return false;
    }
  }
  return relational;
}

/// The top-level `; `, `. `, `, ` and ` (` in [text], as (start, end) of
/// the separator, outside any `( … )` or `[ … ]`. A ` (` keeps its
/// parenthesis in what follows it.
List<(int, int)> _topLevelTrailerCuts(String text) {
  final cuts = <(int, int)>[];
  var depth = 0;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (c == '(' || c == '[') {
      if (depth == 0 && i > 0 && text[i - 1] == ' ' && c == '(') {
        cuts.add((i - 1, i));
      }
      depth++;
    } else if (c == ')' || c == ']') {
      if (depth > 0) depth--;
    } else if (depth == 0 &&
        (c == ';' || c == '.' || c == ',') &&
        i + 1 < text.length &&
        text[i + 1] == ' ') {
      cuts.add((i, i + 2));
    }
  }
  return cuts;
}

// --- Grand right and left (TCB pass-list) decomposition (#295) ---------------

/// Upper bound on the number of passes a `Grand right and left (<pass list>)`
/// line may fan out into.
///
/// The longest attested pass list in the full TCB corpus is 8 passes, so this
/// is generous for real choreography. It exists as a **security bound** (OWASP,
/// mirroring [kMaxMeanwhileSides]): imported figure text is untrusted, and a
/// hostile line carrying hundreds of `;`-separated cells must degrade to the
/// unchanged whole-custom line rather than fanning out unboundedly.
const int kMaxPassListCells = 12;

/// The largest a pass list's inner text can legitimately be. A pass list has at
/// most [kMaxPassListCells] cells and each cell is a short code (a people code,
/// an optional `ricochet`/`~` marker and a trailing hand — the longest real one
/// is ~14 chars), so 24 chars per cell is generous; anything longer is not a
/// pass list we model.
const int _maxPassListChars = kMaxPassListCells * 24;

/// Splits a pass list's inner `;`-separated text into trimmed cells, or returns
/// `null` when the raw text is longer than a pass list we model can be —
/// **before** `String.split` allocates the list it would otherwise build.
///
/// Imported figure text is untrusted (OWASP). A hostile line carrying millions
/// of `;` (or one enormous "cell") must be rejected by a guard that runs before
/// the allocation, not after it: every pass-list decoder used to `split(';')`
/// first and check the cell count afterwards, so the oversized list was built
/// and only then discarded. The [_maxPassListChars] length cap fixes that in
/// O(1) — with the raw text capped, both the resulting list and every substring
/// are provably small. Callers still apply their own exact cell-count rules
/// (`== places`, `>= 2`, `<= kMaxPassListCells`) to the returned cells.
///
/// **This guards the SPLIT, not the caller's own substring.** A caller holding
/// `lower.substring(open + 1, close)` has already allocated the payload before
/// this function can see it, so a caller with the parenthesis indices must use
/// [_boundedPassListCellsIn], which measures the span first. This entry point
/// is for callers whose text is already in hand.
List<String>? _boundedPassListCells(String passText) {
  if (passText.length > _maxPassListChars) return null;
  return passText.split(';').map((c) => c.trim()).toList();
}

/// [_boundedPassListCells] for a pass list still inside its parentheses:
/// measures the span FIRST and only then takes the substring.
///
/// Callers used to hold `lower.substring(open + 1, close)`, so a hostile
/// `Pass through (` + megabytes + `)` allocated the whole payload and discarded
/// it one line later — the guard ran *after* the allocation it is documented as
/// preventing. Passing `(open, close)` makes the bound genuinely O(1):
/// `close - open - 1` is exactly the length the substring would have.
///
/// **Being precise about severity, because overstating it would be its own
/// defect.** This is not an amplification, and not a fix for a measurable
/// slowdown. `lower` already holds a lowercased copy of the entire line, so the
/// marginal cost was one further transient O(payload) allocation among several
/// — benchmarked at ~1,370ms vs ~1,390ms for five parses of a 1.2 MB payload,
/// i.e. indistinguishable from noise. What was actually broken is the STATED
/// PROPERTY: a guard whose doc promises it runs before the allocation, and did
/// not. The value is that the property is now true for the next caller, who may
/// not already have the line materialised.
List<String>? _boundedPassListCellsIn(String lower, int open, int close) {
  if (close - open - 1 > _maxPassListChars) return null;
  return _boundedPassListCells(lower.substring(open + 1, close));
}

/// The title of the sequence a grand right and left becomes. The maintainer
/// ruled (2026-12-11) that a grand right and left is a "named sequence
/// container of pull-bys", so its name is the container's title, which the
/// canonical line (and so search) carries, rather than a note on the first
/// pull by.
const String _grandRightAndLeftTitle = 'Grand right and left';

/// The note a grand right and left of more passes than a sequence holds
/// ([kMaxSequenceFigures]) keeps on its first pull by, as every grand right
/// and left did before the 2026-12-11 ruling.
const String _grandRightAndLeftNote = 'grand right and left';

/// The title of the sequence `Weave the ring (<pass list>)` becomes: the
/// maintainer's ruling (2026-12-11), "weave the ring is probably a named
/// sequence of pass-by's".
const String _weaveTheRingTitle = 'Weave the ring';

/// Reads TCB's `Grand right and left (<pass list>)` shorthand as a sequence
/// titled "Grand right and left" of one canonical `pull_by` per stated pass,
/// each carrying that pass's dancer (`who`) and `hand`, or returns `null` to
/// leave the line alone (→ the caller's ordinary whole-line/custom reading).
///
/// **Why pull-bys (#295).** ContraDB transcribes the SAME choreography as
/// consecutive pull-bys and carries no grand-right-and-left figure at all.
/// *334* by Diane Silver is the decisive side-by-side: TCB #10042 A2 writes
/// `(4) Grand right and left (N3R;N2L)` where ContraDB #3403 A2 writes `[2]
/// 3rd neighbors pull by right` + `[2] 2nd neighbors pull by left`. So the
/// shorthand is lowered onto the canonical `pull_by` move from taxonomy v35;
/// legacy aliases are normalized at persisted-data boundaries.
///
/// **Why a sequence.** The maintainer ruled (2026-12-11) that a grand right
/// and left is a "named sequence container of pull-bys", and, asked whether
/// the grand right and lefts that already imported as a flat run of pull-bys
/// should be wrapped too, so that re-importing changes what those dances
/// store: "Go ahead". So the list holds ONE [Figure.sequence] titled
/// [_grandRightAndLeftTitle], carrying the line's count and any note, for
/// every list of 2 to 4 passes *(agent's call, accepted by the session,
/// 2026-12-11)*. A sequence holds at most [kMaxSequenceFigures] figures, so a
/// pass list longer than that keeps the earlier flat reading (one `pull_by`
/// per pass, [_grandRightAndLeftNote] on the first, the line's progression on
/// the last) *(agent's call, accepted by the session, 2026-12-11: the
/// alternatives, splitting the run into several sequences or leaving it
/// custom, would invent a grouping or lose a reading the line has today)*. Only a line with nothing but the pass list takes
/// that flat reading; one with a note or hand-only codes stays custom.
///
/// **What else is read**, each the maintainer's ruling of 2026-12-11 unless
/// marked:
/// - a clause-final `[with N2]` naming dancers the notation resolves is kept
///   as the sequence's note (`with N2`);
/// - a leading `In columns across the hall,` is kept as the note `in columns
///   across the hall`, since `pull_by` has no formation param (a ruling from
///   another batch that also applies here);
/// - after that formation, hand-only codes (`(R;L)`) are read, as the ruling
///   asks when a formation names the pairs. Which dancers meet is not
///   written, so each `pull_by` states no `who` *(agent's call: the
///   alternative, guessing a dancer from the line before, was rejected)*.
///   Hand-only codes with no formation (`Grand right and left (R;L)`), or
///   with a second parenthetical saying who starts with whom (`(ones and
///   threes begin with neighbor, twos with partner)`), stay custom: each
///   dancer starts with a different person, which one `who` per pass cannot
///   say without guessing.
///
/// **Strictness (conservative / prefer-custom).** Runs on the SCRUBBED text
/// before the front-end's annotation strip, like the hey decoder, because the
/// pass list is the structured payload rather than a droppable annotation.
/// Declines — returning `null`, never a partial structuring — when:
/// - there is no `(...)` pass list, or fewer than 2 / more than
///   [kMaxPassListCells] non-empty cells;
/// - the text OUTSIDE the pass list, the formation and the bracket is not
///   exactly the words `grand right and left` (modulo filler). This is what
///   keeps the corpus's genuinely different figures custom: `Progressive
///   grand right and left …` (its own glossary entry), `Same-role grand right
///   and left …`, `… to place`, a bracket that names no dancer (`[with
///   phantoms]`), a second parenthetical (`(ones and twos begin with
///   neighbor…)`) or any other leftover prose;
/// - any cell is not `<people-code><R|L>` with a people code [tcbPassPerson]
///   names a set for — square corners past `C3` (`C1`..`C3` map since taxonomy
///   v38, #1975), out-of-range mixer partner codes (`P6`+/`P-n`, which have
///   no taxonomy token; the custom-figure survey's proposed reading counts
///   them under another family, T4), out-of-range
///   neighbors/shadows, phantoms, trail buddies in a dance that states no
///   formation, or only `other`, and a hand with no dancer (other than after
///   a formation, above) therefore all stay custom rather than being
///   approximated onto a token that means something else;
/// - [beats] does not divide evenly by the pass count. An even split is
///   arithmetic the source corroborates (TCB's 4 beats over 2 passes == ContraDB's
///   2 + 2); an UNEVEN split would invent a per-pass duration nothing states,
///   so the line stays custom instead (`(10) Grand right and left
///   (P1R;P2L;P3R;P4L)`, `(8) Grand right and left (N0L;N1R;N2L)`). The
///   Caller's Box importer reads the first at 8 when a 6-count figure shares
///   its phrase, before this runs (the maintainer's ruling, 2026-12-11; see
///   `CallersBoxAdapter`), and keeps the sequence only where it fits its
///   phrase;
/// - any emitted figure fails taxonomy validation (defensive).
///
/// **Lossless beats.** The per-pass share is `beats ~/ passCount` with an exact
/// divisibility precondition, so the passes' beats sum EXACTLY to the source
/// line's total, which is also the sequence's own count, and
/// [deriveSections]' cumulative section placement is unchanged. A
/// beats-absent line (`beats == 0`) divides trivially and yields beats-absent
/// passes in a sequence of 0 beats.
List<Figure>? grandRightAndLeftFromPassList(
  String rawText, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
}) {
  try {
    final scrubbed = (scrub ?? scrubFigureText)(rawText);
    // A stray top-level `;` (`Grand right and left (N1R;N2L);`) makes
    // [parseFigureLines] split the line and keep it custom; Re-check, which
    // calls this on the whole line, declines it too, so all three read it
    // alike.
    if (scrubbed.isEmpty || hasTopLevelSeparator(scrubbed, ';')) return null;
    final read = _decodeGrandRightAndLeftPasses(scrubbed);
    if (read == null) return null;
    final passes = read.passes;

    final safeBeats = beats < 0 ? 0 : beats;
    if (safeBeats % passes.length != 0) return null;
    final share = safeBeats ~/ passes.length;
    final tax = taxonomy ?? contraTaxonomy;

    if (passes.length <= kMaxSequenceFigures) {
      final sequence = _passSequence(
        passes,
        move: 'pull_by',
        sideKey: 'hand',
        share: share,
        beats: safeBeats,
        title: _grandRightAndLeftTitle,
        note: read.note,
        progression: progression,
        taxonomy: tax,
      );
      return sequence == null ? null : [sequence];
    }

    // Too many passes for one sequence: the reading every grand right and
    // left had before the 2026-12-11 ruling, for a plain line only.
    if (read.note != null || passes.any((p) => p.who == null)) return null;
    final figures = <Figure>[];
    for (var i = 0; i < passes.length; i++) {
      final figure = Figure(
        move: 'pull_by',
        params: {
          'who': passes[i].who,
          'hand': passes[i].side,
          if (share > 0) 'beats': share,
        },
        note: i == 0 ? _grandRightAndLeftNote : null,
        // Progression is a whole-line marker; conventionally the dance
        // progresses at the end of the sequence, so it rides on the last pass.
        progression: progression && i == passes.length - 1,
      );
      if (_hasValidationError(tax, figure)) return null;
      figures.add(figure);
    }
    return figures;
  } catch (e, st) {
    rethrowRecognizerError(e, st);
    // Parse-never-fails: any unexpected shape leaves the line to the caller's
    // whole-line/custom reading. An Error is a bug, not a shape: it was
    // rethrown above while assertions are on (#2998).
    return null;
  }
}

/// Reads TCB's `Weave the ring (<pass list>)` as a sequence titled "Weave the
/// ring" of one `pass_by` per stated pass, each carrying that pass's dancer
/// (`who`) and `shoulder` (the maintainer's ruling, 2026-12-11: "weave the
/// ring is probably a named sequence of pass-by's"), or returns `null` to leave
/// the line alone.
///
/// The line must be exactly `Weave the ring (<pass list>)`: every cell a
/// people code [tcbPassPerson] names a set for and a shoulder, at most
/// [kMaxSequenceFigures] cells, and [beats] dividing evenly among them, as for
/// [grandRightAndLeftFromPassList]. Anything else stays custom: `P-n` and
/// `C4` codes, a cell with no dancer, a code that names no set (`SRTBR`),
/// prose inside the list (`N2 MR while N3 women allemande right 1`), a second
/// parenthetical, and `Progressive weave the ring …`.
Figure? weaveTheRingFromPassList(
  String rawText, {
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
}) {
  try {
    final scrubbed = (scrub ?? scrubFigureText)(rawText);
    if (scrubbed.isEmpty) return null;
    // Anchored at both ends, so a stray top-level `;` never matches.
    final m = _weaveTheRingRe.firstMatch(scrubbed.trim().toLowerCase());
    if (m == null) return null;
    final cells = _boundedPassListCells(m[1]!);
    if (cells == null ||
        cells.length < 2 ||
        cells.length > kMaxSequenceFigures) {
      return null;
    }
    final passes = <_Pass>[];
    for (final cell in cells) {
      final pass = _codedPass(cell, sides: const {'r': 'right', 'l': 'left'});
      if (pass == null) return null;
      passes.add(pass);
    }
    final safeBeats = beats < 0 ? 0 : beats;
    if (safeBeats % passes.length != 0) return null;
    return _passSequence(
      passes,
      move: 'pass_by',
      sideKey: 'shoulder',
      share: safeBeats ~/ passes.length,
      beats: safeBeats,
      title: _weaveTheRingTitle,
      note: null,
      progression: progression,
      taxonomy: taxonomy ?? contraTaxonomy,
    );
  } catch (e, st) {
    rethrowRecognizerError(e, st);
    return null;
  }
}

/// Whether [figure] is a sequence read from one pass-list line: titled
/// "Grand right and left" ([grandRightAndLeftFromPassList]) or "Weave the
/// ring" ([weaveTheRingFromPassList]).
bool isPassListSequence(Figure figure) =>
    figure.isSequence &&
    (figure.containerTitle == _grandRightAndLeftTitle ||
        figure.containerTitle == _weaveTheRingTitle);

/// The flat run of pull-bys a grand right and left [sequence] read from a
/// plain line stands for: its passes, the first noted `grand right and
/// left` and the last carrying the sequence's progression, as every grand
/// right and left imported before the 2026-12-11 ruling. `null` when
/// [sequence] is not such a sequence: another title, a note (`with N2`, `in
/// columns across the hall`), or a pass that names no dancer. The Caller's
/// Box importer uses it for a sequence too long for its phrase.
List<Figure>? grandRightAndLeftFlatRun(Figure sequence) {
  if (!sequence.isSequence ||
      sequence.containerTitle != _grandRightAndLeftTitle ||
      sequence.note != null) {
    return null;
  }
  final passes = sequence.subFigures;
  if (passes.any((p) => p.move != 'pull_by' || p.params['who'] == null)) {
    return null;
  }
  return [
    for (var i = 0; i < passes.length; i++)
      passes[i].copyWith(
        note: i == 0 ? _grandRightAndLeftNote : null,
        progression: sequence.progression && i == passes.length - 1,
      ),
  ];
}

/// `weave the ring (<cells>)`, lower-cased: group 1 the pass list. Bounded by
/// [_boundedPassListCells], which the caller applies to group 1.
final RegExp _weaveTheRingRe = RegExp(r'^weave\s+the\s+ring\s*\(([^()]*)\)$');

/// [passes] as a sequence of [move] titled [title]: each pass a figure with
/// its `who` (when stated), its side under [sideKey] and [share] beats, the
/// sequence carrying [beats], [note] and [progression]. `null` when a pass
/// fails taxonomy validation or the model will not hold the sequence.
Figure? _passSequence(
  List<_Pass> passes, {
  required String move,
  required String sideKey,
  required int share,
  required int beats,
  required String title,
  required String? note,
  required bool progression,
  required Taxonomy taxonomy,
}) {
  final children = <Figure>[];
  for (final pass in passes) {
    final figure = Figure(
      move: move,
      params: {
        'who': ?pass.who,
        sideKey: pass.side,
        if (share > 0) 'beats': share,
      },
    );
    if (_hasValidationError(taxonomy, figure)) return null;
    children.add(figure);
  }
  try {
    return Figure.sequence(
      figures: children,
      beats: beats,
      title: title,
      note: note,
      progression: progression,
    );
  } on ArgumentError {
    return null;
  }
}

bool _hasValidationError(Taxonomy taxonomy, Figure figure) => taxonomy
    .validateFigure(figure)
    .any((issue) => issue.severity == ValidationSeverity.error);

/// One decoded pass: the dancer set met (`null` for a hand-only code) and the
/// hand or shoulder used.
class _Pass {
  const _Pass(this.who, this.side);
  final String? who;
  final String side;
}

/// A `<people-code><side letter>` cell as a [_Pass], or `null` when the side
/// letter is not one of [sides] or [tcbPassPerson] names no set for the
/// people code. A bare side letter states no dancer, so it is `null` too.
_Pass? _codedPass(String cell, {required Map<String, String> sides}) {
  if (cell.length < 2) return null;
  final side = sides[cell[cell.length - 1]];
  if (side == null) return null;
  final who = tcbPassPerson(cell.substring(0, cell.length - 1));
  return who == null ? null : _Pass(who, side);
}

/// A grand right and left's passes and the note its formation and bracket
/// leave.
typedef _GrandRightAndLeftRead = ({List<_Pass> passes, String? note});

/// A leading formation on a grand right and left, lower-cased: `in columns
/// across the hall,`. Group 1 is the formation's words, kept as the note.
/// Only this wording is read *(agent's call: it is the only formation the
/// corpus writes before a grand right and left)*.
final RegExp _grandRightAndLeftFormationRe = RegExp(
  r'^(in\s+columns\s+across\s+the\s+hall)\s*,\s*',
);

/// Decodes a `Grand right and left (...)` line, or `null` when the line is not
/// an exact, fully-mappable grand right and left. See
/// [grandRightAndLeftFromPassList] for the rules.
_GrandRightAndLeftRead? _decodeGrandRightAndLeftPasses(String scrubbed) {
  var lower = scrubbed.trim().toLowerCase();

  String? formationNote;
  final formation = _grandRightAndLeftFormationRe.firstMatch(lower);
  if (formation != null) {
    formationNote = formation[1]!.replaceAll(_wsRe, ' ');
    lower = lower.substring(formation.end);
  }

  String? bracketNote;
  final bracket = _heyTrailingBracketRe.firstMatch(lower);
  if (bracket != null) {
    final body = bracket[2]!.trim();
    final relation = _squareBracketRelationRe.firstMatch(body);
    if (relation == null ||
        relation[1] != 'with' ||
        resolveDancerSetPhrase(relation[2]!) == null) {
      return null;
    }
    bracketNote = _canonicalSquareBracketNote(body);
    lower = bracket[1]!.trim();
  }

  final open = lower.indexOf('(');
  if (open == -1) return null;
  final close = lower.indexOf(')', open + 1);
  if (close == -1) return null;

  // The non-paren remainder must be EXACTLY "grand right and left" (+ filler);
  // a second parenthetical, a second `[...]` or any other prose lands here as
  // unexplained words and declines the whole line.
  final outside = '${lower.substring(0, open)} ${lower.substring(close + 1)}';
  final words = outside
      .split(_wsRe)
      .map(_stripEdgePunct)
      .where((w) => w.isNotEmpty && !_filler.contains(w))
      .toList();
  if (words.length != _grandRightAndLeftWords.length) return null;
  for (var i = 0; i < words.length; i++) {
    if (words[i] != _grandRightAndLeftWords[i]) return null;
  }

  final cells = _boundedPassListCellsIn(lower, open, close);
  if (cells == null || cells.length < 2 || cells.length > kMaxPassListCells) {
    return null;
  }

  const hands = {'r': 'right', 'l': 'left'};
  final passes = <_Pass>[];
  for (final cell in cells) {
    // After a formation, a bare `R`/`L` is a pass whose dancers the formation
    // places; anywhere else it states a hand but no dancer, so there is
    // nothing to put in `who` and the line declines.
    final handOnly = formationNote == null ? null : hands[cell];
    final pass = handOnly != null
        ? _Pass(null, handOnly)
        : _codedPass(cell, sides: hands);
    if (pass == null) return null;
    passes.add(pass);
  }
  // A list that mixes hand-only and coded cells (`(PL;R;L)`) names some
  // dancers and not others: left custom.
  final handOnlyCount = passes.where((p) => p.who == null).length;
  if (handOnlyCount != 0 && handOnlyCount != passes.length) return null;
  return (passes: passes, note: combineFigureNotes(formationNote, bracketNote));
}

const List<String> _grandRightAndLeftWords = ['grand', 'right', 'and', 'left'];

final RegExp _wsRe = RegExp(r'\s+');
final RegExp _aroundMajorSetRe = RegExp(
  r'\s+around\s+(?:the\s+)?major\s+set\b',
  caseSensitive: false,
);
final RegExp _placesTailRe = RegExp(r'\s*places?\s*$', caseSensitive: false);
final RegExp _crossRe = RegExp(r'^(.+?)\s+cross$', caseSensitive: false);
final RegExp _loopRe = RegExp(
  r'^(.+?)\s+loop(?:\s+(left|right))?$',
  caseSensitive: false,
);
