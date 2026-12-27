import 'package:compendium_core/compendium_core.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'pdf_diagram.dart';
import 'pdf_keep_together.dart';
import 'pdf_layout_probe.dart';

/// Renders the figure table for [dance] as a list of [pw.Widget]s.
///
/// With a [fitter], each [figureBlocks] group that fits on a page is
/// kept on one page, so a phrase heading never ends a page (#3132); without
/// one the lines are laid out one by one.
///
/// Used by [buildDancePdf] (as the main content of a single-dance card). The
/// program-PDF figure appendix ([buildProgramPdf] when the caller opts into
/// "set list and figures") groups [figureBlocks] itself. Kept here to
/// avoid the mutual import that would arise if either PDF builder imported
/// the other directly (`dance_pdf.dart` already imports `program_pdf.dart` for
/// [loadProgramPdfTheme]).
///
/// Layout: bold section-heading rows (A1 / A2 / B1 / B2 …) in blueGrey,
/// indented figure rows with their count (in bars for an English dance, as
/// [DanceExportLabels.count] gives it, and in brackets with
/// [DanceExportLabels.notCounted]'s words, as a text export writes it, for a
/// figure left out of the dance's length) in a right-aligned grey column (with a
/// [fitter], under the figure's text when its row does not fit on a page:
/// [figureBlocks]), and optional italic per-figure notes further indented
/// beneath. A part's heading, a comment or a diagram (ADR-014) is a line of its
/// own, with no count: the heading bold and larger than a phrase's, the comment
/// in italics, the diagram's picture in a fixed-width font.
///
/// With a [fitter] and a [continuation], each move is placed with
/// [placeFigureBlock], so a page that begins part-way through a phrase can
/// repeat it in its header (F2 on #3147); the table ends with no phrase in
/// progress.
List<pw.Widget> buildFigureWidgets(
  Dance dance,
  FigureRenderer renderer,
  Dialect dialect,
  DanceExportLabels labels, {
  bool canonicalizeDiscouragedTerms = false,
  PdfBlockFitter? fitter,
  PdfContinuation? continuation,
  PdfLayoutProbe? probe,
  int card = 0,
}) {
  final rows = figureRows(
    dance,
    renderer,
    dialect,
    labels,
    canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
  );
  final output = figureBlocks(
    rows,
    probe: probe,
    card: card,
    rowFits: fitter?.fitsAlone,
  );
  if (fitter == null) return [for (final block in output) ...block];
  // Measured on twins: a widget keeps what its last layout found.
  final measured = figureBlocks(rows, rowFits: fitter.fitsAlone);
  return [
    for (final (i, block) in output.indexed)
      ...placeFigureBlock(
        fitter,
        measured[i],
        block,
        rows[i],
        continuation: continuation,
      ),
    ?continuation?.markPhrase(null),
  ];
}

/// [output], one of [figureBlocks]'s groups for [row], placed as
/// [PdfBlockFitter.place] places it (its twin [measured] decides), with the
/// [continuation] marks that let a page header repeat the phrase a page
/// begins part-way through (F2 on #3147): one before the group, naming
/// [row]'s phrase unless the group starts with a heading, the phrase's or a
/// part's, and, when the group is laid out line by line (so a page can end
/// inside it), one after the phrase's heading. A kept-together group, once moved, starts the next page,
/// so it gets no mark inside it (see [PdfContinuation]).
List<pw.Widget> placeFigureBlock(
  PdfBlockFitter fitter,
  List<pw.Widget> measured,
  List<pw.Widget> output,
  FigureRow row, {
  PdfContinuation? continuation,
}) {
  if (continuation == null) return fitter.place(measured, output);
  return [
    continuation.markPhrase(
      row.heading == null && row.titles.isEmpty ? row.phrase : null,
    ),
    if (fitter.fits(measured))
      pdfKeepTogether(output)
    else
      ...phraseMarkedLines(output, row, continuation),
  ];
}

/// [lines], a [figureBlocks] group for [row] laid out line by line, with a
/// [PdfContinuation.markPhrase] after its phrase heading, when it has one:
/// past it, a page break falls inside the phrase.
List<pw.Widget> phraseMarkedLines(
  List<pw.Widget> lines,
  FigureRow row,
  PdfContinuation continuation,
) => [
  for (final line in lines) ...[
    line,
    if (line is _PhraseHeading) continuation.markPhrase(row.phrase),
  ],
];

