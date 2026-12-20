import 'dart:typed_data';

import 'package:compendium_app/src/export/program_matrix_pdf.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../support/pdf_probe.dart';

/// The matrix PDF's dance titles and program labels sit in table rows, which
/// cannot run on to the next page. A cell too tall for a page once made
/// [pw.MultiPage] start page after page (an endless loop in a release build;
/// in a test its page cap, an assert, throws after 20 pages) or throw. Such a
/// cell is now cut, and the text printed in full in a list under the table
/// (maintainer ruling, 2026-12-20, for titles and labels; the formation and
/// column headings follow the same rule).

final _now = DateTime.utc(2026, 7, 13);

const _listHeading = 'Shortened in the table';

/// [n] distinct words, so a dropped one can be named.
String _words(int n, {String prefix = 'w'}) =>
    [for (var i = 0; i < n; i++) '$prefix$i'].join(' ');

Dance _dance(String id, String title, {String? formationDetail}) => Dance(
  id: id,
  title: title,
  formation: formationDetail == null
      ? const Formation(FormationShape.dupleImproper)
      : Formation(FormationShape.other, detail: formationDetail),
  figures: [
    testFigure(move: 'balance'),
    testFigure(move: 'swing'),
  ],
  createdAt: _now,
  updatedAt: _now,
);

Future<Uint8List> _matrixPdf(
  List<Dance> dances, {
  List<String>? blockLabels,
  pw.ThemeData? theme,
  String? firstColumnName,
}) {
  final matrix = buildProgramMatrix(dances);
  return buildProgramMatrixPdf(
    matrix,
    taxonomy: contraTaxonomy,
    dialect: Dialect.canonical,
    programTitle: 'Friday Contra',
    rowBlocks: blockLabels == null ? null : [for (final _ in dances) 0],
    blockLabels: blockLabels ?? const [],
    config: MatrixColumnConfig(
      renames: {
        if (firstColumnName != null)
          matrix.columns.first.moveId: firstColumnName,
      },
    ),
    theme: theme,
  );
}

final _helvetica = pw.ThemeData.base();

void _expectEveryWord(Uint8List pdf, int words, String prefix, String where) {
  final printed = pdfText(pdf).split(' ').toSet();
  final missing = [
    for (var i = 0; i < words; i++)
      if (!printed.contains('$prefix$i')) '$prefix$i',
  ];
  expect(missing, isEmpty, reason: where);
}

