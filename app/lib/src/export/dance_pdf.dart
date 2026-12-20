import 'dart:math' as math;
import 'dart:typed_data';

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'pdf_keep_together.dart';
import 'pdf_layout_probe.dart';
import 'pdf_page_furniture.dart';
import 'program_figure_widgets.dart';
import 'program_pdf.dart';

/// Builds a printable/saveable PDF of a single [Dance] card
/// (`docs/design/ux.md` §2 print/share).
///
/// The PDF mirrors the field ordering of [danceToPlainText] — title, authors,
/// formation (without the text card's Type line, which is there for an import
/// to read back), level/status, phrase notation, then the figure table grouped by
/// derived phrase section (A1, A2, …), then optional calling notes. Figures and
/// notes are rendered **dialect-aware** via the same [FigureRenderer] the
/// on-screen card uses, so the export matches what the caller sees.
///
/// It reuses the bundled Unicode font theme from the program export
/// ([loadProgramPdfTheme]) so accents, curly quotes and the `¶` progression
/// marker render correctly, and paginates automatically via [pw.MultiPage] for
/// a long card, keeping each phrase heading on the same page as its first move
/// ([buildFigureWidgets], #3132). A page that begins part-way through a phrase
/// repeats the phrase's label, [DanceExportLabels.continuedPhrase], under the
/// running title (F2 on #3147).
///
/// The caller resolves and passes in the display strings the app owns
/// ([authorNames], [interpreterNames], [formationLabel], [levelLabel],
/// [statusLabel]); [levelLabel]
/// is `null` when unspecified and the Level line is omitted, and the Status
/// line is omitted for an active dance (mirroring the text renderer). [renderer]
/// supplies the dialect engine; when omitted a `FigureRenderer` over
/// `TaxonomyRegistry.anyForm`, as the app wires it,
/// is used. [theme] supplies the Unicode font; when omitted it is loaded from
/// the bundled asset.
///
/// [fields] selects which non-figures fields appear (issue #1434). Gating and
/// the dialect rendering of the notes, walkthrough and tunes happen once, in
/// core's [DanceCardContent], which this builder only lays out — the same
/// object [danceToPlainText] serialises and [buildProgramPdf]'s figure-appendix
/// cards lay out. Defaults to
/// [DanceShareField.allExceptTunes]: every block this builder rendered
/// before the picker existed, plus the meter, key and Barnes lines.
/// [pageFormat] defaults to A4. [layoutProbe] (tests only) records the page
/// each figure line lands on.
Future<Uint8List> buildDancePdf(
  Dance dance, {
  required Dialect dialect,
  required List<String> authorNames,
  List<String> interpreterNames = const [],
  required String formationLabel,
  String? levelLabel,
  required String statusLabel,
  FigureRenderer? renderer,
  DanceExportLabels labels = const DanceExportLabels(),
  pw.ThemeData? theme,
  bool canonicalizeDiscouragedTerms = false,
  Set<DanceShareField> fields = DanceShareField.allExceptTunes,
  List<String> sourceLines = const [],
  PdfPageFormat pageFormat = PdfPageFormat.a4,
  @visibleForTesting PdfLayoutProbe? layoutProbe,
}) async {
  final fig = renderer ?? FigureRenderer(shippedTaxonomies.anyForm);
  final resolvedTheme = theme ?? await loadProgramPdfTheme();
  final doc = pw.Document(title: dance.title, theme: resolvedTheme);

  final content = DanceCardContent.build(
    dance,
    dialect: dialect,
    authorNames: authorNames,
    interpreterNames: interpreterNames,
    formationLabel: formationLabel,
    levelLabel: levelLabel,
    statusLabel: statusLabel,
    renderer: fig,
    labels: labels,
    canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
    fields: fields,
    sourceLines: sourceLines,
  );

  // The phrase a page begins part-way through, repeated in its header (F2 on
  // #3147).
  final continuation = PdfContinuation();
  String? continuedPhrase(String? phrase) =>
      phrase == null ? null : labels.continuedPhrase(pdfHeaderTitle(phrase));
  doc.addPage(
    pw.MultiPage(
      pageFormat: pageFormat,
      header: (context) {
        final phrase = continuation.phraseForPage(context);
        if (phrase != null) {
          layoutProbe?.continuedPhrases[context.pageNumber] = phrase;
        }
        return pdfRunningHeader(
          context,
          content.title,
          phrase: continuedPhrase(phrase),
        );
      },
      footer: (context) => pdfPageFooter(context, labels.pageOf),
      build: (context) {
        double headerHeight(String? phrase) => pdfMeasuredHeight(
          context,
          pdfRunningHeaderContent(
            content.title,
            phrase: continuedPhrase(phrase),
          ),
          pageFormat.availableWidth,
        );
        return danceCardWidgets(
          dance,
          content,
          fig,
          dialect,
          labels,
          canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
          fitter: PdfBlockFitter(
            context,
            width: pageFormat.availableWidth,
            available:
                pageFormat.availableHeight -
                // The tallest header a page can have.
                [
                  headerHeight(null),
                  for (final phrase in figurePhraseLabels(dance))
                    headerHeight(phrase),
                ].reduce(math.max) -
                pdfMeasuredHeight(
                  context,
                  pdfPageFooterContent(labels.pageOf(999, 999)),
                  pageFormat.availableWidth,
                ) -
                // Rounding slack: a block measured as fitting must fit.
                1,
          ),
          continuation: continuation,
          probe: layoutProbe,
        );
      },
    ),
  );

  return doc.save();
}

