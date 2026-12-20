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
///
/// The phrase in progress (A1, B2 …) is tracked the same way, with
/// [markPhrase] (F2 on #3147). A figure table places one before each group
/// of moves it may break before (`placeFigureBlock`): naming the group's
/// phrase when its first move does not start it, and none when it does, so
/// a page that begins with a phrase heading repeats no phrase. (The set
/// list's first group needs none: [mark] after it clears the phrase.) A move laid out line by line, which can run
/// over a page, places another after its phrase heading. A mark inside a
/// block kept on one page ([pdfKeepTogether]) would be laid out before
/// [pw.MultiPage] moves the block on, so none is placed there.
class PdfContinuation {
  String? _current;
  String? _phrase;
  final Map<int, ({String? title, String? phrase})> _byPage = {};

  ({String? title, String? phrase}) _forPage(pw.Context context) =>
      _byPage.putIfAbsent(
        context.pageNumber,
        () => (title: _current, phrase: _phrase),
      );

  /// The title of the card that runs onto the page [context] lays out, or
  /// `null` when the page begins with something new.
  String? titleForPage(pw.Context context) => _forPage(context).title;

  /// The phrase the page [context] lays out begins part-way through, or
  /// `null` when it begins with a phrase heading or outside a figure table.
  String? phraseForPage(pw.Context context) => _forPage(context).phrase;

  /// A zero-size widget that, once laid out, makes [title] the card in
  /// progress (`null`: none), with no phrase in progress.
  pw.Widget mark(String? title) => _ContinuationMark(this, title: title);

  /// A zero-size widget that, once laid out, makes [phrase] the phrase in
  /// progress (`null`: none), leaving the card in progress as it is.
  pw.Widget markPhrase(String? phrase) =>
      _ContinuationMark(this, phrase: phrase, phraseOnly: true);
}

class _ContinuationMark extends pw.Widget {
  _ContinuationMark(
    this.continuation, {
    this.title,
    this.phrase,
    this.phraseOnly = false,
  });

  final PdfContinuation continuation;
  final String? title;
  final String? phrase;
  final bool phraseOnly;

  @override
  void layout(
    pw.Context context,
    pw.BoxConstraints constraints, {
    bool parentUsesSize = false,
  }) {
    if (!phraseOnly) continuation._current = title;
    continuation._phrase = phrase;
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
