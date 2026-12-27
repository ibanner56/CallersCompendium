/// The English Country Dance line parser (ADR-006, workstream W6): reads one
/// typed or imported figure line of an ECD dance into figures of the ECD
/// taxonomy ([ecdTaxonomy]), and never into contra moves.
///
/// The contra grammar (`figure_parser.dart`) follows how contra source sites
/// write calls, and its moves are contra's. Read through it, an English line
/// in an ECD dance became a contra move (`star left` → contra `star`) or, worse,
/// a contra move with a value the line never stated (`balance and swing` →
/// contra `swing` with `who = partners`). This parser is the ECD counterpart:
/// same contract, ECD vocabulary. A line it leaves unread may still be read by
/// the contra grammar and kept as a figure borrowed from contra, but only
/// whole and only where no ECD figure shadows it (ADR-010 §4.4,
/// `borrowed_figure_reading.dart`); this parser itself never produces a contra
/// move.
///
/// ## Contract (as `parseFigureLine`'s)
/// - **Parse never fails.** A line it cannot read in full becomes a custom
///   figure with [CustomOrigin.importGap] carrying the scrubbed text. It never
///   throws on a line it cannot read; an `Error` from a recognizer bug falls
///   back the same way in a release build but is rethrown while assertions are
///   on, as in `parseFigureLine` (#2998, [rethrowRecognizerError]).
/// - **Store what the words say** (ADR-006 §5.3, R2). A value the line does not
///   state is not stored, so it reads as the taxonomy's `unspecified` (`who`
///   included, §5.2). The one exception is the ADR's own: a forward and back
///   with no distance is a double (§9.1). Every word is accounted for:
///   a word the grammar does not know makes the line custom, and so does one
///   the movement has no place to hold (dancers named both before and after
///   a turn, a ring size with no fraction, a preposition the movement does not
///   show, such as `cast to 2s`), and a bracketed aside (`(on the side)`) is kept
///   as the figure's note. A few words are read as adding nothing the figure
///   would hold differently: `the` before dancers, `lines` before a fall
///   back, `the middle` after a lead or a galop down, `hands` beside a ring's
///   size.
/// - **Validated** against the ECD taxonomy on its own (no contra under it),
///   so a candidate with any error-severity issue degrades to custom.
///
/// ## Grammar, in brief
/// A line is one to four steps joined by `and`, `then` or a comma; two or
/// more steps are one `sequence` (ADR-006 §5.4). Sentences and `;` clauses
/// are steps too, each read on its own ([_readSentences]), or, when they do
/// not each read, the line with its stops ignored; a `:` is not read.
/// A line with `as` or `while` is a `meanwhile` of its sides (§5.6), up to
/// [kMaxMeanwhileSides]; one that opens with `as` ends its first side at the
/// first comma. A `sequence` or `meanwhile` whose last step ends everyone
/// improper or proper, or in a set shape, takes that destination for the
/// whole group (#2875, [_withGroupDestination]). A step is an optional
/// subject (`1s`, `1st corners`, `partners`, `1s and 2s`, a role), then, as
/// the display writes it, `dance` after a subject and an `a` before a named
/// figure ([ecdArticledFigures], #2995), words that
/// come before the movement (`right hand`, `half`, `single file`), the
/// movement, and words after it (`by the left`, `once and a half`, `back to
/// place`, `with neighbor`). A subject stated on the first step and not on a
/// later one is the later step's too, as the ADR's worked example reads "1st
/// corners set forward and turn single back to place" (§8.1), except for a
/// ring movement (circle, star, chain, heys…), which more dancers dance. `and back` after
/// a star or a chain is a second one back to place (§5.4, §8.1), and after a
/// lead a second lead back ([_Reader.readReturn]); `balance forward and back`
/// is one balance forward.
///
/// Callers' shorthand is read too: `M`/`W`, `M1`/`1M`, `RHT`, `RHA`, `Rsh`,
/// `ptr`, `R-file`, `the` before dancers, `with partner` after a pair movement,
/// a side or an ending after a comma.
///
/// Three named figures are read as movements the taxonomy already has (#2967):
/// a hole-in-the-wall is a titled `modifier` of a pass through (or a cross)
/// and a turn alone ([_holeInTheWall]), `loop right` is a turn single
/// ([_Reader.readLoop]) and a draw is a draw poussette ([_rules]' `draw`).
///
/// Role words arrive canonical: [scrubFigureText] turns gendered terms into
/// `role1`/`role2`, and free-text entry retries a line with the dialect's own
/// role words read the same way.
library;

import '../dialect/ecd_display.dart' show ecdArticledFigures;
import '../dialect/renderer.dart';
import '../model/bar_timing.dart';
import '../model/figure.dart';
import '../model/formation.dart';
import '../taxonomy/cast_vocabulary.dart';
import '../taxonomy/container_destination.dart';
import '../taxonomy/dance_vocabulary.dart' show dancerWords;
import '../taxonomy/ecd_taxonomy.dart';
import '../taxonomy/mirror_figures.dart'
    show ecdAwayFromPartner, ecdTowardPartner, mirrorSide;
import '../taxonomy/param_types.dart';
import '../validation/validation.dart';
import 'callersbox_figure_dialect.dart' show splitTopLevel;
import 'ecd_bars.dart';
import 'figure_parser.dart' show combineFigureNotes;
import 'figure_text_scrub.dart';
import 'structured_draft.dart';
import 'recognizer_guard.dart';

/// How many dancers a ring holds in a dance of [shape], or null when the
/// shape does not settle it. ADR-006 §7.3 derives a circle's or star's
/// "half" from the ring: two places in a duple minor (four dancers), three in
/// a triple minor (six). Contra shapes an ECD dance may still carry from before
/// the ECD shapes existed are read the same way. A longways set whose
/// [detail] names it a Becket (`ecdFormationFromContra`) is a Becket's ring
/// of four; any other longways set does not settle it.
int? ecdRingDancers(FormationShape? shape, {String? detail}) =>
    shape == FormationShape.longways &&
        (detail ?? '').trimLeft().toLowerCase().startsWith('becket')
    ? 4
    : _ringDancersOf(shape);

int? _ringDancersOf(FormationShape? shape) => switch (shape) {
  FormationShape.dupleMinor ||
  FormationShape.twoCoupleSet ||
  FormationShape.sicilianCircle ||
  FormationShape.dupleProper ||
  FormationShape.dupleImproper ||
  FormationShape.dupleIndecent ||
  FormationShape.progressedImproper ||
  FormationShape.reverseProgressionImproper ||
  FormationShape.becketCw ||
  FormationShape.becketCcw => 4,
  FormationShape.tripleMinor || FormationShape.threeCoupleLongways => 6,
  _ => null,
};

/// Upper bound on the length of a line this parser reads. Lines longer than
/// this are kept as custom text without being read (OWASP bounded input), as
/// `maxFreeTextEntryLength` bounds free-text entry.
const int maxEcdLineLength = 2000;

/// Most steps one line may hold: a sequence's cap.
const int _maxSteps = kMaxSequenceFigures;

/// Parses [rawText], one figure line of an ECD dance, into an ECD figure,
/// or a custom figure when the line is not read in full. Returns null only
/// when the line is empty after scrubbing.
///
/// [beats] is the line's count (0 when it states none). On a single figure it
/// is that figure's `beats`; on a sequence or meanwhile it is the container's
/// span, and the steps carry no timing of their own (ADR-006 §5.5). A
/// container whose line states no count takes the sum of its steps' default
/// beats, so its span is never 0.
///
/// [ringDancers] is the number of dancers in a ring for the dance's formation
/// ([ecdRingDancers]); when it is null and the line does not say, a circle's
/// or star's fraction ("half way") is kept as the figure's note and its
/// `places` stay unstated.
///
/// [scrub] is the scrub to apply (default [scrubFigureText]).
///
/// A line that starts with a bar range (`1-4 partners set`, `(5-8) …`,
/// `A1 1-4 …`, [splitEcdBarRange]) is read without it, and takes its count
/// from it over [beats] and over any count the words give: its bars times the
/// beats in a bar of [meter] ([ecdBeatsPerBar], 2 when [meter] does not say),
/// or with [timing] counted from [startBeat] by the phrase each bar falls in
/// ([ecdBarCount]).
/// A line whose rest also states a count in beats ([ecdRestStatesBeats]) is
/// kept as custom, so that count stays in its words, and so is one that goes
/// on to further ranges (`(5-8) X (9-12) Y`), counted across all of them. A
/// line kept as custom
/// keeps its whole text, range included, and the count. A range whose count
/// is over the beats range is not taken.
Figure? parseEcdFigureLine(
  String rawText, {
  int beats = 0,
  bool progression = false,
  int? ringDancers,
  String Function(String)? scrub,
  String? meter,
  BarTiming? timing,
  int startBeat = 0,
}) {
  var safeBeats = beats < 0 ? 0 : beats;
  var lineText = rawText;
  final bars = ecdBarCount(
    rawText,
    meter: meter,
    timing: timing,
    startBeat: startBeat,
  );
  if (bars != null) {
    // The bars are the count (Hudson: "take them and use them"), over a
    // count the line was given or a custom line kept, so a re-check counts
    // again as the dance counts its bars ([ecdMeterForBars]).
    safeBeats = bars.beats;
    lineText = bars.rest;
  }
  Figure fallback(String text) => customFigure(
    text,
    beats: safeBeats,
    progression: progression,
    origin: CustomOrigin.importGap,
  );
  final String scrubbed;
  try {
    scrubbed = (scrub ?? scrubFigureText)(rawText);
  } catch (e, st) {
    rethrowRecognizerError(e, st);
    final raw = rawText.trim();
    return raw.isEmpty ? null : fallback(raw);
  }
  if (scrubbed.isEmpty) return null;
  if (scrubbed.length > maxEcdLineLength) return fallback(scrubbed);
  // A count in beats as well, or a second range (`(5-8) X (9-12) Y`, two
  // figures), is kept in the words.
  if (bars != null && (bars.several || ecdRestStatesBeats(bars.rest))) {
    return fallback(scrubbed);
  }
  try {
    final read = recognizeEcdLine(
      identical(lineText, rawText)
          ? scrubbed
          : (scrub ?? scrubFigureText)(lineText),
      beats: safeBeats,
      ringDancers: ringDancers,
    );
    if (read == null) return fallback(scrubbed);
    final counted = bars == null || read.params['beats'] == bars.beats
        ? read
        : read.copyWith(params: {...read.params, 'beats': bars.beats});
    return progression ? counted.copyWith(progression: true) : counted;
  } catch (e, st) {
    rethrowRecognizerError(e, st);
    return fallback(scrubbed);
  }
}

/// `go outside below` and `go below the twos who move up`: read as `go
/// below`, with the words after `go` kept verbatim as an aside (the cast's
/// note), so nothing the line says is lost.
final RegExp _goBelowWords = RegExp(
  r'\bgo\s+(?:(outside)\s+)?below\b'
  r'((?:\s+(?:the\s+)?(?:twos|2s|threes|3s)(?:\s+\d)?\s+'
  r'(?:who\s+)?(?:move|moves|moving)\s+up)\b)?',
  caseSensitive: false,
);

/// [scrubbed] with [_goBelowWords] read as `go below (<words>)`.
/// Only outside brackets: an aside already in brackets (`(go outside
/// below)`) is left as it is, so no bracket is nested in another.
String _withGoBelowAside(String scrubbed) {
  String rewrite(String text) => text.replaceAllMapped(_goBelowWords, (m) {
    if (m[1] == null && m[2] == null) return m[0]!;
    return 'go below (${m[0]!.substring(2).trim()})';
  });
  final out = StringBuffer();
  var last = 0;
  for (final group in _bracketGroup.allMatches(scrubbed)) {
    out
      ..write(rewrite(scrubbed.substring(last, group.start)))
      ..write(group[0]);
    last = group.end;
  }
  out.write(rewrite(scrubbed.substring(last)));
  return out.toString();
}

/// A note that is only a list of passes, `PR, NL, PR` (partner right,
/// neighbor left), optionally after `pass`.
final RegExp _passList = RegExp(
  r'^\s*(?:pass\s+)?([pn][rl](?:\s*[,;]\s*[pn][rl])+)\s*$',
  caseSensitive: false,
);

final RegExp _passSeparator = RegExp('[,;]');

/// A side word in an aside: `left` or `right`.
final RegExp _sideWord = RegExp(r'\b(?:left|right)\b', caseSensitive: false);

/// [figure] with a rights and lefts' or a circular hey's aside of passes
/// (`(PR, NL, PR, NL)` or `(PR; NL)`: partner by the right, neighbor by the
/// left) read as who it starts with and its first side, and [asides] without
/// it, when exactly one aside is such a list, of two or more passes that
/// alternate dancers and sides as the figure does and match its explicitly
/// stated number of changes.
/// Otherwise both are returned as they are, and the asides become the note.
({Figure figure, List<String> asides}) _withPassList(
  Figure figure,
  List<String> asides,
) {
  final unread = (figure: figure, asides: asides);
  final side = switch (figure.move) {
    'ecd_rights_and_lefts' => 'hand',
    'ecd_circular_hey' => 'shoulder',
    _ => null,
  };
  if (side == null) return unread;
  final at = asides.indexWhere(_passList.hasMatch);
  if (at < 0 || asides.where(_passList.hasMatch).length != 1) return unread;
  final match = _passList.firstMatch(asides[at])!;
  final passes = [
    for (final pass in match.group(1)!.split(_passSeparator))
      pass.trim().toLowerCase(),
  ];
  for (var i = 1; i < passes.length; i++) {
    if (passes[i][0] == passes[i - 1][0] || passes[i][1] == passes[i - 1][1]) {
      return unread;
    }
  }
  final changes = figure.params['changes'];
  if (changes is! int || changes != passes.length) return unread;
  final whom = passes.first[0] == 'p' ? 'partners' : 'neighbors';
  final first = passes.first[1] == 'r' ? 'right' : 'left';
  final statedWhom = figure.params['whom'];
  final statedSide = figure.params[side];
  if (statedWhom != null && statedWhom != whom) return unread;
  if (statedSide != null && statedSide != first) return unread;
  return (
    figure: figure.copyWith(
      params: {...figure.params, 'whom': whom, side: first},
    ),
    asides: [...asides]..removeAt(at),
  );
}

/// The ECD figure [scrubbed] reads as in full, or null when it does not.
/// [scrubbed] has been through [scrubFigureText] already. See
/// [parseEcdFigureLine] for [beats] and [ringDancers]. Never throws on a line
/// it cannot read; an `Error` from a recognizer bug is rethrown while
/// assertions are on ([rethrowRecognizerError], #2998).
///
/// A line that ends the whole group (`1s cast down as 2s lead up, ending
/// improper`) gives the group its destination ([_withGroupDestination]).
/// One whose courtesy turn follows a chain or a right and left through is not
/// read ([ecdCourtesyTurnRepeats]).
Figure? recognizeEcdLine(String scrubbed, {int beats = 0, int? ringDancers}) {
  final read = _recognizeEcdLine(
    scrubbed,
    beats: beats,
    ringDancers: ringDancers,
  );
  if (read == null || ecdStepsRepeat([read])) return null;
  return _withGroupDestination(read);
}

/// The movements whose own path ends in a courtesy turn: a chain, and a
/// right and left through, whose `whom` is the dancer courtesy turned.
const Set<String> _endsInCourtesyTurn = {'ecd_chain', 'ecd_right_left_through'};

/// Whether [steps], figures danced one after another (a line's steps, or the
/// rows typed entry makes of a line's `;` clauses), hold a courtesy turn
/// straight after a movement that ends in one ([_endsInCourtesyTurn]), at
/// any depth: `right and left through, courtesy turn` names the through's
/// own turn, not a second one, so read as two steps it would dance the turn
/// twice (#2966). Such a line is kept as text, as contra's grammar keeps a
/// chain that names its courtesy turn.
///
/// Only steps danced in turn count: a step of a `sequence` and the next, the
/// last step of a nested `sequence` and the step after it. The sides of a
/// `meanwhile` are danced at once (`1s right and left through as 2s courtesy
/// turn`), so each side is checked on its own and never against another.
bool ecdCourtesyTurnRepeats(List<Figure> steps) {
  for (var i = 1; i < steps.length; i++) {
    if (_endsInCourtesyTurnStep(steps[i - 1]) &&
        _startsWithCourtesyTurn(steps[i])) {
      return true;
    }
  }
  for (final step in steps) {
    if (step.move == sequenceMove) {
      if (ecdCourtesyTurnRepeats(step.subFigures)) return true;
    } else if (step.move == meanwhileMove) {
      if (step.subFigures.any((side) => ecdCourtesyTurnRepeats([side]))) {
        return true;
      }
    }
  }
  return false;
}

/// Whether [steps], figures danced one after another as
/// [ecdCourtesyTurnRepeats] takes them, name one figure twice, so that
/// reading each would dance it twice: the line is kept as text instead.
bool ecdStepsRepeat(List<Figure> steps) =>
    ecdCourtesyTurnRepeats(steps) || _namedFigureRepeats(steps);

/// Whether [steps] hold a hole-in-the-wall or a draw (#2967) beside a figure
/// that only names part of it again, on either side of it.
///
/// - A hole-in-the-wall is a pass through or a cross, and a turn alone
///   (`cross, hole in the wall`, `hole in the wall. Turn alone.`).
/// - A draw is a poussette, so a poussette naming no one else is that one
///   (`half poussette, 1s draw 2s`).
///
/// Only where the second figure names no dancers, or the same ones: `1s
/// cross, 2s hole in the wall` is two figures.
bool _namedFigureRepeats(List<Figure> steps) {
  final flat = _inTurn(steps).toList();
  for (var i = 1; i < flat.length; i++) {
    if (_namesAgain(flat[i - 1], flat[i]) ||
        _namesAgain(flat[i], flat[i - 1])) {
      return true;
    }
  }
  return flat.any(
    (step) =>
        step.move == meanwhileMove &&
        step.subFigures.any((side) => _namedFigureRepeats([side])),
  );
}

/// [steps] with every `sequence` opened.
Iterable<Figure> _inTurn(List<Figure> steps) sync* {
  for (final step in steps) {
    if (step.move == sequenceMove) {
      yield* _inTurn(step.subFigures);
    } else {
      yield step;
    }
  }
}

/// Whether [other] names again what [named], a hole-in-the-wall or a draw,
/// already is ([_namedFigureRepeats]).
bool _namesAgain(Figure named, Figure other) {
  final Figure core;
  if (named.move == modifierMove && named.containerTitle == _holeTitle) {
    const parts = {'ecd_cross', 'ecd_pass_through', 'ecd_turn_alone'};
    if (!parts.contains(other.move)) return false;
    core = named.subFigures.first;
  } else {
    if (named.move != 'ecd_poussette' ||
        named.params['style'] != 'draw' ||
        named.params['whom'] == null ||
        other.move != 'ecd_poussette' ||
        other.params['whom'] != null ||
        other.params['style'] == 'push') {
      return false;
    }
    core = named;
  }
  final mine = core.params['who'];
  final theirs = other.params['who'];
  return mine == null || theirs == null || '$mine' == '$theirs';
}

bool _endsInCourtesyTurnStep(Figure step) => step.move == sequenceMove
    ? step.subFigures.isNotEmpty &&
          _endsInCourtesyTurnStep(step.subFigures.last)
    : _endsInCourtesyTurn.contains(step.move);

bool _startsWithCourtesyTurn(Figure step) => step.move == sequenceMove
    ? step.subFigures.isNotEmpty &&
          _startsWithCourtesyTurn(step.subFigures.first)
    : step.move == 'ecd_courtesy_turn';

/// [read] with a group-wide destination ([groupWideDestinations]: everyone
/// improper or proper, or a set shape) that its last step took moved onto
/// the `meanwhile` or `sequence` it ends, where it belongs to the whole
/// group (ECD taxonomy v2, #2875). The maintainer ruled on 13 December 2026
/// that both containers take it. A last step inside a nested `meanwhile` or
/// `sequence` gives it to the outermost one. A `modifier` is left as it is:
/// its core carries the destination (ADR-006 §6.4), and its last child is a
/// modifier of that core. Any other destination stays on its step: `place`
/// and the numbered places are that step's own path (§5.4).
///
/// Run after the whole line is read, so a double figure eight's closing
/// ending (`…to start, ending improper`) has already gone to the figure
/// eight.
Figure _withGroupDestination(Figure read) {
  if (!read.isMeanwhile && !read.isSequence) return read;
  if (read.params.containsKey(containerDestinationParam)) return read;
  final lifted = _liftLastDestination(read);
  if (lifted == null) return read;
  return lifted.figure.copyWith(
    params: {
      ...lifted.figure.params,
      containerDestinationParam: lifted.destination,
    },
  );
}

/// [figure] with the group-wide destination of its last step removed, and
/// that destination; null when its last step has none.
({Figure figure, String destination})? _liftLastDestination(Figure figure) {
  if (figure.isMeanwhile || figure.isSequence) {
    final children = figure.subFigures;
    if (children.isEmpty) return null;
    final last = _liftLastDestination(children.last);
    if (last == null) return null;
    return (
      figure: figure.copyWith(
        params: {
          ...figure.params,
          'figures': List<Figure>.unmodifiable([
            ...children.take(children.length - 1),
            last.figure,
          ]),
        },
      ),
      destination: last.destination,
    );
  }
  if (figure.isContainer) return null;
  final destination = figure.params['destination'];
  if (destination is! String || !groupWideDestinations.contains(destination)) {
    return null;
  }
  return (
    figure: figure.copyWith(params: {...figure.params}..remove('destination')),
    destination: destination,
  );
}

