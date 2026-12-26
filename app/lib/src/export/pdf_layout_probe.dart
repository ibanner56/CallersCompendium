import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// What a [PdfProbeLine] is: a dance card's title, a part's heading, a phrase
/// heading (A1, B2 …), one move row, a comment or a diagram, or a note.
enum PdfProbeKind { cardTitle, partHeading, phraseHeading, move, line, note }

/// One line of a dance card, in document order, and the page it was laid out
/// on (`null` until the document is laid out).
class PdfProbeLine {
  PdfProbeLine(this.kind, this.text, this.card);

  final PdfProbeKind kind;
  final String text;

  /// The card's index in the document (0 for the single-dance PDF).
  final int card;

  int? page;

  @override
  String toString() => '$card/${kind.name}/$text@$page';
}

/// Test seam: records the page each line of a dance card lands on, and the
/// continuation title and phrase each page's header repeats, so tests can
/// assert on pagination without decoding PDF bytes.
///
/// A [mark] is a zero-size widget placed right after the line it names (in
/// the same container), so it is laid out on whichever page that line ends up
/// on. The `pdf` package lays a widget out again on its final page after any
/// move, so the last layout wins. Production exports pass none.
class PdfLayoutProbe {
  final List<PdfProbeLine> lines = [];

  /// The continuation title the header of each page (by 1-based page number)
  /// repeated; a page whose header repeated none has no entry.
  final Map<int, String> continuedTitles = {};

  /// The phrase (A1, B2 …) the header of each page repeated, as continued,
  /// because the page begins part-way through it; a page whose header
  /// repeated none has no entry.
  final Map<int, String> continuedPhrases = {};

  /// A zero-size widget that records the page it is laid out on as a new
  /// line of [kind] with [text], on card [card].
  pw.Widget mark(PdfProbeKind kind, String text, {required int card}) {
    final line = PdfProbeLine(kind, text, card);
    lines.add(line);
    return _ProbeMarker(line);
  }
}

class _ProbeMarker extends pw.Widget {
  _ProbeMarker(this.line);

  final PdfProbeLine line;

  @override
  void layout(
    pw.Context context,
    pw.BoxConstraints constraints, {
    bool parentUsesSize = false,
  }) {
    line.page = context.pageNumber;
    box = PdfRect.zero;
  }
}
