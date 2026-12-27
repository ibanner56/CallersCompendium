import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:compendium_app/src/export/calling_card_layout.dart';
import 'package:compendium_app/src/export/calling_card_pdf.dart';
import 'package:compendium_app/src/export/dance_pdf.dart';
import 'package:compendium_app/src/export/pdf_diagram.dart';
import 'package:compendium_app/src/export/pdf_layout_probe.dart';
import 'package:compendium_app/src/export/program_pdf.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../support/figure_lines.dart';
import '../support/pdf_probe.dart';

/// How a dance's printed page, a program's figures and a calling card show
/// headings, comments and diagrams (ADR-014 §6, §7).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime.utc(2026);

  // The plain Helvetica theme, so [pdfText] can read the words back.
  final plain = pw.ThemeData.base();

  /// The dance with a picture Helvetica's Courier can draw.
  Dance dance([List<Figure>? figures]) => paperLantern().copyWith(
    figures:
        figures ??
        [
          for (final figure in paperLantern().sectionedFigures.map(
            (s) => s.figure,
          ))
            if (figure.lineKind == FigureLineKind.diagram)
              diagramLine(
                '  W1  M2\n\n  M1  W2',
                caption: 'Where the lines stand',
              )
            else
              figure,
        ],
  );

  Future<Uint8List> sheet(Dance dance, {pw.ThemeData? theme}) => buildDancePdf(
    dance,
    dialect: Dialect.leadsFollows,
    authorNames: const [],
    formationLabel: 'Duple improper',
    statusLabel: 'Active',
    theme: theme ?? plain,
  );

  Future<Uint8List> card(
    Dance dance, {
    String layout = kDefaultCallingCardLayout,
    CallingCardFitReport? report,
  }) => buildCallingCardsPdf(
    [
      CallingCardEntry(
        dance: dance,
        number: '',
        labels: (
          authorNames: const [],
          interpreterNames: const [],
          formationLabel: 'Duple improper',
          levelLabel: null,
          statusLabel: 'Active',
          sourceLines: const [],
        ),
      ),
    ],
    layout: CallingCardLayout.parse(layout),
    size: kDefaultCallingCardSize,
    dialects: DialectsByForm.all(Dialect.leadsFollows),
    fields: DanceShareField.allExceptTunes,
    theme: plain,
    report: report,
  );

  /// The drawing instructions of each page of [pdf].
  List<String> pages(Uint8List pdf) {
    final found = <String>[];
    for (final m in RegExp(
      r'stream\r?\n([\s\S]*?)\r?\nendstream',
    ).allMatches(latin1.decode(pdf))) {
      try {
        found.add(
          latin1.decode(ZLibDecoder().convert(latin1.encode(m.group(1)!))),
        );
      } on Object {
        // Not a page's content.
      }
    }
    return found;
  }

  /// The sizes text is set in, in [pdf].
  Set<double> sizes(Uint8List pdf) => {
    for (final page in pages(pdf))
      for (final tf in RegExp(r'/F\d+ ([\d.]+) Tf').allMatches(page))
        double.parse(tf.group(1)!),
  };

  test('a printed dance shows each line with no count, and phrase labels '
      'where the dance page has them', () async {
    final text = pdfText(await sheet(dance()));
    expect(
      text.substring(text.indexOf('Part 1')),
      startsWith(
        'Part 1 '
        'A1 lead 4 bars '
        'Everyone is home. the leads rest '
        'set 4 bars '
        'A2 lead 4 bars '
        'Part 2 slower '
        'Where the lines stand W1 M2 M1 W2 '
        'A2 set 4 bars',
      ),
    );
  });

  test('a heading with nothing under it is still printed', () async {
    final text = pdfText(
      await sheet(dance([leadStep(48), headingLine('Encore', note: 'fast')])),
    );
    expect(text, contains('16 bars Encore fast'));
  });

  test('a calling card shows them the same way', () async {
    final text = pdfText(await card(dance()));
    final figures = text.substring(text.indexOf('Part 1'));
    // The card draws a phrase's label beside its lines, before them.
    expect(
      figures,
      startsWith(
        'Part 1 '
        'A1 4 lead '
        'Everyone is home. the leads rest '
        '4 set '
        'A2 4 lead '
        'Part 2 slower '
        'Where the lines stand W1 M2 M1 W2 '
        'A2 4 set',
      ),
    );
  });

  test("a step's own label prints, and a passage left out of the count doesn't "
      'move the labels after it', () async {
    final marked = dance([
      leadStep(24),
      setStep().withStepMarks(uncounted: true, phraseLabel: 'Tag'),
      headingLine('Part 2'),
      setStep(24),
    ]);
    expect(
      pdfText(await sheet(marked)),
      contains(
        'A1 lead 8 bars Tag set (4 bars, not counted) Part 2 A2 set 8 bars',
      ),
    );
    expect(
      pdfText(await card(marked)),
      contains('A1 8 lead Tag 4 set not counted Part 2 A2 8 set'),
    );
  });

  test('a passage left out of the count prints its phrase again, and so does '
      'the counted step after it', () async {
    final marked = dance([
      leadStep(24),
      leadStep(),
      setStep().withStepMarks(uncounted: true),
      setStep(),
    ]);
    expect(
      pdfText(await sheet(marked)),
      contains('A2 lead 4 bars A2 set (4 bars, not counted) A2 set 4 bars'),
    );
    expect(
      pdfText(await card(marked)),
      contains('A2 4 lead A2 4 set not counted A2 4 set'),
    );
  });

  test(
    "a program's figures say a figure is not counted, as a text export does, "
    'so an import reads the mark',
    () async {
      final marked = dance([
        leadStep(48),
        setStep().withStepMarks(uncounted: true),
      ]);
      final text = pdfText(
        await buildProgramPdf(
          Program(
            id: 'p',
            title: 'Friday',
            slots: [ProgramSlot(id: 's', position: 0, danceId: marked.id)],
            createdAt: now,
            updatedAt: now,
          ),
          titleFor: (_) => marked.title,
          appendDances: [(dance: marked, isAlternate: false)],
          theme: plain,
        ),
      );
      const line = 'set (4 bars, not counted)';
      expect(text, contains('lead 16 bars A1 $line'));
      expect(readStepMarks(line).uncounted, isTrue);
    },
  );

  test('a card with figures left out of the count fits as well as one without '
      'the marks', () async {
    Future<double> scaleOf({required bool uncounted}) async {
      final report = CallingCardFitReport();
      await card(
        dance([
          for (var i = 0; i < 18; i++)
            setStep().withStepMarks(uncounted: uncounted && i >= 6),
        ]).copyWith(phraseStructure: '9*8*3'),
        report: report,
      );
      expect(report.overflowed, isEmpty);
      return report.scales.single;
    }

    final plainScale = await scaleOf(uncounted: false);
    // Without room to spare, or a line more for each mark would fit too.
    expect(plainScale, lessThan(0.8));
    expect(await scaleOf(uncounted: true), closeTo(plainScale, 0.05));
  });

  test('a card says a figure is not counted beside its words, before its note, '
      'and only where it shows the counts', () async {
    final marked = dance([
      leadStep(48),
      setStep()
          .copyWith(note: 'the second time')
          .withStepMarks(uncounted: true),
    ]);
    Future<String> laidOut(String figures) async =>
        pdfText(await card(marked, layout: 'title\n$figures'));
    expect(
      await laidOut('figures'),
      contains('4 set not counted the second time'),
    );
    expect(
      await laidOut('figures notes=off'),
      allOf(contains('4 set not counted'), isNot(contains('second time'))),
    );
    expect(await laidOut('figures beats=off'), contains('set the second time'));
    // With no count to say it of, nothing.
    expect(
      pdfText(
        await card(
          dance([leadStep(48), setStep(0).withStepMarks(uncounted: true)]),
        ),
      ),
      isNot(contains('not counted')),
    );
  });

  test('a card without notes leaves a heading\'s note out too', () async {
    final text = pdfText(
      await card(dance(), layout: 'title\nfigures notes=off'),
    );
    expect(text, contains('Part 2'));
    expect(text, isNot(contains('slower')));
  });

  group('a picture too wide for the page', () {
    // Wider than an A4 page at the size pictures are printed in.
    final wide = 'x' * 160;

    test('is drawn smaller, whole, on one line', () async {
      final normal = sizes(await sheet(dance([diagramLine('x' * 20)])));
      final shrunk = sizes(await sheet(dance([diagramLine(wide)])));
      final only = shrunk.difference(normal);
      expect(only, hasLength(1));
      // Courier's characters are 0.6 em wide; the page is 595 points.
      expect(only.single * 0.6 * 160, lessThan(595));
      expect(only.single * 0.6 * 160, greaterThan(400));
      expect(pdfText(await sheet(dance([diagramLine(wide)]))), contains(wide));
    });
  });

  group('page breaks', () {
    Future<PdfLayoutProbe> lay(int fillers, Dance dance) async {
      final probe = PdfLayoutProbe();
      await buildProgramPdf(
        Program(
          id: 'p',
          title: 'Friday',
          slots: [
            for (var i = 0; i < fillers; i++)
              ProgramSlot(id: 'f$i', position: i, text: 'Filler line $i'),
            ProgramSlot(id: 's', position: fillers, danceId: dance.id),
          ],
          createdAt: now,
          updatedAt: now,
        ),
        titleFor: (_) => dance.title,
        appendDances: [(dance: dance, isAlternate: false)],
        theme: plain,
        layoutProbe: probe,
      );
      return probe;
    }

    test('never part a heading from the line under it', () async {
      // Longer than a page, so it is laid out line by line.
      final long = dance([
        for (var part = 1; part <= 12; part++) ...[
          headingLine('Part $part', note: 'slower'),
          if (part.isEven) commentLine('All home') else leadStep(2),
          setStep(2),
        ],
      ]);
      final headingPages = <int>{};
      for (var fillers = 0; fillers <= 40; fillers++) {
        final lines = (await lay(fillers, long)).lines;
        for (final (i, line) in lines.indexed) {
          if (line.kind != PdfProbeKind.partHeading &&
              line.kind != PdfProbeKind.phraseHeading) {
            continue;
          }
          headingPages.add(line.page!);
          expect(
            lines[i + 1].page,
            line.page,
            reason: 'fillers $fillers: $line is the last line on its page',
          );
        }
      }
      // The sweep did cross a page break.
      expect(headingPages.length, greaterThan(1));
    });

    test('run a picture taller than a page on to the next', () async {
      final tall = [for (var i = 0; i < 160; i++) 'row$i'].join('\n');
      final pdf = await sheet(dance([leadStep(), diagramLine(tall)]));
      final rows = [
        for (final page in pages(pdf))
          [
            for (final row in RegExp(r'\(row(\d+)\)').allMatches(page))
              int.parse(row.group(1)!),
          ],
      ].where((rows) => rows.isNotEmpty).toList();
      expect(rows.expand((row) => row), [for (var i = 0; i < 160; i++) i]);
      // No more on a page than fit there: 842 points, 13.2 to a row.
      for (final page in rows) {
        expect(page.length, lessThanOrEqualTo(63));
      }
    }, timeout: const Timeout(Duration(minutes: 1)));

    test(
      'a page that begins in a part with no phrase yet repeats none',
      () async {
        // Under a new heading, before its first step, no phrase has started: a
        // page beginning there must not say "A1, continued".
        final long = dance([
          leadStep(2),
          headingLine('Part 2'),
          for (var i = 0; i < 90; i++) commentLine('Remark $i'),
          leadStep(2),
        ]);
        final probe = await lay(0, long);
        final pages = {for (final line in probe.lines) line.page};
        expect(pages.length, greaterThan(1));
        expect(probe.continuedPhrases, isEmpty);
      },
    );
  });

  test('the font a picture prints in has every sign pictures use, one width '
      'each', () async {
    await loadProgramPdfTheme();
    final font = TtfParser(
      await rootBundle.load('assets/fonts/DejaVuSansMono-Regular-Subset.ttf'),
    );
    const signs = 'Mm1↑↓←→↔↕↖↗↘↙⇑⇓─│┌┐└┘├┤┬┴┼╭╮╯╰○●□■△▲▽▼◇◆♫♪×·…';
    for (final sign in signs.runes) {
      final glyph = font.charToGlyphIndexMap[sign];
      expect(glyph, isNotNull, reason: String.fromCharCode(sign));
      expect(
        font.glyphInfoMap[glyph]?.advanceWidth ??
            font.glyphInfoMap[font.charToGlyphIndexMap[0x4D]]!.advanceWidth,
        closeTo(1233 / 2048, 0.001),
        reason: String.fromCharCode(sign),
      );
    }
    expect(
      identical(await loadPdfDiagramFont(), await loadPdfDiagramFont()),
      isTrue,
    );
  });
}
