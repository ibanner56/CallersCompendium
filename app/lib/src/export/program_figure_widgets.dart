import 'package:compendium_core/compendium_core.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'pdf_keep_together.dart';
import 'pdf_layout_probe.dart';

/// Renders the figure table for [dance] as a list of [pw.Widget]s.
///
/// With a [fitter], each [buildFigureBlocks] group that fits on a page is
/// kept on one page, so a phrase heading never ends a page (#3132); without
/// one the lines are laid out one by one.
///
/// Used by [buildDancePdf] (as the main content of a single-dance card). The
/// program-PDF figure appendix ([buildProgramPdf] when the caller opts into
/// "set list and figures") groups [buildFigureBlocks] itself. Kept here to
/// avoid the mutual import that would arise if either PDF builder imported
/// the other directly (`dance_pdf.dart` already imports `program_pdf.dart` for
/// [loadProgramPdfTheme]).
///
/// Layout: bold section-heading rows (A1 / A2 / B1 / B2 …) in blueGrey,
/// indented figure rows with their count (in bars for an English dance, as
/// [DanceExportLabels.count] gives it) in a right-aligned grey column, and
/// optional italic per-figure notes further indented beneath.
List<pw.Widget> buildFigureWidgets(
  Dance dance,
  FigureRenderer renderer,
  Dialect dialect,
  DanceExportLabels labels, {
  bool canonicalizeDiscouragedTerms = false,
  PdfBlockFitter? fitter,
  PdfLayoutProbe? probe,
  int card = 0,
}) {
  List<List<pw.Widget>> blocks({PdfLayoutProbe? probe}) => buildFigureBlocks(
    dance,
    renderer,
    dialect,
    labels,
    canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
    probe: probe,
    card: card,
  );
  final output = blocks(probe: probe);
  if (fitter == null) return [for (final block in output) ...block];
  // Measured on twins: a widget keeps what its last layout found.
  final measured = blocks();
  return [
    for (final (i, block) in output.indexed)
      ...fitter.place(measured[i], block),
  ];
}

/// [buildFigureWidgets]'s figure table as groups that must not be split by a
/// page break (#3132): a move with its note, and a phrase heading (A1, B2 …)
/// with the first move under it, so a heading is never the last line on a
/// page. A caller keeps each group together with [PdfBlockFitter.place].
///
/// [probe] (tests only) records the page each line lands on, as card [card].
List<List<pw.Widget>> buildFigureBlocks(
  Dance dance,
  FigureRenderer renderer,
  Dialect dialect,
  DanceExportLabels labels, {
  bool canonicalizeDiscouragedTerms = false,
  PdfLayoutProbe? probe,
  int card = 0,
}) {
  final blocks = <List<pw.Widget>>[];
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
    // One block per move: its phrase heading, when it starts a phrase, the
    // move, and its note.
    final widgets = <pw.Widget>[];
    blocks.add(widgets);
    // A free-form dance's figures have no label, so no heading.
    if (sf.label != lastLabel && sf.label.isNotEmpty) {
      widgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
          child: pw.Text(
            sf.label,
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blueGrey700,
            ),
          ),
        ),
      );
      if (probe != null) {
        widgets.add(
          probe.mark(PdfProbeKind.phraseHeading, sf.label, card: card),
        );
      }
      lastLabel = sf.label;
    }
    final text = canonicalizeDiscouragedTerms
        ? renderer.renderSummaryWithCanonicalDiscouragedTerms(
            sf.figure,
            dialect,
          )
        : renderer.renderSummary(sf.figure, dialect);
    final beatsLabel = labels.count(sf.figure.beats, timing, sf.startBeat);
    final marker = sf.figure.progression ? ' ¶' : '';
    widgets.add(
      pw.Padding(
        padding: const pw.EdgeInsets.only(left: 12, top: 1, bottom: 1),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Text(
                '$text$marker',
                style: const pw.TextStyle(fontSize: 12),
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Text(
              beatsLabel,
              style: pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
            ),
          ],
        ),
      ),
    );
    if (probe != null) {
      widgets.add(probe.mark(PdfProbeKind.move, text, card: card));
    }
    final note = sf.figure.note?.trim();
    if (note != null && note.isNotEmpty) {
      widgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(left: 24, bottom: 1),
          child: pw.Text(
            canonicalizeDiscouragedTerms
                ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(
                    note,
                    dialect,
                  )
                : renderer.renderFreeText(note, dialect),
            style: pw.TextStyle(
              fontSize: 10,
              fontStyle: pw.FontStyle.italic,
              color: PdfColors.grey700,
            ),
          ),
        ),
      );
      if (probe != null) {
        widgets.add(probe.mark(PdfProbeKind.note, note, card: card));
      }
    }
  }
  return blocks;
}