/// Lays out a [DanceCardContent] as the single-dance PDF's widgets. Layout
/// only: every gating and dialect decision was made when [content] was built.
/// Exposed so tests can assert on what is laid out rather than on PDF bytes.
/// [fitter] keeps each phrase heading with its first move, and
/// [continuation] marks the phrase each move belongs to
/// ([buildFigureWidgets]).
@visibleForTesting
List<pw.Widget> danceCardWidgets(
  Dance dance,
  DanceCardContent content,
  FigureRenderer renderer,
  Dialect dialect,
  DanceExportLabels labels, {
  bool canonicalizeDiscouragedTerms = false,
  PdfBlockFitter? fitter,
  PdfContinuation? continuation,
  PdfLayoutProbe? probe,
}) {
  pw.Widget heading(String text) => pw.Text(
    text,
    style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
  );
  return [
    pw.Header(
      level: 0,
      child: pw.Text(
        content.title,
        style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
        overflow: pw.TextOverflow.span,
      ),
    ),
    for (final line in content.creditLines)
      pw.Text(
        line,
        style: const pw.TextStyle(fontSize: 13),
        overflow: pw.TextOverflow.span,
      ),
    for (final line in content.metaLines)
      pw.Text(
        line,
        style: const pw.TextStyle(fontSize: 12),
        overflow: pw.TextOverflow.span,
      ),
    for (final line in content.musicLines)
      pw.Text(
        line,
        style: const pw.TextStyle(fontSize: 12),
        overflow: pw.TextOverflow.span,
      ),
    if (content.hook case final hook?)
      pw.Text(
        '${labels.labelled(labels.hook)}$hook',
        style: const pw.TextStyle(fontSize: 12),
        overflow: pw.TextOverflow.span,
      ),
    if (content.figures.isNotEmpty) ...[
      pw.SizedBox(height: 12),
      heading(labels.figures),
      pw.SizedBox(height: 4),
      ...buildFigureWidgets(
        dance,
        renderer,
        // The card's own dialect: lark and robin for a dance that requires
        // them (`dialectForDance`), whatever [dialect] calls the roles.
        content.dialect,
        labels,
        canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
        fitter: fitter,
        continuation: continuation,
        probe: probe,
      ),
    ],
    if (content.callingNotes case final notes?) ...[
      pw.SizedBox(height: 12),
      heading(labels.callingNotes),
      pw.SizedBox(height: 4),
      pw.Text(
        notes,
        style: const pw.TextStyle(fontSize: 12),
        overflow: pw.TextOverflow.span,
      ),
    ],
    if (content.walkthrough case final walkthrough?) ...[
      pw.SizedBox(height: 12),
      heading(labels.walkthrough),
      pw.SizedBox(height: 4),
      pw.Text(
        walkthrough,
        style: const pw.TextStyle(fontSize: 12),
        overflow: pw.TextOverflow.span,
      ),
    ],
    if (content.tuneNames.isNotEmpty) ...[
      pw.SizedBox(height: 12),
      heading(labels.tunes),
      pw.SizedBox(height: 4),
      pw.Text(
        content.tuneNames.join(', '),
        style: const pw.TextStyle(fontSize: 12),
        overflow: pw.TextOverflow.span,
      ),
    ],
    if (content.sourceLines.isNotEmpty) ...[
      pw.SizedBox(height: 12),
      heading(labels.sources),
      pw.SizedBox(height: 4),
      for (final line in content.sourceLines)
        pw.Text(
          line,
          style: const pw.TextStyle(fontSize: 12),
          overflow: pw.TextOverflow.span,
        ),
    ],
  ];
}
