import 'dart:math' as math;
import 'dart:typed_data';

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'pdf_keep_together.dart';
import 'pdf_layout_probe.dart';
import 'pdf_page_furniture.dart';
import 'program_figure_widgets.dart';
import 'share_sanitization.dart';

/// Loads the bundled Unicode font (Roboto, SIL OFL-1.1) used for PDF export.
///
/// The built-in PDF standard fonts only cover Latin-1, so real dance titles
/// containing curly quotes, accents, or the `·`/`—` separators used in the set
/// list would render as blank glyphs. Bundling a Unicode TrueType font keeps
/// the app fully offline (no runtime font download) while rendering the same
/// characters as the emailable text. The theme is cached after first load.
///
/// The `pdf` package (unlike the Flutter engine used for on-screen text)
/// cannot resolve OpenType variable-font axes — it always renders whichever
/// master is baked in as a font's default, regardless of the requested
/// [pw.FontWeight]/[pw.FontStyle]. So PDF export loads **static**,
/// single-instance Regular/Bold/Italic TTFs instead of the variable font used
/// on-screen. These are pinned-axis instances of the exact same upstream
/// Roboto (same family/copyright/license, see `Roboto-OFL.txt`), generated
/// with `fonttools varLib.instancer`.
///
/// Roboto has no CJK glyphs, and the `pdf` package draws a placeholder box
/// for any rune no font covers (printing a notice only inside an `assert`, so
/// release builds are silent). The theme therefore carries a
/// [pw.TextStyle.fontFallback] of `NotoSansJP-Regular-Subset.ttf` — a static
/// (`fvar`-free) `fonttools subset` of Noto Sans JP (SIL OFL 1.1) holding
/// Hiragana, Katakana, CJK/fullwidth punctuation and forms, and the JIS X 0208
/// level 1 kanji (plus the kanji the app's own Japanese strings use). It is
/// needed in *every* UI language, since a Japanese program or dance title
/// prints in an English export too. Kanji outside the subset (JIS level 2,
/// Simplified Chinese, Hangul) still draw as boxes. The fallback has no bold
/// face, so CJK text inside a bold heading is drawn at regular weight.
pw.ThemeData? _cachedTheme;

Future<pw.ThemeData> loadProgramPdfTheme() async {
  final cached = _cachedTheme;
  if (cached != null) return cached;
  // The three faces are independent assets, so kick off all three loads
  // before awaiting any of them, instead of paying three sequential I/O
  // round-trips on the first export. (Deliberately *not* `Future.wait` here:
  // under `flutter test`'s asset-loading shim, wrapping concurrent
  // `rootBundle.load` calls in `Future.wait` reproducibly returns an empty
  // result list even though each future resolves correctly on its own —
  // starting the loads eagerly and awaiting them individually sidesteps
  // that while still overlapping the I/O.)
  final regularFuture = rootBundle.load('assets/fonts/Roboto-Regular.ttf');
  final boldFuture = rootBundle.load('assets/fonts/Roboto-Bold.ttf');
  final italicFuture = rootBundle.load('assets/fonts/Roboto-Italic.ttf');
  final cjkFuture = rootBundle.load(
    'assets/fonts/NotoSansJP-Regular-Subset.ttf',
  );
  return _cachedTheme = pw.ThemeData.withFont(
    base: pw.Font.ttf(await regularFuture),
    bold: pw.Font.ttf(await boldFuture),
    italic: pw.Font.ttf(await italicFuture),
    fontFallback: [pw.Font.ttf(await cjkFuture)],
  );
}

/// The program-matrix PDF's marker glyphs (★ ▸ ✓), cached after first load.
pw.Font? _cachedMatrixMarkerFont;

/// Per-dance display labels for a figure-appendix card (issue #1434) — the
/// same strings `program_export_menu.dart` already resolves for the
/// text-path card (`_plainTextWithFigures`): resolved author and interpreter
/// *names* (never a [Choreographer] record), and the app's human-readable
/// facet labels.
typedef DanceCardLabels = ({
  List<String> authorNames,
  List<String> interpreterNames,
  String formationLabel,
  String? levelLabel,
  String statusLabel,
  List<String> sourceLines,
});

/// One figure-appendix entry: the dance, whether it is an alternate, and its
/// laid-out-ready [DanceCardContent] (`null` when the caller supplied no
/// `cardLabelsFor`, i.e. title + figures only).
typedef ProgramAppendixCard = ({
  Dance dance,
  bool isAlternate,
  DanceCardContent? content,
});

