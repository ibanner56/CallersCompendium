import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// The running title shown at the top of every page after the first.
///
/// Page one already carries the document's own large title, so it gets an empty
/// header; repeating the title there would print it twice.
///
/// [continued], when given, is printed under the running title as a dance
/// card's heading: the set list's figure appendix passes it on a page that a
/// dance card runs onto, such as "3. Petronella (continued)" (#3132).
pw.Widget pdfRunningHeader(
  pw.Context context,
  String title, {
  String? continued,
}) {
  if (context.pageNumber == 1) return pw.SizedBox();
  return pdfRunningHeaderContent(title, continued: continued);
}

/// [pdfRunningHeader] on a page after the first; exposed so a builder can
/// measure the header a page will have.
pw.Widget pdfRunningHeaderContent(String title, {String? continued}) {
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
  if (continued == null) return running;
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      running,
      // Styled as the appendix card's own title, which it repeats. A header
      // cannot run on to the next page, so a title too long for two lines is
      // cut here, as the running title is cut to one: the card prints it in
      // full where it starts.
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 2),
        child: pw.Text(
          continued,
          maxLines: 2,
          overflow: pw.TextOverflow.clip,
          style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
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