/// [recognizeEcdLine], reading a double figure eight's closing `to start`
/// only while [foldStart]: the line without it is read once, with
/// [foldStart] off, so a line of many `to start`s costs two readings, not
/// one per `to start`.
Figure? _recognizeEcdLine(
  String scrubbed, {
  required int beats,
  required int? ringDancers,
  bool foldStart = true,
}) {
  try {
    if (scrubbed.length > maxEcdLineLength) return null;
    final toStart = foldStart && _doubleEight.hasMatch(scrubbed)
        ? _closingToStart(scrubbed)
        : null;
    if (toStart != null) {
      final after = scrubbed.substring(toStart.end);
      final read = _recognizeEcdLine(
        scrubbed.substring(0, toStart.start) + after,
        beats: beats,
        ringDancers: ringDancers,
        foldStart: false,
      );
      final folded = read == null
          ? null
          : _withFigureEightStart(
              read,
              beats,
              ending: after.trimLeft().startsWith(','),
            );
      if (folded != null) return folded;
    }
    final lexed = _lex(_withGoBelowAside(scrubbed));
    if (lexed == null || lexed.tokens.isEmpty) return null;
    final asideSides = {
      for (final aside in lexed.notes)
        for (final m in _sideWord.allMatches(aside)) m[0]!.toLowerCase(),
    };
    // A reading the containers refuse (nested too deep) throws: it is no
    // reading, and the other way is still tried.
    Figure? readSplit({required bool keepStops}) {
      try {
        return _readSentences(
          _sentences(lexed.tokens, keepStops: keepStops),
          beats < 0 ? 0 : beats,
          ringDancers: ringDancers,
          asideSides: asideSides,
          clauses: splitTopLevel(scrubbed, ';'),
        );
      } catch (e, st) {
        // The containers' own refusal ([isContainerRefusal]) is a miss, not a
        // recognizer bug, so it is not rethrown; any other Error is (#2998).
        if (!isContainerRefusal(e)) rethrowRecognizerError(e, st);
        return null;
      }
    }

    // When the sentences do not each read, the line is read with its stops
    // ignored, as it was before stops ended sentences, so a line that reads
    // so (`partners set. Then turn single`, `1s turn R. Hand`) still does.
    // Where each stop stood is kept, as a divider for
    // [_foldFigureEightLead].
    final figure =
        readSplit(keepStops: false) ??
        (lexed.tokens.contains(_sentenceBreak)
            ? readSplit(keepStops: true)
            : null);
    if (figure == null) return null;
    final read = _withPassList(figure, lexed.notes);
    if (read.asides.isEmpty) return read.figure;
    var note = read.figure.note;
    for (final aside in read.asides) {
      note = combineFigureNotes(note, aside);
    }
    return read.figure.copyWith(note: note);
  } catch (e, st) {
    rethrowRecognizerError(e, st);
    return null;
  }
}

/// A `to start` in a line ([_closingToStart]).
final RegExp _toStart = RegExp(r'\s+to\s+start\b', caseSensitive: false);

/// What may follow the `to start` that closes who crosses and who casts: the
/// end of the line, a comma (the figure's ending, "…to start, back to
/// place") or a bracketed aside.
final RegExp _afterToStart = RegExp(r'^\s*(?:[,(\[]|$)');

/// "double figure eight", "double figure 8", "double fig 8" and the like: a
/// line without one has no `to start` to fold ([_withFigureEightStart]).
final RegExp _doubleEight = RegExp(
  r'\bdouble\s+fig(?:ure)?\.?\s+(?:of\s+)?(?:8|eight)\b',
  caseSensitive: false,
);

/// The last `to start` in [line], when it closes who crosses and who casts
/// in a double figure eight's display, "double figure eight, 1s cross and 2s
/// cast to start" (#2863): followed by nothing, a comma or a bracketed
/// aside ([_afterToStart]). Null otherwise.
RegExpMatch? _closingToStart(String line) {
  RegExpMatch? last;
  for (final m in _toStart.allMatches(line)) {
    last = m;
  }
  if (last == null || !_afterToStart.hasMatch(line.substring(last.end))) {
    return null;
  }
  return last;
}

/// [read], the line before its closing `to start` ([_closingToStart]), as one
/// double figure eight naming who crosses and who casts to start (#2863), or
/// null when it is not one: a sequence of a double figure eight then a cross,
/// a cast, or a cross and a cast, in either order, each of a single named
/// group and nothing else. [beats] is the line's count, as
/// [recognizeEcdLine] was given it. With [ending], the line went on after
/// `to start` with a comma, and the ending it read onto the last cross or
/// cast (`…to start, back to place`) is the figure eight's.
///
/// A cross and a cast said before the figure eight are
/// [_foldFigureEightLead]'s.
Figure? _withFigureEightStart(Figure read, int beats, {bool ending = false}) {
  if (read.move != sequenceMove) return null;
  final steps = read.subFigures;
  if (steps.length < 2 || steps.length > 3) return null;
  final eight = steps.first;
  if (eight.move != ecdFigureEightMoveId ||
      eight.params['double'] != true ||
      eight.note != null ||
      eight.params.keys.any(ecdFigureEightStartParams.contains)) {
    return null;
  }
  final params = {...eight.params};
  for (final (i, step) in steps.skip(1).indexed) {
    var stepParams = step.params;
    final destination = stepParams['destination'];
    if (ending && i == steps.length - 2 && destination != null) {
      // The destination moves with the dancers or words a `placeOf` or
      // `custom` one names (ECD v2, #2860).
      const moved = {
        'destination',
        ecdDestinationOfParam,
        ecdDestinationTextParam,
      };
      if (params.keys.any(moved.contains)) return null;
      stepParams = {...stepParams};
      for (final k in moved) {
        if (stepParams.containsKey(k)) params[k] = stepParams.remove(k);
      }
    }
    final key = switch (step.move) {
      'ecd_cross' => ecdFigureEightCrossesParam,
      'ecd_cast' => ecdFigureEightCastsParam,
      _ => null,
    };
    final who = stepParams['who'];
    if (key == null ||
        params.containsKey(key) ||
        step.note != null ||
        stepParams.length != 1 ||
        who is! List ||
        who.length != 1 ||
        !_figureEightStartGroups.contains(who.single)) {
      return null;
    }
    params[key] = who.single;
  }
  // One couple cannot both cross and cast to start.
  if (params[ecdFigureEightCrossesParam] != null &&
      params[ecdFigureEightCrossesParam] == params[ecdFigureEightCastsParam]) {
    return null;
  }
  if (beats > 0) params['beats'] = beats;
  final figure = eight.copyWith(params: params, note: read.note);
  final invalid = ecdTaxonomy
      .validateFigure(figure)
      .any((i) => i.severity == ValidationSeverity.error);
  return invalid ? null : figure;
}

/// The figure [sentences] read as, or null when one does not read. One
/// sentence is read as a line always was. Several (`Partners set. Turn single
/// right.`, `circle left; star right`) are one `sequence` under the line's
/// count [beats], in order, as steps joined by `then` are (§5.4), with a
/// sentence's own sequence opened into it; a sentence is read on its own, so
/// a later one takes no dancers from an earlier one. A line of more steps than
/// a sequence holds ([kMaxSequenceFigures]) is not read. Where the sentences
/// are the line's `;` [clauses], one that is only a facing is the facing of
/// the figure before it ([foldEcdFacings]).
Figure? _readSentences(
  List<_Sentence> sentences,
  int beats, {
  required int? ringDancers,
  required Set<String> asideSides,
  required List<String> clauses,
}) {
  _Reader reader(_Sentence sentence) => _Reader(
    sentence.tokens,
    ringDancers: ringDancers,
    asideSides: asideSides,
    stops: sentence.stops,
  );
  if (sentences.length == 1) return reader(sentences.single).readLine(beats);
  final reads = <Figure>[];
  for (final sentence in sentences) {
    final read = reader(sentence).readLine(0);
    if (read == null) return null;
    reads.add(read);
  }
  final figures = <Figure>[];
  for (final read in foldEcdFacings(reads, clauses)) {
    if (read.move == sequenceMove) {
      figures.addAll(read.subFigures);
    } else {
      figures.add(read);
    }
  }
  if (figures.length == 1) {
    return beats > 0 ? _withSpan(figures.single, beats) : figures.single;
  }
  if (figures.length > _maxSteps) return null;
  final span = beats > 0 ? beats : figures.map(_beatsOf).fold(0, _sum);
  if (!_beatsInRange(span)) return null;
  return Figure.sequence(figures: figures, beats: span);
}

/// [figures], read one for each of a line's `;` [clauses], with a clause that
/// is only a facing ([_isFacingOnly]) made the end facing of the figure
/// before it, or that figure's note where it holds no end facing or states
/// one: `fall back; face down` is one fall back that ends facing down, as
/// `fall back and face down` is, and `go forward; face partner` is noted
/// "face partner" (maintainer decision, 25 December 2026). A facing that names
/// its own dancers (`; all face up`), or has a count or an aside of its own
/// (`; face P2 (form two circles)`), stays a step, as does one after a
/// sequence.
List<Figure> foldEcdFacings(List<Figure> figures, List<String> clauses) {
  if (figures.length != clauses.length) return figures;
  final out = <Figure>[];
  for (final (i, figure) in figures.indexed) {
    // The line read whole has lifted its asides off its figures by now.
    if (out.isEmpty ||
        out.last.isSequence ||
        !_isFacingOnly(figure) ||
        _bracketGroup.hasMatch(clauses[i])) {
      out.add(figure);
      continue;
    }
    final before = out.last;
    final facing = {...figure.params}..remove('beats');
    final ending = before.copyWith(params: {...before.params, ...facing});
    final holds =
        !before.params.containsKey('endFacing') &&
        !ecdTaxonomy
            .validateFigure(ending)
            .any((issue) => issue.severity == ValidationSeverity.error);
    out.last = holds
        ? ending
        : before.copyWith(note: combineFigureNotes(before.note, clauses[i]));
  }
  return out;
}

/// Whether [figure] is a `face` figure that names no dancers of its own and
/// has no count ([foldEcdFacings]).
bool _isFacingOnly(Figure figure) =>
    figure.move == 'ecd_face' &&
    !figure.params.containsKey('who') &&
    figure.beats == 0;

// ---------------------------------------------------------------------------
// Lexing.

final RegExp _bracketGroup = RegExp(r'\(([^()\[\]]*)\)|\[([^()\[\]]*)\]');
final RegExp _innerHyphen = RegExp(r'(?<=\w)[-‐‑](?=\w)');
final RegExp _comma = RegExp(r',');
final RegExp _spaceRun = RegExp(r'\s+');
final RegExp _edgeStops = RegExp(r'^[.!]+|[.!]+$');

/// A bracket left after [_bracketGroup] lifted the asides out: an unbalanced
/// one ([_lex]).
final RegExp _strayBracket = RegExp(r'[()\[\]{}]');

/// A word the grammar reads: letters, digits, `/`, `.` and `'` ([_lex]).
final RegExp _lexWord = RegExp(r"^[a-z0-9/.']+$");

/// A word that ends a sentence: one ending in a stop (`set.`, `left!`).
final RegExp _sentenceStop = RegExp(r'[.!]$');

/// `;`, which ends a clause wherever it stands ([_lex]). A `:` is not one:
/// callers write it after a name or a heading (`Chorus: circle left`,
/// `Setting step: set right and left`), which says what the words after it
/// are, not a figure before them, so a line with one is not read.
final RegExp _clauseStop = RegExp(';');

/// The token [_lex] puts where one sentence ends and the next begins (`. `,
/// `! `).
const String _sentenceBreak = '.';

/// The token [_lex] puts where a `;` clause ends.
const String _clauseBreak = ';';

bool _isBreak(String token) => token == _sentenceBreak || token == _clauseBreak;

/// Abbreviations the grammar reads (`fig. 8`, `R. hand`, `ptr.`): a stop after
/// one ends the sentence only when the next word starts with a capital
/// letter (`Turn P. Set`), so `half fig. 8` keeps reading as one figure.
const Set<String> _abbreviations = {
  'fig',
  'r',
  'l',
  'p',
  'n',
  'm',
  'w',
  'ptr',
  'ptnr',
  'nbr',
  'cpl',
  'cpls',
  'rh',
  'lh',
  'cw',
  'ccw',
  'acw',
};

/// [text] as lowercase tokens, with each bracketed aside lifted out as a note,
/// or null when the text holds something the grammar never reads: an
/// unbalanced bracket, or punctuation other than a comma, a stop or a `;`. A
/// stop between sentences and a `;` become one [_sentenceBreak] token; one at
/// either end states nothing.
({List<String> tokens, List<String> notes})? _lex(String text) {
  final notes = <String>[];
  var body = text.replaceAllMapped(_bracketGroup, (m) {
    final inner = (m.group(1) ?? m.group(2) ?? '').trim();
    if (inner.isNotEmpty) notes.add(inner);
    return ' ';
  });
  if (_strayBracket.hasMatch(body)) return null;
  // Case is kept until each word is read: a capital after an abbreviation's
  // stop starts a sentence ([_abbreviations]).
  body = body
      .replaceAll('½', ' 1/2 ')
      .replaceAll('¼', ' 1/4 ')
      .replaceAll('¾', ' 3/4 ')
      .replaceAll('&', ' and ')
      .replaceAll('+', ' and ')
      .replaceAll('’', "'")
      .replaceAll(_innerHyphen, ' ')
      .replaceAll(_comma, ' , ')
      .replaceAllMapped(_clauseStop, (_) => ' $_clauseBreak ');
  final raws = [
    for (final raw in body.split(_spaceRun))
      if (raw.isNotEmpty) raw,
  ];
  final tokens = <String>[];
  for (final (i, raw) in raws.indexed) {
    if (raw == ',' || _isBreak(raw)) {
      tokens.add(raw);
      continue;
    }
    final word = raw.toLowerCase().replaceAll(_edgeStops, '');
    final stops = _sentenceStop.hasMatch(raw);
    if (word.isNotEmpty) {
      // A word with punctuation the grammar does not read (a dash between
      // words, a quote) keeps the line out.
      if (!_lexWord.hasMatch(word)) return null;
      tokens.add(word);
    }
    if (!stops) continue;
    final next = i + 1 < raws.length ? raws[i + 1] : null;
    final capital = next == null || next[0] != next[0].toLowerCase();
    if (word.isEmpty || !_abbreviations.contains(word) || capital) {
      tokens.add(_sentenceBreak);
    }
  }
  // A break beside another is one (a `;` over a stop); a comma or a break at
  // either end states nothing. A comma beside a break is kept, so a sentence
  // that opens or ends with one does not read on its own.
  final out = <String>[];
  for (final token in tokens) {
    if (_isBreak(token) && out.isNotEmpty && _isBreak(out.last)) {
      if (token == _clauseBreak) out.last = _clauseBreak;
      continue;
    }
    out.add(token);
  }
  bool edge(String t) => t == ',' || _isBreak(t);
  while (out.isNotEmpty && edge(out.first)) {
    out.removeAt(0);
  }
  while (out.isNotEmpty && edge(out.last)) {
    out.removeLast();
  }
  return (tokens: out, notes: notes);
}

/// A sentence's or clause's tokens, and where in them a break was dropped
/// ([_sentences]).
typedef _Sentence = ({List<String> tokens, Set<int> stops});

