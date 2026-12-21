import 'dart:math' as math;
import 'dart:typed_data';

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'pdf_keep_together.dart' show pdfMeasuredHeight;
import 'pdf_page_furniture.dart';
import 'program_pdf.dart' show loadProgramMatrixMarkerFont, loadProgramPdfTheme;

/// Marker glyphs for the printed matrix. Deliberately distinct SHAPES + a
/// legend (never colour alone) so the report matches the on-screen table's
/// accessibility contract (`ProgramMatrixTable`, WCAG 1.4.1): a same-figure
/// collision with a strictly-adjacent dance ([ProgramMatrix.isCollision],
/// under whichever [MatrixCollisionMode] the matrix carries — issue #962) is
/// an alert (`‼`, top precedence), a move's program debut (first dance to use
/// it) is a star, a dance's own first figure is a triangle, any other present
/// move is a check, and an absent move is blank.
///
/// The collision mark (`‼`, U+203C) is present in the bundled Roboto font's
/// glyph set, so it renders without help. The star/triangle/check marks are
/// not — the `pdf` package silently drops glyphs the active font lacks (#633)
/// — so [buildProgramMatrixPdf] registers [loadProgramMatrixMarkerFont] as a
/// `fontFallback` on the cell/legend text styles, letting `pdf` fall back to
/// it per-glyph instead of swapping these documented marks
/// (`docs/user/programs.md`) for different characters.
const String _collisionMark = '‼';
const String _debutMark = '★';
const String _firstMark = '▸';
const String _presentMark = '✓';

/// The mark in every move cell of a dance with no structured figures, as the
/// on-screen matrix draws a dash there: an empty cell would say a move is
/// absent from a dance nobody has transcribed (#3121 F9).
const String _noFiguresMark = '–';

/// How tall any text in a table cell may be, as a share of the page's content
/// height (agent's call): a dance title, a program label, a formation or a
/// column heading; on small paper [_cellMaxHeight] allows less. A table row
/// cannot run on to the next page, so a taller text is cut at as many lines
/// as fit, and printed in full under
/// the table ([ProgramMatrixExportLabels.shortenedInTable]; maintainer ruling,
/// 2026-12-20, for titles and labels). A height, not a count of lines: with
/// many move columns every column is narrow, and ordinary text (a move's name,
/// a formation) runs to several lines without being anywhere near too tall.
/// The content height is the page's less its running header and footer. Two
/// fifths of it, or on small paper less, leaves room on every page for the
/// repeated heading row and at least one row of dances, each at most this
/// tall plus its padding (see [_cellMaxHeight]); a larger share would cut less
/// often but leave less of that room, a smaller one cut ordinary text in
/// narrow columns.
const double _cellMaxHeightShare = 0.4;

/// The tallest a cell's text may be on a page whose content (between its
/// running header and footer) is [contentHeight] tall: two rows, the repeated
/// heading row and one of dances, each this tall plus its padding (and a
/// point to spare), fit in it.
double _cellMaxHeight(double contentHeight) => math.min(
  contentHeight * _cellMaxHeightShare,
  contentHeight / 2 - 2 * _cellPadding - 1,
);

/// The most each column's one-line width counts for, as a share of the
/// table's width (agent's call). A table shares out its width in proportion to
/// its columns' one-line widths (and so may still widen a column past its cap
/// when the others are narrow), so a column holding a very long text (a
/// title, a formation, a renamed column) would otherwise squeeze every other
/// column to nothing.
const double _danceColumnMaxShare = 0.4;
const double _formationColumnMaxShare = 0.25;
const double _moveColumnMaxShare = 0.2;

/// Padding on each side of a table cell's content.
const double _cellPadding = 4;

