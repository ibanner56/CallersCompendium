import 'dart:typed_data';

import 'package:compendium_app/src/export/program_matrix_pdf.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import '../support/pdf_probe.dart';

/// The matrix PDF's dance titles and program labels sit in table rows, which
/// cannot run on to the next page. A cell too tall for a page once made
/// [pw.MultiPage] start page after page (an endless loop in a release build;
/// in a test its page cap, an assert, throws after 20 pages) or throw. Such a
/// cell is now cut, and the text printed in full in a "Full titles" list
/// under the table (maintainer ruling, 2026-12-20).

final _now = DateTime.utc(2026, 7, 13);

/// [n] distinct words, so a dropped one can be named.
String _words(int n, {String prefix = 'w'}) =>
    [for (var i = 0; i < n; i++) '$prefix$i'].join(' ');

Dance _dance(String id, String title) => Dance(
  id: id,
  title: title,
  figures: [testFigure(move: 'balance'), testFigure(move: 'swing')],
  createdAt: _now,
  updatedAt: _now,
);

Future<Uint8List> _matrixPdf(
  List<Dance> dances, {
  List<String>? blockLabels,
  pw.ThemeData? theme,
}) => buildProgramMatrixPdf(
  buildProgramMatrix(dances),
  taxonomy: contraTaxonomy,
  dialect: Dialect.canonical,
  programTitle: 'Friday Contra',
  rowBlocks: blockLabels == null ? null : [for (final _ in dances) 0],
  blockLabels: blockLabels ?? const [],
  theme: theme,
);

final _helvetica = pw.ThemeData.base();

void _expectEveryWord(Uint8List pdf, int words, String prefix, String where) {
  final printed = pdfText(pdf).split(' ').toSet();
  final missing = [
    for (var i = 0; i < words; i++)
      if (!printed.contains('$prefix$i')) '$prefix$i',
  ];
  expect(missing, isEmpty, reason: where);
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
    expect(pdfText(pdf), contains('Full titles'));
  });

  test('a very long program label prints in full under the table', () async {
    final pdf = await _matrixPdf(
      [_dance('d1', 'Short')],
      blockLabels: [_words(1500, prefix: 'p')],
      theme: _helvetica,
    );
    _expectEveryWord(pdf, 1500, 'p', 'program label');
    expect(pdfText(pdf), contains('Full titles'));
  });

  test('a very long dance title leaves the move columns their width', () async {
    // A table shares out its width by its columns' one-line widths, so an
    // uncapped title column squeezed every move column to a letter a line.
    final pdf = await _matrixPdf([
      _dance('d1', 'Short'),
      _dance('d2', _words(1500, prefix: 't')),
    ], theme: _helvetica);
    final printed = pdfText(pdf).split(' ').toSet();
    expect(printed, containsAll(['balance', 'swing', 'Formation']));
  });

  test('titles that fit add no list', () async {
    final pdf = await _matrixPdf([
      _dance('d1', 'Short'),
      _dance('d2', 'A Dance With a Longer but Ordinary Title'),
    ], theme: _helvetica);
    expect(pdfText(pdf), isNot(contains('Full titles')));
  });
}