/// [tokens] split at each break ([_isBreak]): one list per sentence or
/// clause. With [keepStops], a stop does not split: like a break dropped
/// when two sentences are kept together, it is recorded in `stops` as the
/// index of the token after it, so a reading of the joined words still
/// knows a stop stood there ([_foldFigureEightLead]).
///
/// A sentence that opens with `as` or `while` and holds no comma (`Role1s
/// forward a double. While role2s fall back a double.`) is the other side of
/// the sentence before it, so it stays with it. One with a comma (`As 1s
/// cast, 2s lead up`) is a meanwhile of its own ([_Reader.readLine]).
List<_Sentence> _sentences(List<String> tokens, {bool keepStops = false}) {
  _Sentence empty() => (tokens: <String>[], stops: <int>{});
  final out = [empty()];
  for (final token in tokens) {
    if (keepStops && token == _sentenceBreak) {
      out.last.stops.add(out.last.tokens.length);
    } else if (_isBreak(token)) {
      out.add(empty());
    } else {
      out.last.tokens.add(token);
    }
  }
  for (var i = out.length - 1; i > 0; i--) {
    final sentence = out[i].tokens;
    if ((sentence.first == 'as' || sentence.first == 'while') &&
        !sentence.contains(',')) {
      final before = out[i - 1];
      final after = out.removeAt(i);
      final offset = before.tokens.length;
      before.stops
        ..add(offset)
        ..addAll([for (final stop in after.stops) stop + offset]);
      before.tokens.addAll(after.tokens);
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Vocabulary.

/// Ordinals as callers write them, to the couple number.
const Map<String, int> _ordinals = {
  '1st': 1,
  'first': 1,
  '2nd': 2,
  'second': 2,
  '3rd': 3,
  'third': 3,
  '4th': 4,
  'fourth': 4,
  '5th': 5,
  'fifth': 5,
};

/// Small counts, as words or digits.
const Map<String, int> _counts = {
  '1': 1,
  'one': 1,
  '2': 2,
  'two': 2,
  '3': 3,
  'three': 3,
  '4': 4,
  'four': 4,
  '5': 5,
  'five': 5,
  '6': 6,
  'six': 6,
  '7': 7,
  'seven': 7,
  '8': 8,
  'eight': 8,
  '9': 9,
  'nine': 9,
  '10': 10,
  'ten': 10,
};

const List<String> _coupleTokens = ['ones', 'twos', 'threes', 'fours', 'fives'];

/// A Caller's Box numbered dancer's code in [dancerWords]: a series letter
/// and a number (`n2`, `p3`, `s1`, `s-1`). The couple codes (`m1`, `w2`) are
/// read by [_Reader.dancerAt], and the bare `n` and `p` are listed in
/// [_dancerPhrases].
final RegExp _tcbCode = RegExp(r'^[nps]-?\d$');

/// The Caller's Box's numbered dancers (`N2`, `P2`, `S2`, #2981), to the
/// selector each names, read as the contra reader reads them: they are the
/// keys of [dancerWords] itself, so the two readers cannot disagree about
/// which codes name which dancers. A code whose selector is not one of ECD's
/// is left out, so `N5` does not read as a dancer: it is `fifthNeighbors`,
/// which ECD does not offer (the maintainer's ruling, 13 December 2026). As
/// the owner of a place, `N5's place` is still the custom destination it
/// read as before ([_Reader.takeCustomPlace]).
///
/// The lexer reads a hyphen between word characters as a space
/// ([_innerHyphen]), so `S-1` arrives as the two words `s 1`.
final Map<String, String> _tcbCodePhrases = {
  for (final MapEntry(key: code, value: selector) in dancerWords.entries)
    if (_tcbCode.hasMatch(code) && ecdSelectors.contains(selector))
      code.replaceAll('-', ' '): selector,
};

/// The words a numbered dancer's code may be followed by, which say what the
/// code already does: `N2 neighbor`, `P2 partner`, `S2 shadow`, as The
/// Caller's Box writes them. By the first letter of the code, as contra's
/// reader takes them (`_takeDancer`).
const Map<String, Set<String>> _codeNouns = {
  'n': {'neighbor', 'neighbors'},
  'p': {'partner', 'partners'},
  's': {'shadow', 'shadows'},
};

/// The codes that take the word [_codeNouns] gives: the numbered codes only.
/// The bare `P` and `N` do not (`P partners swing` stays custom). A call of
/// this reader's own: contra's reader lets the bare `P` take it, but the
/// maintainer's ruling named the numbered codes.
final Set<String> _nounTakingCodes = _tcbCodePhrases.keys.toSet();

/// The first words of [_tcbCodePhrases]: `n2`, and `s` for `S-1`.
final Set<String> _codeFirstWords = {
  for (final phrase in _tcbCodePhrases.keys) phrase.split(' ').first,
};

/// One- and two-word dancer phrases, to the ECD selector each names
/// (ADR-006 §6.2). Longer phrases are tried first. Couples by number and
/// singles (`1st role2`) are read by [_Reader.dancerAt] rather than listed;
/// the neighbour series (`prev`, `next`, `second`, `third`, `fourth`
/// neighbors) is listed here, and so are The Caller's Box's numbered dancers
/// ([_tcbCodePhrases]).
final Map<String, String> _dancerPhrases = {
  ..._tcbCodePhrases,
  'all': 'everyone',
  'everyone': 'everyone',
  'everybody': 'everyone',
  'all dancers': 'everyone',
  'partners': 'partners',
  'partner': 'partners',
  'your partner': 'partners',
  'ptnr': 'partners',
  'ptnrs': 'partners',
  'ptr': 'partners',
  'ptrs': 'partners',
  // `P` and `N` are callers' shorthand for partner and neighbour ("Pass P by
  // L"), as the contra grammar reads them.
  'p': 'partners',
  'ps': 'partners',
  'neighbors': 'neighbors',
  'neighbor': 'neighbors',
  'neighbours': 'neighbors',
  'neighbour': 'neighbors',
  'your neighbor': 'neighbors',
  'your neighbour': 'neighbors',
  'nbr': 'neighbors',
  'nbrs': 'neighbors',
  'n': 'neighbors',
  'ns': 'neighbors',
  'corners': 'corners',
  'corner': 'corners',
  'your corner': 'corners',
  'long corners': 'longCorners',
  'first corners': 'firstCorners',
  'first corner': 'firstCorners',
  '1st corners': 'firstCorners',
  '1st corner': 'firstCorners',
  'second corners': 'secondCorners',
  'second corner': 'secondCorners',
  '2nd corners': 'secondCorners',
  '2nd corner': 'secondCorners',
  'first diagonals': 'firstDiagonals',
  'first diagonal': 'firstDiagonals',
  '1st diagonals': 'firstDiagonals',
  '1st diagonal': 'firstDiagonals',
  'second diagonals': 'secondDiagonals',
  'second diagonal': 'secondDiagonals',
  '2nd diagonals': 'secondDiagonals',
  '2nd diagonal': 'secondDiagonals',
  'shadows': 'shadows',
  'shadow': 'shadows',
  'second shadows': 'secondShadows',
  'second shadow': 'secondShadows',
  'same roles': 'sameRoles',
  'role1s': 'role1s',
  'role1': 'role1s',
  'role2s': 'role2s',
  'role2': 'role2s',
  // `M` and `W`, callers' shorthand for men and women, which the scrub reads
  // as `role1` and `role2` when written out ([scrubFigureText]).
  'm': 'role1s',
  'w': 'role2s',
  'top couple': 'top',
  'top': 'top',
  'bottom couple': 'bottom',
  'bottom': 'bottom',
  'ends': 'ends',
  'end couples': 'ends',
  'middles': 'middles',
  'middle couple': 'middles',
  'middle couples': 'middles',
  'centers': 'centers',
  'centres': 'centers',
  'actives': 'actives',
  'active couples': 'actives',
  'active couple': 'actives',
  'couples': 'couples',
  'side couples': 'sideCouples',
  // ECD taxonomy v2 (#2864). Plural only, as `side couples` is: each names
  // two couples. A bare `sides` is not read: in a longways set "the sides"
  // are as likely the side lines ("set to the sides"), and the issue asked
  // only for the heads.
  'heads': 'headCouples',
  'head couples': 'headCouples',
  // `head men`, `side ladies`: the scrub has made the role words `role1s`
  // and `role2s` by now ([scrubFigureText]).
  'head role1s': 'headRole1s',
  'head role2s': 'headRole2s',
  'side role1s': 'sideRole1s',
  'side role2s': 'sideRole2s',
  // `head man`, `side lady`: a singular names them all, as a bare `role1`
  // does above.
  'head role1': 'headRole1s',
  'head role2': 'headRole2s',
  'side role1': 'sideRole1s',
  'side role2': 'sideRole2s',
  // The role words "leads" and "follows". The scrub leaves them as written,
  // because they are as often the verbs (`canonicalizeText` reads them as
  // roles only for the Leads/Follows role words); they are read here only
  // where a dancer is. Plural only: a singular `lead` or `follow` there is
  // the verb (`Lead down the middle`).
  'leads': 'role1s',
  'follows': 'role2s',
  'head leads': 'headRole1s',
  'head follows': 'headRole2s',
  'side leads': 'sideRole1s',
  'side follows': 'sideRole2s',
  // ECD taxonomy v3: the end and middle dancers by role, in the same words.
  // `end` is also a verb, so after an earlier step [_Reader.dancerAt] reads it
  // only with a movement after it.
  for (final place in const ['end', 'middle'])
    for (final (words, role) in const [
      (['role1s', 'role1', 'leads'], 'Role1s'),
      (['role2s', 'role2', 'follows'], 'Role2s'),
    ])
      for (final word in words) '$place $word': '$place$role',
  'left file': 'leftFile',
  'right file': 'rightFile',
  // `L-file`, `R-file`: the hyphen is a space by now ([_lex]).
  'l file': 'leftFile',
  'r file': 'rightFile',
  'prev neighbors': 'prevNeighbors',
  'previous neighbors': 'prevNeighbors',
  'next neighbors': 'nextNeighbors',
  'next neighbor': 'nextNeighbors',
  // The display names the set so (`second neighbor set`), and reads back.
  'second neighbors': 'nextNeighbors',
  'second neighbor': 'nextNeighbors',
  'third neighbors': 'thirdNeighbors',
  'fourth neighbors': 'fourthNeighbors',
  'prev partners': 'prevPartners',
  'next partners': 'nextPartners',
  // The display names them so, and a `placeOf` reads them back (ECD v2).
  'third partners': 'thirdPartners',
  'fourth partners': 'fourthPartners',
  'fifth partners': 'fifthPartners',
};

/// Where a stated destination is written (ADR-006 §6.4). Longer phrases are
/// tried first.
final Map<String, String> _destinationPhrases = {
  'back to place': 'place',
  'back to places': 'place',
  'back to your place': 'place',
  'to your place': 'place',
  'to your places': 'place',
  'to your own place': 'place',
  'to your own places': 'place',
  'back to your own place': 'place',
  'back to your own places': 'place',
  'to own place': 'place',
  'to own places': 'place',
  'to their own places': 'place',
  'to same places': 'place',
  'to place': 'place',
  'to places': 'place',
  'into place': 'place',
  'home': 'place',
  'back home': 'place',
  'to progressed place': 'progressedPlace',
  'to progressed places': 'progressedPlace',
  'to your progressed place': 'progressedPlace',
  'to progressed position': 'progressedPlace',
  'into progressed place': 'progressedPlace',
  'into progressed places': 'progressedPlace',
  'progressed': 'progressedPlace',
  'to original places': 'originalPlaces',
  'to original place': 'originalPlaces',
  'all home': 'originalPlaces',
  "to partner's place": 'partnersPlace',
  "into partner's place": 'partnersPlace',
  "to neighbor's place": 'neighborsPlace',
  "into neighbor's place": 'neighborsPlace',
  "to neighbour's place": 'neighborsPlace',
  "to diagonal's place": 'diagonalsPlace',
  'all improper': 'allImproper',
  'ending improper': 'allImproper',
  'to end improper': 'allImproper',
  'end improper': 'allImproper',
  'all proper': 'allProper',
  'ending proper': 'allProper',
  // The ends of the set, values only a cast takes (ADR-006 §9.4); a lead reads
  // them first, as words ([_Reader.takeEndOfSet]). "The top"
  // is never a dancer phrase, so no other movement's line reads differently;
  // a bare `to top`/`to bottom` reaches a cast as dancers instead.
  'to the top': 'top',
  'to the bottom': 'bottom',
  'to end proper': 'allProper',
  'end proper': 'allProper',
  // Set shapes (ECD v2, #2860). A line of four's facing is the movement's
  // `endFacing` (`into a line of four facing up`).
  for (final lead in const ['into', 'to', 'ending in', 'finishing in'])
    for (final MapEntry(key: shape, value: value) in _shapePhrases.entries)
      '$lead $shape': value,
  for (final MapEntry(key: word, value: n) in _ordinals.entries)
    if (n <= 5) ...{
      'to $word place': _placeName(n),
      'into $word place': _placeName(n),
      'to $word position': _placeName(n),
    },
  // `finishing in same places`, `ending in original places`: the places
  // above after words that say the movement ends there. (`back to` is not
  // added: after a lead or a cast, `back` is the movement's `where`.)
  for (final lead in const [
    'finishing in',
    'finish in',
    'ending in',
    'end in',
    'ends in',
    'to end in',
    'to finish in',
  ])
    for (final MapEntry(key: place, value: value) in _endPlaces.entries)
      '$lead $place': value,
};

/// The words that end a place a line names (`to the middle place`).
const Set<String> _placeNouns = {'place', 'places', 'position', 'positions'};

/// The set shapes a movement may end in (ADR-006 §6.4, ECD v2): only these
/// four, by the maintainer's ruling of 11 December 2026.
const Map<String, String> _shapePhrases = {
  'a line of four': 'lineOfFour',
  'a line of 4': 'lineOfFour',
  'line of four': 'lineOfFour',
  'line of 4': 'lineOfFour',
  'lines of four': 'lineOfFour',
  'lines of 4': 'lineOfFour',
  'a square': 'square',
  'a square set': 'square',
  'square formation': 'square',
  'a diamond': 'diamond',
  'diamond formation': 'diamond',
  'a becket': 'becket',
  'becket formation': 'becket',
  'a becket formation': 'becket',
};

/// The places a movement may end in, as [_destinationPhrases] reads them
/// after `finishing in`. `same places` and `own places` are where
/// the dancers began: `place`.
final Map<String, String> _endPlaces = {
  'place': 'place',
  'places': 'place',
  'same place': 'place',
  'same places': 'place',
  'own place': 'place',
  'own places': 'place',
  'their own places': 'place',
  'original place': 'originalPlaces',
  'original places': 'originalPlaces',
  'progressed place': 'progressedPlace',
  'progressed places': 'progressedPlace',
  "partner's place": 'partnersPlace',
  "neighbor's place": 'neighborsPlace',
  "neighbour's place": 'neighborsPlace',
  for (final MapEntry(key: word, value: n) in _ordinals.entries)
    if (n <= 5) '$word place': _placeName(n),
};

String _placeName(int n) => const [
  'firstPlace',
  'secondPlace',
  'thirdPlace',
  'fourthPlace',
  'fifthPlace',
  'sixthPlace',
][n - 1];

/// Amounts of a turn or a figure, as fractions of a whole one. Longer
/// phrases are tried first.
final Map<String, double> _amountPhrases = {
  'a quarter': 0.25,
  'quarter': 0.25,
  '1/4': 0.25,
  'quarter way': 0.25,
  '1/4 way': 0.25,
  'half': 0.5,
  'a half': 0.5,
  'halfway': 0.5,
  'half way': 0.5,
  '1/2': 0.5,
  '1/2 way': 0.5,
  'three quarters': 0.75,
  'three quarter': 0.75,
  '3/4': 0.75,
  '3/4 way': 0.75,
  'once': 1,
  'once round': 1,
  'once around': 1,
  'one full turn': 1,
  'all the way': 1,
  'all the way round': 1,
  'all the way around': 1,
  'full': 1,
  'whole': 1,
  '1x': 1,
  'one and a half': 1.5,
  'once and a half': 1.5,
  '1 and a half': 1.5,
  '1 1/2': 1.5,
  '1 and 1/2': 1.5,
  '1.5': 1.5,
  '1.5x': 1.5,
  '1 1/4': 1.25,
  '1 and 1/4': 1.25,
  'one and a quarter': 1.25,
  '1 3/4': 1.75,
  '1 and 3/4': 1.75,
  'one and three quarters': 1.75,
  'twice': 2,
  'twice round': 2,
  'twice around': 2,
  '2x': 2,
};

/// The movements a bare number after is how many times round
/// ([_Reader.takeTimesRound]).
const Set<String> _turns = {'arm_turn', 'shoulder_round', 'turn'};

/// Side words: a bare `right` or `left`, whose parameter depends on the
/// movement ([_MoveRule.side]).
const Map<String, String> _sideWords = {
  'right': 'right',
  'r': 'right',
  'left': 'left',
  'l': 'left',
};

const Map<String, String> _spinPhrases = {
  'clockwise': 'clockwise',
  'cw': 'clockwise',
  'counterclockwise': 'counterclockwise',
  'counter clockwise': 'counterclockwise',
  'anticlockwise': 'counterclockwise',
  'anti clockwise': 'counterclockwise',
  'ccw': 'counterclockwise',
  'acw': 'counterclockwise',
};

const Map<String, String> _wherePhrases = {
  'up': 'up',
  'up the set': 'up',
  'up the hall': 'up',
  'down': 'down',
  'down the set': 'down',
  'down the hall': 'down',
  'forward': 'forward',
  'forwards': 'forward',
  'advancing': 'forward',
  'moving forward': 'forward',
  'across': 'across',
  'across the set': 'across',
  'along': 'along',
  'along the set': 'along',
  'along the line': 'along',
  'diagonally': 'diagonally',
  'on the diagonal': 'diagonally',
  'back': 'back',
  'out': 'out',
  'to the middle': 'toTheMiddle',
  'into the middle': 'toTheMiddle',
  'off': 'off',
  'around': 'around',
  'round': 'around',
};

const Map<String, String> _facingWords = {
  'up': 'up',
  'down': 'down',
  'in': 'in',
  'out': 'out',
};

const Map<String, String> _styleWords = {
  'straight': 'straight',
  'sharp': 'swirly',
  'swirly': 'swirly',
  'playford': 'straight',
  'push': 'push',
  'pushing': 'push',
  'draw': 'draw',
  'drawing': 'draw',
  'slipping': 'slipping',
  'skipping': 'skipping',
};

const Set<String> _boundaryWords = {',', 'and', 'then', 'as', 'while'};

/// The movements that read `and back` as their own return (`goBack`). After
/// any other movement, `and back` is a step of its own ([_Reader.readReturn]).
const Set<String> _goesBack = {'forward_and_back', 'galop'};

// ---------------------------------------------------------------------------
// Movements.

/// What one step states, slot by slot, before it is mapped onto a movement's
/// parameters. A slot is set once; a second statement of the same slot makes
/// the step unreadable. Every slot that is set must be read by the movement
/// ([_Bag.take]), or the step is unreadable: no word is dropped.
class _Bag {
  final Map<String, Object> _slots = {};
  final Set<String> _taken = {};

  bool has(String slot) => _slots.containsKey(slot);

  /// [slot]'s value, without reading it.
  Object? peek(String slot) => _slots[slot];

  /// Sets [slot], or returns false when it is set already.
  bool put(String slot, Object value) {
    if (_slots.containsKey(slot)) return false;
    _slots[slot] = value;
    return true;
  }

  T? take<T>(String slot) {
    final value = _slots[slot];
    if (value == null) return null;
    _taken.add(slot);
    return value as T;
  }

  /// Marks [slot] read without using it.
  void drop(String slot) => _taken.add(slot);

  bool get allTaken => _slots.keys.every(_taken.contains);
}

/// The parameter map a movement builds from a step's [_Bag], or null when the
/// step states something the movement cannot hold.
typedef _Build = Map<String, Object?>? Function(_Bag bag, _Context context);

class _Context {
  const _Context({required this.ringDancers});
  final int? ringDancers;
}

class _MoveRule {
  const _MoveRule(this.id, this.build);
  final String id;
  final _Build build;
}

/// The phrases that name a movement, each with the slots the phrase itself
/// states (`up a double` states `where` and `distance`). Matched longest
/// first at the point a step's movement is expected.
typedef _VerbPhrase = ({
  List<String> words,
  String rule,
  Map<String, Object> preset,
});

_VerbPhrase _v(
  String words,
  String rule, [
  Map<String, Object> preset = const {},
]) => (words: words.split(' '), rule: rule, preset: preset);

final List<_VerbPhrase> _verbPhrases = [
  _v('set and link', 'set_and_link'),
  _v('set', 'set'),
  _v('honor', 'honor'),
  _v('honour', 'honor'),
  _v('step and honor', 'honor'),
  _v('step and honour', 'honor'),
  _v('bow', 'honor'),
  _v('clap', 'clap'),
  _v('turn single', 'turn_single'),
  // A loop is a turn single ([_Reader.readLoop], #2967).
  _v('loop', _loopVerb),
  _v('loops', _loopVerb),
  _v('hole in the wall', _holeRule),
  _v('hole in the wall trade', _holeRule),
  _v('hole in the wall pass through', _holeRule),
  _v('pass through hole in the wall', _holeRule),
  _v('hole in the wall cross', _holeCrossRule),
  _v('cross hole in the wall', _holeCrossRule),
  _v('draw', 'draw'),
  _v('draws', 'draw'),
  _v('cloverleaf turn single', 'turn_single', {'cloverleaf': true}),
  _v('turn alone', 'turn_alone'),
  // User-ruled 2026-11-27: turn around is turn alone, in every grammar.
  _v('turn around', 'turn_alone'),
  _v('hand turn', 'turn'),
  _v('turn', 'turn'),
  // `RHT`, `LHT`: a right- or left-hand turn.
  _v('rht', 'turn', {'hand': 'right'}),
  _v('lht', 'turn', {'hand': 'left'}),
  _v('two hand turn', 'turn', {'hand': 'two'}),
  _v('arm turn', 'arm_turn'),
  _v('arm', 'arm_turn'),
  _v('shoulder round', 'shoulder_round'),
  _v('gyre', 'shoulder_round'),
  _v('swing', 'swing'),
  _v('box the gnat', 'box_the_gnat'),
  // ECD v2 (#2964). `wheel around` and `wheel round` are this movement
  // too: the maintainer's ruling of 13 December 2026, recorded in #2964.
  _v('turn as a couple', 'turn_as_couples'),
  _v('turn as couples', 'turn_as_couples'),
  _v('wheel as a couple', 'turn_as_couples'),
  _v('wheel as couples', 'turn_as_couples'),
  _v('couples wheel', 'turn_as_couples'),
  _v('wheel around', 'turn_as_couples'),
  _v('wheel round', 'turn_as_couples'),
  _v('couples wheel around', 'turn_as_couples'),
  _v('couples wheel round', 'turn_as_couples'),
  // ECD v2 (#2965).
  _v('california twirl', 'california_twirl'),
  _v('cal twirl', 'california_twirl'),
  _v('california turn', 'california_twirl'),
  // ECD v2 (#2966). A courtesy turn that ends a right and left through or
  // a chain is that movement's, never a step of its own
  // ([ecdCourtesyTurnRepeats]).
  _v('courtesy turn', 'courtesy_turn'),
  _v('swat the flea', 'swat_the_flea'),
  _v('gate', 'gate'),
  _v('hand cast', 'hand_cast'),
  _v('orbit', 'orbit'),
  _v('mad robin', 'mad_robin'),
  _v('balance', 'balance'),
  _v('balance the ring', 'balance_ring'),
  _v('balance in a ring', 'balance_ring'),
  _v('petronella', 'petronella'),
  _v('petronella turn', 'petronella'),
  _v('circle', 'circle'),
  _v('ring', 'circle'),
  _v('chase', 'circle', {'singleFile': true}),
  _v('slip', 'circle', {'style': 'slipping'}),
  // `hands four`, `hands six`: a circle of that many (`hands four once
  // round`), whose size is held as a ring's (`circle four`, [_ringOf]).
  for (final MapEntry(key: word, value: n) in _counts.entries)
    if (n >= 4 && n.isEven) _v('hands $word', 'circle', {'ringSize': n}),
  // `slip up`, `slip down`: slipping along the set is a galop; `slip left`
  // stays a slipping circle.
  for (final where in const ['up', 'down'])
    _v('slip $where', 'galop', {'where': where}),
  _v('star', 'star'),
  _v('hands across', 'star'),
  _v('hand across', 'star'),
  // `RHA`, `LHA`: right or left hands across.
  _v('rha', 'star', {'hand': 'right'}),
  _v('lha', 'star', {'hand': 'left'}),
  _v('form short waves', 'form_short_wave'),
  _v('form a short wave', 'form_short_wave'),
  _v('form long waves', 'form_long_wave'),
  _v('form long wave', 'form_long_wave'),
  _v('circular hey', 'circular_hey'),
  _v('square hey', 'circular_hey'),
  _v('rights and lefts', 'rights_and_lefts'),
  // `lefts and rights`: rights and lefts by the left first.
  _v('lefts and rights', 'rights_and_lefts', {'hand': 'left'}),
  _v('right and left', 'rights_and_lefts'),
  _v('r and l', 'rights_and_lefts'),
  _v('chain', 'chain'),
  _v('figure eight', 'figure_eight'),
  _v('figure 8', 'figure_eight'),
  _v('figure of eight', 'figure_eight'),
  _v('figure of 8', 'figure_eight'),
  _v('fig 8', 'figure_eight'),
  _v('fig eight', 'figure_eight'),
  _v('dolphin hey', 'dolphin_hey'),
  // Each hey by its number of dancers, as a word or a numeral, after
  // `hey for`, `hey of`, `reel of` or `reel for` (#2873: a hyphenated
  // `reel-for-5` reads as `reel for 5`).
  _v('hey for three', 'hey_for_three'),
  _v('hey for 3', 'hey_for_three'),
  _v('hey of three', 'hey_for_three'),
  _v('hey of 3', 'hey_for_three'),
  _v('reel of three', 'hey_for_three'),
  _v('reel of 3', 'hey_for_three'),
  _v('reel for three', 'hey_for_three'),
  _v('reel for 3', 'hey_for_three'),
  _v('hey for four', 'hey_for_four'),
  _v('hey for 4', 'hey_for_four'),
  _v('hey of four', 'hey_for_four'),
  _v('hey of 4', 'hey_for_four'),
  _v('reel of four', 'hey_for_four'),
  _v('reel of 4', 'hey_for_four'),
  _v('reel for four', 'hey_for_four'),
  _v('reel for 4', 'hey_for_four'),
  _v('straight hey', 'hey_for_four'),
  _v('hey for five', 'hey_for_five'),
  _v('hey for 5', 'hey_for_five'),
  _v('hey of five', 'hey_for_five'),
  _v('hey of 5', 'hey_for_five'),
  _v('reel of five', 'hey_for_five'),
  _v('reel of 5', 'hey_for_five'),
  _v('reel for five', 'hey_for_five'),
  _v('reel for 5', 'hey_for_five'),
  _v('hey for six', 'hey_for_six'),
  _v('hey for 6', 'hey_for_six'),
  _v('hey of six', 'hey_for_six'),
  _v('hey of 6', 'hey_for_six'),
  _v('reel of six', 'hey_for_six'),
  _v('reel of 6', 'hey_for_six'),
  _v('reel for six', 'hey_for_six'),
  _v('reel for 6', 'hey_for_six'),
  _v('tandem reel', 'tandem_reel'),
  _v('shetland reel', 'tandem_reel'),
  _v('mirror hey', 'mirror_hey'),
  _v('mirror heys', 'mirror_hey'),
  _v('grimstock hey', 'mirror_hey'),
  _v('grand chain', 'grand_chain'),
  _v('cross', 'cross'),
  _v('cross over', 'cross'),
  _v('right and left through', 'right_left_through'),
  _v('right left through', 'right_left_through'),
  _v('fall back', 'fall_back'),
  _v('forward and back', 'forward_and_back', {'goBack': true}),
  _v('forward', 'forward_and_back', {'where': 'forward'}),
  _v('go forward and back', 'forward_and_back', {'goBack': true}),
  _v('go forward', 'forward_and_back', {'where': 'forward'}),
  // `advance and retire` is a forward and back (#2968).
  _v('advance and retire', 'forward_and_back', {'goBack': true}),
  // On a right or left diagonal (#2968): the verbs carry the diagonal, so
  // the `forward` the display words it with is not a second `where`. A
  // diagonal that names no side (`on the diagonal`) is not read: it is
  // `diagonally` in the `where` slot, which a forward and back refuses, so
  // the line stays text rather than guessing a side.
  for (final side in const ['right', 'left'])
    for (final article in const ['the ', ''])
      for (final (verb, preset) in const [
        ('forward and back', {'goBack': true}),
        ('go forward and back', {'goBack': true}),
        ('advance and retire', {'goBack': true}),
        ('forward', <String, Object>{}),
        ('go forward', <String, Object>{}),
      ])
        _v('$verb on $article$side diagonal', 'forward_and_back', {
          ...preset,
          'where': '${side}Diagonal',
        }),
  // `up` or `down` alone is a direction of travel (`robin up, lark down`),
  // so it names a forward and back only with its distance.
  for (final where in const ['up', 'down'])
    for (final distance in const ['double', 'single'])
      _v('$where a $distance', 'forward_and_back', {
        'where': where,
        'distance': distance,
      }),
  _v('back to back', 'back_to_back'),
  _v('siding', 'siding'),
  _v('side', 'siding'),
  _v('sharp siding', 'siding', {'style': 'swirly'}),
  _v('playford siding', 'siding', {'style': 'straight'}),
  _v('pass through', 'pass_through'),
  // `pass P by L`: dancers passing by a shoulder, as a pass through holds
  // them (the side after `by` is the shoulder, [_rules]' `pass`).
  _v('pass', 'pass'),
  _v('promenade', 'promenade'),
  _v('poussette', 'poussette'),
  _v('draw poussette', 'poussette', {'style': 'draw'}),
  _v('arch', 'arch'),
  _v('make an arch', 'arch'),
  _v('roll away', 'rollaway'),
  _v('rollaway', 'rollaway'),
  _v('change places', 'change_places'),
  _v('change', 'change_places'),
  _v('trade places', 'change_places'),
  _v('trade', 'change_places'),
  _v('pull by', 'pull_by'),
  _v('contra corners', 'contra_corners'),
  _v('turn contra corners', 'contra_corners'),
  _v('lead', 'lead'),
  _v('cast', 'cast'),
  _v('cast off', 'cast', {'where': 'off'}),
  // "Cross and go below": down the outside past one couple, a cast down one
  // place (the next couple moves up). Read only after a cross
  // ([_Reader.readLine]).
  _v('go below', 'cast', {'where': 'down', 'placeCount': 1}),
  _v('galop', 'galop'),
  _v('gallop', 'galop'),
  _v('spiral', 'spiral'),
  // `spiral in`, `spiralling out`: winding towards the centre or out of it.
  for (final verb in const ['spiral', 'spiralling', 'spiraling'])
    for (final way in const ['in', 'out'])
      _v('$verb $way', 'spiral', {'inOut': way}),
  _v('chevron', 'chevron'),
  _v('pothooks', 'chevron'),
  // A facing step (ECD v2, #2861). `turn to face` is longer than `turn`, so
  // it is matched first: a turn that says no hand is not read as a turn.
  _v('face', 'face'),
  _v('turn to face', 'face'),
  _v('turn and face', 'face'),
]..sort((a, b) => b.words.length.compareTo(a.words.length));

/// Whether [verb] begins with words a step's subject could take: `couples
/// wheel`, whose `couples` would otherwise be read as the dancers (#2964).
bool _verbStartsWithSubject(_VerbPhrase? verb) =>
    verb != null && verb.words.first == 'couples';

/// The one-word `turn`, which a `turn and face` after a hand falls back to.
final _VerbPhrase _turnVerb = _verbPhrases.firstWhere(
  (v) => v.words.length == 1 && v.words.single == 'turn',
);

/// The parameter `who` holds for a step, from its subject (or, for a movement
/// with no `whom`, the dancers it names after the movement).
///
/// A step that names dancers both before and after such a movement (`1s turn
/// 2s`) has no place to hold both, so it is unreadable ([_fail]).
///
/// For such a movement, `with X` after it (`siding with neighbor`) names
/// the same dancers as `X` straight after it would: the movement has no
/// `whom` for it to name. And a subject of `all` beside the dancers named
/// after it (`All siding with neighbor`) adds no one, as `All partners
/// set` does not ([_Reader.takeSubject]).
Object? _whoOf(_Bag bag, {bool objectIsWho = true}) {
  var subject = bag.take<List<String>>('who');
  if (objectIsWho) {
    var object = bag.take<List<String>>('object');
    if (bag.peek('whomVia') == 'with') {
      final named = bag.take<List<String>>('whom');
      bag.drop('whomVia');
      // `side with partners and neighbours` is one after the other, not one
      // set of dancers.
      if (object != null || named == null || named.length != 1) return _fail;
      object = named;
    }
    if (object != null &&
        subject != null &&
        subject.length == 1 &&
        subject.single == 'everyone' &&
        !object.contains('everyone')) {
      subject = null;
    }
    if (subject != null && object != null) return _fail;
    return subject ?? object;
  }
  return subject;
}

/// A step's dancers as the movement's single `whom` set.
String? _single(List<String>? dancers) =>
    dancers == null || dancers.length != 1 ? null : dancers.single;

/// Whether [bag] stated something that [build] could not hold: `null` from a
/// builder means the step is unreadable.
const Object _fail = Object();

/// The set shapes a balance is danced in (ECD taxonomy v2, #2809), in the
/// words the app writes for each, and the token. `in a ring` is read with the
/// movements' other formations, and a balance maps it to `ring`.
const List<(List<String>, String)> _balanceShapes = [
  (['in', 'a', 'line', 'of', 'four'], 'lineOfFour'),
  (['in', 'a', 'square'], 'square'),
  (['in', 'a', 'diamond'], 'diamond'),
  (['in', 'becket', 'formation'], 'becket'),
];

Map<String, Object?>? _params(Map<String, Object?> stated) {
  if (stated.values.contains(_fail)) return null;
  return {
    for (final entry in stated.entries)
      if (entry.value != null) entry.key: entry.value,
  };
}

/// The value [slot] holds as one of [allowed], `null` when the slot is not
/// stated, or [_fail] when it holds another value.
Object? _oneOf(_Bag bag, String slot, Iterable<String> allowed) {
  final value = bag.take<Object>(slot);
  if (value == null) return null;
  return value is String && allowed.contains(value) ? value : _fail;
}

/// A turn amount as the ECD taxonomy's rotation (quarter steps, 0.25–2.5).
Object? _travel(_Bag bag) {
  final amount = bag.take<double>('amount');
  if (amount == null) return null;
  return amount >= 0.25 && amount <= 2.5 && (amount * 4) % 1 == 0
      ? amount
      : _fail;
}

/// An amount as the ECD `fraction` choice.
Object? _fraction(_Bag bag) {
  final amount = bag.take<double>('amount');
  if (amount == null) return null;
  return switch (amount) {
    0.25 => 'quarter',
    0.5 => 'half',
    0.75 => 'threeQuarter',
    1.0 => 'full',
    _ => _fail,
  };
}

/// The side a bare `right`/`left` names, when the movement reads it as
/// [param]: the param's value, merged with any explicit statement of the same
/// param in [explicit].
///
/// A side stated as `to the right` names a way to travel, never a hand or a
/// shoulder, so it is unreadable ([_fail]) unless [toTheAllowed].
Object? _sideAs(_Bag bag, String explicit, {bool toTheAllowed = true}) {
  final toThe = bag.take<bool>('sideToThe') == true;
  final side = bag.take<String>('side');
  if (toThe && !toTheAllowed && side != null) return _fail;
  final stated = bag.take<String>(explicit);
  if (side != null && stated != null) return _fail;
  return side ?? stated;
}

Object? _hand(
  _Bag bag, {
  bool sideIsHand = true,
  Set<String> allowed = const {'right', 'left'},
}) {
  final hand = sideIsHand
      ? _sideAs(bag, 'hand', toTheAllowed: false)
      : bag.take<String>('hand');
  if (hand == null || hand == _fail) return hand;
  return allowed.contains(hand) ? hand : _fail;
}

Object? _shoulder(
  _Bag bag, {
  bool sideIsShoulder = true,
  bool toTheAllowed = false,
}) {
  final value = sideIsShoulder
      ? _sideAs(bag, 'shoulder', toTheAllowed: toTheAllowed)
      : bag.take<String>('shoulder');
  if (value == null || value == _fail) return value;
  return value == 'right' || value == 'left' ? value : _fail;
}

Object? _where(_Bag bag, List<String> allowed) => _oneOf(bag, 'where', allowed);

/// The verb rules whose movement takes a mirror (ECD v2, #2829): a
/// `mirror` before the verb reads as the [mirrorSide] in its side param
/// ([_mirrorOr]); so, for some, does each role's side named after it
/// ([_roleSidesRules]).
const Set<String> _mirrorRules = {
  'shoulder_round',
  'siding',
  'back_to_back',
  'arm_turn',
  'turn',
};

/// The verb rules that read each role's side after the movement as a
/// mirror ([_Reader.takeRoleSides]): the shoulder moves, as the maintainer
/// ruled for shoulder round on 12 December 2026. Not a hand or arm turn:
/// there a mirror is two pairs turning by opposite hands, which "men by the
/// right, women by the left" in one pair does not say (the implementer's
/// call).
const Set<String> _roleSidesRules = {
  'shoulder_round',
  'siding',
  'back_to_back',
};

/// A movement's side, or [mirrorSide] when the line says mirror (`mirror
/// siding`), or names each role's side after it (`, role1s by the right,
/// role2s by the left`, after a shoulder move only: [_roleSidesRules]),
/// with those words as the note: the maintainer's ruling of 12 December
/// 2026 for shoulder round (#2829), which keeps which role takes which
/// side. A mirror beside a stated [side] is
/// unreadable ([_fail]).
(Object?, String?) _mirrorOr(_Bag bag, Object? side) {
  final mirror = bag.take<bool>('mirror') == true;
  final roleSides = bag.take<String>('roleSides');
  if (!mirror && roleSides == null) return (side, null);
  if (side != null) return (_fail, null);
  return (mirrorSide, roleSides);
}

/// Whether [verb]'s movement takes a mirror before it ([_mirrorRules]).
bool _takesMirror(_VerbPhrase? verb) =>
    verb != null && (_mirrorRules.contains(verb.rule) || _isTurn(verb));

/// Whether [verb] is a turn: `turn`, or `turn and face` / `turn to face`,
/// which [_Reader.readStep] reads as a turn once a word came before it.
bool _isTurn(_VerbPhrase? verb) =>
    verb != null &&
    (verb.rule == 'turn' ||
        (verb.rule == 'face' && verb.words.first == 'turn'));

/// [params] with [note] as the step's note, or null when [params] is.
Map<String, Object?>? _withNote(Map<String, Object?>? params, String? note) =>
    params == null ? null : {...params, _noteSlot: ?note};

/// A gate's params, for `gate` and its other name, `hand cast`. Dancers named
/// straight after the movement: no preposition reads as its `whom`.
Map<String, Object?>? _gateParams(_Bag b, _Context c) {
  final gated = _objectOrWhom(
    b.take<List<String>>('object'),
    _whomVia(b, const <String>{}),
  );
  return _params({
    'who': b.take<List<String>>('who'),
    'whom': gated,
    'direction': b.take<String>('spin'),
    'travel': _travel(b),
    'endFacing': b.take<String>('endFacing'),
    'destination': _dest(b),
  });
}

/// The dancers a step names after a preposition, when the movement reads
/// that preposition as its `whom` ([via]); [_fail] for any other preposition,
/// since each movement shows `whom` with its own word ("around", "through",
/// "with") and another would change what the line says.
Object? _whomVia(_Bag bag, Set<String> via) {
  final whom = bag.take<List<String>>('whom');
  final word = bag.take<String>('whomVia');
  if (whom == null) return null;
  if (word == null || !via.contains(word)) return _fail;
  return whom;
}

/// [_whomVia] as the movement's single `whom` set.
Object? _whom(_Bag bag, Set<String> via) {
  final whom = _whomVia(bag, via);
  if (whom is! List<String>) return whom;
  return _single(whom) ?? _fail;
}

/// [object] (dancers named straight after the movement) or [via] (after a
/// preposition), as one single `whom` set: [_fail] when both are stated.
Object? _objectOrWhom(List<String>? object, Object? via) {
  if (via == _fail || (object != null && via != null)) return _fail;
  final whom = object ?? via as List<String>?;
  return whom == null ? null : (_single(whom) ?? _fail);
}

Object? _flag(_Bag bag, String slot) =>
    bag.take<bool>(slot) == true ? true : null;

Object? _dest(_Bag bag) => bag.take<String>('destination');

/// [params] with the words a `placeOf` or `custom` destination carries beside
/// it in [bag], read only when [params] took that destination (ECD v2,
/// #2860). Every path that builds a step from a bag with a destination comes
/// through here, so a `placeOf` never loses whose place it names.
Map<String, Object?> _withDestinationWords(
  Map<String, Object?> params,
  _Bag bag,
) => {
  ...params,
  if (params['destination'] == 'placeOf')
    ecdDestinationOfParam: ?bag.take<String>(ecdDestinationOfParam),
  if (params['destination'] == 'custom')
    ecdDestinationTextParam: ?bag.take<String>(ecdDestinationTextParam),
};

/// [params], those of a step of [move], with the end facing in [bag] (ECD v2,
/// #2861): every movement that takes `endFacing` holds one stated after it,
/// so a movement's rule need not read it; and the dancer a `facingDancer`
/// faces, read only when [params] took that facing. A movement without
/// `endFacing` leaves the facing in [bag], so the step is not read.
Map<String, Object?> _withEndFacing(
  Map<String, Object?> params,
  _Bag bag,
  String move,
) {
  final takes =
      ecdTaxonomy.resolve(move)?.params.containsKey('endFacing') ?? false;
  if (!takes) return params;
  final facing = params['endFacing'] ?? bag.take<String>('endFacing');
  return {
    ...params,
    'endFacing': ?facing,
    if (facing == ecdEndFacingDancer)
      ecdEndFacingWhomParam: ?bag.take<String>(ecdEndFacingWhomParam),
  };
}

/// `places` for a ring of [ring] dancers from a stated count of places or a
/// fraction of the ring (ADR-006 §7.3), or the fraction's words as a note
/// (the figure's note) when the ring is not known.
({Object? places, String? note}) _places(_Bag bag, int? ring) {
  final count = bag.take<int>('placeCount');
  final amount = bag.take<double>('amount');
  final words = bag.take<String>('amountWords');
  if (count != null && amount != null) return (places: _fail, note: null);
  if (count != null) return (places: count, note: null);
  if (amount == null) return (places: null, note: null);
  if (ring == null) return (places: null, note: words);
  final places = amount * ring;
  if (places % 1 != 0 || places < 1 || places > 10) {
    return (places: _fail, note: null);
  }
  return (places: places.toInt(), note: null);
}

/// The ring a circle or star is danced in: a ring size the line states, the
/// couples its subject names, or the dance's formation. [stated] is true for
/// a stated size, which the movement holds only through the places it turns
/// (ADR-006 §7.3), so a stated size with no fraction to work out is not read.
({int? ring, bool stated}) _ringOf(Object? who, _Bag bag, _Context context) {
  final stated = bag.take<int>('ringSize');
  if (stated != null) return (ring: stated, stated: true);
  if (who is List<String> &&
      who.isNotEmpty &&
      who.every(_coupleTokens.contains)) {
    return (ring: who.length * 2, stated: false);
  }
  return (ring: context.ringDancers, stated: false);
}

/// The verb rule of a loop, which [_Reader.readLoop] reads in place of
/// [_rules].
const String _loopVerb = 'loop';

/// The verb rules of a hole-in-the-wall: with a pass through, and with the
/// cross its line names.
const String _holeRule = 'hole_in_the_wall';
const String _holeCrossRule = 'hole_in_the_wall_cross';
const Set<String> _holeRules = {_holeRule, _holeCrossRule};

/// The title of a hole-in-the-wall's `modifier`, as contra's is
/// (`tcbHoleInTheWall`).
const String _holeTitle = 'Hole-in-the-wall trade';

/// The pass through, or cross, of a hole-in-the-wall (#2967), which
/// [_Reader.readStep] puts in a modifier with a turn alone. The maintainer
/// defined the trade for contra (12 December 2026): the pair pass across by
/// the right shoulder, each turning alone, so those are stored when the line
/// does not say otherwise. A `with` names who trade, and one beside a subject
/// may only be `partner`, as contra's reader has it: another dancer there
/// names a second pair. A diagonal has no value in ECD's pass through, so
/// such a line is not read.
Map<String, Object?>? _holeInTheWall(_Bag b, _Context context) {
  final viaBy = b.take<bool>('handBy') == true;
  final hand = b.take<String>('hand');
  if (hand != null && !viaBy) return null;
  final shoulder = _shoulder(b, sideIsShoulder: false);
  if (hand != null && shoulder != null && hand != shoulder) return null;
  var who = b.take<List<String>>('who');
  final traded = _whom(b, const {'with'});
  if (traded == _fail) return null;
  if (traded is String) {
    if (who != null && traded != 'partners') return null;
    who ??= [traded];
  }
  return _params({
    'who': who,
    'shoulder': shoulder ?? hand ?? 'right',
    'where': _where(b, const ['across']) ?? 'across',
    'destination': _dest(b),
  });
}

/// A loop's side: `clockwise` is over the right shoulder, as for a cast.
const Map<String, String> _loopSides = {
  'right': 'right',
  'clockwise': 'right',
  'left': 'left',
  'counterclockwise': 'left',
};

final Map<String, _MoveRule> _rules = {
  _holeRule: _MoveRule('ecd_pass_through', _holeInTheWall),
  _holeCrossRule: _MoveRule('ecd_cross', _holeInTheWall),
  // A draw: one dancer walks backward, taking the other forward. Filed as a
  // draw poussette, the drawers as `who` and the drawn as `whom` (#2967).
  // TENTATIVE: the maintainer ruled on 13 December 2026 to route `draw` here
  // for now; this filing may change in the future.
  'draw': _MoveRule('ecd_poussette', (b, c) {
    var who = b.take<List<String>>('who');
    if (who != null && who.length == 1 && who.single == 'everyone') who = null;
    // A draw draws someone: with no one drawn, the line is not read.
    final whom = _objectOrWhom(b.take<List<String>>('object'), null);
    if (whom == null) return null;
    return _params({
      'who': who,
      'whom': whom,
      'fraction': _fraction(b),
      'direction': b.take<String>('spin'),
      'style': 'draw',
      'destination': _dest(b),
    });
  }),
  'set_and_link': _MoveRule('ecd_set_and_link', (b, c) {
    // Everyone sets and links (§7.1), so an "all" adds nothing to hold.
    final who = b.take<List<String>>('who');
    if (who != null && !(who.length == 1 && who.single == 'everyone')) {
      return null;
    }
    return const {};
  }),
  'set': _MoveRule('ecd_set', (b, c) {
    // `set left and right` names both sides; `set left`, `set to the left`
    // and `set left only` name one, and `set to one side` one it does not
    // name (#2850). A set that names no side keeps the default, both sides,
    // unless it says `only`, which needs a side.
    final bothSides = b.take<bool>(ecdSetBothSidesParam);
    final only = b.take<bool>('setOnly') == true;
    final direction = _sideAs(b, 'direction');
    if (only && (bothSides != null || direction is! String)) return null;
    return _params({
      'who': _whoOf(b, objectIsWho: false),
      'whom': _whom(b, const {'to'}),
      'where': _where(b, const ['forward', 'along', 'across']),
      'direction': direction,
      ecdSetBothSidesParam: bothSides ?? (direction is String ? false : null),
    });
  }),
  'honor': _MoveRule('ecd_honor', (b, c) {
    final subject = b.take<List<String>>('who');
    final object = b.take<List<String>>('object');
    return _params({
      'who': subject,
      'whom': _objectOrWhom(object, _whomVia(b, const {'to'})),
    });
  }),
  'clap': _MoveRule('ecd_clap', (b, c) => const {}),
  'turn_single': _MoveRule('ecd_turn_single', (b, c) {
    final cloverleaf = b.take<bool>('cloverleaf') == true;
    // A turn single's side is the side turned to: `to the right` names it.
    final shoulder = _shoulder(b, toTheAllowed: true);
    // `away from partner`, `toward partner` (ECD v2, #2829): a mirror turn,
    // which names no side, so it stands in the shoulder's place.
    final relative = b.take<String>('partnerSide');
    if ([cloverleaf ? true : null, shoulder, relative].nonNulls.length > 1) {
      return null;
    }
    // `turn single right forward`: turning while moving forward. The movement
    // has no place for where it travels, so the word is its note.
    final where = _where(b, const ['forward']);
    // `turn single right face P`: the dancers faced at its end are its
    // `endFacing` (ECD v2, #2861), which [_withEndFacing] reads. It was its
    // note until the maintainer ruled on 13 December 2026 that a turn single
    // holds an end facing; stored notes are migrated.
    final params = _params({
      'who': _whoOf(b, objectIsWho: false),
      'shoulder': cloverleaf ? 'cloverleaf' : relative ?? shoulder,
      'destination': _dest(b),
      'where': where,
    });
    if (params == null) return null;
    return {...params..remove('where'), _noteSlot: ?where as String?};
  }),
  'turn_alone': _MoveRule(
    'ecd_turn_alone',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'destination': _dest(b),
    }),
  ),
  'arm_turn': _MoveRule('ecd_arm_turn', (b, c) {
    final (hand, note) = _mirrorOr(b, _hand(b));
    return _withNote(
      _params({
        'who': _whoOf(b),
        'hand': hand,
        'travel': _travel(b),
        'endFacing': b.take<String>('endFacing'),
        'destination': _dest(b),
      }),
      note,
    );
  }),
  'shoulder_round': _MoveRule('ecd_shoulder_round', (b, c) {
    // `mirror shoulder round` (`mirror gypsy`), or each role's side named
    // after it (`, role1s by the right, role2s by the left`): the two turn
    // by opposite shoulders (ECD v2, #2829). Stored as the `mirror`
    // shoulder, as contra's is; the roles' sides are kept as the note, so
    // the import keeps which role takes which shoulder (the maintainer, 12
    // December 2026).
    final (shoulder, note) = _mirrorOr(b, _shoulder(b));
    return _withNote(
      _params({
        'who': _whoOf(b),
        'shoulder': shoulder,
        'travel': _travel(b),
        'destination': _dest(b),
      }),
      note,
    );
  }),
  'swing': _MoveRule(
    'ecd_swing',
    (b, c) => _params({
      'who': _whoOf(b),
      'endFacing': b.take<String>('endFacing'),
      'destination': _dest(b),
    }),
  ),
  'box_the_gnat': _MoveRule(
    'ecd_box_the_gnat',
    (b, c) => _params({
      'who': _whoOf(b),
      'balance': _flag(b, 'balance'),
      'destination': _dest(b),
    }),
  ),
  // Dancers after the movement are not who turns: in `wheel around the 2s`
  // the 1s go round the 2s, so such a line is not read.
  'turn_as_couples': _MoveRule(
    'ecd_turn_as_couples',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'destination': _dest(b),
    }),
  ),
  'california_twirl': _MoveRule(
    'ecd_california_twirl',
    (b, c) => _params({'who': _whoOf(b), 'destination': _dest(b)}),
  ),
  // Dancers named on both sides in one step (`1s courtesy turn 2s`) are the
  // pair and the dancer turned, `who` and `whom`, as the display words them;
  // dancers on one side only are the pair (`partners courtesy turn`,
  // `courtesy turn partner`), even when an earlier step names a subject
  // (`1s lead down, courtesy turn 2s`).
  'courtesy_turn': _MoveRule('ecd_courtesy_turn', (b, c) {
    Object? who;
    String? whom;
    if (b.peek('who') != null && b.peek('object') != null) {
      who = b.take<List<String>>('who');
      whom = _single(b.take<List<String>>('object'));
      if (whom == null) return null;
    } else {
      who = _whoOf(b);
    }
    return _params({
      'who': who,
      'whom': whom,
      'direction': b.take<String>('spin'),
      'destination': _dest(b),
    });
  }),
  'swat_the_flea': _MoveRule(
    'ecd_swat_the_flea',
    (b, c) => _params({
      'who': _whoOf(b),
      'balance': _flag(b, 'balance'),
      'destination': _dest(b),
    }),
  ),
  'gate': _MoveRule('ecd_gate', _gateParams),
  // A gate by its other name, stored under its own ID (ADR-006 §9.4).
  'hand_cast': _MoveRule('ecd_hand_cast', _gateParams),
  'orbit': _MoveRule(
    'ecd_orbit',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'whom': _whom(b, const {'around'}),
      'direction': b.take<String>('spin'),
      'travel': _travel(b),
      'destination': _dest(b),
    }),
  ),
  'spiral': _MoveRule(
    'ecd_spiral',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'inOut': b.take<String>('inOut'),
      'direction': b.take<String>('spin'),
      'travel': _travel(b),
      'destination': _dest(b),
    }),
  ),
  'mad_robin': _MoveRule(
    'ecd_mad_robin',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'whom': _whom(b, const {'around'}),
      'direction': b.take<String>('spin'),
      'travel': _travel(b),
      'double': _flag(b, 'double'),
      'destination': _dest(b),
    }),
  ),
  'balance': _MoveRule(
    'ecd_balance',
    (b, c) => _params({
      'who': _whoOf(b),
      'where': _where(b, const ['forward', 'along', 'across', 'diagonally']),
      'hand': _hand(b),
      // ECD taxonomy v2 (#2809): `in a ring` is the balance's `ring`.
      'formation': switch (b.take<String>('formation')) {
        'inARing' => 'ring',
        final other => other,
      },
    }),
  ),
  // `balance the ring` / `balance in a ring`. With a subset, a hand or a
  // direction stated, an `ecd_balance` in a ring, which is how the app
  // writes one (ECD taxonomy v2, #2809): `ecd_balance_ring` pins the whole
  // set and leaves the rest unsaid.
  'balance_ring': _MoveRule('ecd_balance_ring', (b, c) {
    final who = _whoOf(b);
    final where = _where(b, const ['forward', 'along', 'across', 'diagonally']);
    final hand = _hand(b);
    if (who == _fail || where == _fail || hand == _fail) return null;
    final whole =
        who == null ||
        (who is List && who.length == 1 && who.single == 'everyone');
    if (whole && where == null && hand == null) return const {};
    return _params({
      _moveSlot: 'ecd_balance',
      'who': who,
      'where': where,
      'hand': hand,
      'formation': 'ring',
    });
  }),
  'petronella': _MoveRule(
    'ecd_petronella',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'places': b.take<int>('placeCount'),
      'direction': _sideAs(b, 'direction'),
      'destination': _dest(b),
    }),
  ),
  'circle': _MoveRule('ecd_circle', (b, c) {
    final who = _whoOf(b, objectIsWho: false);
    final ring = _ringOf(who, b, c);
    final places = _places(b, ring.ring);
    // `circle six` with no fraction: the size has nowhere to go.
    if (ring.stated && places.places == null) return null;
    final spin = b.take<String>('spin');
    final side = _sideAs(b, 'direction');
    if (spin != null && side != null) return null;
    final singleFile = b.take<bool>('singleFile') == true;
    final params = _params({
      'who': who,
      'direction': spin ?? side,
      'places': places.places,
      'singleFile': singleFile ? true : null,
      'step': _oneOf(b, 'style', const ['slipping', 'skipping']),
      'destination': _dest(b),
    });
    if (params == null) return null;
    return {...params, if (places.note != null) _noteSlot: places.note};
  }),
  'star': _MoveRule('ecd_star', (b, c) {
    final who = _whoOf(b, objectIsWho: false);
    final ring = _ringOf(who, b, c);
    final places = _places(b, ring.ring);
    // `circle six` with no fraction: the size has nowhere to go.
    if (ring.stated && places.places == null) return null;
    final params = _params({
      'who': who,
      'hand': _hand(b),
      'places': places.places,
      'destination': _dest(b),
    });
    if (params == null) return null;
    return {...params, if (places.note != null) _noteSlot: places.note};
  }),
  'form_short_wave': _MoveRule(
    'ecd_form_short_wave',
    (b, c) => _params({
      'axis': _where(b, const ['along', 'across']),
      'balance': _flag(b, 'balance'),
    }),
  ),
  'form_long_wave': _MoveRule(
    'ecd_form_long_wave',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'whom': _whom(b, const {'with'}),
      'balance': _flag(b, 'balance'),
    }),
  ),
  'circular_hey': _MoveRule(
    'ecd_circular_hey',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'whom': _whom(b, const <String>{}),
      'slow': _flag(b, 'slow'),
      'changes': b.take<int>('changes'),
      'where': _where(b, const ['along', 'across', 'diagonally']),
      'shoulder': _shoulder(b, sideIsShoulder: false),
      'destination': _dest(b),
    }),
  ),
  'rights_and_lefts': _MoveRule(
    'ecd_rights_and_lefts',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'whom': _whom(b, const {'starting with'}),
      'slow': _flag(b, 'slow'),
      'changes': b.take<int>('changes'),
      'where': _where(b, const ['along', 'across', 'diagonally']),
      'hand': _hand(b, sideIsHand: false),
      'destination': _dest(b),
    }),
  ),
  'chain': _MoveRule(
    'ecd_chain',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'hand': _hand(b),
      'where': _where(b, const ['along', 'across', 'diagonally']),
      'open': _flag(b, 'open'),
      'destination': _dest(b),
    }),
  ),
  'figure_eight': _MoveRule(
    'ecd_figure_eight',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'whom': _whom(b, const {'through'}),
      'where': _where(b, const ['up', 'down', 'across']),
      'fraction': _fraction(b),
      'double': _flag(b, 'double'),
      'destination': _dest(b),
    }),
  ),
  for (final hey in const [
    'dolphin_hey',
    'hey_for_three',
    'hey_for_four',
    'hey_for_five',
    'hey_for_six',
  ])
    hey: _MoveRule(
      'ecd_$hey',
      (b, c) => _params({
        'who': _whoOf(b, objectIsWho: false),
        'whom': _whom(b, const <String>{}),
        'shoulder': _shoulder(b, sideIsShoulder: false),
        'where': _where(b, const ['along', 'across', 'diagonally']),
        'fraction': _fraction(b),
        'destination': _dest(b),
      }),
    ),
  'tandem_reel': _MoveRule(
    'ecd_tandem_reel',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'whom': _whom(b, const {'with'}),
      'shoulder': _shoulder(b, sideIsShoulder: false),
      'where': _where(b, const ['along', 'across', 'diagonally']),
      'destination': _dest(b),
    }),
  ),
  'mirror_hey': _MoveRule(
    'ecd_mirror_hey',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'whom': _whom(b, const <String>{}),
      'fraction': _fraction(b),
      'destination': _dest(b),
    }),
  ),
  'grand_chain': _MoveRule(
    'ecd_grand_chain',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'whom': _whom(b, const {'starting with'}),
      'changes': b.take<int>('changes'),
      'hand': _hand(b, sideIsHand: false),
      'destination': _dest(b),
    }),
  ),
  'cross': _MoveRule('ecd_cross', (b, c) {
    // `cross by right`: the side after `by` is the side crossed by, as for a
    // change of places; a hand given (`cross giving right hands`) is not read.
    final viaBy = b.take<bool>('handBy') == true;
    final hand = b.take<String>('hand');
    if (hand != null && !viaBy) return null;
    final shoulder = _shoulder(b, sideIsShoulder: false);
    if (hand != null && shoulder != null && hand != shoulder) return null;
    return _params({
      'who': _whoOf(b),
      'shoulder': shoulder ?? hand,
      'where': _where(b, const ['diagonally', 'along', 'across', 'up', 'down']),
      'endFacing': b.take<String>('endFacing'),
      'destination': _dest(b),
    });
  }),
  'right_left_through': _MoveRule(
    'ecd_right_left_through',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'where': _where(b, const ['along', 'across', 'diagonally']),
      'destination': _dest(b),
    }),
  ),
  'fall_back': _MoveRule(
    'ecd_fall_back',
    (b, c) => _params({
      // `Lines fall back`: a bare `lines` states no formation and no
      // dancers, as for a forward and back (§7.5).
      'who': _whoOf(b..drop('lines'), objectIsWho: false),
      'whom': _whom(b, const {'with'}),
      'where': _where(b, const ['across', 'along', 'diagonally', 'up', 'down']),
      'distance': b.take<String>('distance'),
      'destination': _dest(b),
    }),
  ),
  'forward_and_back': _MoveRule(
    'ecd_forward_and_back',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'where': _where(b, const [
        'up',
        'down',
        'forward',
        'rightDiagonal',
        'leftDiagonal',
      ]),
      // A bare `lines` is the movement's own (§7.5): it states no formation.
      'formation': (b..drop('lines')).take<String>('formation'),
      // A double when the line gives no distance: the one exception to R2
      // (ADR-006 §9.1 point 3), stored so it never reads as unstated.
      'distance': b.take<String>('distance') ?? 'double',
      'goBack': _flag(b, 'goBack'),
    }),
  ),
  // A mirror back to back or siding (ECD v2, #2829): [_mirrorOr].
  'back_to_back': _MoveRule('ecd_back_to_back', (b, c) {
    final (shoulder, note) = _mirrorOr(b, _shoulder(b));
    return _withNote(
      _params({
        'who': _whoOf(b),
        'shoulder': shoulder,
        'travel': _travel(b),
        'where': _where(b, const ['across', 'along']),
        'destination': _dest(b),
      }),
      note,
    );
  }),
  'siding': _MoveRule('ecd_siding', (b, c) {
    final (shoulder, note) = _mirrorOr(b, _shoulder(b));
    return _withNote(
      _params({
        'who': _whoOf(b),
        'shoulder': shoulder,
        'where': _where(b, const ['across', 'along']),
        'style': _oneOf(b, 'style', const ['straight', 'swirly']),
        'destination': _dest(b),
      }),
      note,
    );
  }),
  'pass_through': _MoveRule(
    'ecd_pass_through',
    (b, c) => _params({
      'who': _whoOf(b),
      'where': _where(b, const ['along', 'across', 'diagonally', 'up', 'down']),
      'shoulder': _shoulder(b, sideIsShoulder: false),
      'destination': _dest(b),
    }),
  ),
  // `pass P by L`: a pass is by a shoulder, so the side after `by`, or a bare
  // side, is the shoulder passed. A stated hand (`pass by the right hand`) is
  // a pull by, not this, so it is not read.
  'pass': _MoveRule('ecd_pass_through', (b, c) {
    final viaBy = b.take<bool>('handBy') == true;
    final hand = b.take<String>('hand');
    if (hand != null && !viaBy) return null;
    final shoulder = _shoulder(b);
    if (hand != null && shoulder != null) return null;
    final side = hand ?? shoulder;
    final subject = b.take<List<String>>('who');
    final object = b.take<List<String>>('object');
    // `Ones pass P by R`: a couple passing its own partner by a side trades
    // places by it (the maintainer, 26 November 2026).
    if (subject != null && object != null) {
      if (side == null ||
          subject.length != 1 ||
          !_coupleTokens.contains(subject.single) ||
          object.length != 1 ||
          object.single != 'partners') {
        return null;
      }
      final traded = _params({
        'who': subject,
        'hand': side,
        'where': _where(b, const [
          'along',
          'across',
          'diagonally',
          'up',
          'down',
        ]),
        'destination': _dest(b),
      });
      return traded == null
          ? null
          : {...traded, _moveSlot: 'ecd_change_places'};
    }
    return _params({
      'who': subject ?? object,
      'where': _where(b, const ['along', 'across', 'diagonally', 'up', 'down']),
      'shoulder': side,
      'destination': _dest(b),
    });
  }),
  'promenade': _MoveRule('ecd_promenade', (b, c) {
    final singleFile = b.take<bool>('singleFile') == true;
    return _params({
      'who': _whoOf(b),
      'where': _where(b, const ['along', 'across', 'up', 'down']),
      'direction': b.take<String>('spin'),
      'fraction': _fraction(b),
      'places': b.take<int>('placeCount'),
      'singleFile': singleFile ? true : null,
      'destination': _dest(b),
    });
  }),
  'poussette': _MoveRule('ecd_poussette', (b, c) {
    // `who` names the dancers who push or draw (§7.5), so only the dancers
    // named with "push"/"draw" after the movement are held there. A subject
    // before it names who dances, not who pushes: "all" adds nothing, as for
    // set and link, and any other subject is not read (R2).
    final subject = b.take<List<String>>('who');
    if (subject != null &&
        !(subject.length == 1 && subject.single == 'everyone')) {
      return null;
    }
    return _params({
      'who': b.take<List<String>>('styleWho'),
      'whom': _whom(b, const {'with'}),
      'fraction': _fraction(b),
      'direction': b.take<String>('spin'),
      'style': _oneOf(b, 'style', const ['push', 'draw']),
      'destination': _dest(b),
    });
  }),
  'arch': _MoveRule(
    'ecd_arch',
    (b, c) => _params({'who': _whoOf(b, objectIsWho: false)}),
  ),
  'rollaway': _MoveRule('ecd_rollaway', (b, c) {
    // Dancers named straight after the movement: no preposition reads as its
    // `whom`.
    final rolled = _objectOrWhom(
      b.take<List<String>>('object'),
      _whomVia(b, const <String>{}),
    );
    return _params({
      'who': b.take<List<String>>('who'),
      'whom': rolled,
      'where': _where(b, const ['along', 'across', 'up', 'down']),
      'halfSashay': _flag(b, 'halfSashay'),
      'destination': _dest(b),
    });
  }),
  'change_places': _MoveRule('ecd_change_places', (b, c) {
    // `trade by right shoulder`: the movement's `hand` names the side the
    // dancers pass by, not a hand they give (the maintainer, 26 November
    // 2026), so a shoulder is that side too.
    final shoulder = _shoulder(b, sideIsShoulder: false);
    final hand = _hand(
      b,
      // `change R`: the side is the hand, as for a turn.
      allowed: const {'right', 'left', 'none'},
    );
    if (hand != null && shoulder != null && hand != shoulder) return null;
    return _params({
      'who': _whoOf(b, objectIsWho: false),
      'whom': _whom(b, const {'with'}),
      'hand': hand ?? shoulder,
      'where': _where(b, const ['along', 'across', 'diagonally', 'up', 'down']),
      'destination': _dest(b),
    });
  }),
  'pull_by': _MoveRule('ecd_pull_by', (b, c) {
    // Dancers named straight after the movement: no preposition reads as its
    // `whom`.
    final passed = _objectOrWhom(
      b.take<List<String>>('object'),
      _whomVia(b, const <String>{}),
    );
    return _params({
      'who': b.take<List<String>>('who'),
      'whom': passed,
      'hand': _hand(b),
      'where': _where(b, const ['along', 'across', 'diagonally']),
      'destination': _dest(b),
    });
  }),
  'contra_corners': _MoveRule(
    'ecd_contra_corners',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'destination': _dest(b),
    }),
  ),
  'lead': _MoveRule(
    'ecd_lead',
    (b, c) => _params({
      // `down the middle`: where a lead up or down always goes.
      'who': _whoOf(b..drop('middle'), objectIsWho: false),
      'where': _where(b, const ['up', 'down', 'out', 'toTheMiddle', 'back']),
      'whom': _whom(b, const {'through'}),
      'destination': _dest(b),
    }),
  ),
  // A cast's `direction` is up, down, or the shoulder turned over (ADR-006
  // §9.4): a bare `left`/`right`, never `to the left`, which is a way to
  // travel. `back` is how a cast with no `up` or `down` reads ("cast back
  // left"), so it states nothing. "Cast off" is down one place unless the
  // line states a count or where the cast ends.
  'cast': _MoveRule('ecd_cast', (b, c) {
    final who = _whoOf(b, objectIsWho: false);
    final where = _where(b, const ['off', 'up', 'down', 'back']);
    // `clockwise` is over the right shoulder, `counterclockwise` the left
    // (the maintainer's mapping). A role never implies one (§9.4).
    final side = _sideAs(b, 'direction', toTheAllowed: false);
    final spin = switch (b.take<String>('spin')) {
      null => null,
      'clockwise' => 'right',
      'counterclockwise' => 'left',
      _ => _fail,
    };
    final shoulder = side != null && spin != null ? _fail : side ?? spin;
    final count = b.take<int>('placeCount');
    final direction = where == null || where == 'back'
        ? shoulder
        : shoulder != null
        ? _fail
        : where == 'off'
        ? 'down'
        : where;
    // A bare `to top`/`to bottom` reaches the step as dancers after `to`;
    // only a cast and a lead ([_Reader.takeEndOfSet]) read it as where they end,
    // so other movements keep reading
    // `set to top` as setting to the top couple.
    var end = _dest(b);
    Object? whom;
    final named = b.take<List<String>>('whom');
    final via = b.take<String>('whomVia');
    if (named != null) {
      final single = _single(named);
      if (via == 'to' && (single == 'top' || single == 'bottom')) {
        end = end == null ? single : _fail;
      } else {
        whom = via == 'around' ? single ?? _fail : _fail;
      }
    }
    // `second corners cast partner follow`: who follows has no parameter,
    // so the words are the note.
    final follow = b.take<String>('follow');
    final params = _params({
      'who': who,
      'direction': direction,
      'places': count ?? (where == 'off' && end == null ? 1 : null),
      'whom': whom,
      'destination': end,
    });
    if (params == null) return null;
    return {...params, _noteSlot: ?follow};
  }),
  'galop': _MoveRule(
    'ecd_galop',
    (b, c) => _params({
      // `slip down the middle`: where a galop up or down always goes.
      'who': _whoOf(b..drop('middle'), objectIsWho: false),
      'where': _where(b, const ['up', 'down', 'along', 'across']),
      'goBack': _flag(b, 'goBack'),
      'destination': _dest(b),
    }),
  ),
  'chevron': _MoveRule(
    'ecd_chevron',
    (b, c) => _params({
      'who': _whoOf(b, objectIsWho: false),
      'shoulder': _shoulder(b, sideIsShoulder: false),
      'whom': _whom(b, const <String>{}),
      'destination': _dest(b),
    }),
  ),
  // A facing with no movement before it (ECD v2, #2861): `all face up`,
  // `turn to face partner`. Its way is read straight after the verb
  // ([_Reader.readStep]) and held by [_withEndFacing].
  'face': _MoveRule(
    'ecd_face',
    (b, c) => _params({'who': _whoOf(b, objectIsWho: false)}),
  ),
};