/// Each of [texts] prints whole in the table and is not in the list under
/// it. Had a long text's column squeezed the others to almost no width, their
/// texts would print a letter or two a line in the table, or be clipped and
/// listed.
void _expectWholeInTableOnly(Uint8List pdf, List<String> texts) {
  final text = pdfText(pdf);
  final list = text.indexOf(_listHeading);
  expect(list, isNonNegative);
  final table = text.substring(0, list).split(' ').toSet();
  final below = text.substring(list).split(' ').toSet();
  for (final t in texts) {
    expect(table, contains(t), reason: '$t in the table');
    expect(below, isNot(contains(t)), reason: '$t not in the list');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a dance title close to a page tall lays out', () async {
    // With the app's fonts a title cell once looped from about 800 words;
    // the sweep steps through that and past it.
    for (var words = 600; words <= 1200; words += 50) {
      await _matrixPdf([_dance('d1', _words(words)), _dance('d2', 'Short')]);
    }
  });

  test('a very long dance title prints in full under the table', () async {
    final pdf = await _matrixPdf([
      _dance('d1', 'Short'),
      _dance('d2', _words(1500, prefix: 't')),
    ], theme: _helvetica);
    _expectEveryWord(pdf, 1500, 't', 'title');
    expect(pdfText(pdf), contains(_listHeading));
  });

  test('a very long program label prints in full under the table', () async {
    final pdf = await _matrixPdf(
      [_dance('d1', 'Short')],
      blockLabels: [_words(1500, prefix: 'p')],
      theme: _helvetica,
    );
    _expectEveryWord(pdf, 1500, 'p', 'program label');
    expect(pdfText(pdf), contains(_listHeading));
  });

  test('a very long dance title leaves the move columns their width', () async {
    // A table shares out its width by its columns' one-line widths, so an
    // uncapped title column squeezed every move column to almost no width.
    final pdf = await _matrixPdf([
      _dance('d1', 'Short'),
      _dance('d2', _words(1500, prefix: 't')),
    ], theme: _helvetica);
    _expectWholeInTableOnly(pdf, ['Dance', 'Formation', 'balance', 'swing']);
  });

  test('a long formation lays out', () async {
    // A formation column wider than the table once squeezed the dance column
    // to nothing, and measuring its cell threw.
    for (var words = 50; words <= 1200; words += 50) {
      await _matrixPdf([
        _dance('d1', 'Short', formationDetail: _words(words)),
        _dance('d2', 'Petronella'),
      ], theme: _helvetica);
    }
  });

  test('a very long formation prints in full under the table', () async {
    final pdf = await _matrixPdf([
      _dance('d1', 'Short', formationDetail: _words(1500, prefix: 'f')),
    ], theme: _helvetica);
    _expectEveryWord(pdf, 1500, 'f', 'formation');
    expect(pdfText(pdf), contains(_listHeading));
    _expectWholeInTableOnly(pdf, ['Short', 'Dance', 'Formation', 'balance']);
  });

  test('a long column heading lays out', () async {
    for (var words = 50; words <= 1200; words += 50) {
      await _matrixPdf(
        [_dance('d1', 'Short')],
        firstColumnName: _words(words),
        theme: _helvetica,
      );
    }
  });

  test('a very long column heading prints in full under the table', () async {
    final pdf = await _matrixPdf(
      [_dance('d1', 'Short')],
      firstColumnName: _words(1500, prefix: 'c'),
      theme: _helvetica,
    );
    _expectEveryWord(pdf, 1500, 'c', 'column heading');
    expect(pdfText(pdf), contains(_listHeading));
    _expectWholeInTableOnly(pdf, ['Short', 'Dance', 'Formation', 'swing']);
  });

  test('long headings over many columns lay out', () async {
    // Each move column is capped at a fifth of the width, but enough long
    // column headings still squeeze the dance column narrower than its
    // padding, where measuring its title once threw.
    final moves = contraTaxonomy.moves.keys.take(30).toList();
    final dance = Dance(
      id: 'd1',
      title: 'Short',
      figures: [for (final m in moves) testFigure(move: m)],
      createdAt: _now,
      updatedAt: _now,
    );
    final matrix = buildProgramMatrix([dance]);
    final pdf = await buildProgramMatrixPdf(
      matrix,
      taxonomy: contraTaxonomy,
      dialect: Dialect.canonical,
      programTitle: 'Friday Contra',
      config: MatrixColumnConfig(
        renames: {
          for (var c = 0; c < matrix.columns.length; c++)
            matrix.columns[c].moveId: _words(40, prefix: 'h${c}x'),
        },
      ),
      theme: _helvetica,
    );
    for (var c = 0; c < matrix.columns.length; c++) {
      _expectEveryWord(pdf, 40, 'h${c}x', 'heading $c');
    }
    expect(pdfText(pdf), contains(_listHeading));
  });

  test('a Latin line then Japanese lines stay under the cap', () async {
    // A line is as tall as its own fonts: one in the Japanese fallback font
    // is taller than the Latin first line, so a cut counted from the first
    // line's height once left a row too tall to share a page with the
    // repeated heading row. The app's own fonts, for the fallback.
    String mixed(int latin) => [
      ...List.filled(latin, 'W'),
      ...List.filled(400, 'ああああああああああ'),
    ].join(' ');
    for (final format in [PdfPageFormat.a4, PdfPageFormat.letter]) {
      for (final latin in [20, 30, 40]) {
        final matrix = buildProgramMatrix([
          _dance('d1', 'Short'),
          _dance('d2', mixed(latin)),
        ]);
        await buildProgramMatrixPdf(
          matrix,
          taxonomy: contraTaxonomy,
          dialect: Dialect.canonical,
          programTitle: 'Friday Contra',
          pageFormat: format,
          config: MatrixColumnConfig(
            renames: {matrix.columns.first.moveId: mixed(latin ~/ 2 + 5)},
          ),
        );
      }
    }
  });

  test('a text clipped in a narrow column is in the list', () async {
    // So many columns that one is narrower than a letter: a line breaks only
    // where a letter fits, so the cell clips its text.
    final taxonomy = shippedTaxonomies.anyForm;
    final moves = taxonomy.moves.keys.take(100).toList();
    final pdf = await buildProgramMatrixPdf(
      buildProgramMatrix([
        for (var d = 0; d < 8; d++)
          Dance(
            id: 'd$d',
            title: 'Dance number $d',
            figures: [
              for (var i = d; i < moves.length; i += 3)
                testFigure(move: moves[i]),
            ],
            createdAt: _now,
            updatedAt: _now,
          ),
      ]),
      taxonomy: taxonomy,
      dialect: Dialect.canonical,
      programTitle: 'Friday Contra',
      theme: _helvetica,
    );
    final text = pdfText(pdf);
    final list = text.indexOf(_listHeading);
    expect(list, isNonNegative);
    for (var d = 0; d < 8; d++) {
      expect(text.substring(list), contains('Dance number $d'));
    }
  });

  test('long texts lay out on small paper', () async {
    // A cut cell is at most a share of the page's height between its running
    // header and footer, and at most half of it less both rows' padding, so
    // the repeated heading row and a row of dances fit together on any of
    // these papers: a share of the whole page left too little room on A6.
    // (Paper whose content is shorter than the first page's title cannot lay
    // out any matrix.)
    final formats = [
      PdfPageFormat.a6,
      PdfPageFormat.a5,
      const PdfPageFormat(
        4 * PdfPageFormat.inch,
        6 * PdfPageFormat.inch,
        marginAll: 0.25 * PdfPageFormat.inch,
      ),
      // Down to a page about 5 cm tall, with 1 cm margins, at every 4 points:
      // each part of the cap binds only near some heights.
      for (var height = 152.0; height <= 420; height += 4)
        PdfPageFormat(height, 2 * height, marginAll: PdfPageFormat.cm),
    ];
    for (final format in formats) {
      final dances = [_dance('d1', _words(300)), _dance('d2', 'Other')];
      final matrix = buildProgramMatrix(dances);
      await buildProgramMatrixPdf(
        matrix,
        taxonomy: contraTaxonomy,
        dialect: Dialect.canonical,
        programTitle: 'Friday Contra',
        pageFormat: format,
        rowBlocks: const [0, 0],
        blockLabels: [_words(300, prefix: 'p')],
        config: MatrixColumnConfig(
          renames: {matrix.columns.first.moveId: _words(300, prefix: 'c')},
        ),
        theme: _helvetica,
      );
    }
  });

  test('a title taller than two fifths of a page is cut', () async {
    // On A4 the dance column is wide, and a title of 190 words is taller than
    // two fifths of the page's content but shorter than half of it: cut by
    // the share, where the half-page bound alone would not cut it. One of 150
    // words is shorter than the share, and is not.
    for (final (words, cut) in [(150, false), (190, true)]) {
      final pdf = await _matrixPdf([
        _dance('d1', 'Short'),
        _dance('d2', _words(words)),
      ], theme: _helvetica);
      expect(pdfText(pdf).contains(_listHeading), cut, reason: '$words words');
    }
  });

  test('an evening of many moves adds no list', () async {
    // Twenty move columns share out the width, so every cell is narrow and
    // its ordinary text (a move's name, a formation, a title) runs to several
    // lines; none of it is too tall for its row, so none of it is cut. (A few
    // more, and a short move's column is narrower than a letter: see "a text
    // clipped in a narrow column is in the list".)
    for (final moveCount in [20]) {
      final moves = contraTaxonomy.moves.keys.take(moveCount).toList();
      final pdf = await _matrixPdf([
        for (var d = 0; d < 8; d++)
          Dance(
            id: 'd$d',
            title: 'Dance number $d',
            figures: [
              for (var i = d; i < moves.length; i += 3)
                testFigure(move: moves[i]),
            ],
            createdAt: _now,
            updatedAt: _now,
          ),
      ], theme: _helvetica);
      expect(
        pdfText(pdf),
        isNot(contains(_listHeading)),
        reason: '$moveCount moves',
      );
    }
  });

  test('titles that fit add no list', () async {
    final pdf = await _matrixPdf([
      _dance('d1', 'Short'),
      _dance('d2', 'A Dance With a Longer but Ordinary Title'),
    ], theme: _helvetica);
    expect(pdfText(pdf), isNot(contains(_listHeading)));
  });
}