/// Builds a printable/saveable PDF of the Programming Matrix (ROADMAP §4.4).
///
/// A separate landscape layout from the set-list PDF ([buildProgramPdf]): a
/// matrix is wide (moves × dances), so it lays out [pageFormat] (A4 unless the
/// print dialog chose otherwise) turned landscape, as a [pw.Table] whose header
/// row repeats on every page. The header row is the dialect-aware column labels (via
/// [matrixColumnLabel]); the first column is the dance title; body cells carry
/// [_debutMark]/[_firstMark]/[_presentMark]/[_noFiguresMark]/blank markers with the same
/// semantics as the on-screen [ProgramMatrix]
/// (`isProgramDebut`/`isFirst`/`isPresent`). A short legend explains the marks.
/// The header block (program title + event date, times and venue) mirrors the
/// field ordering/format of [buildProgramPdf].
///
/// - [formatDate] formats [eventDate]; defaults to ISO `yyyy-MM-dd`.
/// - [times] is the dance's start and end, already phrased
///   (`danceTimesText`), printed between the date and the venue (#2350). The
///   lesson and Arrive by times are not printed here.
/// - [omittedFreeTextCount] renders the same "free-text slots omitted" caption
///   as the on-screen matrix, so the dances-only scope stays explicit.
/// - The empty matrix (no move columns) renders the header, the omitted caption
///   (when any), and an empty-state line instead of a table.
/// - [theme] supplies the bundled Unicode font; when omitted it is loaded via
///   [loadProgramPdfTheme].
/// - [markerFont] supplies the fallback font for the ★/▸/✓ marker glyphs the
///   bundled Roboto lacks (#633); when omitted it is loaded via
///   [loadProgramMatrixMarkerFont].
/// - [dialectForColumn] picks the dialect a column's label is shown in, so a
///   program that mixes dance forms names each form's figures in that form's
///   dialect (ADR-006 §12.2, S3); with none given, every label uses [dialect].
/// - [formatFormation] renders each row's [MatrixRow.formation] as plain text
///   (#663), matching the on-screen matrix's pinned formation column. It is
///   given the whole row, so a caller can use the dance's own dialect. It
///   defaults to an English fallback so pure-Dart callers/tests don't need to
///   wire up localization; the app passes the same localized
///   `formationLabel(l10n, formation)` helper the on-screen widget and
///   `dance_list_tile.dart` use, keeping screen/PDF wording consistent. Text
///   only — no formation glyph — since an unlocalized/unbundled icon isn't
///   guaranteed to be in the marker font's fallback glyph set (#633).
/// - [rowBlocks] and [blockLabels] print a matrix over several programs
///   (#2349): [rowBlocks] gives each row's index in [blockLabels] (a
///   program's title and date), aligned to the matrix rows, and a heading row
///   goes above each program's first dance. Nothing else is printed for a
///   program than its matrix PDF prints, beyond that heading.
Future<Uint8List> buildProgramMatrixPdf(
  ProgramMatrix matrix, {
  required Taxonomy taxonomy,
  required Dialect dialect,
  required String programTitle,
  String Function(DateTime date)? formatDate,
  DateTime? eventDate,
  String? times,
  String? venue,
  int omittedFreeTextCount = 0,
  ProgramMatrixExportLabels labels = const ProgramMatrixExportLabels(),
  pw.ThemeData? theme,
  pw.Font? markerFont,
  String Function(MatrixRow row)? formatFormation,
  Dialect Function(MatrixColumn column)? dialectForColumn,
  MatrixColumnConfig config = MatrixColumnConfig.empty,
  PdfPageFormat pageFormat = PdfPageFormat.a4,
  List<int>? rowBlocks,
  List<String> blockLabels = const [],
}) async {
  if (rowBlocks != null && rowBlocks.length != matrix.rows.length) {
    throw ArgumentError.value(
      rowBlocks.length,
      'rowBlocks',
      'must be aligned to the matrix rows (${matrix.rows.length})',
    );
  }
  final fmtDate = formatDate ?? isoDate;
  final fmtFormation =
      formatFormation ?? (row) => _englishFormationLabel(row.formation);
  final resolvedTheme = theme ?? await loadProgramPdfTheme();
  final title = programTitle.trim().isEmpty
      ? labels.defaultTitle
      : programTitle.trim();
  final doc = pw.Document(title: title, theme: resolvedTheme);

  final dateVenue = _dateVenue(eventDate, times, venue, fmtDate);

  // The marker font is only used when the matrix actually has rows/columns
  // to draw (the legend + marker cells), so it's loaded lazily rather than
  // unconditionally — an empty matrix shouldn't pay for the extra asset I/O.
  final resolvedMarkerFont = matrix.isEmpty
      ? null
      : (markerFont ?? await loadProgramMatrixMarkerFont());

  doc.addPage(
    pw.MultiPage(
      pageFormat: pageFormat.landscape,
      header: (context) => pdfRunningHeader(context, title),
      footer: (context) => pdfPageFooter(context, labels.pageOf),
      build: (context) => [
        pw.Header(
          level: 0,
          child: pw.Text(
            title,
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
            overflow: pw.TextOverflow.span,
          ),
        ),
        if (dateVenue.isNotEmpty)
          pw.Text(
            dateVenue,
            style: const pw.TextStyle(fontSize: 12),
            overflow: pw.TextOverflow.span,
          ),
        pw.SizedBox(height: 12),
        if (matrix.isEmpty)
          pw.Text(labels.emptyState, style: const pw.TextStyle(fontSize: 12))
        else ...[
          _legend(
            labels,
            resolvedMarkerFont!,
            matrix.collisionMode,
            // Only a matrix with such a dance explains the dash, as on screen.
            noFigures: matrix.rows.any((row) => row.presentMoveIds.isEmpty),
          ),
          pw.SizedBox(height: 8),
          ..._matrixTable(
            context,
            pageFormat.landscape.availableWidth,
            // The content height of a page after the first, between its
            // running header and footer. The first has no running header but
            // the title and legend; a table that does not fit under them moves
            // on to the next page.
            pageFormat.landscape.availableHeight -
                pdfMeasuredHeight(
                  context,
                  pdfRunningHeaderContent(title),
                  pageFormat.landscape.availableWidth,
                ) -
                pdfMeasuredHeight(
                  context,
                  pdfPageFooterContent(labels.pageOf(1, 1)),
                  pageFormat.landscape.availableWidth,
                ),
            matrix,
            taxonomy,
            dialect,
            labels,
            resolvedMarkerFont,
            fmtFormation,
            dialectForColumn,
            config,
            rowBlocks,
            blockLabels,
          ),
        ],
        if (omittedFreeTextCount > 0) ...[
          pw.SizedBox(height: 12),
          pw.Text(
            labels.omittedCaption(omittedFreeTextCount),
            style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
        ],
      ],
    ),
  );

  return doc.save();
}

/// The matrix as a [pw.Table] at [width], then, when any text in a cell is
/// taller than `_cellMaxHeight(height)`, where [height] is the page's content
/// height between its running header and footer, a list that prints each such
/// text whole, so the cut cell loses nothing.
/// [context] (the [pw.MultiPage] build context) measures the cells, on a twin
/// of the table laid out at [width].
List<pw.Widget> _matrixTable(
  pw.Context context,
  double width,
  double height,
  ProgramMatrix matrix,
  Taxonomy taxonomy,
  Dialect dialect,
  ProgramMatrixExportLabels labels,
  pw.Font markerFont,
  String Function(MatrixRow row) fmtFormation,
  Dialect Function(MatrixColumn column)? dialectForColumn,
  MatrixColumnConfig config,
  List<int>? rowBlocks,
  List<String> blockLabels,
) {
  final columnLabels = [
    for (final c in matrix.columns)
      matrixColumnLabel(
        c,
        taxonomy,
        dialectForColumn?.call(c) ?? dialect,
        config: config,
      ),
  ];

  final headerStyle = pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);
  // The dance-title and formation columns never contain marker glyphs, so
  // they keep the plain Roboto-only style; only the marker cells (below) get
  // the fallback font, keeping its scope exactly to the ★/▸/✓/‼ marks (#633).
  const titleStyle = pw.TextStyle(fontSize: 12);
  const formationStyle = pw.TextStyle(fontSize: 10);
  final markerStyle = pw.TextStyle(fontSize: 12, fontFallback: [markerFont]);

  // The table as data, built once: the measuring twin and the printed table
  // are both made from it, so each formation is formatted once per row.
  // A null cell is an empty one.
  final rows = <_MatrixRow>[
    _MatrixRow(
      repeat: true,
      color: PdfColors.grey300,
      cells: [
        _MatrixCell(labels.danceColumn, headerStyle, pw.Alignment.centerLeft),
        // Formation (#663) is pinned right after the dance column, matching
        // the on-screen matrix's pinned-column ordering (`_Corner`,
        // `_FormationColumnHeader`, then the scrolling move columns).
        _MatrixCell(
          labels.formationColumn,
          headerStyle,
          pw.Alignment.centerLeft,
        ),
        for (final label in columnLabels)
          _MatrixCell(label, headerStyle, pw.Alignment.center),
      ],
    ),
    for (var r = 0; r < matrix.rows.length; r++) ...[
      if (rowBlocks != null && (r == 0 || rowBlocks[r] != rowBlocks[r - 1]))
        _MatrixRow(
          color: PdfColors.grey200,
          cells: [
            _MatrixCell(
              rowBlocks[r] < blockLabels.length
                  ? blockLabels[rowBlocks[r]]
                  : '',
              headerStyle,
            ),
            null,
            for (var c = 0; c < matrix.columns.length; c++) null,
          ],
        ),
      _MatrixRow(
        cells: [
          _MatrixCell(matrix.rows[r].title, titleStyle),
          _MatrixCell(fmtFormation(matrix.rows[r]), formationStyle),
          for (var c = 0; c < matrix.columns.length; c++)
            _MatrixCell(
              matrixPdfMark(matrix, r, c),
              markerStyle,
              pw.Alignment.center,
              true,
            ),
        ],
      ),
    ],
  ];

  // [maxLines] cuts a text too tall for its cell (null: printed whole).
  pw.Widget cellWidget(_MatrixCell? cell, int? maxLines) {
    if (cell == null) return pw.SizedBox();
    final text = pw.Text(
      cell.text,
      style: cell.style,
      maxLines: maxLines,
      overflow: maxLines == null ? null : pw.TextOverflow.clip,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.all(_cellPadding),
      child: cell.align == null
          ? text
          : pw.Align(alignment: cell.align!, child: text),
    );
  }

  // [widths] fixes each column's width, so the printed table has the twin's
  // columns whatever its cut texts' widths.
  pw.Table table(Map<(int, int), int> maxLines, [List<double>? widths]) =>
      pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        columnWidths: widths == null
            ? {
                0: _CappedIntrinsicColumnWidth(width * _danceColumnMaxShare),
                1: _CappedIntrinsicColumnWidth(
                  width * _formationColumnMaxShare,
                ),
              }
            : {
                for (var j = 0; j < widths.length; j++)
                  j: pw.FixedColumnWidth(widths[j]),
              },
        defaultColumnWidth: _CappedIntrinsicColumnWidth(
          width * _moveColumnMaxShare,
        ),
        children: [
          for (var i = 0; i < rows.length; i++)
            pw.TableRow(
              repeat: rows[i].repeat,
              decoration: rows[i].color == null
                  ? null
                  : pw.BoxDecoration(color: rows[i].color),
              children: [
                for (var j = 0; j < rows[i].cells.length; j++)
                  cellWidget(rows[i].cells[j], maxLines[(i, j)]),
              ],
            ),
        ],
      );

  // Which texts the table cuts, from a twin with every text whole, laid out
  // at [width]; the printed table takes the twin's column widths.
  // - A text taller at its column's width than `_cellMaxHeight(height)` is
  //   cut at as many lines as fit under it, measured on the cut text
  //   itself: a line's height is its own fonts', so a line in a fallback font
  //   (Japanese after Latin) is taller than the first.
  // - A text with a letter wider than its column (a great many columns) is
  //   clipped in the cell. This compares a letter's advance, which can be a
  //   little wider than its ink, and a line breaks where the ink fits, so a
  //   text close to the line may print whole and still be listed: listed
  //   twice, never lost.
  // Both are printed whole in the list under the table. A column narrower
  // than its padding lays its text out at no width, as the printed cell
  // does: measuring at a width below 0 throws.
  final cellMaxHeight = _cellMaxHeight(height);
  final twin = table(const {});
  twin.layout(context, pw.BoxConstraints(maxWidth: width));
  final widths = [
    for (final cell in twin.children.first.children) cell.box!.width,
  ];
  final letterWidths = <pw.TextStyle, Map<int, double>>{};
  double widestLetter(_MatrixCell cell) {
    final known = letterWidths.putIfAbsent(cell.style, () => {});
    var widest = 0.0;
    for (final rune in cell.text.runes.toSet()) {
      final letter = String.fromCharCode(rune);
      if (letter.trim().isEmpty) continue;
      widest = math.max(
        widest,
        known.putIfAbsent(rune, () {
          final text = pw.Text(letter, style: cell.style);
          text.layout(context, const pw.BoxConstraints());
          return text.box!.width;
        }),
      );
    }
    return widest;
  }

  double heightAt(_MatrixCell cell, double textWidth, [int? maxLines]) =>
      pdfMeasuredHeight(
        context,
        pw.Text(cell.text, style: cell.style, maxLines: maxLines),
        textWidth,
      );

  final maxLines = <(int, int), int>{};
  final cut = <String>{};
  for (var i = 0; i < rows.length; i++) {
    for (var j = 0; j < rows[i].cells.length; j++) {
      final cell = rows[i].cells[j];
      if (cell == null || cell.mark || cell.text.isEmpty) continue;
      final textWidth = math.max(0.0, widths[j] - 2 * _cellPadding);
      if (heightAt(cell, textWidth) > cellMaxHeight) {
        var lines = math.max(1, cellMaxHeight ~/ heightAt(cell, textWidth, 1));
        while (lines > 1 && heightAt(cell, textWidth, lines) > cellMaxHeight) {
          lines--;
        }
        maxLines[(i, j)] = lines;
        cut.add(cell.text);
      } else if (widestLetter(cell) > textWidth) {
        cut.add(cell.text);
      }
    }
  }
  return [
    table(maxLines, widths),
    if (cut.isNotEmpty) ...[
      pw.SizedBox(height: 12),
      pw.Text(
        labels.shortenedInTable,
        style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
      ),
      for (final text in cut) ...[
        pw.SizedBox(height: 4),
        pw.Text(
          text,
          style: const pw.TextStyle(fontSize: 10),
          overflow: pw.TextOverflow.span,
        ),
      ],
    ],
  ];
}

