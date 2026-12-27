import '../model/figure.dart';
import '../taxonomy/contra_taxonomy.dart';
import '../taxonomy/taxonomy.dart';
import 'callersbox_figure_dialect.dart'
    show
        forwardAndBackSideFrontEnd,
        hasTopLevelSeparator,
        isTcbFacingStatement,
        lineWithTrailingFacings,
        tcbFigureFrontEnd,
        tcbNamedModifier;
import 'figure_parser.dart';
import 'figure_text_scrub.dart';
import 'free_text_entry.dart' show displayedForwardAndBackSide;
import 'recognizer_guard.dart';
import 'structured_draft.dart' show customFigure;

/// Moves that can be the CORE of a `while` modifier: whole-set moves whose
/// dancing another group can change without becoming a separate group. A
/// forward and back in any formation is one, as long lines (its alias) is.
const Set<String> _whileCoreMoves = {'long_lines', 'forward_and_back', 'slice'};

/// Moves that MODIFY a [_whileCoreMoves] core when written after `while`, and
/// the figure before them on a Caller's Companion comma line (#1975).
const Set<String> whileModifierMoves = {'roll_away', 'give_and_take'};

/// The regex both front-ends split a `while` line on. `whiles` is ContraDB's
/// spelling; `while` alone would cut it mid-word without the word boundary.
final RegExp whileConnective = RegExp(r'\bwhiles?\b', caseSensitive: false);

/// Decides whether the two [sides] of an `A while B` line are a **modifier**
/// (`B` changes how `A`, a whole-set move, is danced) and, if so, builds the
/// [Figure.modifier] container. Returns `null` for anything else, so each
/// front-end keeps its existing behaviour for the line: ContraDB builds a
/// [Figure.meanwhile] (two groups acting at once), Caller's Box only where both
/// sides read ([readTcbWhileLine]).
///
/// The one place both front-ends make this call, so they cannot drift apart. A
/// line is a modifier only when it is exactly two structured sides in
/// core-first order: `long_lines`, `forward_and_back` or `slice`, then `roll_away` or
/// `give_and_take` (ContraDB's take-only `give: false` included; `give` is not
/// inspected). A custom side, a container side, a reversed order and any other
/// pairing all decline: the reversed line does not say which side is the core,
/// and a genuine `larks X while robins Y` is two groups.
///
/// The source states one combined beat total, which rides on the container
/// ([beats]); the children carry none, the same rule the `||` fan-out follows.
Figure? whileModifierContainer(
  List<Figure> sides, {
  required int beats,
  bool progression = false,
}) {
  if (sides.length != 2) return null;
  final core = sides[0];
  final modifier = sides[1];
  if (core.isCustom || core.isContainer) return null;
  if (modifier.isCustom || modifier.isContainer) return null;
  if (!_whileCoreMoves.contains(core.move)) return null;
  if (!whileModifierMoves.contains(modifier.move)) return null;
  return Figure.modifier(
    figures: sides,
    beats: beats < 0 ? 0 : beats,
    progression: progression,
  );
}

/// Whether every one of [sides], the parts of a `||` or `while` line, only
/// says which way its dancers face: `Men face down || Women face up` (the
/// Caller's Box 18327 and 18328). Nothing is danced on either side, so the
/// line is one line of text and not two sides of text, as the Caller's Box
/// import keeps the same words joined by a comma *(agent's call, from the maintainer's ruling of 23
/// December 2026 that the Caller's Box import makes such a line the note of
/// the figure before it, "text when it is first")*.
bool everySideFaces(List<String> sides, {String Function(String)? scrub}) =>
    sides.length > 1 &&
    sides.every((s) => isTcbFacingStatement((scrub ?? scrubFigureText)(s)));

/// [figures], a line's reading once nothing more can read its sides, or, where
/// the line is an `A || B` or an `A while B` neither side of which reads as a
/// figure, the line as one text, [whole]: split, it is still only text (the
/// maintainer, 27 December 2026, of a `while`: "if neither side reads the whole
/// thing should stay text", and the same day of a `||`). Every import and typed
/// entry end their reading of a line here, but the Caller's Box, which reads some
/// sides by the figure before the line and so ends a dance's with
/// [withUnreadPairsWhole].
///
/// A side counts as read only where the line's own reading made it a figure. Some
/// would read as a line of their own, and don't here. Re-check splits a stored line
/// itself, so in a contra dance it finds in the one text what it found in the two:
/// one side of `[All eight] In a ring, go forward and back while partner roll away
/// (M roll L, W side-step R)` (the Caller's Box 16357), and none of `Men walk
/// forward; form long wave in center || Women stay` (10834) *(agent's call, over
/// keeping both lines split)*.
///
/// [line] is what was read. A caller's shorthand that stands for two such texts has
/// neither a `||` nor a `while`, so it still gives the figure the caller saved, not
/// its token.
///
/// The text keeps the count the split line stated where [whole] reads less off
/// the line.
List<Figure> withUnreadSidesWhole(
  List<Figure> figures,
  String line,
  Figure Function() whole,
) {
  if (figures.length != 1) return figures;
  final read = figures.single;
  if (!isUnreadPair(read)) return figures;
  if (!hasTopLevelSeparator(line, '||') &&
      splitTopLevelOnWord(line, whileConnective) == null) {
    return figures;
  }
  final text = whole();
  return [
    if (read.beats > text.beats)
      text.copyWith(params: {...text.params, 'beats': read.beats})
    else
      text,
  ];
}

