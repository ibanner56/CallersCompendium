/// Reading a line of text as figures borrowed from another dance form
/// (ADR-010 §4.4): the one rule free-text entry, Re-check unrecognized
/// figures and the importers that route through it share.
library;

import '../model/enums.dart';
import '../model/figure.dart';
import '../taxonomy/figure_counterparts.dart';
import '../taxonomy/form_figures.dart' show figureFitsForm;
import '../taxonomy/taxonomy.dart';
import '../taxonomy/user_figure_use.dart' show hasUserFigureReferenceKeys;
import 'callersbox_figure_dialect.dart' show isPassListSequence;

/// Whether [figures] holds a line its reader did not read: a custom line
/// the reader made of it ([CustomOrigin.importGap]), at any depth. A custom
/// the user entered as such, or one a shorthand expands to, is a reading.
bool leavesLineUnread(Iterable<Figure> figures) => figures.any(
  (f) => f.isContainer
      ? leavesLineUnread(f.subFigures)
      : f.isCustom && f.customOrigin == CustomOrigin.importGap,
);

/// Whether a dance of [danceForm] takes [figures], a line's reading with
/// [lender]'s grammar, as borrowed figures (ADR-010 §4.4): the whole line
/// reads, every figure (each leaf of a container) is a figure of [lender]'s
/// own taxonomy that resolves there, and none of them is shadowed in the
/// dance ([FigureCounterparts.isShadowed]). An empty reading, a custom line
/// anywhere in it, or a figure of a third form is not taken.
bool takesBorrowedReading(
  List<Figure> figures,
  DanceForm danceForm,
  DanceForm lender, {
  FigureCounterparts? counterparts,
}) {
  final c = counterparts ?? shippedCounterparts;
  final lenderTaxonomy = c.registry.ownTaxonomy(lender);
  if (lenderTaxonomy == null || figures.isEmpty) return false;
  bool takes(Figure f) {
    if (f.isContainer) {
      return f.subFigures.isNotEmpty && f.subFigures.every(takes);
    }
    return !f.isCustom &&
        c.registry.formOfMoveId(f.move) == lender &&
        lenderTaxonomy.resolve(f.move) != null &&
        !c.isShadowed(f.move, danceForm);
  }

  return figures.every(takes);
}

/// The figures a line gives as borrowed figures in a dance of [danceForm],
/// or null when it gives none (ADR-010 §4.4). Call it only when the dance's
/// own form's grammar did not read the line: the dance's own reading always
/// wins.
///
/// The line is tried with each of the dance's lending forms in turn
/// ([FigureCounterparts.lendingFormsOf]), and **the first that reads it
/// decides** (the maintainer's decision, 14 December 2026, #2903 comment
/// 7691973473): its reading is taken when [takesBorrowedReading] does and
/// no figure of it is one an earlier lender has one of its own like (the
/// maintainer, 14 December 2026: `ecd_mad_robin` in a square dance is
/// contra's to read), and
/// otherwise (a figure of it shadowed in the dance, say) the line gives
/// none, whatever a later lender would make of it. A lender *reads* the line
/// when [read] gives it a non-empty reading that leaves nothing unread
/// ([leavesLineUnread]: no import-gap custom line at any depth); a null or
/// empty reading, or one with a line left unread, passes the line on to the
/// next lender *(agent's call: "reads the whole line" is the readers' own
/// test of a line read, so a reading holding a figure of a third form, or a
/// custom line the user's words made, still decides, and is not taken)*.
///
/// [read] reads the line as the caller reads one of a dance whose form's
/// taxonomy is the one it is given (`TaxonomyRegistry.forForm` of the
/// lending form), and returns null or an empty list when it reads nothing,
/// or when the caller has no reader for that form. A form that borrows from
/// none never calls [read].
///
/// [line] is the text being read. A line that says `loop` outside a bracketed
/// aside is not read with the English grammar: contra reads a loop itself, as
/// a cast of 0 places, and keeps one it does not read as text (the
/// maintainer, 12 December 2026), where the English grammar would make it a
/// turn single (#2967) *(agent's call)*. The English grammar is then treated
/// as not reading it, though it would, so the next lender, if any, is tried:
/// an exception to the first reader deciding *(agent's call, ADR-010 §9)*.
List<Figure>? readBorrowedFigures(
  DanceForm? danceForm,
  List<Figure>? Function(Taxonomy lenderTaxonomy) read, {
  required String line,
  FigureCounterparts? counterparts,
}) {
  if (danceForm == null) return null;
  final c = counterparts ?? shippedCounterparts;
  final saysLoop = _loopWord.hasMatch(line.replaceAll(_aside, ' '));
  final earlier = <DanceForm>[];
  for (final lender in c.lendingFormsOf(danceForm)) {
    if (lender == DanceForm.ecd && saysLoop) continue;
    final figures = read(c.registry.forForm(lender));
    if (figures == null || figures.isEmpty || leavesLineUnread(figures)) {
      earlier.add(lender);
      continue;
    }
    // First reader decides: a reading this lender makes of the whole line is
    // its answer, taken or not; and a figure an earlier lender has one of its
    // own like is that lender's to read, so the line stays text.
    return takesBorrowedReading(figures, danceForm, lender, counterparts: c) &&
            !_heldByEarlierLender(figures, earlier, c)
        ? figures
        : null;
  }
  return null;
}

