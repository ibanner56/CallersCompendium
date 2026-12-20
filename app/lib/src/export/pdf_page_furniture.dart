import 'package:compendium_core/compendium_core.dart'
    show truncateOnRuneBoundary;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// The longest title, in UTF-16 code units, that a page header's
/// "(continued)" line repeats in full (agent's call): short enough that the
/// line stays a few lines tall, long enough to tell most titles apart.
const int pdfHeaderTitleMaxLength = 60;

/// [title] as a page header repeats it: its runs of whitespace (line breaks
/// included) folded to one space, and then, when longer than
/// [pdfHeaderTitleMaxLength], cut at the last space within that length (or
/// at the length, when there is none in its second half) and ended with
/// "…". A header cannot run on to the next page, and the "(continued)"
/// marker the label adds after the title must stay in it; the page the card
/// starts on prints the title in full.
String pdfHeaderTitle(String title) {
  final folded = title.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (folded.length <= pdfHeaderTitleMaxLength) return folded;
  // One unit past the limit, so a space just after it keeps the whole last
  // word.
  final cut = truncateOnRuneBoundary(folded, pdfHeaderTitleMaxLength + 1);
  final space = cut.lastIndexOf(' ');
  final kept = space > pdfHeaderTitleMaxLength ~/ 2
      ? cut.substring(0, space)
      : truncateOnRuneBoundary(folded, pdfHeaderTitleMaxLength);
  return '${kept.trimRight()}…';
}

/// The running title shown at the top of every page after the first.
///
/// Page one already carries the document's own large title, so it gets an empty
/// header; repeating the title there would print it twice.
///
/// [continued], when given, is printed under the running title as a dance
/// card's heading: the set list's figure appendix passes it on a page that a
/// dance card runs onto, such as "3. Petronella (continued)" (#3132).
///
/// [phrase], when given, is printed under those, styled as the figure table's
/// phrase headings: both PDFs pass it on a page that begins part-way through a
/// phrase, such as "A2 (continued)", so the page's first move can be placed in
/// the dance (F2 on #3147).
pw.Widget pdfRunningHeader(
  pw.Context context,
  String title, {
  String? continued,
  String? phrase,
}) {
  if (context.pageNumber == 1) return pw.SizedBox();
  return pdfRunningHeaderContent(title, continued: continued, phrase: phrase);
}

/// [pdfRunningHeader] on a page after the first; exposed so a builder can
/// measure the header a page will have.
pw.Widget pdfRunningHeaderContent(
  String title, {
  String? continued,
  String? phrase,
}) {
  final running = pw.Container(
    alignment: pw.Alignment.centerLeft,
    margin: const pw.EdgeInsets.only(bottom: 8),
    child: pw.Text(
      title,
      maxLines: 1,
      overflow: pw.TextOverflow.clip,
      style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
    ),
  );
  if (continued == null && phrase == null) return running;
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      running,
      // Styled as the appendix card's own title, which it repeats. A header
      // cannot run on to the next page, so callers shorten the title
      // ([pdfHeaderTitle]), which keeps the line a few lines tall at most;
      // it is not cut to a number of lines, which could cut off the
      // "(continued)" marker after it.
      if (continued != null)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 2),
          child: pw.Text(
            continued,
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
        ),
      // Styled as the phrase heading it repeats (`figureBlocks`), and
      // shortened by callers the same way.
      if (phrase != null)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 2),
          child: pw.Text(
            phrase,
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blueGrey700,
            ),
          ),
        ),
    ],
  );
}

/// The "Page x of y" footer shown on every page.
pw.Widget pdfPageFooter(
  pw.Context context,
  String Function(int page, int pages) pageOf,
) => pdfPageFooterContent(pageOf(context.pageNumber, context.pagesCount));

/// [pdfPageFooter] showing [text]; exposed so a builder can measure it.
pw.Widget pdfPageFooterContent(String text) => pw.Container(
  alignment: pw.Alignment.centerRight,
  margin: const pw.EdgeInsets.only(top: 8),
  child: pw.Text(
    text,
    style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
  ),
);
