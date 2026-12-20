import 'dart:typed_data';

import 'package:compendium_app/src/export/dance_pdf.dart';
import 'package:compendium_app/src/export/pdf_layout_probe.dart';
import 'package:compendium_app/src/export/program_matrix_pdf.dart';
import 'package:compendium_app/src/export/program_pdf.dart';
import 'package:compendium_app/src/export/share_sanitization.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import '../support/pdf_probe.dart';

/// Any text a user can type, as long as they like, still makes a PDF, with
/// every word in it (a follow-up to #3147; `pdf_long_note_test.dart` covers
/// figure notes).
///
/// A [pw.MultiPage] child that cannot run on to the next page and is taller
/// than a page's content area is never placed: a little shorter than the
/// page, it starts page after page (an endless loop in a release build, where
/// the page cap is an assert; in a test that assert throws after 20 pages),
/// and taller, it throws. Each field here is filled with more text than a
/// page holds, so a field laid out as such a block fails at once.

final _now = DateTime.utc(2026, 7, 13);

/// [n] distinct words, so a dropped one can be named; [prefix] tells two
/// fields' words apart.
String _words(int n, {String prefix = 'w'}) =>
    [for (var i = 0; i < n; i++) '$prefix$i'].join(' ');

/// More than a page of text in any of these PDFs (at 11 points, the smallest
/// size of these fields, about a page and a half), and fewer than the 20 pages
/// a debug build lets one widget run over (the 24-point program title runs
/// over 10 or 11).
const _longWords = 1500;
final _long = _words(_longWords);

Dance _dance({
  String title = 'Plain Dance',
  String hook = '',
  String meter = '',
  String musicalKey = '',
  List<String> tunes = const [],
  String custom = '',
  String phraseStructure = '',
}) => Dance(
  id: 'd1',
  title: title,
  hook: hook,
  meter: meter,
  musicalKey: musicalKey,
  tunes: tunes,
  phraseStructure: phraseStructure,
  figures: [
    if (custom.isNotEmpty)
      testFigure(move: 'custom', params: {'text': custom, 'beats': 8}),
    testFigure(move: 'swing', params: {'who': 'partners', 'beats': 8}),
  ],
  createdAt: _now,
  updatedAt: _now,
);

final _theme = pw.ThemeData.base();

Future<Uint8List> _dancePdf(
  Dance dance, {
  List<String> authors = const ['Jane Caller'],
  List<String> interpreters = const [],
  String formation = 'Duple improper',
  String? level,
  List<String> sources = const [],
  pw.ThemeData? theme,
  PdfLayoutProbe? probe,
}) => buildDancePdf(
  dance,
  dialect: Dialect.canonical,
  authorNames: authors,
  interpreterNames: interpreters,
  formationLabel: formation,
  levelLabel: level,
  statusLabel: 'Active',
  fields: DanceShareField.values.toSet(),
  sourceLines: sources,
  theme: theme ?? _theme,
  layoutProbe: probe,
);

/// The set list and figures PDF of a program holding [dance], its card built
/// with [card] when given (otherwise the figures-only appendix).
Future<Uint8List> _programPdf(
  Dance dance, {
  String title = 'Friday Contra',
  String? band,
  String? caller,
  Venue? venue,
  DanceCardLabels? card,
  pw.ThemeData? theme,
  PdfLayoutProbe? probe,
}) => buildProgramPdf(
  Program(
    id: 'p1',
    title: title,
    band: band,
    caller: caller,
    venueId: venue?.id,
    slots: [ProgramSlot(id: 's0', position: 0, danceId: dance.id)],
    createdAt: _now,
    updatedAt: _now,
  ),
  // Not the dance's title: the set list's line would print every word of a
  // long one, so a card that dropped its title would go unnoticed.
  titleFor: (_) => 'Slot line',
  venuesById: venue == null ? const {} : {venue.id: venue},
  includeVenueContact: VenueContactField.values.toSet(),
  appendDances: [(dance: dance, isAlternate: false)],
  cardLabelsFor: card == null ? null : (_) => card,
  fields: DanceShareField.values.toSet(),
  theme: theme ?? _theme,
  layoutProbe: probe,
);

DanceCardLabels _card({
  List<String> authors = const ['Jane Caller'],
  String formation = 'Duple improper',
  String? level,
  List<String> sources = const [],
}) => (
  authorNames: authors,
  interpreterNames: const <String>[],
  formationLabel: formation,
  levelLabel: level,
  statusLabel: 'Active',
  sourceLines: sources,
);

Future<Uint8List> _matrixPdf({String title = 'Friday Contra', String? venue}) =>
    buildProgramMatrixPdf(
      buildProgramMatrix([_dance()]),
      taxonomy: contraTaxonomy,
      dialect: Dialect.canonical,
      programTitle: title,
      venue: venue,
      theme: _theme,
    );