/// [figures], the figures of a dance from the Caller's Box once every pass has
/// read them, with each `A || B` no side of which reads as the one text it was
/// written as (see [withUnreadSidesWhole]). A step of a titled block keeps its
/// sides, as before: a block is never half-structured, so one with a step of text
/// would be text itself, and four of the corpus's ten blocks with such a step have
/// one that reads, as dance 17611 does *(agent's call)*.
List<Figure> withUnreadPairsWhole(List<Figure> figures) => [
  for (final figure in figures)
    if (isUnreadPair(figure))
      customFigure(
        [
          for (final side in figure.subFigures) side.params['text'],
        ].join(' || '),
        beats: figure.beats,
        progression: figure.progression,
        origin: CustomOrigin.importGap,
      ).copyWith(note: figure.note)
    else
      figure,
];

/// Whether [figure] is two or more things at once, none of which an import read. A
/// side of the caller's own, a custom figure they wrote, is not one.
bool isUnreadPair(Figure figure) =>
    figure.isMeanwhile &&
    figure.subFigures.every(
      (side) => side.isCustom && side.customOrigin == CustomOrigin.importGap,
    );

/// One side of a meanwhile (`A || B`, `A while B`) or of a `while` modifier,
/// read with [frontEnd] as [parseFigureLine] reads it. A side that reads as
/// custom text is then read as a forward and back the way a line of its own
/// is (#2808): by the Caller's Box reading (`Ones go forward and back`,
/// [forwardAndBackSideFrontEnd]) and by the typed-line reading (`lines of
/// eight forward and back`, `role2s forward and back`,
/// [displayedForwardAndBackSide]). Either takes only a shape or a group of
/// dancers it names, so a side such as `partners rock forward and back` stays
/// custom text. A side either reading reads as anything but a forward and
/// back (long lines being one) is left as [frontEnd] read it.
///
/// Before this, each front end read a side with its own grammar alone, so a
/// side that named a custom formation stayed custom text although the same
/// words on a line of their own did not (the maintainer's ask, 2026-12-12,
/// recorded in the description of the PR that adds it; running both readings,
/// and keeping only a forward and back, is the agent's call).
Figure? parseMeanwhileSide(
  String side, {
  required Taxonomy? taxonomy,
  required String Function(String)? scrub,
  required FigureFrontEnd frontEnd,
}) {
  final read = parseFigureLine(
    side,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: frontEnd,
  );
  if (read == null || !read.isCustom) return read;
  return forwardAndBackSide(side, taxonomy: taxonomy, scrub: scrub) ??
      (identical(frontEnd, tcbFigureFrontEnd)
          ? lineWithTrailingFacings(side, taxonomy: taxonomy, scrub: scrub)
          : null) ??
      // T6 batch E: a side `Slice left; men give-and-take neighbor N2` is the
      // modifier a line of its own is, as Re-check reads a stored side
      // (agent's call, from a review).
      (identical(frontEnd, tcbFigureFrontEnd)
          ? tcbNamedModifier(
              side,
              beats: 0,
              progression: false,
              taxonomy: taxonomy,
              scrub: scrub,
            )
          : null) ??
      read;
}

/// [side], one side of a meanwhile or a part of a `while` modifier, as a
/// forward and back the way a line of its own reads one (#2808): by the
/// Caller's Box reading ([forwardAndBackSideFrontEnd]), then the typed-line
/// reading ([displayedForwardAndBackSide]). Null when neither reads it as a
/// `forward_and_back` or `long_lines`, whatever else either would make of it.
/// [parseMeanwhileSide] tries it on a side its front end left custom, and
/// Re-check (`reparseImportGapFigures`) on a stored custom side.
Figure? forwardAndBackSide(
  String side, {
  required Taxonomy? taxonomy,
  String Function(String)? scrub,
}) {
  bool isForwardAndBack(Figure? f) =>
      f != null &&
      !f.isCustom &&
      (f.move == 'forward_and_back' || f.move == 'long_lines');
  final caller = parseFigureLine(
    side,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: forwardAndBackSideFrontEnd,
  );
  if (isForwardAndBack(caller)) return caller;
  final String scrubbed;
  try {
    scrubbed = (scrub ?? scrubFigureText)(side);
  } catch (e, st) {
    rethrowRecognizerError(e, st);
    // The scrub's failure is [parseFigureLine]'s to report: it already read
    // the side as custom text (or, for an Error while assertions are on, threw
    // it, #2998).
    return null;
  }
  final typed = displayedForwardAndBackSide(
    scrubbed,
    taxonomy ?? contraTaxonomy,
  );
  return isForwardAndBack(typed) ? typed : null;
}
