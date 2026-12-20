import 'package:compendium_core/compendium_core.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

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
/// [DanceExportLabels.count] gives it) in a right-aligned grey column (with a
/// [fitter], under the figure's text when its row does not fit on a page:
/// [figureBlocks]), and optional italic per-figure notes further indented
/// beneath.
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
/// [row]'s phrase unless the group starts it with its heading, and, when the
/// group is laid out line by line (so a page can end inside it), one after
/// that heading. A kept-together group starts on a page of its own once
/// moved, so it gets no mark inside it (see [PdfContinuation]).
List<pw.Widget> placeFigureBlock(
  PdfBlockFitter fitter,
  List<pw.Widget> measured,
  List<pw.Widget> output,
  FigureRow row, {
  PdfContinuation? continuation,
}) {
  if (continuation == null) return fitter.place(measured, output);
  return [
    continuation.markPhrase(row.heading == null ? row.phrase : null),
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
) => row.heading == null || lines.isEmpty
    ? lines
    // The heading is the group's first widget ([figureBlocks]).
    : [lines.first, continuation.markPhrase(row.phrase), ...lines.skip(1)];

/// The labels of [dance]'s phrases (A1, B2 …) as its figure table heads them,
/// without rendering a figure: what a page header may repeat as continued.
Set<String> figurePhraseLabels(Dance dance) => {
  for (final sf in deriveSections(
    switch (dance.figuresSource) {
      DecodedFigures(:final figures) => figures,
      UnreadableFigures() => const <Figure>[],
    },
    dance.phraseStructure,
    freeForm: dance.isFreeForm,
  ))
    if (sf.label.isNotEmpty) sf.label,
};

/// One line of a figure table, its text already rendered in the dance's
/// dialect: the phrase [heading] it starts (A1, B2 …; `null` when it starts
/// none), the [phrase] it belongs to (`null` in a free-form dance, whose
/// moves have none), the move's [text] with any progression mark, its
/// [count], and its [note].
typedef FigureRow = ({
  String? heading,
  String? phrase,
  String text,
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
  final sectioned = deriveSections(
    switch (dance.figuresSource) {
      DecodedFigures(:final figures) => figures,
      UnreadableFigures() => const <Figure>[],
    },
    dance.phraseStructure,
    freeForm: dance.isFreeForm,
  );
  // An English dance is counted in bars, as on screen (ADR-006 §5.5).
  final timing = barTimingForDance(dance);
  String? lastLabel;
  for (final sf in sectioned) {
    // A free-form dance's figures have no label, so no heading.
    final startsPhrase = sf.label != lastLabel && sf.label.isNotEmpty;
    if (startsPhrase) lastLabel = sf.label;
    final text = canonicalizeDiscouragedTerms
        ? renderer.renderSummaryWithCanonicalDiscouragedTerms(
            sf.figure,
            dialect,
          )
        : renderer.renderSummary(sf.figure, dialect);
    final note = sf.figure.note?.trim();
    rows.add((
      heading: startsPhrase ? sf.label : null,
      phrase: sf.label.isEmpty ? null : sf.label,
      text: '$text${sf.figure.progression ? ' ¶' : ''}',
      count: labels.count(sf.figure.beats, timing, sf.startBeat),
      note: note == null || note.isEmpty
          ? null
          : canonicalizeDiscouragedTerms
          ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(note, dialect)
          : renderer.renderFreeText(note, dialect),
    ));
  }
  return rows;
}

/// [rows] as groups that must not be split by a page break (#3132): a move
/// with its note, and a phrase heading (A1, B2 …) with the first move under
/// it, so a heading is never the last line on a page. A caller keeps each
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
      if (row.heading case final heading?) ...[
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
          child: pw.Text(
            heading,
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blueGrey700,
            ),
            overflow: pw.TextOverflow.span,
          ),
        ),
        ?probe?.mark(PdfProbeKind.phraseHeading, heading, card: card),
      ],
      // Measured on a twin: [rowFits] lays out what it is given.
      if (rowFits == null || rowFits(_moveRow(row)))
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
      ?probe?.mark(PdfProbeKind.move, row.text, card: card),
      if (row.note case final note?) ...[
        // A spanning text, so a note too tall to share a page with its move
        // runs on to the next page when its group is laid out line by line
        // ([PdfBlockFitter.place]). A block that cannot split is never
        // placed when it is taller than a page's content area (`MultiPage`
        // starts page after page), and throws when taller than the page.
        // `pw.Padding` passes the span through to its child.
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
      ],
    ],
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