/// A turn: by one hand ([ecd_hand_turn]) or two ([ecd_two_hand_turn]),
/// chosen by the hand the line states. A turn that states neither is not read:
/// which turn it is would be a guess. A mirror turn (`neighbors mirror
/// turn`, ECD v2, #2829) is by one hand each, the [mirrorSide] hand
/// ([_mirrorOr]); a two-hand turn has no side to mirror.
Map<String, Object?>? _turnParams(
  _Bag bag,
  _Context context,
  void Function(String) setMove,
) {
  final side = _sideAs(bag, 'hand', toTheAllowed: false);
  final (hand, note) = _mirrorOr(bag, side);
  if (hand == _fail) return null;
  if (hand == 'two') {
    setMove('ecd_two_hand_turn');
    return _params({
      'who': _whoOf(bag),
      'travel': _travel(bag),
      'direction': bag.take<String>('spin'),
      'endFacing': bag.take<String>('endFacing'),
      'destination': _dest(bag),
    });
  }
  if (hand != 'right' && hand != 'left' && hand != mirrorSide) return null;
  setMove('ecd_hand_turn');
  return _withNote(
    _params({
      'who': _whoOf(bag),
      'hand': hand,
      'travel': _travel(bag),
      'endFacing': bag.take<String>('endFacing'),
      'destination': _dest(bag),
    }),
    note,
  );
}