void _expectEveryWord(
  Uint8List pdf,
  int words,
  String where, {
  String prefix = 'w',
}) {
  final printed = pdfText(pdf).split(' ').toSet();
  final missing = [
    for (var i = 0; i < words; i++)
      if (!printed.contains('$prefix$i')) '$prefix$i',
  ];
  expect(missing, isEmpty, reason: where);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final cases = <String, Future<Uint8List> Function()>{
    'dance PDF: title': () => _dancePdf(_dance(title: _long)),
    'dance PDF: hook': () => _dancePdf(_dance(hook: _long)),
    'dance PDF: meter': () => _dancePdf(_dance(meter: _long)),
    'dance PDF: key': () => _dancePdf(_dance(musicalKey: _long)),
    'dance PDF: tune': () => _dancePdf(_dance(tunes: [_long])),
    'dance PDF: custom move': () => _dancePdf(_dance(custom: _long)),
    'dance PDF: author': () => _dancePdf(_dance(), authors: [_long]),
    'dance PDF: interpreter': () => _dancePdf(_dance(), interpreters: [_long]),
    'dance PDF: formation': () => _dancePdf(_dance(), formation: _long),
    'dance PDF: level': () => _dancePdf(_dance(), level: _long),
    'dance PDF: source': () => _dancePdf(_dance(), sources: [_long]),
    'set list PDF: program title': () => _programPdf(_dance(), title: _long),
    'set list PDF: band': () => _programPdf(_dance(), band: _long),
    'set list PDF: caller': () => _programPdf(_dance(), caller: _long),
    'set list PDF: venue': () => _programPdf(
      _dance(),
      venue: Venue(id: 'v1', name: _long, notes: _long),
    ),
    'set list PDF: card title': () => _programPdf(_dance(title: _long)),
    'set list PDF: card title, built card': () =>
        _programPdf(_dance(title: _long), card: _card()),
    'set list PDF: card hook': () =>
        _programPdf(_dance(hook: _long), card: _card()),
    'set list PDF: card meter': () =>
        _programPdf(_dance(meter: _long), card: _card()),
    'set list PDF: card tune': () =>
        _programPdf(_dance(tunes: [_long]), card: _card()),
    'set list PDF: card author': () =>
        _programPdf(_dance(), card: _card(authors: [_long])),
    'set list PDF: card formation': () =>
        _programPdf(_dance(), card: _card(formation: _long)),
    'set list PDF: card level': () =>
        _programPdf(_dance(), card: _card(level: _long)),
    'set list PDF: card source': () =>
        _programPdf(_dance(), card: _card(sources: [_long])),
    'set list PDF: custom move': () => _programPdf(_dance(custom: _long)),
    'set list PDF: custom move, built card': () =>
        _programPdf(_dance(custom: _long), card: _card()),
    'matrix PDF: program title': () => _matrixPdf(title: _long),
    'matrix PDF: date and venue': () => _matrixPdf(venue: _long),
  };

  group('more than a page of text prints in full', () {
    for (final MapEntry(key: name, value: build) in cases.entries) {
      test(name, () async {
        _expectEveryWord(await build(), _longWords, name);
      });
    }
  });

  group('a card that runs over pages under a long title still says '
      'continued', () {
    // A header cannot run on to the next page, so it repeats a shortened
    // title, and the "(continued)" marker after it stays; the card prints the
    // title in full where it starts.
    for (final (name, title) in [
      ('40 words', _words(40, prefix: 't')),
      ('60 wide letters', 'W' * 60),
      ('$_longWords words', _words(_longWords, prefix: 't')),
    ]) {
      test(name, () async {
        final probe = PdfLayoutProbe();
        final pdf = await _programPdf(
          _dance(title: title, custom: _long),
          probe: probe,
        );
        // Positive control: the card did run on, under its title.
        expect(probe.continuedTitles, isNotEmpty);
        // Each page the custom move's text runs onto begins part-way through
        // its phrase, so it repeats that too (F2 on #3147).
        expect(probe.continuedPhrases, {
          for (final page in probe.continuedTitles.keys) page: 'A1',
        });
        expect(
          'continued'.allMatches(pdfText(pdf)).length,
          probe.continuedTitles.length + probe.continuedPhrases.length,
          reason: 'every continued page says so, for the card and the phrase',
        );
        _expectEveryWord(pdf, _longWords, 'custom move');
        if (title.startsWith('t')) {
          _expectEveryWord(pdf, title.split(' ').length, 'title', prefix: 't');
        }
      });
    }
  });

  group('a custom move close to a page tall lays out', () {
    // With the app's fonts the move's row once looped from about 700 words
    // (single-dance PDF, A4) and threw from about 740; the sweep steps
    // through that band and past it.
    for (final (name, build) in [
      (
        'the single-dance PDF',
        (Dance d, PdfLayoutProbe p) => _dancePdf(d, theme: null, probe: p),
      ),
      (
        'the set list and figures PDF',
        (Dance d, PdfLayoutProbe p) => _programPdf(d, theme: null, probe: p),
      ),
    ]) {
      test(name, () async {
        for (var words = 600; words <= 900; words += 10) {
          final probe = PdfLayoutProbe();
          await build(_dance(custom: _words(words)), probe);
          final moves = [
            for (final l in probe.lines)
              if (l.kind == PdfProbeKind.move) l,
          ];
          expect(moves, hasLength(2), reason: '$words words');
          for (final line in moves) {
            expect(line.page, isNotNull, reason: '$words words: $line');
          }
        }
      });
    }
  });
}