/// The labels of [dance]'s phrases (A1, B2 …) as its figure table heads them,
/// without rendering a figure: what a page header may repeat as continued.
Set<String> figurePhraseLabels(Dance dance) =>
    phraseHeadings(_sections(dance)).nonNulls.toSet();

List<SectionedFigure> _sections(Dance dance) => deriveSections(
  switch (dance.figuresSource) {
    DecodedFigures(:final figures) => figures,
    UnreadableFigures() => const <Figure>[],
  },
  dance.phraseStructure,
  freeForm: dance.isFreeForm,
);

/// The heading of a part of the dance ([FigureLineKind.heading]) and its note.
typedef PartHeading = ({String text, String? note});

/// One line of a figure table, its text already rendered in the dance's
/// dialect: the headings of parts ([titles]) right above it, the phrase
/// [heading] it starts (A1, B2 …; `null` when it starts none), the [phrase] it
/// belongs to (`null` in a free-form dance, whose moves have none, and between
/// a part's heading and its first move), the move's [text] with any progression
/// mark, its [count] (`(4 bars, not counted)` for one left out of the dance's
/// length, as a text export writes it), and its [note].
///
/// A comment or a diagram is a row of its own, of that [line] kind, with no
/// [count]; [text] is a diagram's caption, or empty, and [drawing] the rows of
/// its picture. A part's heading is in the [titles] of the row under it, so a
/// page break can't part the two; one with nothing under it is a row whose
/// [line] is [FigureLineKind.heading] and whose [text] is empty.
typedef FigureRow = ({
  List<PartHeading> titles,
  String? heading,
  String? phrase,
  FigureLineKind? line,
  String text,
  List<String> drawing,
  String count,
  String? note,
});

/// [dance]'s figure table as [FigureRow]s: each figure rendered once, so a
/// caller can build the table's widgets more than once (to measure, then to
/// place) without rendering it again.
List<FigureRow> figureRows(
  Dance dance,
  FigureRenderer renderer,
  Dialect dialect,
  DanceExportLabels labels, {
  bool canonicalizeDiscouragedTerms = false,
}) {
  final rows = <FigureRow>[];
  final sectioned = _sections(dance);
  final headings = phraseHeadings(sectioned);
  // An English dance is counted in bars, as on screen (ADR-006 §5.5).
  final timing = barTimingForDance(dance);
  String words(String text) => canonicalizeDiscouragedTerms
      ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(text, dialect)
      : renderer.renderFreeText(text, dialect);
  var titles = <PartHeading>[];
  String? phrase;
  for (final (i, sf) in sectioned.indexed) {
    final rawNote = sf.figure.note?.trim() ?? '';
    final note = rawNote.isEmpty ? null : words(rawNote);
    if (sf.figure.lineKind case final line?) {
      final text = words(sf.figure.lineText.trim());
      if (line == FigureLineKind.heading) {
        titles.add((text: text, note: note));
        phrase = null;
        continue;
      }
      rows.add((
        titles: titles,
        heading: null,
        phrase: phrase,
        line: line,
        text: text,
        drawing: sf.figure.drawingRows,
        count: '',
        note: note,
      ));
      titles = [];
      continue;
    }
    phrase = headings[i] ?? phrase;
    final text = canonicalizeDiscouragedTerms
        ? renderer.renderSummaryWithCanonicalDiscouragedTerms(
            sf.figure,
            dialect,
          )
        : renderer.renderSummary(sf.figure, dialect);
    final count = labels.count(sf.figure.beats, timing, sf.startBeat);
    rows.add((
      titles: titles,
      heading: headings[i],
      phrase: phrase,
      line: null,
      text: '$text${sf.figure.progression ? ' ¶' : ''}',
      drawing: const [],
      count: sf.figure.isUncounted ? '(${labels.notCounted(count)})' : count,
      note: note,
    ));
    titles = [];
  }
  if (titles.isNotEmpty) {
    rows.add((
      titles: titles,
      heading: null,
      phrase: null,
      line: FigureLineKind.heading,
      text: '',
      drawing: const [],
      count: '',
      note: null,
    ));
  }
  return rows;
}