/// Loads the bundled marker-glyph fallback font used by the program-matrix
/// PDF (see `program_matrix_pdf.dart`, #633).
///
/// The bundled Roboto TTFs above don't include ★ (U+2605), ▸ (U+25B8), or ✓
/// (U+2713) — the `pdf` package silently drops glyphs missing from the active
/// font, so those matrix markers rendered blank in exported PDFs. Rather than
/// swap the documented marker glyphs (`docs/user/programs.md`,
/// `docs/ROADMAP.md` both describe the matrix legend by these exact
/// characters) for ones Roboto happens to have, this loads a single static
/// TTF — `ProgramMatrixMarkers-Regular.ttf`, a hand-subsetted (`fonttools
/// subset`) instance of Google's Noto Sans Symbols 2 (OFL 1.1) trimmed to
/// just those three glyphs — and registers it as a `pw.TextStyle
/// .fontFallback` only on the matrix's marker/legend text, so the `pdf`
/// package falls back to it per-glyph instead of dropping the character (see
/// `pdf`'s `Text._buildSpans` rune-fallback loop). Like the static Roboto
/// faces above, this is a fixed-instance TTF, never a variable font.
Future<pw.Font> loadProgramMatrixMarkerFont() async {
  final cached = _cachedMatrixMarkerFont;
  if (cached != null) return cached;
  final bytes = await rootBundle.load(
    'assets/fonts/ProgramMatrixMarkers-Regular.ttf',
  );
  return _cachedMatrixMarkerFont = pw.Font.ttf(bytes);
}

