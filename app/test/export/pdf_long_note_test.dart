import 'dart:math' as math;
import 'dart:typed_data';

import 'package:compendium_app/src/export/dance_pdf.dart';
import 'package:compendium_app/src/export/pdf_layout_probe.dart';
import 'package:compendium_app/src/export/program_pdf.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import '../support/pdf_probe.dart';

/// A figure note longer than the room a page leaves for content still makes
/// a PDF, split across pages, with every word in it (a follow-up to #3147).
///
/// Before the fix such a note was a block [pw.MultiPage] could not split: one
/// a little shorter than a whole page made it start page after page without
/// placing it (an endless loop in a release build, where the page cap is an
/// assert; in a test that assert throws after 20 pages, so these cases fail
/// fast rather than hang), and one longer than a page made it throw.
///
/// The sweeps step the note's length through the band where that happened
/// with the app's fonts on A4 (995 to 1060 of these words in the set list and
/// figures PDF, 1010 to 1060 in the single-dance PDF; #3147 saw 930 to 990 of
/// real ones), and past a page, rather than at one length tuned to today's
/// font metrics.

final _now = DateTime.utc(2026, 7, 13);

/// [n] distinct words, so a dropped one can be named.
String _note(int n) => [for (var i = 0; i < n; i++) 'w$i'].join(' ');

/// A dance whose move [noted] (the second, by default) of three carries a
/// note of [noteWords] words.
Dance _dance(int noteWords, {int noted = 1}) => Dance(
  id: 'd1',
  title: 'Wordy Dance',
  figures: [
    for (var i = 0; i < 3; i++)
      testFigure(
        move: 'swing',
        params: {'who': 'partners', 'beats': 8},
        note: i == noted ? _note(noteWords) : null,
      ),
  ],
  createdAt: _now,
  updatedAt: _now,
  formation: const Formation(FormationShape.dupleImproper),
);

/// A program whose set list holds [fillers] free-text lines before [dance],
/// so its card starts further down the page; the dance is number
/// `fillers + 1`.
Program _program(Dance dance, {int fillers = 0}) => Program(
  id: 'p1',
  title: 'Friday Contra',
  slots: [
    for (var i = 0; i < fillers; i++)
      ProgramSlot(id: 'f$i', position: i, text: 'Filler line $i'),
    ProgramSlot(id: 's0', position: fillers, danceId: dance.id),
  ],
  createdAt: _now,
  updatedAt: _now,
);

Future<Uint8List> _programPdf(
  Dance dance, {
  pw.ThemeData? theme,
  PdfLayoutProbe? probe,
  int fillers = 0,
}) => buildProgramPdf(
  _program(dance, fillers: fillers),
  titleFor: (_) => dance.title,
  appendDances: [(dance: dance, isAlternate: false)],
  theme: theme,
  layoutProbe: probe,
);

Future<Uint8List> _dancePdf(
  Dance dance, {
  pw.ThemeData? theme,
  PdfLayoutProbe? probe,
}) => buildDancePdf(
  dance,
  dialect: Dialect.canonical,
  authorNames: const ['Jane Caller'],
  formationLabel: 'Duple improper',
  statusLabel: 'Active',
  theme: theme,
  layoutProbe: probe,
);

/// Every line of the card was laid out, in order, and the note ends on a
/// later page than its move exactly when [spans] (unchecked when `null`).
void _expectLaidOut(PdfLayoutProbe probe, String where, {bool? spans}) {
  for (final line in probe.lines) {
    expect(line.page, isNotNull, reason: '$where: $line was never laid out');
  }
  final moves = [
    for (final l in probe.lines)
      if (l.kind == PdfProbeKind.move) l,
  ];
  expect(moves, hasLength(3), reason: where);
  // The lines are recorded in document order, so their pages never go back.
  for (var i = 1; i < probe.lines.length; i++) {
    expect(
      probe.lines[i].page,
      greaterThanOrEqualTo(probe.lines[i - 1].page!),
      reason: '$where: ${probe.lines[i]} comes before ${probe.lines[i - 1]}',
    );
  }
  if (spans != null) {
    expect(
      _noteSpans(probe),
      spans,
      reason: '$where: the note ends on a later page than its move',
    );
  }
}