/// The key a builder uses to hand a note back with its params.
const String _noteSlot = '\u0000note';

/// A rule's result slot naming a movement other than its own (a couple's
/// `pass P by R` is a change of places), as [_noteSlot] names its note.
const String _moveSlot = '\u0000move';

// ---------------------------------------------------------------------------
// Reading.

class _Step {
  _Step(this.move, this.params, {this.note, this.statedWho = false});
  final String move;
  final Map<String, Object?> params;
  final String? note;
  final bool statedWho;
}

class _Reader {
  _Reader(
    this.tokens, {
    required int? ringDancers,
    this.asideSides = const {},
    this.stops = const {},
  }) : context = _Context(ringDancers: ringDancers);

  final List<String> tokens;

  /// The indexes in [tokens] a dropped break stood before ([_sentences]).
  final Set<int> stops;

  /// The sides (`left`, `right`) the line's asides name (`(take left
  /// hands)`), which the line's note keeps: a cross before `go below` trades
  /// by the one they name.
  final Set<String> asideSides;
  final _Context context;
  int pos = 0;

  bool get atEnd => pos >= tokens.length;
  String? at(int i) => i < tokens.length ? tokens[i] : null;

  /// Whether the words from [i] are [words].
  bool wordsAt(int i, List<String> words) {
    if (i + words.length > tokens.length) return false;
    for (var k = 0; k < words.length; k++) {
      if (tokens[i + k] != words[k]) return false;
    }
    return true;
  }

  /// The longest key of [phrases] at [i]: its value and length.
  (T, int)? phraseAt<T>(int i, Map<String, T> phrases) {
    (T, int)? best;
    for (final entry in phrases.entries) {
      final words = entry.key.split(' ');
      if ((best == null || words.length > best.$2) && wordsAt(i, words)) {
        best = (entry.value, words.length);
      }
    }
    return best;
  }

  Figure? readLine(int beats) {
    // Split at each `as`/`while`: a meanwhile of up to [kMaxMeanwhileSides]
    // sides. A line that opens with `as` or `while` (`As 1s cast, 2s lead
    // up`) has its first side end at the first bare comma.
    final sides = <List<_Step>>[[]];
    // The connector before each step of each side (null before its first),
    // for [_foldFigureEightLead].
    final joins = <List<String?>>[[]];
    String? lastConnector;
    var opensWithAs = false;
    if (at(pos) == 'as' || at(pos) == 'while') {
      opensWithAs = true;
      pos++;
    }
    while (!atEnd) {
      final stopped = stops.contains(pos);
      if (sides.last.isNotEmpty) {
        var connector = takeConnector();
        if (connector == null) return null;
        if (opensWithAs && sides.length == 1 && connector == ',') {
          connector = 'as';
        }
        if (connector == 'as' || connector == 'while') {
          if (sides.length == kMaxMeanwhileSides) return null;
          sides.add([]);
          joins.add([]);
        }
        lastConnector = connector;
      }
      final join = sides.last.isEmpty
          ? null
          : stopped
          ? _sentenceBreak
          : lastConnector;
      final current = sides.last;
      // `and back` after a star: a second star back to place (§5.4).
      final back = readReturn(current);
      if (back != null) {
        current.add(back);
        joins.last.add(join);
      } else {
        final start = pos;
        final step = readStep();
        if (step == null) return null;
        // `go below` is a cast down one place only after a cross (`cross and
        // go below`): after a lead down the middle, or a cast, it is not.
        if (_goesBelow(start, pos) &&
            (current.isEmpty || current.last.move != 'ecd_cross')) {
          return null;
        }
        // `cross and go below` is a trade by the right, or the side the cross
        // states, then the cast (the maintainer, 26 November 2026). A cross
        // stating more than its dancers and side keeps reading as a cross.
        if (_goesBelow(start, pos)) {
          final cross = current.last;
          final other = cross.params.keys.toSet()
            ..removeAll({'who', 'shoulder'});
          // A side the line's asides name (`(take left hands)`, `(passing
          // left)`) is its side; asides naming both, or one the cross
          // contradicts, keep the cross.
          final named = asideSides;
          final stated = cross.params['shoulder'] as String?;
          final side = stated ?? (named.length == 1 ? named.single : 'right');
          if (other.isEmpty &&
              named.length < 2 &&
              (stated == null || named.isEmpty || named.single == stated)) {
            current[current.length - 1] = _Step(
              'ecd_change_places',
              {
                if (cross.params['who'] != null) 'who': cross.params['who'],
                'hand': side,
              },
              note: cross.note,
              statedWho: cross.statedWho,
            );
          }
        }
        // `, bending the line` makes the step before it a modifier.
        current.add(step);
        joins.last.add(join);
      }
      if (current.length > _maxSteps) return null;
    }
    if (lastConnector != null && sides.last.isEmpty) return null;
    final built = [
      for (final (i, side) in sides.indexed)
        _foldFigureEightLead(
          _inheritWho(side),
          joins[i],
          alone: sides.length == 1,
        ),
    ];
    if (built.any((side) => side.isEmpty)) return null;
    // `As 1s cast` with no second side says nothing more than `1s cast`
    // with a word left over.
    if (opensWithAs && sides.length == 1) return null;
    if (sides.length == 1) return _assemble(built.single, beats);
    final figures = [for (final side in built) _assemble(side, 0)];
    if (figures.any((f) => f == null)) return null;
    final span = beats > 0
        ? beats
        : figures
              .map((f) => _beatsOf(f!))
              .fold<int>(0, (a, b) => a > b ? a : b);
    // As for one side (see [_assemble]): a count outside the beats range is
    // not read.
    if (!_beatsInRange(span)) return null;
    return Figure.meanwhile(
      figures: [for (final f in figures) f!],
      beats: span,
    );
  }