/// Builds a printable/saveable PDF of a [Program] set list (ROADMAP §4.3).
///
/// The PDF mirrors the field ordering of [programToPlainText] — title,
/// event date/venue, band/caller/level, then the ordered slots with indented
/// ALTs, optional per-slot notes/guest caller/planned minutes and performed
/// markers, then optional program notes. It is laid out top-to-bottom in a
/// single logical reading order (accessible) and paginates automatically via
/// [pw.MultiPage] so a long set list flows onto extra pages for a handout.
///
/// - [titleFor] resolves a slot's dance id to a title (same contract as the
///   text renderer); [ProgramExportLabels.unknownDance] (`labels.unknownDance`)
///   is used when it returns null.
/// - [formatDate] formats the event date; defaults to ISO `yyyy-MM-dd`.
/// - [formatTime] formats the start, end and lesson times (minutes after
///   midnight); defaults to 24-hour `HH:mm`. Arrive by is never printed: the
///   PDF is made for other people (#2350).
/// - [venuesById] maps venue ids to the loaded [Venue] records. When the
///   program links a resolvable venue ([Program.venueId]), its
///   [Venue.displayName] wins in the header date·venue line and a richer venue
///   block (sponsor/website, schedule/price, and the contact lines the user
///   consented to) is rendered below the metadata; otherwise the free-text
///   [Program.venue] is used and no block is drawn. The builder runs the venue
///   through [sanitizeVenueForShare] itself: the postal address is never
///   printed, in the block or the header label. Defaults to empty, preserving
///   the pre-venue-entity output.
/// - [includeVenueContact] names the venue contact fields the user opted in to
///   print (empty by default: none). Same contract as
///   [buildProgramShareBundle].
/// - [theme] supplies the Unicode font; when omitted it is loaded from the
///   bundled asset via [loadProgramPdfTheme].
/// - [appendDances] — when non-null and non-empty, appends a figure appendix
///   after the set list: one compact dance card per entry using
///   [figureBlocks] (the same layout as the single-dance PDF but at a
///   smaller scale), titled with the dance's set-list number
///   ([appendixSetListNumbers]). A card that fits on a page is kept whole,
///   and a longer one repeats its number and title,
///   [ProgramExportLabels.continued], at the top of the page it runs onto
///   (#3132; see [_paginatedAppendix]). Alternates are labelled with
///   [labels.alternate] instead of a number.
///   Each card reads in its own dance's form's dialect from [dialects]; the
///   program's own text reads in contra's. Both [dialects] and [renderer]
///   default sensibly ([dialects] falls back to [DialectsByForm.defaults],
///   [renderer] to a fresh [FigureRenderer] using [TaxonomyRegistry.anyForm]).
/// - [authorNamesFor] resolves a slot's `danceId` to its already-resolved
///   author *names* for the numbered set-list line (issue #1434) — same
///   contract as `programToPlainText`'s parameter of the same name. `null`
///   (the default) omits the suffix, preserving the pre-#1434 slot-line
///   format.
/// - [formLabelFor] names a slot's dance form in its line, as
///   `programToPlainText`'s parameter of the same name does.
/// - [tuneDetailsFor] adds a slot's meter and key to its line, as
///   `programToPlainText`'s parameter of the same name does.
/// - [cardLabelsFor] resolves an appendix dance to the labels its card needs
///   (issue #1434). `null` (the default) preserves the pre-#1434 appendix
///   content exactly (title + figures only); when supplied, each appendix
///   card is enriched to the same field set as [buildDancePdf] — a core
///   [DanceCardContent] built with [fields] (defaults to
///   [DanceShareField.allExceptTunes]) and laid out here, so the two builders
///   can't drift.
/// - [pageFormat] is the page size; defaults to A4.
/// - [layoutProbe] (tests only) records the page each appendix line lands on.
Future<Uint8List> buildProgramPdf(
  Program program, {
  required String? Function(String danceId) titleFor,
  Map<String, Venue> venuesById = const {},
  String Function(DateTime date)? formatDate,
  String Function(int minuteOfDay)? formatTime,
  ProgramExportLabels labels = const ProgramExportLabels(),
  pw.ThemeData? theme,
  List<({Dance dance, bool isAlternate})>? appendDances,
  DanceExportLabels? danceLabels,
  DialectsByForm? dialects,
  FigureRenderer? renderer,
  bool canonicalizeDiscouragedTerms = false,
  List<String> Function(String danceId)? authorNamesFor,
  String? Function(String danceId)? formLabelFor,
  String? Function(String danceId)? tuneDetailsFor,
  DanceCardLabels Function(Dance dance)? cardLabelsFor,
  Set<DanceShareField> fields = DanceShareField.allExceptTunes,
  PdfPageFormat pageFormat = PdfPageFormat.a4,
  Set<VenueContactField> includeVenueContact = const {},
  @visibleForTesting PdfLayoutProbe? layoutProbe,
}) async {
  final resolvedTheme = theme ?? await loadProgramPdfTheme();
  final doc = pw.Document(title: program.title, theme: resolvedTheme);
  final fig = renderer ?? FigureRenderer(shippedTaxonomies.anyForm);
  final resolvedDialects = dialects ?? DialectsByForm.defaults;
  // The program's own text (header, slot notes, program notes) belongs to no
  // one dance form, so it reads in contra's dialect; each appended dance card
  // reads in its own form's (ADR-006 §12.2, S3).
  final resolvedDialect = resolvedDialects.forForm(DanceForm.contra);

  final venueText = programPdfVenueText(
    program,
    venuesById,
    labels,
    includeVenueContact: includeVenueContact,
  );

  final metaLines = programHeaderLines(
    program,
    venueNameFor: (_) => venueText.headerLabel,
    formatDate: formatDate,
    // Start, end and lesson only: the header never prints Arrive by, the
    // caller's own logistics (maintainer ruling, #2350).
    formatTime: formatTime,
    labels: labels,
    renderer: fig,
    dialect: resolvedDialect,
    canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
  );

  final resolvedDanceLabels = danceLabels ?? const DanceExportLabels();

  // `cardLabelsFor == null` keeps the pre-#1434 appendix (title + figures
  // only): no content is built, so no gated block can be laid out.
  final appendCards = <ProgramAppendixCard>[
    for (final entry
        in appendDances ?? const <({Dance dance, bool isAlternate})>[])
      (
        dance: entry.dance,
        isAlternate: entry.isAlternate,
        content: switch (cardLabelsFor?.call(entry.dance)) {
          final card? => DanceCardContent.build(
            entry.dance,
            dialect: resolvedDialects.wordingForDance(entry.dance),
            authorNames: card.authorNames,
            interpreterNames: card.interpreterNames,
            formationLabel: card.formationLabel,
            levelLabel: card.levelLabel,
            statusLabel: card.statusLabel,
            renderer: fig,
            labels: resolvedDanceLabels,
            canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
            fields: fields,
            sourceLines: card.sourceLines,
          ),
          null => null,
        },
      ),
  ];

  final runningTitle = program.title.trim();
  final continuation = PdfContinuation();
  doc.addPage(
    pw.MultiPage(
      pageFormat: pageFormat,
      header: (context) {
        final continued = continuation.titleForPage(context);
        if (continued != null) {
          layoutProbe?.continuedTitles[context.pageNumber] = continued;
        }
        final phrase = continuation.phraseForPage(context);
        if (phrase != null) {
          layoutProbe?.continuedPhrases[context.pageNumber] = phrase;
        }
        return pdfRunningHeader(
          context,
          runningTitle,
          continued: continued == null
              ? null
              : labels.continued(pdfHeaderTitle(continued)),
          phrase: phrase == null
              ? null
              : resolvedDanceLabels.continuedPhrase(pdfHeaderTitle(phrase)),
        );
      },
      footer: (context) => pdfPageFooter(context, labels.pageOf),
      build: (context) => [
        pw.Header(
          level: 0,
          child: pw.Text(
            program.title.trim(),
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
            overflow: pw.TextOverflow.span,
          ),
        ),
        for (final line in metaLines)
          pw.Text(
            line,
            style: const pw.TextStyle(fontSize: 12),
            overflow: pw.TextOverflow.span,
          ),
        ..._venueBlock(venueText.blockLines, labels),
        if (program.outputGrouped.isNotEmpty) pw.SizedBox(height: 12),
        ..._slotWidgets(
          program,
          titleFor,
          labels,
          renderer: fig,
          dialect: resolvedDialect,
          canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
          authorNamesFor: authorNamesFor,
          formLabelFor: formLabelFor,
          tuneDetailsFor: tuneDetailsFor,
        ),
        if (_has(program.notes)) ...[
          pw.SizedBox(height: 12),
          pw.Text(
            labels.notes,
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            canonicalizeDiscouragedTerms
                ? fig.renderFreeTextWithCanonicalDiscouragedTerms(
                    program.notes.trim(),
                    resolvedDialect,
                  )
                : program.notes.trim(),
            style: const pw.TextStyle(fontSize: 12),
            overflow: pw.TextOverflow.span,
          ),
        ],
        if (appendCards.isNotEmpty)
          ..._paginatedAppendix(
            context,
            () => [
              pw.SizedBox(height: 16),
              pw.Text(
                labels.figures,
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
            appendCards,
            fig,
            resolvedDialects,
            resolvedDanceLabels,
            labels,
            width: pageFormat.availableWidth,
            availableHeightFor: (String? title, {String? phrase}) =>
                pageFormat.availableHeight -
                pdfMeasuredHeight(
                  context,
                  pdfRunningHeaderContent(
                    runningTitle,
                    continued: title == null
                        ? null
                        : labels.continued(pdfHeaderTitle(title)),
                    phrase: phrase == null
                        ? null
                        : resolvedDanceLabels.continuedPhrase(
                            pdfHeaderTitle(phrase),
                          ),
                  ),
                  pageFormat.availableWidth,
                ) -
                pdfMeasuredHeight(
                  context,
                  pdfPageFooterContent(labels.pageOf(999, 999)),
                  pageFormat.availableWidth,
                ) -
                // Rounding slack: a block measured as fitting must fit.
                1,
            continuation: continuation,
            numbers: appendixSetListNumbers(program),
            canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
            probe: layoutProbe,
          ),
      ],
    ),
  );

  return doc.save();
}

/// The widgets of each figure-appendix card, in reading order, without the
/// page grouping [buildProgramPdf] adds: the card's title (a bold
/// sub-header, prefixed with the dance's number in [numbers], or with
/// [labels.alternate] for an alternate), then its details, figures and
/// notes.
///
/// Each entry's `content` is the field-gated card added by issue #1434 (author
/// line, formation/level/mixer/status/phrase, calling notes, walkthrough,
/// tunes), the same core [DanceCardContent] [buildDancePdf] lays out. A `null`
/// `content` (no `cardLabelsFor`) preserves the pre-#1434 appendix exactly:
/// title + figures only, regardless of the selected fields.
@visibleForTesting
List<pw.Widget> programAppendixWidgets(
  List<ProgramAppendixCard> cards,
  FigureRenderer renderer,
  DialectsByForm dialects,
  DanceExportLabels danceLabels,
  ProgramExportLabels labels, {
  bool canonicalizeDiscouragedTerms = false,
  Map<String, int> numbers = const {},
}) => [
  for (final (index, entry) in cards.indexed)
    if (_appendixCardParts(
          entry,
          index,
          _appendixFigureRows(
            entry,
            renderer,
            dialects,
            danceLabels,
            canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
          ),
          danceLabels,
          labels,
          number: numbers[entry.dance.id],
        )
        case final parts?)
      ...parts.all,
];

/// One appendix card's widgets, in the groups a page break must not split.
class _AppendixCardParts {
  _AppendixCardParts(this.title, this.head, this.figures, this.tail);

  /// The card's title as printed.
  final String title;

  /// The spacing above the card, its title and its detail lines.
  final List<pw.Widget> head;

  /// [figureBlocks]'s groups.
  final List<List<pw.Widget>> figures;

  /// Calling notes, walkthrough, tunes and sources: each a heading and its
  /// text. The notes and walkthrough end in a spanning [pw.Text], which may be
  /// longer than a page.
  final List<List<pw.Widget>> tail;

  List<pw.Widget> get all => [
    ...head,
    for (final block in figures) ...block,
    for (final block in tail) ...block,
  ];
}

/// [entry]'s card title: an alternate keeps its label; a planned dance takes
/// its set-list [number], written as the set list writes it
/// (`setListPrimaryLine`), so the card can be matched to its line
/// (maintainer ruling on #3132, 2026-12-19).
String _appendixCardTitle(
  ProgramAppendixCard entry,
  ProgramExportLabels labels, {
  int? number,
}) {
  final titlePrefix = entry.isAlternate
      ? labels.labelled(labels.alternate)
      : number == null
      ? ''
      : '$number. ';
  return '$titlePrefix${entry.dance.title.trim()}';
}

/// [entry]'s card as [_AppendixCardParts], or `null` when it has nothing
/// beneath its title. [probe] (tests only) records where each line lands.
///
/// [rows] is the card's figure table from [_appendixFigureRows], rendered
/// once however many times the card's widgets are built. [rowFits] is
/// [figureBlocks]'s.
_AppendixCardParts? _appendixCardParts(
  ProgramAppendixCard entry,
  int index,
  List<FigureRow> rows,
  DanceExportLabels danceLabels,
  ProgramExportLabels labels, {
  int? number,
  PdfLayoutProbe? probe,
  bool Function(pw.Widget row)? rowFits,
}) {
  final dance = entry.dance;
  final content = entry.content;
  // A card needs something beneath its title: figures, or (with a built
  // card) the selected calling notes or walkthrough. Without `content` this
  // is the pre-#1434 figures-only appendix.
  final hasBody =
      switch (dance.figuresSource) {
        DecodedFigures(:final figures) => figures.isNotEmpty,
        UnreadableFigures() => false,
      } ||
      (content != null &&
          (content.callingNotes != null ||
              content.walkthrough != null ||
              content.hook != null ||
              content.sourceLines.isNotEmpty));
  if (!hasBody) return null;
  final title = _appendixCardTitle(entry, labels, number: number);
  final head = <pw.Widget>[
    pw.SizedBox(height: 10),
    pw.Text(
      title,
      style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
      overflow: pw.TextOverflow.span,
    ),
    ?probe?.mark(PdfProbeKind.cardTitle, title, card: index),
  ];
  if (content != null) {
    for (final line in content.creditLines) {
      head.add(
        pw.Text(
          line,
          style: const pw.TextStyle(fontSize: 12),
          overflow: pw.TextOverflow.span,
        ),
      );
    }
    for (final line in content.metaLines) {
      head.add(
        pw.Text(
          line,
          style: const pw.TextStyle(fontSize: 11),
          overflow: pw.TextOverflow.span,
        ),
      );
    }
    for (final line in content.musicLines) {
      head.add(
        pw.Text(
          line,
          style: const pw.TextStyle(fontSize: 11),
          overflow: pw.TextOverflow.span,
        ),
      );
    }
    if (content.hook case final hook?) {
      head.add(
        pw.Text(
          '${danceLabels.labelled(danceLabels.hook)}$hook',
          style: const pw.TextStyle(fontSize: 11),
          overflow: pw.TextOverflow.span,
        ),
      );
    }
  }
  final figures = figureBlocks(
    rows,
    probe: probe,
    card: index,
    rowFits: rowFits,
  );
  final tail = <List<pw.Widget>>[];
  if (content != null) {
    if (content.callingNotes case final notes?) {
      tail.add([
        pw.SizedBox(height: 4),
        _appendixHeading(danceLabels.callingNotes),
        pw.Text(
          notes,
          style: const pw.TextStyle(fontSize: 11),
          overflow: pw.TextOverflow.span,
        ),
      ]);
    }
    if (content.walkthrough case final walkthrough?) {
      tail.add([
        pw.SizedBox(height: 4),
        _appendixHeading(danceLabels.walkthrough),
        pw.Text(
          walkthrough,
          style: const pw.TextStyle(fontSize: 11),
          overflow: pw.TextOverflow.span,
        ),
      ]);
    }
    if (content.tuneNames.isNotEmpty) {
      tail.add([
        pw.SizedBox(height: 4),
        _appendixHeading(danceLabels.tunes),
        pw.Text(
          content.tuneNames.join(', '),
          style: const pw.TextStyle(fontSize: 11),
          overflow: pw.TextOverflow.span,
        ),
      ]);
    }
    if (content.sourceLines.isNotEmpty) {
      tail.add([
        pw.SizedBox(height: 4),
        _appendixHeading(danceLabels.sources),
        for (final line in content.sourceLines)
          pw.Text(
            line,
            style: const pw.TextStyle(fontSize: 11),
            overflow: pw.TextOverflow.span,
          ),
      ]);
    }
  }
  return _AppendixCardParts(title, head, figures, tail);
}

/// Each dance's set-list number in [program], for its figure-appendix card:
/// the number of the first planned-dance slot ([ProgramSlot.isPlannedDance])
/// that holds it, counted as the set list counts ([setListPrimaryLine]). The
/// appendix prints a dance once, so a dance in two slots takes its first
/// slot's number (agent's call on #3132). A dance only in an alternate slot
/// has none; a card whose first slot is an alternate is labelled
/// [ProgramExportLabels.alternate] instead (its entry's `isAlternate`), as
/// its calling card is (`callingCardPlaces`).
@visibleForTesting
Map<String, int> appendixSetListNumbers(Program program) {
  final numbers = <String, int>{};
  var n = 0;
  for (final group in program.outputGrouped) {
    final primary = group.primary;
    if (!primary.isPlannedDance) continue;
    n++;
    if (primary.danceId case final id?) numbers.putIfAbsent(id, () => n);
  }
  return numbers;
}

/// [entry]'s figure table, in its own dance's dialect.
List<FigureRow> _appendixFigureRows(
  ProgramAppendixCard entry,
  FigureRenderer renderer,
  DialectsByForm dialects,
  DanceExportLabels danceLabels, {
  bool canonicalizeDiscouragedTerms = false,
}) => figureRows(
  entry.dance,
  renderer,
  // A built card carries the dance's own dialect (`dialectForDance`); without
  // one only the title can say the dance requires larks and robins.
  entry.content?.dialect ??
      dialectForDance(
        dialects.wordingForDance(entry.dance),
        title: entry.dance.title,
        authorNames: const [],
      ),
  danceLabels,
  canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
);

/// The figure appendix as [buildProgramPdf] lays it out: the section's
/// heading ([lead]) and then each card, grouped so a page break keeps each
/// dance identifiable (#3132).
///
/// - A card that fits on one page is one block, so [pw.MultiPage] moves it
///   whole to the next page rather than splitting it. The first card takes
///   the section heading with it.
/// - A longer card breaks between groups: its title and details stay with its
///   first move, a phrase heading with the move under it
///   ([figureBlocks]), and a section heading with its text when that text
///   fits on a page. Its last two moves stay together, so a break among its
///   figures never leaves one move alone on the next page (agent's call: the
///   smallest carry-over that is more than a single line). [continuation]
///   marks the card as in progress, so the next page's header repeats its
///   title, "continued", and marks each move's phrase ([placeFigureBlock]),
///   so a page that begins part-way through a phrase repeats it too (F2 on
///   #3147).
/// - Every group is measured first ([PdfBlockFitter]): one that would not fit
///   on a page is laid out line by line instead, as before #3132.
///
/// [context] is the [pw.MultiPage] build context, used to measure each card at
/// [width] against [availableHeightFor]: the page's height for content, less
/// the footer and the header, one that repeats the card's title and the
/// phrase with the tallest label for its groups, and a plain one (`null`) for
/// the whole card. A whole card is never placed under a "continued" title:
/// the card before it has ended by then.
List<pw.Widget> _paginatedAppendix(
  pw.Context context,
  List<pw.Widget> Function() lead,
  List<ProgramAppendixCard> cards,
  FigureRenderer renderer,
  DialectsByForm dialects,
  DanceExportLabels danceLabels,
  ProgramExportLabels labels, {
  required double width,
  required double Function(String? title, {String? phrase})
  availableHeightFor,
  required PdfContinuation continuation,
  Map<String, int> numbers = const {},
  bool canonicalizeDiscouragedTerms = false,
  PdfLayoutProbe? probe,
}) {
  final widgets = <pw.Widget>[];
  // The section heading goes with the first card, so it never ends a page.
  var leadPending = true;
  for (final (index, entry) in cards.indexed) {
    final rows = _appendixFigureRows(
      entry,
      renderer,
      dialects,
      danceLabels,
      canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
    );
    final number = numbers[entry.dance.id];
    final cardTitle = _appendixCardTitle(entry, labels, number: number);
    final fitter = PdfBlockFitter(
      context,
      width: width,
      // The tallest header a page of this card can have.
      available: [
        availableHeightFor(cardTitle),
        for (final phrase in {for (final row in rows) ?row.phrase})
          availableHeightFor(cardTitle, phrase: phrase),
      ].reduce(math.min),
    );
    _AppendixCardParts? build({PdfLayoutProbe? probe}) => _appendixCardParts(
      entry,
      index,
      rows,
      danceLabels,
      labels,
      number: number,
      probe: probe,
      rowFits: fitter.fitsAlone,
    );
    // Every group is measured on a twin built for measuring: a spanning text
    // keeps where its last layout stopped, so the placed widgets are built
    // separately.
    final measured = build();
    if (measured == null) continue;
    final parts = build(probe: probe)!;
    final withLead = leadPending;
    leadPending = false;
    // The last two moves stay together only when the two fit on a page.
    final mergeLastTwo =
        measured.figures.length >= 3 &&
        fitter.fits([
          ...measured.figures[measured.figures.length - 2],
          ...measured.figures.last,
        ]);
    final measuredGroups = _cardGroups(
      measured,
      withLead ? lead() : const [],
      mergeLastTwo: mergeLastTwo,
    );
    final groups = _cardGroups(
      parts,
      withLead ? lead() : const [],
      mergeLastTwo: mergeLastTwo,
    );
    final wholeCard = PdfBlockFitter(
      context,
      width: width,
      available: availableHeightFor(null),
    );
    if (wholeCard.fits([for (final g in measuredGroups) ...g])) {
      widgets.add(pdfKeepTogether([for (final g in groups) ...g]));
      continue;
    }
    // Groups 1 to [firstTail] - 1 are the figure groups after the first, one
    // per row (the merged last two are their first row's); the tail follows.
    final firstTail = parts.figures.isEmpty
        ? 1
        : parts.figures.length - (mergeLastTwo ? 1 : 0);
    for (final (i, group) in groups.indexed) {
      if (i > 0 && i < firstTail) {
        widgets.addAll(
          placeFigureBlock(
            fitter,
            measuredGroups[i],
            group,
            rows[i],
            continuation: continuation,
          ),
        );
        continue;
      }
      if (i > 0) {
        if (i == firstTail) widgets.add(continuation.markPhrase(null));
        widgets.addAll(fitter.place(measuredGroups[i], group));
        continue;
      }
      // The card is under way once its first group is placed. Laid out line
      // by line (it does not fit on a page), that group may itself run over
      // one, its first move's note continuing, so then the card is under way
      // once its title and details are.
      if (fitter.fits(measuredGroups[0])) {
        widgets
          ..add(pdfKeepTogether(group))
          ..add(continuation.mark(parts.title));
      } else {
        final headEnd =
            group.length -
            (parts.figures.isEmpty ? 0 : parts.figures.first.length);
        widgets
          ..addAll(group.take(headEnd))
          ..add(continuation.mark(parts.title))
          ..addAll(
            rows.isEmpty
                ? group.skip(headEnd)
                : phraseMarkedLines(
                    group.skip(headEnd).toList(),
                    rows.first,
                    continuation,
                  ),
          );
      }
    }
    widgets.add(continuation.mark(null));
  }
  if (leadPending) widgets.addAll(lead());
  return widgets;
}

/// [parts] as the groups [_paginatedAppendix] keeps on one page: [lead],
/// the title and details with the first figure group, the other figure
/// groups (the last two as one when [mergeLastTwo]), then each section of the
/// tail.
List<List<pw.Widget>> _cardGroups(
  _AppendixCardParts parts,
  List<pw.Widget> lead, {
  required bool mergeLastTwo,
}) {
  final figures = [...parts.figures];
  final first = [
    ...lead,
    ...parts.head,
    if (figures.isNotEmpty) ...figures.removeAt(0),
  ];
  if (mergeLastTwo && figures.length >= 2) {
    final last = figures.removeLast();
    figures.add([...figures.removeLast(), ...last]);
  }
  return [first, ...figures, ...parts.tail];
}

pw.Widget _appendixHeading(String text) => pw.Text(
  text,
  style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
);

List<pw.Widget> _slotWidgets(
  Program program,
  String? Function(String danceId) titleFor,
  ProgramExportLabels labels, {
  required FigureRenderer renderer,
  required Dialect dialect,
  bool canonicalizeDiscouragedTerms = false,
  List<String> Function(String danceId)? authorNamesFor,
  String? Function(String danceId)? formLabelFor,
  String? Function(String danceId)? tuneDetailsFor,
}) {
  final widgets = <pw.Widget>[];
  var n = 0;
  for (final group in program.outputGrouped) {
    final primary = programSlotLine(
      group.primary,
      titleFor,
      labels,
      renderer: renderer,
      dialect: dialect,
      canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
      authorNamesFor: authorNamesFor,
      formLabelFor: formLabelFor,
      tuneDetailsFor: tuneDetailsFor,
    );
    // Slot lines are direct `pw.Text(overflow: span)` children, spaced with
    // `SizedBox`es, so a note longer than a page runs on to the next page:
    // inside a widget that cannot span (a `pw.Row`, a kept-together block)
    // it would make `MultiPage` start page after page or throw.
    widgets.add(pw.SizedBox(height: 2));
    widgets.add(
      pw.Text(
        setListPrimaryLine(group.primary, primary, labels, () => ++n),
        style: const pw.TextStyle(fontSize: 13),
        overflow: pw.TextOverflow.span,
      ),
    );
    widgets.add(pw.SizedBox(height: 2));
    for (final alt in group.alternates) {
      final alternate = programSlotLine(
        alt,
        titleFor,
        labels,
        renderer: renderer,
        dialect: dialect,
        canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
        authorNamesFor: authorNamesFor,
        formLabelFor: formLabelFor,
        tuneDetailsFor: tuneDetailsFor,
      );
      widgets.add(pw.SizedBox(height: 1));
      widgets.add(
        pw.Text(
          '${labels.labelled(labels.alt)}$alternate',
          style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
          overflow: pw.TextOverflow.span,
        ),
      );
      widgets.add(pw.SizedBox(height: 1));
    }
  }
  return widgets;
}

/// The venue text [buildProgramPdf] prints for [program]: the header
/// date/venue label and the venue detail block's lines (empty when the program
/// links no resolvable venue).
///
/// The venue goes through [sanitizeVenueForShare] here, so the postal address
/// is never printed (in the block or in the header label) and a contact field
/// is printed only when it is in [includeVenueContact]. Callers pass the raw
/// venue; they need no redaction of their own.
///
/// When [program] records its own start or end time (#2350), the block leaves
/// out the venue's free-text `time`: that is the series' usual schedule, and
/// printing it beside this evening's times would give the reader two answers.
/// A lesson time alone does not say when the dance runs, so it keeps it.
///
/// Extracted so the redaction is testable without decoding PDF bytes; it is the
/// single path [buildProgramPdf] draws from.
@visibleForTesting
({String? headerLabel, List<String> blockLines}) programPdfVenueText(
  Program program,
  Map<String, Venue> venuesById,
  ProgramExportLabels labels, {
  Set<VenueContactField> includeVenueContact = const {},
}) {
  final linkedVenue = program.venueId != null
      ? venuesById[program.venueId!]
      : null;
  return (
    headerLabel: resolveSanitizedVenueLabelParts(
      program.venueId,
      program.venue,
      venuesById,
    ),
    blockLines: linkedVenue == null
        ? const []
        : _venueLines(
            sanitizeVenueForShare(linkedVenue, include: includeVenueContact),
            labels,
            includeTime:
                program.startMinute == null && program.endMinute == null,
          ),
  );
}

/// The venue detail block's text lines for an already-sanitised [venue]: the
/// descriptive fields, then the contact lines that survived the consent
/// choice. Each line/field is emitted only when present (relying on the model's
/// trim/empty→null normalization) so an unset field never shows a placeholder.
/// [includeTime] is false when the program's own times replace the venue's.
List<String> _venueLines(
  Venue venue,
  ProgramExportLabels labels, {
  required bool includeTime,
}) {
  final detail = <String>[
    if (_has(venue.eventName)) venue.eventName!,
    if (includeTime && _has(venue.time))
      '${labels.labelled(labels.time)}${venue.time}',
    if (_has(venue.genericSchedule))
      '${labels.labelled(labels.schedule)}${venue.genericSchedule}',
    if (_has(venue.price)) '${labels.labelled(labels.price)}${venue.price}',
    if (_has(venue.sponsor))
      '${labels.labelled(labels.sponsor)}${venue.sponsor}',
    if (_has(venue.website)) venue.website!,
  ];

  final contacts = <String>[
    _contactLine(venue.contact1Name, venue.contact1Phone, venue.contact1Email),
    _contactLine(venue.contact2Name, venue.contact2Phone, venue.contact2Email),
  ].where((l) => l.isNotEmpty).toList();

  return [...detail, ...contacts];
}

/// Renders the venue detail block for [lines] (see [programPdfVenueText]).
/// Values are drawn as plain PDF text — no markup interpolation — so stored
/// venue text can't inject layout.
List<pw.Widget> _venueBlock(List<String> lines, ProgramExportLabels labels) {
  if (lines.isEmpty) return const [];

  return [
    pw.SizedBox(height: 8),
    pw.Text(
      labels.venue,
      style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
    ),
    pw.SizedBox(height: 2),
    for (final line in lines)
      pw.Text(
        line,
        style: const pw.TextStyle(fontSize: 11),
        overflow: pw.TextOverflow.span,
      ),
  ];
}

/// Renders one contact as "name · phone · email", skipping empty parts; empty
/// when the contact has no fields at all.
String _contactLine(String? name, String? phone, String? email) => [
  if (_has(name)) name!.trim(),
  if (_has(phone)) phone!.trim(),
  if (_has(email)) email!.trim(),
].join(' · ');

bool _has(String? value) => value != null && value.trim().isNotEmpty;