/// Whether a figure of [figures], at any depth, is one a lender tried
/// before it ([earlier]) has a figure of its own like
/// ([FigureCounterparts.isShadowed] in that lender's form): `ecd_mad_robin`
/// in a square dance whose contra lender left `mad robin` unread. Such a
/// line stays text (the maintainer, 14 December 2026, #2903: "If a figure
/// does not parse in its home form, it should not fall through to another
/// dance form"), as the picker offers only the earlier lender's figure.
bool _heldByEarlierLender(
  List<Figure> figures,
  List<DanceForm> earlier,
  FigureCounterparts c,
) {
  if (earlier.isEmpty) return false;
  bool held(Figure f) {
    if (f.isContainer) return f.subFigures.any(held);
    return !f.isCustom && earlier.any((lender) => c.isShadowed(f.move, lender));
  }

  return figures.any(held);
}

/// The figures a square dance's line gives as squares read one, or null
/// when [danceForm] is not a square dance or that reading leaves the line
/// unread: [read] with the square dance's taxonomy, which until squares
/// have a grammar of their own (ADR-007 §9, phase 3) reads the line as a
/// square call's name (`readTypedSquareCall`, ADR-010 §9).
///
/// Every text-import path tries this first in a square dance, as the
/// square dance's own reading, before its lenders read the line (contra's
/// grammar, then English's; [readUnreadLine]), as free-text entry does (the
/// maintainer, 14 December 2026,
/// [#2903 comment 7703572964](https://github.com/ibanner56/CallersCompendium/issues/2903#issuecomment-7703572964):
/// "part of the standard import from anywhere ... I don't want per source
/// forking"): `allemande left` in a square dance is `sq_allemande_left`
/// from every source. [read] is the caller's exhaustive reader by form, as
/// for [readBorrowedFigures].
List<Figure>? readSquareDanceLine(
  DanceForm? danceForm,
  List<Figure>? Function(Taxonomy grammar) read, {
  FigureCounterparts? counterparts,
}) {
  if (danceForm != DanceForm.square) return null;
  final c = counterparts ?? shippedCounterparts;
  final own = read(c.registry.forForm(DanceForm.square));
  return own == null || own.isEmpty || leavesLineUnread(own) ? null : own;
}

/// [figures], a square dance's line as contra's grammar reads it, as far as
/// it is the square dance's own reading: [figures] when every one of them
/// fits a square dance ([figureFitsForm]: a custom line, the structural
/// containers and contra's stand still, the placeholder every form holds),
/// else the line kept whole as [unread] gives it, an unread custom line.
/// That line carries the counts [figures] state between them where they
/// state more than [unread] read off the line: a spreadsheet's
/// `(8) Swing partner; (8) Promenade` is 16 beats of text, as it was 16
/// beats of contra figures (a figure that states no count is 0, so none is
/// made up).
///
/// A square dance's own reading is the square call's name
/// ([readSquareDanceLine]); contra's grammar runs in it only for this, so a
/// contra figure reaches a square dance only as a borrowed one, through the
/// contra lender ([readUnreadLine]; ADR-010 §9, "Squares joining borrowing:
/// the flip"). What it keeps is contra's stand still and a line's split into
/// the sides of a meanwhile whose sides it left unread, which the lenders
/// then read side by side where a caller reads sides ([withBorrowedSides]).
/// Free-text entry and Re-check keep a square dance's line so with
/// [figureFitsForm] themselves; the Caller's Companion and spreadsheet
/// importers call this.
List<Figure> squareDanceOwnFigures(
  List<Figure> figures,
  Figure Function() unread,
) {
  if (figures.every((figure) => figureFitsForm(figure, DanceForm.square))) {
    return figures;
  }
  final line = unread();
  final stated = figures.fold(0, (sum, figure) => sum + figure.beats);
  return [
    if (stated > line.beats)
      line.copyWith(params: {...line.params, 'beats': stated})
    else
      line,
  ];
}