  /// Whether the tokens from [start] to [end] read `go below`.
  bool _goesBelow(int start, int end) {
    for (var i = start; i < end - 1; i++) {
      if (wordsAt(i, const ['go', 'below'])) return true;
    }
    return false;
  }

  /// A connector between steps, or null when there is none at [pos].
  String? takeConnector() {
    if (wordsAt(pos, const [',', 'and', 'then'])) {
      pos += 3;
      return 'then';
    }
    if (wordsAt(pos, const ['and', 'then'])) {
      pos += 2;
      return 'then';
    }
    if (wordsAt(pos, const [',', 'then'])) {
      pos += 2;
      return 'then';
    }
    if (wordsAt(pos, const [',', 'and'])) {
      pos += 2;
      return 'and';
    }
    if (wordsAt(pos, const [',', 'as'])) {
      pos += 2;
      return 'as';
    }
    if (wordsAt(pos, const [',', 'while'])) {
      pos += 2;
      return 'while';
    }
    final word = at(pos);
    if (word == null || !_boundaryWords.contains(word)) return null;
    pos++;
    return word;
  }

  /// `back` as a step of its own after the step before it, or null when
  /// [pos] is not one:
  /// - after a star, `back [by the left] [to place]` is a second star back to
  ///   place (§5.4, §8.1); after a chain, which crosses back as a star turns
  ///   back, a second chain back to place (the maintainer, 10 December 2026);
  /// - after a lead, whose `where` holds `back`, `back` is a second lead
  ///   back (`lead down and back`), with its destination when the line
  ///   states one. (A balance's `and back` is its own: [takeContinuation].)
  _Step? readReturn(List<_Step> side) {
    if (side.isEmpty || at(pos) != 'back') return null;
    final previous = side.last;
    if (previous.move == 'ecd_lead') {
      return readWhereBack(previous.move);
    }
    if (previous.move != 'ecd_star' && previous.move != 'ecd_chain') {
      return null;
    }
    // `back to place`/`back home` are destinations of the star's own reading.
    final start = pos;
    pos++;
    final bag = _Bag();
    while (!atEnd && !_boundaryWords.contains(at(pos))) {
      if (!takeHand(bag) && !takeSide(bag) && !takeDestination(bag)) {
        pos = start;
        return null;
      }
    }
    final hand = _sideAs(bag, 'hand', toTheAllowed: false);
    final destination = bag.take<String>('destination');
    if (hand == _fail ||
        !bag.allTaken ||
        (destination != null && destination != 'place')) {
      pos = start;
      return null;
    }
    return _Step(previous.move, {'hand': ?hand, 'destination': 'place'});
  }

  /// `back [to <destination>]` after a lead: [move] again with `where =
  /// back`.
  _Step? readWhereBack(String move) {
    final start = pos;
    pos++;
    final bag = _Bag();
    if (move == 'ecd_lead' && !atEnd && !_boundaryWords.contains(at(pos))) {
      if (!takeEndOfSet(bag)) takeDestination(bag);
    }
    if (!atEnd && !_boundaryWords.contains(at(pos))) {
      pos = start;
      return null;
    }
    final params = _withDestinationWords({
      'where': 'back',
      'destination': ?_dest(bag),
    }, bag);
    if (!bag.allTaken) {
      pos = start;
      return null;
    }
    return _Step(move, params);
  }

  _Step? readStep() {
    final start = pos;
    final bag = _Bag();
    // `couples wheel` names a turn as a couple, not the couples' wheel: a
    // verb that starts at the step's first word is the step's movement.
    final who = _verbStartsWithSubject(verbAt(pos)) ? null : takeSubject();
    if (who != null) {
      bag.put('who', who);
      // `Partner, 2 hand turn`: a comma may set the subject off.
      if (at(pos) == ',' && verbAt(pos + 1) != null) pos++;
    }
    // `ones dance a circular hey`, `a mad robin`: the words the display writes
    // before a named figure. `dance` follows a subject; the article may stand
    // alone or follow `dance`, and only before a figure that takes one
    // ([ecdArticledFigures]), so `a set` and `ones a circular hey` stay as
    // they were. Either read nothing before, and the step's own words follow.
    final danced = who != null && at(pos) == 'dance';
    if (danced) pos++;
    var articled = false;
    if ((who == null || danced) &&
        at(pos) == 'a' &&
        _articledFigureAhead(pos + 1)) {
      pos++;
      articled = true;
    }
    final leadIn = danced || articled;
    // Words before the movement.
    _VerbPhrase? verb;
    var modified = false;
    while (!atEnd) {
      // `balance and box the gnat` is the gnat's `balance` flag (§5.4), not
      // a balance step.
      if (takeFixed(bag)) {
        modified = true;
        continue;
      }
      // `pass right shoulder` before a movement is the shoulder it passes
      // by, not the movement `pass`.
      if (takePassingShoulder(bag)) {
        modified = true;
        continue;
      }
      verb = verbAt(pos);
      if (verb != null) break;
      if (!takePreModifier(bag)) {
        pos = start;
        return null;
      }
      modified = true;
    }
    // `turn and face` / `turn to face` is a face step only when nothing came
    // before `turn`: after a hand (`right-hand turn and face up`) it is a
    // turn whose end facing follows (#2861).
    if (modified &&
        verb != null &&
        verb.rule == 'face' &&
        verb.words.first == 'turn') {
      verb = _turnVerb;
    }
    if (verb == null) {
      pos = start;
      return null;
    }
    pos += verb.words.length;
    for (final MapEntry(:key, :value) in verb.preset.entries) {
      if (!bag.put(key, value)) {
        pos = start;
        return null;
      }
    }
    if (verb.rule == _loopVerb) {
      final loop = modified ? null : readLoop(who);
      if (loop == null) pos = start;
      return loop;
    }
    // A facing step says which way at once (`face up`, `face partner`).
    if (verb.rule == 'face' && !takeFacingValue(bag)) {
      pos = start;
      return null;
    }
    // Words after it, up to the next connector.
    var bend = false;
    while (!atEnd) {
      final word = at(pos)!;
      // A circular hey's `, partners pass left shoulder` is its `whom` and
      // `shoulder`, which this reader does not read. After words that were
      // read for the first time (#2995) it would be a second step, a pass
      // through, in a sequence the line never stated, where it was kept as
      // text; so the line stays text.
      if (leadIn && verb.rule == 'circular_hey' && _passTailAt(pos)) {
        pos = start;
        return null;
      }
      if (word == ',' || word == 'and') {
        // Some phrases after a movement begin with a comma or `and`.
        if (takeContinuation(bag, verb.rule)) continue;
        if (wordsAt(pos, const [',', 'bending', 'the', 'line'])) {
          pos += 4;
          bend = true;
          continue;
        }
        break;
      }
      // `set right and left`: the side set to first, then the other.
      if (verb.rule == 'set' && takeSetSides(bag)) continue;
      // `set to one side`: one side, not named (#2850), as the display writes
      // a set to one side that states none.
      if (verb.rule == 'set' &&
          wordsAt(pos, const ['to', 'one', 'side']) &&
          bag.put(ecdSetBothSidesParam, false)) {
        pos += 3;
        continue;
      }
      // `turn single away from partner` (ECD v2, #2829).
      if (verb.rule == 'turn_single' && takePartnerSide(bag)) continue;
      // `set left only`: that side and not the other (#2850).
      if (verb.rule == 'set' && word == 'only' && bag.put('setOnly', true)) {
        pos++;
        continue;
      }
      if (_boundaryWords.contains(word)) break;
      if (verb.rule == 'lead' && takeEndOfSet(bag)) continue;
      if (!takePostModifier(bag) &&
          !(_turns.contains(verb.rule) && takeTimesRound(bag))) {
        pos = start;
        return null;
      }
    }
    final rule = _rules[verb.rule];
    String move = rule?.id ?? '';
    final built = verb.rule == 'turn'
        ? _turnParams(bag, context, (id) => move = id)
        : rule!.build(bag, context);
    // A `placeOf` or `custom` destination's own words travel beside it, read
    // only by a movement that took the destination (ECD v2, #2860).
    final withWords = built == null ? null : _withDestinationWords(built, bag);
    final moved = withWords?[_moveSlot];
    if (moved is String) move = moved;
    // An end facing stated after the movement, on any movement that takes
    // one (ECD v2, #2861).
    // A hole-in-the-wall holds no end facing: its turn alone faces the
    // dancers back into the set.
    final hole = _holeRules.contains(verb.rule);
    final raw = withWords == null
        ? null
        : hole
        ? withWords
        : _withEndFacing(withWords, bag, move);
    if (raw == null || !bag.allTaken || (hole && bend)) {
      pos = start;
      return null;
    }
    final note = raw[_noteSlot] as String?;
    final params = {...raw}
      ..remove(_noteSlot)
      ..remove(_moveSlot);
    if (hole) {
      return _Step(modifierMove, {
        'title': _holeTitle,
        'figures': [
          _Step(move, params, statedWho: who != null),
          _Step('ecd_turn_alone', const {}),
        ],
      }, statedWho: who != null);
    }
    if (bend) {
      return _Step(modifierMove, {
        'figures': [
          _Step(move, params, note: note, statedWho: who != null),
          _Step('ecd_bend_line', const {}),
        ],
      }, statedWho: who != null);
    }
    return _Step(move, params, note: note, statedWho: who != null);
  }

  /// `loop right`, `role1s loop left to partner's place`, read after the word
  /// `loop` (#2967): a turn single to the side named. The side follows `loop`
  /// straight, a dancer's place after `to` is kept as the note, and anything
  /// else (`loop around partner`) keeps the line custom, as contra's loop
  /// reader does. Contra reads a loop as a cast of 0 places; for an English
  /// dance the maintainer ruled it a turn single (13 December 2026), and
  /// ECD's cast is unchanged.
  _Step? readLoop(List<String>? who) {
    final side = _loopSides[at(pos) ?? ''];
    if (side == null) return null;
    pos++;
    String? note;
    if (at(pos) == 'to') {
      var end = pos + 1;
      while (end < tokens.length && !_boundaryWords.contains(tokens[end])) {
        end++;
      }
      final place = castDestinationFromWords(tokens.sublist(pos + 1, end));
      final phrase = place == null ? '' : castDestinationPhrase(place);
      // Only a dancer's place, as contra's: `to the top` travels.
      if (!phrase.endsWith("'s place")) return null;
      note = phrase;
      pos = end;
    }
    if (!atEnd && !_boundaryWords.contains(at(pos))) return null;
    return _Step(
      'ecd_turn_single',
      {'who': ?who, 'shoulder': side},
      note: note,
      statedWho: who != null,
    );
  }

  /// Whether `, <dancers> pass` starts at [i]: the words a circular hey's
  /// `whom` is displayed with.
  bool _passTailAt(int i) {
    if (at(i) != ',') return false;
    final whom = dancerAt(i + 1);
    return whom != null && at(i + 1 + whom.$2) == 'pass';
  }

  /// Whether the movement that starts at or after [from], past the words
  /// that may come before a movement (`a slow circular hey`, `a double mad
  /// robin`), is a figure that takes an article ([ecdArticledFigures]). Reads
  /// nothing: [pos] is as it was.
  bool _articledFigureAhead(int from) {
    final start = pos;
    pos = from;
    final scratch = _Bag();
    _VerbPhrase? verb;
    while (!atEnd) {
      verb = verbAt(pos);
      if (verb != null ||
          !(takePassingShoulder(scratch) || takePreModifier(scratch))) {
        break;
      }
    }
    pos = start;
    return verb != null && ecdArticledFigures.contains(verb.rule);
  }

  _VerbPhrase? verbAt(int i) {
    for (final verb in _verbPhrases) {
      if (!wordsAt(i, verb.words)) continue;
      // Beside a poussette, `draw` is its style (`draw half poussette`,
      // [takeStyle]), not a movement of its own.
      if (verb.rule == 'draw' && _poussetteFollows(i)) continue;
      return verb;
    }
    return null;
  }

  /// Whether the step holding the word at [i] names a poussette after it.
  bool _poussetteFollows(int i) {
    for (var k = i + 1; k < tokens.length; k++) {
      if (_boundaryWords.contains(tokens[k])) return false;
      if (tokens[k] == 'poussette') return true;
    }
    return false;
  }

  // ---- Dancers.

  /// A step's subject: [takeDancers], with the words that add no dancers
  /// to it read as part of it.
  ///
  /// - A leading `all`/`everyone` before other dancers (`All Partner Set`,
  ///   `Everyone P two-hand turn`): each partner pair is all the dancers, and
  ///   `everyone` is never stored beside another selector (ADR-006 Q1b).
  /// - `all` after the dancers (`Partners all 2-hand turn`), the same.
  /// - A couple's `partner` (`Ones Partner Set`): a couple's partners are the
  ///   couple's own two dancers, so it names no one else, and the subject is
  ///   the couple. (A partner named after the movement, `Ones set to P`, is
  ///   still read as `set`'s `whom`, as before.)
  List<String>? takeSubject() {
    var who = takeDancers(subject: true);
    if (who == null) return null;
    if (who.length == 1 && who.single == 'everyone') {
      final start = pos;
      final rest = takeDancers(subject: true);
      if (rest != null && !rest.contains('everyone')) {
        who = rest;
      } else {
        pos = start;
      }
    }
    if (who.length == 1 && _coupleTokens.contains(who.single)) {
      final partner = phraseAt(pos, _dancerPhrases);
      if (partner != null &&
          partner.$1 == 'partners' &&
          at(pos + partner.$2) != 'and' &&
          dancerAt(pos + partner.$2) == null) {
        pos += partner.$2;
      }
    }
    if (at(pos) == 'all' &&
        !who.contains('everyone') &&
        dancerAt(pos)?.$2 == 1 &&
        phraseAt(pos, _destinationPhrases) == null &&
        dancerAt(pos + 1) == null) {
      pos++;
    }
    return who;
  }

  /// One or more dancer phrases joined by `and` or a comma (`1s and 2s`,
  /// `1s, 2s and 3s`), or null when [pos] does not start one.
  List<String>? takeDancers({bool subject = false}) {
    final first = dancerAt(pos);
    if (first == null) return null;
    final out = [first.$1];
    pos += first.$2;
    while (true) {
      final joiner = at(pos);
      if (joiner != 'and' && !(subject && joiner == ',')) break;
      final next = dancerAt(pos + 1);
      if (next == null) break;
      // `partners and neighbors` is two sets; but `1s and turn` is a step.
      out.add(_carriedPlace(out, next));
      pos += 1 + next.$2;
    }
    return out;
  }

  /// [next] after `and` or a comma, with the head, side, end or middle of the
  /// dancer before it carried over when [next] is a bare role word of the other
  /// role: `head man and lady` is the head men and the head ladies, not every
  /// lady. A `the` before it stops the carry (`head man and the ladies`),
  /// which is how the display writes a bare role there.
  static String _carriedPlace(List<String> before, (String, int) next) {
    final previous = before.last;
    if (next.$2 != 1) return next.$1;
    final role = switch (next.$1) {
      'role1s' => 'Role1s',
      'role2s' => 'Role2s',
      _ => null,
    };
    if (role == null) return next.$1;
    for (final place in const ['head', 'side', 'end', 'middle']) {
      if (previous != '${place}Role1s' && previous != '${place}Role2s') {
        continue;
      }
      // `head men and men`, `head men and ladies and men`: a role already
      // named is not named twice, so the later one is everyone's.
      return before.contains('$place$role') ? next.$1 : '$place$role';
    }
    return next.$1;
  }

  /// The dancer phrase at [i]: its selector and length.
  ///
  /// One `the` before one (`3s gate the 2s`, `the first corners`) adds
  /// nothing. (`to the top` after a movement is where it ends, which
  /// [_Reader.takeDestination] reads before any dancers.)
  ///
  /// A numbered dancer's code takes the word that repeats what it names
  /// (`N2 neighbor`, `P2 partner`, `S2 shadow`, [_codeNouns]). [asFaced] is
  /// for the dancer an end facing names (`face N2 neighbor`), where only the
  /// neighbors' code does, as in contra's reader (`_takeFacingDancer`);
  /// `face P2 partner` is left as text.
  (String, int)? dancerAt(int i, {bool asFaced = false}) {
    final word = at(i);
    if (word == null) return null;
    if (word == 'the') {
      if (at(i + 1) == 'the') return null;
      final named = dancerAt(i + 1, asFaced: asFaced);
      return named == null ? null : (named.$1, named.$2 + 1);
    }
    // `M1`, `W2`, `1M`: a couple's man or woman (`role1`, `role2`), as the
    // contra vocabulary reads `M1` (`dance_vocabulary.dart`).
    final code = _roleCode.firstMatch(word);
    if (code != null) {
      final n = int.parse(code[2] ?? code[3]!);
      final role = (code[1] ?? code[4]) == 'm' ? 'Role1' : 'Role2';
      return ('${_coupleTokens[n - 1]}$role', 1);
    }
    // Single dancers: `1st role2`, `role2 1`, `first role1`.
    final ordinal = _ordinals[word];
    if (ordinal != null) {
      final role = _roleOf(at(i + 1));
      if (role != null) return ('${_coupleTokens[ordinal - 1]}$role', 2);
    }
    final role = _roleOf(word);
    if (role != null) {
      final n = int.tryParse(at(i + 1) ?? '');
      if (n != null && n >= 1 && n <= 5) {
        return ('${_coupleTokens[n - 1]}$role', 2);
      }
    }
    // Couples by number: `1s`, `ones`, `1st couple(s)`, `couple 1`.
    final couple = _coupleAt(i);
    if (couple != null) return couple;
    final phrase = phraseAt(i, _dancerPhrases);
    if (phrase == null) return null;
    // A singular `side role1` names the side dancers only when a movement
    // follows it, after any dancers joined to it (`Side lady cross`, `Side
    // man and head lady cross`). Otherwise it is the siding verb and the role
    // (`Set and side lady`, `Side man, turn single`, `Side man and turn
    // single`, `Side man and lady`), as it read before.
    if (phrase.$2 == 2 &&
        word == 'side' &&
        const {'role1', 'role2'}.contains(at(i + 1)) &&
        !_movementFollows(i + 2)) {
      return null;
    }
    if (phrase.$2 == 2 &&
        word == 'end' &&
        phrase.$1 != 'ends' &&
        !_endNamesDancers(i)) {
      return null;
    }
    if (phrase.$2 == 2 &&
        const {'end', 'middle'}.contains(word) &&
        const {'leads', 'follows'}.contains(at(i + 1)) &&
        _startsStep(i) &&
        !_movementFollows(i + 2)) {
      // `Middle leads, cast off`: one couple is "the middle", so this is more
      // likely the verb. Read as the dancers, their lead would be lost.
      return null;
    }
    final spelled = tokens.sublist(i, i + phrase.$2).join(' ');
    if (_nounTakingCodes.contains(spelled) &&
        _codeNouns[spelled[0]]!.contains(at(i + phrase.$2))) {
      // A faced `P2 partner` is not read at all: read as `P2`, its noun would
      // be left to be taken as the dancer of another slot (`courtesy turn`'s
      // `whom`), a reading the line does not give.
      if (asFaced && !spelled.startsWith('n')) return null;
      return (phrase.$1, phrase.$2 + 1);
    }
    // `top`/`bottom` alone are places, not dancers, unless a movement follows
    // (`top couple` is read above).
    return phrase;
  }

  /// Whether `end` and the role word after it, at [i], name the end dancers,
  /// rather than saying how the figure before them finishes (`circle left, end
  /// ladies in the middle`, `two-hand turn. End men facing out`).
  ///
  /// They do at the start of the line; after a word that takes dancers (`set
  /// to end men`, `the end men`); and after a comma or a joining word when a
  /// movement follows (`ones set, end men cross`). Anywhere else, and after a
  /// stop the reader is ignoring ([stops]), the line stays text rather than
  /// guess.
  bool _endNamesDancers(int i) {
    if (i == 0) return true;
    if (stops.contains(i)) return false;
    final before = tokens[i - 1];
    final after = at(i + 2);
    if (_beforeDancers.contains(before)) return true;
    // `to end ladies in second place` is the verb, and so may `gate end
    // ladies facing out` be.
    if (_beforeWhom.contains(before) || _endsMovementPhrase(i - 1)) {
      return !_endingWords.contains(after) &&
          !_placeWords.contains(after) &&
          !_ordinals.containsKey(after);
    }
    if (before != ',' && !_joiningWords.contains(before)) return false;
    var j = i + 2;
    while (at(j) == 'and' || at(j) == ',') {
      final next = dancerAt(j + 1);
      if (next == null) break;
      j += 1 + next.$2;
    }
    // `circle left while end men, hands across` is how the display writes a
    // circle's or a star's dancers. After a comma it may be a list of steps.
    if (at(j) == ',' && before != ',') j++;
    final first = at(j);
    // `end men up a double` is a movement, `end men up` where they finish;
    // and `, end ladies back to back` may be how they finish.
    if (first == 'up' || first == 'down') {
      if (at(j + 1) != 'a') return false;
    } else if (first == 'back') {
      if (before == ',' || at(j + 1) != 'to') return false;
    } else if (_endingWords.contains(first)) {
      return false;
    }
    for (; j < tokens.length && !_boundaryWords.contains(tokens[j]); j++) {
      if (verbAt(j) != null || _styleWords.containsKey(tokens[j])) return true;
    }
    return false;
  }

  /// Whether the word at [i], or a `the` before it, starts the line, a
  /// sentence or a step, where it says who moves.
  bool _startsStep(int i) {
    final start = i > 0 && tokens[i - 1] == 'the' ? i - 1 : i;
    if (start == 0 || stops.contains(start)) return true;
    final before = tokens[start - 1];
    return before == ',' || _joiningWords.contains(before);
  }

  /// Whether the word at [i] takes dancers because of the movement before it
  /// ([_beforeWhomAfter]), past any direction (`orbit clockwise around end
  /// men`, `lead up through end men`).
  bool _endsMovementPhrase(int i) {
    final after = _beforeWhomAfter[tokens[i]];
    if (after == null) return false;
    var j = i - 1;
    while (j > 0 && _directionWords.contains(tokens[j])) {
      j--;
    }
    return j >= 0 && after.contains(tokens[j]);
  }

