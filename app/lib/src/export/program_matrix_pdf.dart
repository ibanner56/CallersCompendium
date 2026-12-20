import 'dart:typed_data';

import 'package:compendium_core/compendium_core.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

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

/// Builds a printable/saveable PDF of the Programming Matrix (ROADMAP §4.4).
///
/// A separate landscape layout from the set-list PDF ([buildProgramPdf]): a
/// matrix is wide (moves × dances), so it lays out [pageFormat] (A4 unless the
/// print dialog chose otherwise) turned landscape, as a [pw.Table] whose header
/// row repeats on every page. The header row is the dialect-aware column labels (via
/// [matrixColumnLabel]); the first column is the dance title; body cells carry
/// [_debutMark]/[_firstMark]/[_presentMark]/blank markers with the same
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
          _legend(labels, resolvedMarkerFont!, matrix.collisionMode),
          pw.SizedBox(height: 8),
          _matrixTable(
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

pw.Widget _matrixTable(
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

  pw.Widget headerCell(String text, {pw.Alignment? align}) => pw.Padding(
    padding: const pw.EdgeInsets.all(4),
    child: pw.Align(
      alignment: align ?? pw.Alignment.center,
      child: pw.Text(text, style: headerStyle),
    ),
  );

  pw.Widget markCell(String mark) => pw.Padding(
    padding: const pw.EdgeInsets.all(4),
    child: pw.Center(child: pw.Text(mark, style: markerStyle)),
  );

  final headerRow = pw.TableRow(
    repeat: true,
    decoration: const pw.BoxDecoration(color: PdfColors.grey300),
    children: [
      headerCell(labels.danceColumn, align: pw.Alignment.centerLeft),
      // Formation (#663) is pinned right after the dance column, matching
      // the on-screen matrix's pinned-column ordering (`_Corner`,
      // `_FormationColumnHeader`, then the scrolling move columns).
      headerCell(labels.formationColumn, align: pw.Alignment.centerLeft),
      for (final label in columnLabels) headerCell(label),
    ],
  );

  final bodyRows = <pw.TableRow>[];
  for (var r = 0; r < matrix.rows.length; r++) {
    if (rowBlocks != null && (r == 0 || rowBlocks[r] != rowBlocks[r - 1])) {
      final block = rowBlocks[r];
      bodyRows.add(
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey200),
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.all(4),
              child: pw.Text(
                block < blockLabels.length ? blockLabels[block] : '',
                style: headerStyle,
              ),
            ),
            pw.SizedBox(),
            for (var c = 0; c < matrix.columns.length; c++) pw.SizedBox(),
          ],
        ),
      );
    }
    bodyRows.add(
      pw.TableRow(
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.all(4),
            child: pw.Text(matrix.rows[r].title, style: titleStyle),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(4),
            child: pw.Text(fmtFormation(matrix.rows[r]), style: formationStyle),
          ),
          for (var c = 0; c < matrix.columns.length; c++)
            markCell(
              matrix.isCollision(r, c)
                  ? _collisionMark
                  : matrix.isProgramDebut(r, c)
                  ? _debutMark
                  : matrix.isFirst(r, c)
                  ? _firstMark
                  : matrix.isPresent(r, c)
                  ? _presentMark
                  : '',
            ),
        ],
      ),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
    defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
    children: [headerRow, ...bodyRows],
  );
}

/// The legend caption for the alert marker must always match
/// [collisionMode] — the same [ProgramMatrix] object drives both the
/// on-screen matrix and this PDF, so the printed legend can never disagree
/// with what the screen's alert marker means (issue #962).
pw.Widget _legend(
  ProgramMatrixExportLabels labels,
  pw.Font markerFont,
  MatrixCollisionMode collisionMode,
) => pw.Text(
  '$_collisionMark  '
  '${collisionMode == MatrixCollisionMode.exactBeats ? labels.legendCollisionBeats : labels.legendCollisionPhrase}      '
  '$_debutMark  ${labels.legendDebut}      '
  '$_firstMark  ${labels.legendFirst}      '
  '$_presentMark  ${labels.legendPresent}',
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