/// [rows] as groups that must not be split by a page break (#3132): a move
/// with its note, and a phrase heading (A1, B2 …) or a part's heading with the
/// first line under it, so a heading is never the last line on a page. A caller keeps each
/// group together with [PdfBlockFitter.place].
///
/// A move is a row (its text, then its count to the right), which cannot run
/// on to the next page. With [rowFits], a move whose row does not fit on a
/// page (a custom move's free text, about 700 words) is laid out instead as
/// its text, which can, with its count on the line under it; without
/// [rowFits] every move is a row.
///
/// [probe] (tests only) records the page each line lands on, as card [card].
List<List<pw.Widget>> figureBlocks(
  List<FigureRow> rows, {
  PdfLayoutProbe? probe,
  int card = 0,
  bool Function(pw.Widget row)? rowFits,
}) => [
  for (final row in rows)
    [
      for (final title in row.titles) ...[
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 8, bottom: 2),
          child: pw.Text(
            title.text,
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blueGrey800,
            ),
            overflow: pw.TextOverflow.span,
          ),
        ),
        ?probe?.mark(PdfProbeKind.partHeading, title.text, card: card),
        if (title.note case final note?) ..._noteLines(note, probe, card),
      ],
      if (row.heading case final heading?) ...[
        _PhraseHeading(heading),
        ?probe?.mark(PdfProbeKind.phraseHeading, heading, card: card),
      ],
      if (row.line != null)
        ..._lineOfItsOwn(row)
      // Measured on a twin: [rowFits] lays out what it is given.
      else if (rowFits == null || rowFits(_moveRow(row)))
        _moveRow(row)
      else ...[
        pw.Padding(
          padding: const pw.EdgeInsets.only(left: 12, top: 1),
          child: pw.Text(
            row.text,
            style: const pw.TextStyle(fontSize: 12),
            overflow: pw.TextOverflow.span,
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 1),
          child: pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              row.count,
              style: pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
            ),
          ),
        ),
      ],
      if (row.line != FigureLineKind.heading)
        ?probe?.mark(
          row.line == null ? PdfProbeKind.move : PdfProbeKind.line,
          row.text,
          card: card,
        ),
      if (row.note case final note?) ..._noteLines(note, probe, card),
    ],
];

/// A phrase's heading (A1, B2 …), told from the lines around it by
/// [phraseMarkedLines].
class _PhraseHeading extends pw.Padding {
  _PhraseHeading(String label)
    : super(
        padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
        child: pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blueGrey700,
          ),
          overflow: pw.TextOverflow.span,
        ),
      );
}

/// A note, beneath the line it belongs to.
///
/// A spanning text, so a note too tall to share a page with its move runs on
/// to the next page when its group is laid out line by line
/// ([PdfBlockFitter.place]). A block that cannot split is never placed when it
/// is taller than a page's content area (`MultiPage` starts page after page),
/// and throws when taller than the page. `pw.Padding` passes the span through
/// to its child.
List<pw.Widget> _noteLines(String note, PdfLayoutProbe? probe, int card) => [
  pw.Padding(
    padding: const pw.EdgeInsets.only(left: 24, bottom: 1),
    child: pw.Text(
      note,
      style: pw.TextStyle(
        fontSize: 10,
        fontStyle: pw.FontStyle.italic,
        color: PdfColors.grey700,
      ),
      overflow: pw.TextOverflow.span,
    ),
  ),
  ?probe?.mark(PdfProbeKind.note, note, card: card),
];

/// A comment or a diagram ([row]'s [FigureRow.line]) as lines a page can break
/// between: its words, which can also run on to the next page, then the rows of
/// its picture.
List<pw.Widget> _lineOfItsOwn(FigureRow row) => [
  if (row.text.isNotEmpty)
    pw.Padding(
      padding: const pw.EdgeInsets.only(left: 12, top: 1, bottom: 1),
      child: pw.Text(
        row.text,
        style: row.line == FigureLineKind.diagram
            ? pw.TextStyle(fontSize: 11, color: PdfColors.grey700)
            : pw.TextStyle(fontSize: 12, fontStyle: pw.FontStyle.italic),
        overflow: pw.TextOverflow.span,
      ),
    ),
  for (final picture in pdfDiagramRows(row.drawing, fontSize: 11))
    pw.Padding(padding: const pw.EdgeInsets.only(left: 12), child: picture),
];

/// [row]'s move as one line of the figure table: its text, and its count in a
/// right-aligned grey column.
pw.Widget _moveRow(FigureRow row) => pw.Padding(
  padding: const pw.EdgeInsets.only(left: 12, top: 1, bottom: 1),
  child: pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Expanded(
        child: pw.Text(row.text, style: const pw.TextStyle(fontSize: 12)),
      ),
      pw.SizedBox(width: 8),
      pw.Text(
        row.count,
        style: pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
      ),
    ],
  ),
);