  static const Set<String> _directionWords = {
    'clockwise',
    'counterclockwise',
    'counter',
    'left',
    'right',
    'up',
    'down', //
    'back', 'in', 'out', 'across', 'to', 'the', 'middle',
  };

  /// After the dancers, the start of a place someone ends in (`to end men
  /// middle place`), or of a facing (`gate end men face out`).
  static const Set<String> _placeWords = {
    'middle', 'top', 'bottom', 'original', 'face', //
  };

  static const Set<String> _joiningWords = {'and', 'then', 'while', 'as'};

  /// Words that take dancers after them, so `end` is not a verb there.
  static const Set<String> _beforeDancers = {
    'the', 'of', 'with', 'by', 'past', 'between', 'behind', 'below', //
    'above', 'for', 'from', 'face', 'facing',
  };

  /// The word before the dancers a movement is done to, as the display writes
  /// it (`honor end men`, `roll away end men`, `hey for three, pass end men`).
  /// For words that are only sometimes one, see [_beforeWhomAfter].
  static const Set<String> _beforeWhom = {
    'to', 'honor', 'gate', 'pass', 'away', //
  };

  /// Words that are like [_beforeWhom] only after one of these: `orbit around
  /// end men`, but not `two-hand turn once around, end men`; `lead through end
  /// men`, but not `pass through`.
  static const Map<String, Set<String>> _beforeWhomAfter = {
    'turn': {'courtesy'},
    'through': {'lead', 'eight'},
    'around': {'orbit', 'robin', 'cast'},
  };

  /// Words that say where or how someone finishes.
  static const Set<String> _endingWords = {
    'in', 'at', 'on', 'facing', 'back', 'out', 'home', //
  };

  /// Whether a movement starts at [i], after any dancers joined on with
  /// `and` or a comma.
  bool _movementFollows(int i) {
    var j = i;
    while (at(j) == 'and' || at(j) == ',') {
      final next = dancerAt(j + 1);
      if (next == null) break;
      j += 1 + next.$2;
    }
    return verbAt(j) != null;
  }

  (String, int)? _coupleAt(int i) {
    final word = at(i)!;
    const plural = {
      '1s': 1,
      "1's": 1,
      'ones': 1,
      '2s': 2,
      "2's": 2,
      'twos': 2,
      '3s': 3,
      "3's": 3,
      'threes': 3,
      '4s': 4,
      "4's": 4,
      'fours': 4,
      '5s': 5,
      "5's": 5,
      'fives': 5,
    };
    final n = plural[word];
    if (n != null) {
      final couples = at(i + 1) == 'couples' || at(i + 1) == 'couple';
      return (_coupleTokens[n - 1], couples ? 2 : 1);
    }
    final ordinal = _ordinals[word];
    if (ordinal != null) {
      final noun = at(i + 1);
      if (noun == 'couple' ||
          noun == 'couples' ||
          noun == 'cpl' ||
          noun == 'cpls') {
        return (_coupleTokens[ordinal - 1], 2);
      }
    }
    if (word == 'couple') {
      final number = int.tryParse(at(i + 1) ?? '');
      if (number != null && number >= 1 && number <= 5) {
        return (_coupleTokens[number - 1], 2);
      }
    }
    return null;
  }

  /// `m1`, `w2`, `1m`, `2w`: couple 1 to 5 (the fifth couple's dancers are
  /// [ecdFifthCoupleDancers]).
  static final RegExp _roleCode = RegExp(r'^(?:([mw])([1-5])|([1-5])([mw]))$');

  static String? _roleOf(String? word) => switch (word) {
    'role1' || 'role1s' => 'Role1',
    'role2' || 'role2s' => 'Role2',
    _ => null,
  };

  // ---- Modifiers.

  /// A word or phrase that may come before the movement.
  bool takePreModifier(_Bag bag) =>
      takeChanges(bag) ||
      takeFixed(bag) ||
      takeAmount(bag) ||
      takeHand(bag) ||
      takeShoulder(bag) ||
      takeSide(bag) ||
      takeFormation(bag) ||
      takeStyle(bag) ||
      takeWithWhom(bag);

  /// A word or phrase that may come after the movement.
  bool takePostModifier(_Bag bag) =>
      takeBalanceShape(bag) ||
      takeFacing(bag) ||
      takeNamedDestination(bag) ||
      takePlaceCount(bag) ||
      takeAmount(bag) ||
      takeHand(bag) ||
      takeShoulder(bag) ||
      takeSpin(bag) ||
      takeSide(bag) ||
      takeDistance(bag) ||
      takeWhom(bag) ||
      takeStyleWho(bag) ||
      takeFollow(bag) ||
      takeStyle(bag) ||
      takeRingSize(bag) ||
      takeFixed(bag) ||
      takeWhere(bag) ||
      takeMiddle(bag) ||
      takeObject(bag) ||
      // Last: a place a selector or the line's own words name (ECD v2).
      takePlaceOf(bag) ||
      takeCustomPlace(bag);

  /// `to [the] top` or `to [the] bottom` after a lead, where it ends, as the
  /// words of a `custom` destination: only a cast has the ends of the set as
  /// values (ADR-006 §9.4). Words that go on to name a place (`to top place`,
  /// `to top couple's place`) are that place, [takeDestination]'s to read.
  bool takeEndOfSet(_Bag bag) {
    if (at(pos) != 'to') return false;
    final end = at(pos + 1) == 'the' ? pos + 2 : pos + 1;
    if (!const {'top', 'bottom'}.contains(at(end)) ||
        _placeNoun(pos + 1) != null ||
        !bag.put('destination', 'custom')) {
      return false;
    }
    bag.put(
      ecdDestinationTextParam,
      tokens.sublist(pos + 1, end + 1).join(' '),
    );
    pos = end + 1;
    return true;
  }

  /// A phrase after a movement that starts with a comma or `and`: `and back`,
  /// `and face up`, `and balance`, `, to progressed place`, `, robins push`.
  bool takeContinuation(_Bag bag, String rule) {
    final start = pos;
    if (_goesBack.contains(rule) && wordsAt(pos, const ['and', 'back'])) {
      final next = at(pos + 2);
      if (next == null || _boundaryWords.contains(next)) {
        if (bag.has('goBack')) return false;
        pos += 2;
        bag.put('goBack', true);
        return true;
      }
    }
    // `balance forward and back` is one balance: forward, then back, is what
    // a balance is (the maintainer, 10 December 2026).
    if (rule == 'balance' &&
        bag.peek('where') == 'forward' &&
        wordsAt(pos, const ['and', 'back'])) {
      final next = at(pos + 2);
      if ((next == null || _boundaryWords.contains(next)) &&
          bag.put('balanceBack', true)) {
        bag.drop('balanceBack');
        pos += 2;
        return true;
      }
    }
    if (wordsAt(pos, const ['and', 'balance'])) {
      pos += 2;
      return bag.put('balance', true) || _undo(start);
    }
    if (_roleSidesRules.contains(rule) && takeRoleSides(bag)) return true;
    if (at(pos) == 'and' || at(pos) == ',') {
      pos++;
      // Only a movement that holds an end facing reads one after `and`; for
      // any other, `and face up` is a facing step of its own (ECD v2, #2861).
      if (_ruleTakesFacing(rule) && takeFacing(bag)) return true;
      // `, passing by the right shoulder`, `, by the right`: the side, as it
      // would read with no comma. `, finishing in same places`, and after
      // `and` a destination that says it ends the movement (`and finish in
      // original places`).
      final ends = at(start) == ','
          ? (rule == 'lead' && takeEndOfSet(bag)) ||
                takeDestination(bag) ||
                takeStyleWho(bag, last: true) ||
                takeShoulder(bag) ||
                (const {'by', 'giving'}.contains(at(pos)) && takeHand(bag))
          : _finishWords.contains(at(pos)) && takeDestination(bag);
      if (ends) {
        final next = at(pos);
        if (next == null || _boundaryWords.contains(next)) return true;
      }
      pos = start;
    }
    return false;
  }

  /// Whether the movement [rule] reads holds an end facing (ECD v2, #2861).
  /// A turn is a hand or a two-hand turn, which both do.
  static bool _ruleTakesFacing(String rule) =>
      !_holeRules.contains(rule) &&
      (rule == 'turn' ||
          (ecdTaxonomy
                  .resolve(_rules[rule]?.id ?? '')
                  ?.params
                  .containsKey('endFacing') ??
              false));

  /// The words a destination may open with that say a movement ends there.
  static const Set<String> _finishWords = {
    'finishing',
    'finish',
    'ending',
    'end',
    'ends',
  };

  bool _undo(int start) {
    pos = start;
    return false;
  }

  bool takeDestination(_Bag bag) =>
      takeNamedDestination(bag) || takePlaceOf(bag) || takeCustomPlace(bag);

  /// A destination one of [_destinationPhrases] names. A step's words after
  /// its movement try this first (a lead's, [takeEndOfSet] before it), and [takePlaceOf] and [takeCustomPlace]
  /// only once every other reading has failed ([takePostModifier]), so `to
  /// the left three places` stays a side and a count.
  bool takeNamedDestination(_Bag bag) {
    final hit = phraseAt(pos, _destinationPhrases);
    if (hit == null) return false;
    if (!bag.put('destination', hit.$1)) return false;
    pos += hit.$2;
    return true;
  }

  /// The words that open a destination [takePlaceOf] and [takeCustomPlace]
  /// read: `to`, `into`, and the words that say a movement ends there
  /// (`finishing in`), with their length.
  int? _placeLead(int i) {
    final word = at(i);
    if (word == 'to' && _finishWords.contains(at(i + 1)) && at(i + 2) == 'in') {
      return 3;
    }
    if (_finishWords.contains(word) && at(i + 1) == 'in') return 2;
    if (word == 'to' || word == 'into') return 1;
    return null;
  }

  /// The index of the `place` (or `places`, `position`, `positions`) that
  /// ends a destination whose words start at [from], within a few words and
  /// before any connector, or null.
  int? _placeNoun(int from) {
    for (var i = from; i < from + 6 && i < tokens.length; i++) {
      final word = tokens[i];
      if (_boundaryWords.contains(word) || _isBreak(word)) return null;
      if (_placeNouns.contains(word)) {
        return i > from ? i : null;
      }
    }
    return null;
  }

  /// `to first corners' place`, `into 2nd diagonal's place`: the place of
  /// dancers a selector names (`placeOf`, ECD v2, #2860). Dancers whose place
  /// has a value of its own are stored as it (`to partner's place` is
  /// `partnersPlace`, [ecdPlaceOfShorthand]).
  bool takePlaceOf(_Bag bag) {
    final lead = _placeLead(pos);
    if (lead == null) return false;
    var from = pos + lead;
    if (at(from) == 'your') from++;
    final noun = _placeNoun(from);
    if (noun == null) return false;
    final owner = tokens[noun - 1];
    final String stem;
    if (owner.endsWith("'s")) {
      stem = owner.substring(0, owner.length - 2);
    } else if (owner.endsWith("s'")) {
      stem = owner.substring(0, owner.length - 1);
    } else {
      return false;
    }
    if (stem.isEmpty) return false;
    // The display makes the dialect's words possessive as they stand, so a
    // selector it names in the singular ("prev neighbor's place") is read as
    // that word's plural when the singular is not a phrase of its own.
    (String, int)? dancerOwning(String word) {
      tokens[noun - 1] = word;
      final dancer = dancerAt(from);
      tokens[noun - 1] = owner;
      return dancer != null && from + dancer.$2 == noun ? dancer : null;
    }

    final dancer = dancerOwning(stem) ?? dancerOwning('${stem}s');
    if (dancer == null) return false;
    final shorthand = ecdPlaceOfShorthand[dancer.$1];
    if (!bag.put('destination', shorthand ?? 'placeOf')) return false;
    if (shorthand == null) bag.put(ecdDestinationOfParam, dancer.$1);
    pos = noun + 1;
    return true;
  }

  /// Any other place a line says a movement ends in (`to the middle place`,
  /// `ending in Jane's place`), kept as a `custom` destination's words rather
  /// than leaving the line unread (ECD v2, #2860). Only words that end in
  /// `place` or `position` are read so: `to` before anything else is a
  /// preposition the movement reads, or the line is not read. The ends of the
  /// set after a lead are [takeEndOfSet]'s.
  bool takeCustomPlace(_Bag bag) {
    final lead = _placeLead(pos);
    if (lead == null) return false;
    final from = pos + lead;
    final noun = _placeNoun(from);
    if (noun == null) return false;
    // `to change places`, `to face partner's place`: a movement or a facing,
    // not a place. `to the left three places`: a side and a count of places.
    final first = at(from)!;
    if (verbAt(from) != null || first == 'face' || first == 'facing') {
      return false;
    }
    for (var i = from; i < noun; i++) {
      if (_sideWords.containsKey(tokens[i]) || _counts.containsKey(tokens[i])) {
        return false;
      }
    }
    if (!bag.put('destination', 'custom')) return false;
    bag.put(ecdDestinationTextParam, tokens.sublist(from, noun + 1).join(' '));
    pos = noun + 1;
    return true;
  }

  bool takeAmount(_Bag bag) {
    final hit = phraseAt(pos, _amountPhrases);
    if (hit == null) return false;
    var length = hit.$2;
    // `half way round`, `3/4 around`: the ring word adds nothing.
    final after = at(pos + length);
    if (after == 'round' || after == 'around') length++;
    if (!bag.put('amount', hit.$1)) return false;
    bag.put('amountWords', tokens.sublist(pos, pos + length).join(' '));
    // The words travel with the amount; only a ring reads them.
    bag.drop('amountWords');
    pos += length;
    return true;
  }

  /// A bare `1` or `2` after a turn: once or twice round (`arm right 1`; the
  /// maintainer, 23 December 2026).
  bool takeTimesRound(_Bag bag) {
    final times = switch (at(pos)) {
      '1' => 1.0,
      '2' => 2.0,
      _ => null,
    };
    if (times == null || !bag.put('amount', times)) return false;
    pos++;
    return true;
  }

  bool takePlaceCount(_Bag bag) {
    final n = _counts[at(pos) ?? ''];
    final noun = at(pos + 1);
    if (n == null || (noun != 'places' && noun != 'place')) return false;
    if (!bag.put('placeCount', n)) return false;
    pos += 2;
    return true;
  }

  bool takeChanges(_Bag bag) {
    final start = pos;
    final n = _counts[at(pos) ?? ''];
    if (n == null) return false;
    var i = pos + 1;
    var slow = false;
    if (at(i) == 'slow') {
      slow = true;
      i++;
    }
    if (at(i) != 'changes' && at(i) != 'change') return false;
    i++;
    if (at(i) == 'of') i++;
    if (at(i) == 'a') i++;
    if (!bag.put('changes', n)) return _undo(start);
    if (slow && !bag.put('slow', true)) return _undo(start);
    pos = i;
    return true;
  }

  bool takeHand(_Bag bag) {
    final start = pos;
    if (at(pos) == 'by' || at(pos) == 'with' || at(pos) == 'giving') {
      pos++;
      if (at(pos) == 'the') pos++;
    }
    String? hand;
    var viaBy = false;
    final word = at(pos);
    if (word == 'rh') {
      hand = 'right';
      pos++;
    } else if (word == 'lh') {
      hand = 'left';
      pos++;
    } else if (word == 'two' || word == '2' || word == 'both') {
      if (at(pos + 1) == 'hand' || at(pos + 1) == 'hands') {
        hand = 'two';
        pos += 2;
      }
    } else if (word == '2h') {
      hand = 'two';
      pos++;
    } else if (word == 'no' || word == 'without') {
      if (at(pos + 1) == 'hands') {
        hand = 'none';
        pos += 2;
      }
    } else if (_sideWords.containsKey(word)) {
      final noun = at(pos + 1);
      if ((noun == 'hand' || noun == 'hands') && at(pos + 2) == 'across') {
        // `right hands across`: the star's own name keeps its `hands`.
        hand = _sideWords[word];
        pos++;
      } else if (noun == 'hand' || noun == 'hands') {
        hand = _sideWords[word];
        pos += 2;
      } else if (start != pos && noun != 'shoulder' && noun != 'shoulders') {
        // `by the right`: the side after `by` is a hand, except to a
        // movement that passes by a shoulder (`pass P by L`), which reads
        // `handBy`. `by the right shoulder` is [takeShoulder]'s.
        hand = _sideWords[word];
        pos++;
        viaBy = true;
      }
    }
    if (hand == null || !bag.put('hand', hand)) return _undo(start);
    if (viaBy && bag.put('handBy', true)) bag.drop('handBy');
    return true;
  }

  /// `pass right shoulder` before a movement (`pass right shoulder cross`,
  /// `pass right shoulder half hey for three`): the shoulder, rather than the
  /// movement `pass`, when a movement follows it, past any words that may
  /// come before a movement.
  bool takePassingShoulder(_Bag bag) {
    if (at(pos) != 'pass') return false;
    final start = pos;
    final scratch = _Bag();
    var ok = takeShoulder(scratch);
    while (ok && !atEnd && verbAt(pos) == null) {
      if (!takePreModifier(scratch)) ok = false;
    }
    ok = ok && !atEnd && verbAt(pos) != null;
    pos = start;
    return ok && takeShoulder(bag);
  }

  /// `right and left`, `L & R` after a set: the side set to first, and that
  /// the set goes to both sides (#2850).
  bool takeSetSides(_Bag bag) {
    final first = _sideWords[at(pos) ?? ''];
    final second = _sideWords[at(pos + 2) ?? ''];
    if (first == null || at(pos + 1) != 'and' || second == null) return false;
    if (first == second) return false;
    if (!bag.put('side', first)) return false;
    if (!bag.put(ecdSetBothSidesParam, true)) return false;
    pos += 3;
    return true;
  }

  /// `partner follow`, `partners following`, `followed by partner`: who
  /// follows a cast, which no parameter holds, as its words (a cast's note).
  bool takeFollow(_Bag bag) {
    final start = pos;
    if (wordsAt(pos, const ['followed', 'by'])) {
      pos += 2;
      if (takeDancers() == null) return _undo(start);
    } else {
      if (takeDancers() == null) return _undo(start);
      if (!const {'follow', 'follows', 'following'}.contains(at(pos))) {
        return _undo(start);
      }
      pos++;
    }
    if (!bag.put('follow', tokens.sublist(start, pos).join(' '))) {
      return _undo(start);
    }
    return true;
  }

  bool takeShoulder(_Bag bag) {
    final start = pos;
    if (const {'by', 'passing', 'over', 'pass'}.contains(at(pos))) {
      // `passing by the right shoulder`.
      if (at(pos) == 'passing' && at(pos + 1) == 'by') pos++;
      pos++;
      if (at(pos) == 'the') pos++;
    }
    // `Rsh`, `Lsh`: one word for the side and the shoulder.
    final short = _shoulderWords[at(pos) ?? ''];
    final side = short ?? _sideWords[at(pos) ?? ''];
    final noun = short != null ? null : at(pos + 1);
    if (side == null ||
        (short == null &&
            noun != 'shoulder' &&
            noun != 'shoulders' &&
            noun != 'sh')) {
      return _undo(start);
    }
    final length = short != null ? 1 : 2;
    // `right shoulder round` is the movement's own name.
    if (at(pos + length) == 'round') return _undo(start);
    if (!bag.put('shoulder', side)) return _undo(start);
    pos += length;
    return true;
  }

  /// `rsh`, `lsh`: a side and a shoulder in one word.
  static const Map<String, String> _shoulderWords = {
    'rsh': 'right',
    'lsh': 'left',
  };

  /// `the middle` after `up` or `down` (`lead down the middle`), where a lead
  /// or a galop up or down the set goes; no other movement reads it.
  bool takeMiddle(_Bag bag) {
    final where = bag.peek('where');
    if (where != 'up' && where != 'down') return false;
    if (at(pos) != 'the' ||
        !const {'middle', 'centre', 'center'}.contains(at(pos + 1)) ||
        const {'couple', 'couples'}.contains(at(pos + 2))) {
      return false;
    }
    if (!bag.put('middle', true)) return false;
    pos += 2;
    return true;
  }

  bool takeSide(_Bag bag) {
    final start = pos;
    // `to the left`, or `to left` as some write it (but `to right file` is
    // to the dancers).
    final toThe =
        at(pos) == 'to' &&
        (at(pos + 1) == 'the' ||
            (_sideWords.containsKey(at(pos + 1)) && dancerAt(pos + 1) == null));
    if (toThe) pos += at(pos + 1) == 'the' ? 2 : 1;
    final side = _sideWords[at(pos) ?? ''];
    if (side == null || !bag.put('side', side)) return _undo(start);
    if (toThe) bag.put('sideToThe', true);
    pos++;
    return true;
  }

  bool takeSpin(_Bag bag) {
    final hit = phraseAt(pos, _spinPhrases);
    if (hit == null || !bag.put('spin', hit.$1)) return false;
    pos += hit.$2;
    return true;
  }

  bool takeWhere(_Bag bag) {
    final hit = phraseAt(pos, _wherePhrases);
    if (hit == null) return false;
    // `to the middle place`: a place the line names, which [takeCustomPlace]
    // keeps as its words (ECD v2), not the direction `to the middle`.
    if (_placeNouns.contains(at(pos + hit.$2))) return false;
    if (!bag.put('where', hit.$1)) return false;
    pos += hit.$2;
    return true;
  }

  /// `away from partner`, `toward partner`, `towards your partner`, `away
  /// from each other`: a turn single's side relative to the partner (ECD v2,
  /// #2829), into the `partnerSide` slot. `each other` or `one another` is
  /// the partner only when the subject is partners, one couple, or unstated:
  /// neighbors turning away from each other is not a turn from the partner.
  bool takePartnerSide(_Bag bag) {
    final start = pos;
    final String side;
    if (wordsAt(pos, const ['away', 'from'])) {
      side = ecdAwayFromPartner;
      pos += 2;
    } else if (at(pos) == 'toward' || at(pos) == 'towards') {
      side = ecdTowardPartner;
      pos++;
    } else {
      return false;
    }
    if (wordsAt(pos, const ['each', 'other']) ||
        wordsAt(pos, const ['one', 'another'])) {
      final who = bag.peek('who');
      final partnersOfEachOther =
          who == null ||
          (who is List &&
              who.length == 1 &&
              (who.single == 'partners' || _coupleTokens.contains(who.single)));
      if (!partnersOfEachOther) return _undo(start);
      pos += 2;
    } else {
      if (at(pos) == 'your' || at(pos) == 'their') pos++;
      final dancer = dancerAt(pos);
      if (dancer == null || dancer.$1 != 'partners') return _undo(start);
      pos += dancer.$2;
    }
    if (!bag.put('partnerSide', side)) return _undo(start);
    return true;
  }