/// One row of the matrix table, as data.
class _MatrixRow {
  const _MatrixRow({required this.cells, this.color, this.repeat = false});

  final List<_MatrixCell?> cells;
  final PdfColor? color;
  final bool repeat;
}

/// One cell of the matrix table, as data: a marker ([mark]), or text, which
/// may have been typed by the user.
class _MatrixCell {
  const _MatrixCell(this.text, this.style, [this.align, this.mark = false]);

  final String text;
  final pw.TextStyle style;
  final pw.Alignment? align;
  final bool mark;
}

/// A column as wide as its widest cell's one-line width
/// ([pw.IntrinsicColumnWidth]), but no wider than [max].
class _CappedIntrinsicColumnWidth extends pw.TableColumnWidth {
  const _CappedIntrinsicColumnWidth(this.max);

  final double max;

  @override
  pw.ColumnLayout layout(
    pw.Widget child,
    pw.Context context,
    pw.BoxConstraints constraints,
  ) {
    final natural = const pw.IntrinsicColumnWidth().layout(
      child,
      context,
      constraints,
    );
    return pw.ColumnLayout(math.min(natural.width, max), natural.flex);
  }
}

/// The mark printed in the cell of row [r] and move column [c] of [matrix]:
/// the same precedence the on-screen cell has, [_noFiguresMark] in every cell
/// of a dance with no structured figures, and `''` for a move a dance with
/// figures does not use.
@visibleForTesting
String matrixPdfMark(ProgramMatrix matrix, int r, int c) =>
    matrix.isCollision(r, c)
    ? _collisionMark
    : matrix.isProgramDebut(r, c)
    ? _debutMark
    : matrix.isFirst(r, c)
    ? _firstMark
    : matrix.isPresent(r, c)
    ? _presentMark
    : matrix.rows[r].presentMoveIds.isEmpty
    ? _noFiguresMark
    : '';