/// Whether the note ends on a later page than the move it belongs to.
bool _noteSpans(PdfLayoutProbe probe) {
  final lines = probe.lines;
  final i = lines.indexWhere((l) => l.kind == PdfProbeKind.note);
  return lines[i].page! > lines[i - 1].page!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (name, build) in [
    ('the set list and figures PDF', _programPdf),
    ('the single-dance PDF', _dancePdf),
  ]) {
    group(name, () {
      test('lays out a note close to a page tall', () async {
        var spanned = 0;
        for (var words = 900; words <= 1100; words += 10) {
          final probe = PdfLayoutProbe();
          await build(_dance(words), probe: probe);
          _expectLaidOut(probe, '$words words');
          if (_noteSpans(probe)) spanned++;
        }
        // Positive control: some of these notes are too tall to sit on one
        // page with the move above them, so the sweep reached the band.
        expect(spanned, greaterThan(0));
      });

      test('splits a note longer than a page across pages', () async {
        final probe = PdfLayoutProbe();
        await build(_dance(2500), probe: probe);
        _expectLaidOut(probe, '2500 words', spans: true);
      });

      test('prints every word of a long note', () async {
        // The plain Helvetica theme writes one word per text operator, so the
        // PDF can be read back (`pdfText`). Its metrics differ from the app's
        // fonts, so the sweep is wider, and runs past a page.
        final theme = pw.ThemeData.base();
        for (final words in [for (var w = 900; w <= 1400; w += 25) w, 2500]) {
          final pdf = await build(_dance(words), theme: theme);
          final printed = pdfText(pdf).split(' ').toSet();
          final missing = [
            for (var i = 0; i < words; i++)
              if (!printed.contains('w$i')) 'w$i',
          ];
          expect(missing, isEmpty, reason: '$words words');
        }
      });
    });
  }

  group('a card a long note runs over repeats its title, continued, on every '
      'page after its first (#3132)', () {
    for (final noted in [0, 1, 2]) {
      test('with the note on move ${noted + 1}', () async {
        final probe = PdfLayoutProbe();
        await _programPdf(_dance(2500, noted: noted), probe: probe);
        _expectLaidOut(probe, 'move ${noted + 1}', spans: true);
        final pages = {for (final l in probe.lines) l.page!};
        final first = probe.lines.first.page!;
        final runOnto = {
          for (var p = first + 1; p <= pages.reduce(math.max); p++) p,
        };
        // Positive control: the note runs over at least two more pages.
        expect(runOnto.length, greaterThanOrEqualTo(2));
        for (final page in runOnto) {
          expect(
            probe.continuedTitles[page],
            '1. Wordy Dance',
            reason: 'page $page',
          );
        }
        expect(probe.continuedTitles.keys.toSet(), runOnto);
        // The note is laid out line by line and runs over each of those
        // pages, so each begins part-way through its move's phrase, and
        // repeats it (F2 on #3147): moves 1 and 2 are A1, move 3 is A2.
        final phrase = noted < 2 ? 'A1' : 'A2';
        expect(probe.continuedPhrases, {for (final p in runOnto) p: phrase});
      });
    }

    test('wherever the card starts, only the pages after its title say '
        'continued', () async {
      // The set-list lines before the card move its title, and the Figures
      // heading above the first card, past the page boundary one line at a
      // time, so a mark placed before the title would name the card on the
      // page it starts on.
      final titlePages = <int>{};
      for (var fillers = 0; fillers <= 80; fillers++) {
        final probe = PdfLayoutProbe();
        await _programPdf(
          _dance(2500, noted: 0),
          probe: probe,
          fillers: fillers,
        );
        final title = probe.lines.firstWhere(
          (l) => l.kind == PdfProbeKind.cardTitle,
        );
        final last = probe.lines.last.page!;
        titlePages.add(title.page!);
        expect(probe.continuedTitles.keys.toSet(), {
          for (var p = title.page! + 1; p <= last; p++) p,
        }, reason: 'fillers $fillers: title on page ${title.page}');
        expect(probe.continuedTitles.values.toSet(), {
          '${fillers + 1}. Wordy Dance',
        }, reason: 'fillers $fillers');
      }
      // Positive control: the sweep moved the title onto a later page.
      expect(titlePages, containsAll([1, 2]));
    });
  });
}
