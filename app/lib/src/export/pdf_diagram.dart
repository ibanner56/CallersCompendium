import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// The font a diagram's picture prints in, cached after the first load. Null
/// until `loadProgramPdfTheme` has loaded it; a document built with a theme of
/// its own (some tests) then prints the picture in Courier.
pw.Font? _diagramFont;

/// Loads the fixed-width font a diagram's picture prints in: the DejaVu Sans
/// Mono subset the screen draws it with (`AppTypography.diagramFamily`), since
/// Roboto is not fixed-width and lacks the arrows, box lines and ♫ that
/// pictures use.
Future<pw.Font> loadPdfDiagramFont() async => _diagramFont ??= pw.Font.ttf(
  await rootBundle.load('assets/fonts/DejaVuSansMono-Regular-Subset.ttf'),
);

/// A character's width in that font, in ems.
const double _charWidth = 1233 / 2048;

/// The space from one row to the next, in ems.
const double _rowHeight = 1.2;

/// A diagram's picture ([rows], `FigureLines.drawingRows`), one widget to a
/// row, so a page can break inside a picture taller than the page. A page
/// doesn't scroll, so where the widest row doesn't fit at [fontSize] the whole
/// picture is drawn smaller.
List<pw.Widget> pdfDiagramRows(
  List<String> rows, {
  required double fontSize,
  PdfColor? color,
}) {
  final widest = rows.fold(0.0, (most, row) => math.max(most, _ems(row)));
  final font = _diagramFont ?? pw.Font.courier();
  return [
    for (final row in rows)
      pw.LayoutBuilder(
        builder: (context, constraints) {
          final room = constraints?.maxWidth ?? double.infinity;
          final size = widest * fontSize > room ? room / widest : fontSize;
          return pw.SizedBox(
            height: size * _rowHeight,
            child: pw.Text(
              row,
              softWrap: false,
              style: pw.TextStyle(
                font: font,
                fontNormal: font,
                fontBold: font,
                fontItalic: font,
                fontBoldItalic: font,
                fontSize: size,
                color: color,
              ),
            ),
          );
        },
      ),
  ];
}

/// The width of [row] in ems. A character from East Asian scripts comes from
/// another font, where it is an em wide.
double _ems(String row) => row.runes.fold(
  0,
  (sum, rune) => sum + (rune >= 0x1100 && !_narrow(rune) ? 1 : _charWidth),
);

bool _narrow(int rune) => rune >= 0x2000 && rune < 0x2E80;