/// The legend caption for the alert marker must always match
/// [collisionMode] — the same [ProgramMatrix] object drives both the
/// on-screen matrix and this PDF, so the printed legend can never disagree
/// with what the screen's alert marker means (issue #962).
pw.Widget _legend(
  ProgramMatrixExportLabels labels,
  pw.Font markerFont,
  MatrixCollisionMode collisionMode, {
  required bool noFigures,
}) => pw.Text(
  '$_collisionMark  '
  '${collisionMode == MatrixCollisionMode.exactBeats ? labels.legendCollisionBeats : labels.legendCollisionPhrase}      '
  '$_debutMark  ${labels.legendDebut}      '
  '$_firstMark  ${labels.legendFirst}      '
  '$_presentMark  ${labels.legendPresent}'
  '${noFigures ? '      $_noFiguresMark  ${labels.legendNoFigures}' : ''}',
  style: pw.TextStyle(
    fontSize: 10,
    color: PdfColors.grey700,
    fontFallback: [markerFont],
  ),
);

String _dateVenue(
  DateTime? eventDate,
  String? times,
  String? venue,
  String Function(DateTime) fmtDate,
) {
  final parts = <String>[
    if (eventDate != null) fmtDate(eventDate),
    if (times != null && times.trim().isNotEmpty) times.trim(),
    if (venue != null && venue.trim().isNotEmpty) venue.trim(),
  ];
  return parts.join(' · ');
}

