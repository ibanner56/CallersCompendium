import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Lays [children] out as one block that [pw.MultiPage] moves whole to the
/// next page rather than splitting (#3132).
///
/// A block taller than a page cannot be moved and makes [pw.MultiPage] throw,
/// so callers only group what fits on one page: a phrase heading with its
/// first move, a move with its note, or a dance card they have measured
/// ([pdfMeasuredHeight]). Text longer than a page stays a direct, spanning
/// child of the page instead.
pw.Widget pdfKeepTogether(List<pw.Widget> children) => pw.Inseparable(
  child: pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: children,
  ),
);

/// The height [widget] takes at [width], laid out with [context] (the
/// [pw.MultiPage] build context, which carries the document's theme).
///
/// Lay out a widget built for measuring only: a spanning [pw.Text] keeps where
/// it stopped, so measuring the instance that is then placed on the page could
/// change what it draws.
double pdfMeasuredHeight(pw.Context context, pw.Widget widget, double width) {
  widget.layout(
    context,
    pw.BoxConstraints(maxWidth: width),
    parentUsesSize: true,
  );
  return widget.box!.height;
}

/// Which dance card, if any, runs on from one page to the next, so the page
/// header can repeat its title (#3132).
///
/// [pw.MultiPage] lays the page's content out in order and builds a page's
/// header when that page begins, that is, just after the widget that did not
/// fit on the page before. A card that may run over a page places a [mark]
/// after its first block, or after its title and details when that block is
/// laid out line by line (naming the card), and another after its last
/// (naming none), so when a page begins [current] names the card that is
/// part-way through. [titleForPage] remembers each page's answer: the header
/// is built again when the pages are painted, after every page is laid out.
class PdfContinuation {
  String? _current;
  final Map<int, String?> _byPage = {};

  /// The title of the card that runs onto the page [context] lays out, or
  /// `null` when the page begins with something new.
  String? titleForPage(pw.Context context) =>
      _byPage.putIfAbsent(context.pageNumber, () => _current);

  /// A zero-size widget that, once laid out, makes [title] the card in
  /// progress (`null`: none).
  pw.Widget mark(String? title) => _ContinuationMark(this, title);
}

class _ContinuationMark extends pw.Widget {
  _ContinuationMark(this.continuation, this.title);

  final PdfContinuation continuation;
  final String? title;

  @override
  void layout(
    pw.Context context,
    pw.BoxConstraints constraints, {
    bool parentUsesSize = false,
  }) {
    continuation._current = title;
    box = PdfRect.zero;
  }
}

/// Keeps a group of widgets on one page only when it fits there (#3132).
///
/// [pw.MultiPage] cannot place a kept-together block that is taller than the
/// room a page leaves for content: if it is still shorter than the page
/// itself, it starts page after page without placing it (an endless loop in a
/// release build, where its page cap is an assert). So every group is
/// measured first, on a twin built for measuring, against [available]: the
/// page's height for content less the tallest header and the footer.
class PdfBlockFitter {
  PdfBlockFitter(this.context, {required this.width, required this.available});

  final pw.Context context;
  final double width;
  final double available;

  /// Whether [measured], kept together, fits on one page.
  bool fits(List<pw.Widget> measured) =>
      pdfMeasuredHeight(context, pdfKeepTogether(measured), width) <= available;

  /// Whether [measured] alone fits on one page.
  bool fitsAlone(pw.Widget measured) => fits([measured]);

  /// [output] kept together when its twin [measured] [fits], otherwise its
  /// widgets one by one, as they were laid out before #3132.
  List<pw.Widget> place(List<pw.Widget> measured, List<pw.Widget> output) =>
      fits(measured) ? [pdfKeepTogether(output)] : output;
}