/// The figures a line of a dance of [danceForm] gives when the dance's own
/// reading of it leaves it unread ([leavesLineUnread]), or null when it
/// gives none: the one rule every text-import path calls for such a line,
/// free-text entry, Re-check and every importer alike (the maintainer, 14
/// December 2026, #2903 comment 7703572964).
///
/// In a square dance the line is first read as squares read a line
/// ([readSquareDanceLine]): the square dance's own reading, not a
/// borrowing. A caller that tried that before its own grammar, as every one
/// does, finds nothing more here; a caller with no square dances of its own
/// (the Caller's Box and ContraDB imports make every dance a contra) is
/// given one this way. Otherwise the line is read as figures borrowed from
/// another form ([readBorrowedFigures]), with the same [read], whose square
/// arm reads the line as a square call's name, with the count the caller
/// reads off the line as its contra and English arms do.
List<Figure>? readUnreadLine(
  DanceForm? danceForm,
  List<Figure>? Function(Taxonomy grammar) read, {
  required String line,
  FigureCounterparts? counterparts,
}) {
  if (danceForm == null) return null;
  final c = counterparts ?? shippedCounterparts;
  return readSquareDanceLine(danceForm, read, counterparts: c) ??
      readBorrowedFigures(danceForm, read, line: line, counterparts: c);
}

/// [figures], a line's own reading that leaves it unread and that is not
/// borrowed whole, with each unread side of a meanwhile (a `||` line, or a
/// typed `while`) read on its own by [readSide], given the side's text and
/// beats, as figures borrowed from another form: `Men allemande left 1/2
/// || Women turn single right` in a contra dance is contra's allemande
/// beside ECD's turn single (the maintainer, 13 December 2026: a `||` line
/// that mixes the forms borrows per side). [readSide] keeps
/// [readBorrowedFigures]'s rule for the side, and returns null when the
/// side is not borrowed. Free-text entry also reads a square dance's unread
/// sides with it, each as a square call's name (`readSquareCallName`,
/// ADR-010 §9), which is the square dance's own reading, not a borrowed one.
///
/// A side is replaced by one figure, or by one container that holds no
/// container and is not a pass-list sequence ([isPassListSequence]), as
/// Re-check replaces a side ([reparseImportGapFigures]), which reads each
/// side of a stored meanwhile on its own: `Women set and turn single` is a
/// sequence of ECD's set and turn single. A side that reads as several
/// figures (`Women set; turn single`), or not at all, stays custom, where
/// Re-check, which reads a side as one line, may join them in a sequence
/// *(agent's call: the side's reading is the import's, and this rule takes
/// it whole or not at all)*. Only an import-gap custom side that uses no
/// figure of your own is read, as Re-check reads one. A `;` clause or a
/// sequence's step is not a side *(agent's call: the ruling was about `||`
/// lines)*.
List<Figure> withBorrowedSides(
  List<Figure> figures,
  List<Figure>? Function(String text, int beats) readSide,
) => [
  for (final f in figures)
    if (!f.isMeanwhile)
      f
    else
      f.copyWith(
        params: {
          ...f.params,
          'figures': List<Figure>.unmodifiable([
            for (final side in f.subFigures) _borrowedSide(side, readSide),
          ]),
        },
      ),
];

Figure _borrowedSide(
  Figure side,
  List<Figure>? Function(String text, int beats) readSide,
) {
  final text = side.params['text'];
  if (!side.isCustom ||
      side.customOrigin != CustomOrigin.importGap ||
      hasUserFigureReferenceKeys(side) ||
      text is! String) {
    return side;
  }
  final borrowed = readSide(text, side.beats);
  if (borrowed == null || borrowed.length != 1) return side;
  final read = borrowed.single;
  if (read.isContainer &&
      (read.isMeanwhile ||
          read.subFigures.any((step) => step.isContainer) ||
          isPassListSequence(read))) {
    return side;
  }
  return read;
}

/// A bracketed aside, and the word `loop` ([readBorrowedFigures]).
final RegExp _aside = RegExp(r'\([^()]*\)|\[[^\[\]]*\]');
final RegExp _loopWord = RegExp(r'\bloops?\b', caseSensitive: false);