/// English fallback for [Formation] (used when [buildProgramMatrixPdf]'s
/// caller doesn't supply `formatFormation`), mirroring the
/// `commonFormation*` English source strings in `app_en.arb` — kept in sync
/// with `formationShapeLabel` (`../search/facet_labels.dart`), which the app
/// uses to localize this for real exports.
String _englishFormationLabel(Formation formation) {
  final base = switch (formation.shape) {
    FormationShape.dupleImproper => 'Improper',
    FormationShape.progressedImproper => 'Progressed improper',
    FormationShape.reverseProgressionImproper => 'Reverse progression improper',
    FormationShape.becketCw => 'Becket (CW)',
    FormationShape.becketCcw => 'Becket (CCW)',
    FormationShape.dupleProper => 'Proper',
    FormationShape.dupleIndecent => 'Indecent',
    FormationShape.tripleMinor => 'Triple minor',
    FormationShape.threeFaceThree => 'Three-face-three',
    FormationShape.fourFaceFour => 'Four-face-four',
    FormationShape.circleMixer => 'Circle mixer',
    FormationShape.sicilianCircle => 'Sicilian circle',
    FormationShape.scatterMixer => 'Scatter mixer',
    FormationShape.longways => 'Longways',
    FormationShape.triplet => 'Triplet',
    FormationShape.grid => 'Grid',
    FormationShape.quadruplet => 'Quadruplet',
    FormationShape.other => 'Other',
    FormationShape.dupleMinor => 'Duple minor',
    FormationShape.threeCoupleLongways => 'Three-couple longways',
    FormationShape.fourCoupleLongways => 'Four-couple longways',
    FormationShape.fiveCoupleLongways => 'Five-couple longways',
    FormationShape.sixCoupleLongways => 'Six-couple longways',
    FormationShape.circle => 'Circle',
    FormationShape.square => 'Square',
    FormationShape.twoCoupleSet => 'Two-couple set',
  };
  final shape = formation.improper ? '$base, improper' : base;
  final detail = formation.detail?.trim();
  return (detail == null || detail.isEmpty) ? shape : '$shape — $detail';
}