  /// `, role1s by the right, role2s by the left` after a shoulder move
  /// ([_roleSidesRules]: shoulder round, siding, back to back): each role by
  /// its own shoulder, the two opposite (ECD v2, #2829). A mirror of that
  /// move whose roles' sides are its note, in the `roleSides` slot, worded
  /// as the line words them. Each clause names one
  /// role (`role1s`, or one couple's, `M1`), and the two clauses the two
  /// roles; anything else (`partners by the right, neighbors by the left`,
  /// the same side twice) reads nothing.
  bool takeRoleSides(_Bag bag) {
    final start = pos;
    final clauses = <(int, String, String)>[];
    while (clauses.length < 2 && at(pos) == ',') {
      pos++;
      final from = pos;
      final dancers = takeDancers();
      final role = dancers == null ? null : _roleOfDancers(dancers);
      if (role == null || at(pos) != 'by') return _undo(start);
      pos++;
      if (at(pos) == 'the') pos++;
      final side = _sideWords[at(pos) ?? ''];
      if (side == null) return _undo(start);
      pos++;
      if (at(pos) == 'shoulder' || at(pos) == 'shoulders') pos++;
      clauses.add((role, side, tokens.sublist(from, pos).join(' ')));
    }
    final next = at(pos);
    if (clauses.length != 2 ||
        clauses[0].$1 == clauses[1].$1 ||
        clauses[0].$2 == clauses[1].$2 ||
        (next != null && !_boundaryWords.contains(next))) {
      return _undo(start);
    }
    final note = '${clauses[0].$3}, ${clauses[1].$3}';
    if (!bag.put('roleSides', note)) return _undo(start);
    return true;
  }

  /// 1 or 2 when every one of [dancers] is of that role (`role1s`, or a
  /// couple's, `onesRole1`), else null.
  static int? _roleOfDancers(List<String> dancers) {
    int? roleOf(String token) => token == 'role1s' || token.endsWith('Role1')
        ? 1
        : token == 'role2s' || token.endsWith('Role2')
        ? 2
        : null;
    final roles = dancers.map(roleOf).toSet();
    return roles.length == 1 ? roles.single : null;
  }

  /// `face up`, `facing out`, `to face partner`, `end facing first corner`:
  /// an end facing after a movement ([takeFacingValue]).
  bool takeFacing(_Bag bag) {
    final start = pos;
    if (at(pos) == 'face' || at(pos) == 'facing') {
      pos++;
    } else if (at(pos) == 'to' && at(pos + 1) == 'face') {
      pos += 2;
    } else if ((at(pos) == 'end' || at(pos) == 'ending') &&
        at(pos + 1) == 'facing') {
      // `, end facing up`: the words the dolphin hey's display writes (ECD
      // v2, #2861).
      pos += 2;
    } else {
      return false;
    }
    return takeFacingValue(bag) || _undo(start);
  }

  /// The way dancers face, after `face` or a facing step's verb: `up`,
  /// `down`, `in` or `out`, or the dancers faced (`partner`, `your corner`,
  /// `first corners`), which is `facingDancer` with the selector in
  /// `endFacingWhom` (ECD v2, #2861).
  bool takeFacingValue(_Bag bag) {
    final start = pos;
    final facing = _facingWords[at(pos) ?? ''];
    if (facing != null) {
      if (!bag.put('endFacing', facing)) return false;
      pos++;
      return true;
    }
    final dancer = dancerAt(pos, asFaced: true);
    if (dancer == null ||
        dancer.$1 == ParamVocab.unspecified ||
        !ecdSelectors.contains(dancer.$1) ||
        !bag.put('endFacing', ecdEndFacingDancer) ||
        !bag.put(ecdEndFacingWhomParam, dancer.$1)) {
      return _undo(start);
    }
    pos += dancer.$2;
    return true;
  }

  bool takeDistance(_Bag bag) {
    final start = pos;
    if (at(pos) == 'a') pos++;
    final word = at(pos);
    if (word != 'double' && word != 'single') return _undo(start);
    // `single file` is a flag, not a distance.
    if (word == 'single' && at(pos + 1) == 'file') return _undo(start);
    if (!bag.put('distance', word!)) return _undo(start);
    pos++;
    return true;
  }

  bool takeStyle(_Bag bag) {
    final style = _styleWords[at(pos) ?? ''];
    if (style == null || !bag.put('style', style)) return false;
    pos++;
    return true;
  }

  /// `role2s push`, `1s draw`: who pushes or draws a poussette (§7.5). With
  /// [last], only where nothing follows in the step, so that a comma before a
  /// step of its own (`, 2s draw 1s`) leaves [bag] as it was.
  bool takeStyleWho(_Bag bag, {bool last = false}) {
    final start = pos;
    final dancers = takeDancers();
    if (dancers == null) return false;
    final style = _styleWords[at(pos) ?? ''];
    if (style == null || (style != 'push' && style != 'draw')) {
      return _undo(start);
    }
    final next = at(pos + 1);
    if (last && next != null && !_boundaryWords.contains(next)) {
      return _undo(start);
    }
    if (!bag.put('styleWho', dancers) || !bag.put('style', style)) {
      return _undo(start);
    }
    pos++;
    return true;
  }

  bool takeRingSize(_Bag bag) {
    // `circle four`, `circle of six`, `circle hands six`, `circle 4 hands`.
    final start = pos;
    if (at(pos) == 'of' || at(pos) == 'hands') pos++;
    final n = _counts[at(pos) ?? ''];
    if (n == null || n < 4 || n.isOdd) return _undo(start);
    // A count before `places`/`changes` is not a ring.
    final after = at(pos + 1);
    if (after == 'places' || after == 'place' || after == 'changes') {
      return _undo(start);
    }
    if (!bag.put('ringSize', n)) return _undo(start);
    pos++;
    if (at(start) != 'hands' && at(pos) == 'hands' && at(pos + 1) != 'across') {
      pos++;
    }
    return true;
  }

  bool takeFormation(_Bag bag) {
    final start = pos;
    if (wordsAt(pos, const ['in', 'a', 'ring'])) {
      pos += 3;
      return bag.put('formation', 'inARing') || _undo(start);
    }
    return takeBalanceShape(bag) || _takeLinesFormation(bag);
  }

  /// A balance's set shape (ECD taxonomy v2, #2809), as the app writes it
  /// (`in a diamond`), before or after the movement. Only a balance takes
  /// one; on any other movement the figure does not validate, and the line
  /// reads as it did before.
  bool takeBalanceShape(_Bag bag) {
    final start = pos;
    for (final (words, token) in _balanceShapes) {
      if (wordsAt(pos, words)) {
        pos += words.length;
        return bag.put('formation', token) || _undo(start);
      }
    }
    return false;
  }

  /// `lines`, or lines of three to six, before the movement.
  bool _takeLinesFormation(_Bag bag) {
    final start = pos;
    if (at(pos) != 'lines' && at(pos) != 'line') return false;
    if (at(pos) == 'lines' && at(pos + 1) != 'of') {
      // `lines forward and back` names the movement's own lines (§7.5).
      pos++;
      return bag.put('lines', true) || _undo(start);
    }
    if (at(pos + 1) == 'of') {
      final n = _counts[at(pos + 2) ?? ''];
      final value = switch (n) {
        3 => 'linesOfThree',
        4 => 'linesOfFour',
        5 => 'linesOfFive',
        6 => 'linesOfSix',
        _ => null,
      };
      if (value == null) return false;
      pos += 3;
      return bag.put('formation', value) || _undo(start);
    }
    return false;
  }

  /// Fixed words with one meaning wherever they appear.
  bool takeFixed(_Bag bag) {
    final start = pos;
    bool flag(String slot, int length) {
      if (!bag.put(slot, true)) return _undo(start);
      pos += length;
      return true;
    }

    if (wordsAt(pos, const ['single', 'file'])) return flag('singleFile', 2);
    // "double" names both couples moving only right before a figure eight
    // or a Mad Robin; before any other word it is a distance.
    if (at(pos) == 'double' &&
        const {'figure_eight', 'mad_robin'}.contains(verbAt(pos + 1)?.rule)) {
      return flag('double', 1);
    }
    if (at(pos) == 'slow') return flag('slow', 1);
    if (at(pos) == 'open') return flag('open', 1);
    if (at(pos) == 'cloverleaf') return flag('cloverleaf', 1);
    // `mirror shoulder round`, `mirror siding`, `mirror turn` (ECD v2,
    // #2829). Only before a movement that takes a mirror ([_mirrorRules]):
    // a mirror hey is a movement of its own. `mirror handy hand turn` is how
    // sources word a mirror hand turn: each pair turns by its handy hand,
    // so the two pairs turn by opposite hands. A siding's style may come
    // between (`mirror swirly siding`), and so may `and face` or `to face`
    // after a turn, which [readStep] reads back as the turn.
    if (at(pos) == 'mirror') {
      if (_takesMirror(verbAt(pos + 1))) return flag('mirror', 1);
      if (at(pos + 1) == 'handy' && _isTurn(verbAt(pos + 2))) {
        return flag('mirror', 2);
      }
      if (_styleWords.containsKey(at(pos + 1)) &&
          verbAt(pos + 2)?.rule == 'siding') {
        return flag('mirror', 1);
      }
    }
    if (wordsAt(pos, const ['balance', 'and']) &&
        const {'box', 'swat'}.contains(at(pos + 2))) {
      return flag('balance', 2);
    }
    if (wordsAt(pos, const ['with', 'a', 'half', 'sashay'])) {
      return flag('halfSashay', 4);
    }
    return false;
  }

  /// `with X`, `to X`, `around X`, `through X`, `starting with X`: the
  /// dancers acted with.
  bool takeWhom(_Bag bag) {
    final start = pos;
    final String via;
    if (wordsAt(pos, const ['starting', 'with'])) {
      via = 'starting with';
      pos += 2;
    } else if (const {
      'to',
      'with',
      'around',
      'round',
      'through',
      'past',
    }.contains(at(pos))) {
      via = at(pos) == 'round' ? 'around' : at(pos)!;
      pos++;
    } else {
      return false;
    }
    final dancers = takeDancersNotPlace();
    if (dancers == null || !bag.put('whom', dancers)) return _undo(start);
    bag.put('whomVia', via);
    return true;
  }

  /// `with X` before the movement (`with neighbor, half poussette`).
  bool takeWithWhom(_Bag bag) {
    final start = pos;
    if (at(pos) != 'with') return false;
    pos++;
    final dancers = takeDancers();
    if (dancers == null || !bag.put('whom', dancers)) return _undo(start);
    bag.put('whomVia', 'with');
    if (at(pos) == ',') pos++;
    return true;
  }

  /// [takeDancers], except that a numbered dancer's code that only owns a
  /// place is not read as the dancers: `to N2 neighbor's place` is the place
  /// of the second neighbors, not `N2` and some words left over, and `to N2
  /// place` is a place [takeCustomPlace] keeps as words, as they read before
  /// the codes were dancers (#2981). Anything else is [takeDancers].
  List<String>? takeDancersNotPlace() {
    final start = pos;
    final dancers = takeDancers();
    if (dancers == null) return null;
    final named = tokens.sublist(start, pos);
    if (!named.any(_codeFirstWords.contains)) return dancers;
    final next = at(pos);
    final ownsPlace =
        _placeNouns.contains(next) ||
        (next != null &&
            (next.endsWith("'s") || next.endsWith("s'")) &&
            _placeNouns.contains(at(pos + 1)));
    if (!ownsPlace) return dancers;
    pos = start;
    return null;
  }

  /// Dancers named after the movement with no preposition (`turn partner`).
  bool takeObject(_Bag bag) {
    final start = pos;
    final dancers = takeDancers();
    if (dancers == null || !bag.put('object', dancers)) return _undo(start);
    return true;
  }
}

/// [side] with a cross, a cast, or a cross and a cast said just before a
/// double figure eight, with no stop, `;` or `then` between them, read as
/// who starts it (#2863): "1s cast and 2s cross up, double figure 8" is one
/// figure eight with `casts: ones` and `crosses: twos`. [joins] is the
/// connector before each step, or a stop where one was dropped to read the
/// line ([_sentences]) and stood between two steps; a `;` ends a clause, which is read on its own. Those
/// are every clear divider; on one line with no clear
/// divider between them, the steps are one figure (the maintainer's ruling
/// of 12 December 2026; which words divide is the author's call). [side]
/// is returned as it is when no such steps are there.
///
/// The author's calls, besides the dividers:
/// - Each cross or cast names its own dancers, one couple
///   ([_figureEightStartGroups]), not the same couple as the other.
/// - It may also say which way it goes ("cross up"), which has no param on
///   the figure eight, so that step is kept as the figure's note in its
///   canonical words ("twos cross up").
/// - A cross or cast just before the figure eight that is not a start (it
///   says more, such as a place, or names no couple of its own) keeps every
///   step as it is, so a start is never read in half.
/// - It reads at most the two steps just before the figure eight; a cross
///   or cast before those stays its own step.
/// - On a line with `as` or `while` ([alone] false), only a whole start,
///   a cross and a cast, is read: the other side may hold the rest of it
///   ("1s cast while 2s cross up, double figure 8", "2s cross up, double
///   figure 8 while 1s cast").
/// - Run after [_inheritWho], so later steps keep the subject the line gives
///   them; the figure eight keeps a `who` only when the line states it of
///   the figure eight itself.
List<_Step> _foldFigureEightLead(
  List<_Step> side,
  List<String?> joins, {
  required bool alone,
}) {
  final k = side.lastIndexWhere(
    (step) =>
        step.move == ecdFigureEightMoveId &&
        step.params['double'] == true &&
        step.note == null &&
        !step.params.keys.any(ecdFigureEightStartParams.contains),
  );
  if (k < 1 || joins.length != side.length) return side;
  final eight = side[k];
  final params = {...eight.params};
  if (!eight.statedWho) params.remove('who');
  String? note;
  var start = k;
  while (start > 0 &&
      k - start < 2 &&
      joins[start] != 'then' &&
      joins[start] != _sentenceBreak) {
    final step = side[start - 1];
    final key = switch (step.move) {
      'ecd_cross' => ecdFigureEightCrossesParam,
      'ecd_cast' => ecdFigureEightCastsParam,
      _ => null,
    };
    if (key == null) break;
    final who = step.params['who'];
    final said = {
      for (final MapEntry(:key, :value) in step.params.entries)
        if (key != 'who' && key != 'beats') key: value,
    };
    if (params.containsKey(key) ||
        step.note != null ||
        !step.statedWho ||
        who is! List ||
        who.length != 1 ||
        !_figureEightStartGroups.contains(who.single) ||
        // Only which way it goes, which its canonical words keep as said.
        said.keys.any((k) => !const {'where', 'direction'}.contains(k))) {
      return side;
    }
    params[key] = who.single;
    if (said.isNotEmpty) {
      final words = FigureRenderer(
        ecdTaxonomy,
      ).renderCanonical(Figure(move: step.move, params: step.params));
      note = note == null ? words : '$words; $note';
    }
    start--;
  }
  if (start == k) return side;
  if (!alone &&
      (params[ecdFigureEightCrossesParam] == null ||
          params[ecdFigureEightCastsParam] == null)) {
    return side;
  }
  if (params[ecdFigureEightCrossesParam] != null &&
      params[ecdFigureEightCrossesParam] == params[ecdFigureEightCastsParam]) {
    return side;
  }
  // No validation here: each param added names one of
  // [_figureEightStartGroups], a value both take, so the folded figure is
  // invalid only if the figure eight was, which [_figureOf] rejects either
  // way.
  return [
    ...side.take(start),
    _Step(ecdFigureEightMoveId, params, note: note, statedWho: eight.statedWho),
    ...side.skip(k + 1),
  ];
}

/// The couples a parsed line may name as who crosses or casts to start a
/// double figure eight (#2863): a numbered couple, not a role, a corner, a
/// single dancer or everyone (the author's call): each of [_coupleTokens].
final Set<String> _figureEightStartGroups = {..._coupleTokens};

/// [side] with the first step's stated subject given to each later step that
/// states none, as "1st corners set and turn single" is read (§8.1).
List<_Step> _inheritWho(List<_Step> side) {
  if (side.isEmpty) return side;
  final first = side.first;
  final who = first.statedWho ? _whoParam(first) : null;
  if (who == null) return side;
  // A later step that names other dancers (`1s cast and 2s lead up, double
  // figure 8`) leaves it unclear whose the steps after it are, so no step
  // takes a subject it does not state.
  if (side.skip(1).any((step) => step.statedWho)) return side;
  return [
    first,
    for (final step in side.skip(1))
      step.statedWho || !_takesWho(step.move) ? step : _withWho(step, who),
  ];
}

Object? _whoParam(_Step step) => step.move == modifierMove
    ? ((step.params['figures'] as List).first as _Step).params['who']
    : step.params['who'];

bool _takesWho(String move) =>
    move == modifierMove ||
    (!_ringMoves.contains(move) &&
        (ecdTaxonomy.resolve(move)?.params.containsKey('who') ?? false));

/// Movements danced by a ring or by more dancers than one step's subject
/// usually names: "1s set and circle left" does not say the 1s circle alone,
/// so such a step never takes an earlier step's subject (R2).
const Set<String> _ringMoves = {
  'ecd_circle',
  'ecd_star',
  'ecd_chain',
  'ecd_rights_and_lefts',
  'ecd_grand_chain',
  'ecd_right_left_through',
  'ecd_circular_hey',
  'ecd_dolphin_hey',
  'ecd_hey_for_three',
  'ecd_hey_for_four',
  'ecd_hey_for_five',
  'ecd_hey_for_six',
  'ecd_mirror_hey',
  // Danced by the set round a ring (#2874).
  'ecd_spiral',
  'ecd_tandem_reel',
  'ecd_form_long_wave',
  'ecd_poussette',
  'ecd_contra_corners',
  'ecd_chevron',
};

_Step _withWho(_Step step, Object who) {
  if (step.move == modifierMove) {
    final children = step.params['figures'] as List;
    final core = children.first as _Step;
    return _Step(modifierMove, {
      ...step.params,
      'figures': [_withWho(core, who), ...children.skip(1)],
    });
  }
  if (step.params.containsKey('who') || !_takesWho(step.move)) return step;
  return _Step(step.move, {'who': who, ...step.params}, note: step.note);
}

/// The figure for one side of a line: one step, or a sequence of them.
Figure? _assemble(List<_Step> steps, int beats) {
  final figures = <Figure>[];
  for (final step in steps) {
    final figure = _figureOf(step);
    if (figure == null) return null;
    figures.add(figure);
  }
  // A count outside the beats range is left to the range check, as contra's
  // parser leaves it: the line is not read, so it stays custom.
  if (!_beatsInRange(beats)) return null;
  if (figures.length == 1) {
    final only = figures.single;
    if (beats <= 0) return only;
    if (only.isContainer) return _withSpan(only, beats);
    return only.copyWith(params: {...only.params, 'beats': beats});
  }
  final span = beats > 0 ? beats : figures.map(_beatsOf).fold(0, _sum);
  if (!_beatsInRange(span)) return null;
  return Figure.sequence(figures: figures, beats: span);
}

int _sum(int a, int b) => a + b;

/// The counts a figure's `beats` may hold ([ParamKind.beats]: 0 to 64).
bool _beatsInRange(int beats) => beats >= 0 && beats <= 64;

/// One step as a figure, validated against the ECD taxonomy alone.
Figure? _figureOf(_Step step) {
  if (step.move == modifierMove) {
    final children = [
      for (final child in step.params['figures'] as List)
        _figureOf(child as _Step),
    ];
    if (children.any((c) => c == null)) return null;
    final core = children.first!;
    return Figure.modifier(
      figures: [for (final c in children) c!],
      beats: _beatsOf(core),
      title: step.params['title'] as String?,
    );
  }
  final figure = Figure(move: step.move, params: step.params, note: step.note);
  final invalid = ecdTaxonomy
      .validateFigure(figure)
      .any((i) => i.severity == ValidationSeverity.error);
  return invalid ? null : figure;
}

/// The beats [figure] lasts: its own, or its movement's default.
int _beatsOf(Figure figure) {
  if (figure.isContainer) return figure.beats;
  final beats = ecdTaxonomy.effectiveParams(figure)['beats'];
  return beats is int ? beats : 0;
}

Figure _withSpan(Figure container, int beats) =>
    container.copyWith(params: {...container.params, 'beats': beats});

/// [text], one line of an English dance as an import reads it (the CSV
/// import's English rows, and the export's join check, which must read a line
/// back as the import will), by the ECD grammar
/// ([parseEcdFigureLine], which reads a sequence such as `partners set and
/// turn single`). A `;` line is read clause by clause first
/// ([recognizeEcdLine]), as the dance editor reads one, unless it has a bar
/// range, which the editor too keeps whole; only when a clause does not read
/// on its own is the line's whole reading taken ([parseEcdFigureLine]): a
/// custom, or a structured figure, where its `;` joins a sequence or, before
/// a `while`/`as` clause (`1s cast down; while 2s lead up`), a meanwhile. The
/// line's count goes on its first
/// figure and its progression mark on the last; as an import reads any
/// counted `;` line (#2602), and unlike the editor, a later figure with no
/// count of its own stores 0, sharing the line's count (a sequence keeps the
/// span it is read with). Any clause that does not read leaves the line's
/// whole reading, one figure. A clause that is only a facing is the facing of
/// the figure before it ([foldEcdFacings]).
List<Figure> readEcdLineFigures(
  String text, {
  int beats = 0,
  bool progression = false,
  int? ringDancers,
  String meter = '',
}) {
  final whole = parseEcdFigureLine(
    text,
    beats: beats,
    progression: progression,
    ringDancers: ringDancers,
    meter: meter,
  );
  final clauses = splitTopLevel(text, ';');
  // A line with a bar range (`(1-4) partners set; (5-8) turn single`) keeps
  // its one reading, as the editor keeps such a line whole: a clause read on
  // its own would take its range for a note and lose the count.
  // Clauses first, though the whole line may read too (as a sequence): the
  // export joins figures with `; ` and reads each back as its own figure.
  if (whole == null ||
      clauses.length < 2 ||
      ecdBarCount(text, meter: meter) != null ||
      clauses.any((c) => ecdBarCount(c, meter: meter) != null)) {
    return [?whole];
  }
  final figures = <Figure>[];
  for (final (i, clause) in clauses.indexed) {
    final figure = recognizeEcdLine(
      scrubFigureText(clause),
      beats: i == 0 ? beats : 0,
      ringDancers: ringDancers,
    );
    if (figure == null) return [whole];
    figures.add(
      i > 0 && beats > 0 && !figure.params.containsKey('beats')
          ? figure.copyWith(params: {...figure.params, 'beats': 0})
          : figure,
    );
  }
  // Each clause read on its own may name the figure before it again.
  if (_namedFigureRepeats(figures)) return [whole];
  final folded = foldEcdFacings(figures, clauses);
  if (progression) {
    folded.last = folded.last.copyWith(progression: true);
  }
  return folded;
}
