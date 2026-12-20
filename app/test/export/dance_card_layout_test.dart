import 'package:compendium_app/src/export/dance_pdf.dart';
import 'package:compendium_app/src/export/pdf_layout_probe.dart';
import 'package:compendium_app/src/export/program_pdf.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../support/pdf_probe.dart';

/// The PDF byte tests only see `%PDF`; these assert what is actually laid out:
/// for the dance PDF, via the widget lists [danceCardWidgets] produces from a
/// `DanceCardContent`; for the set list PDF's figure appendix, via the text
/// read back from a [buildProgramPdf] built with the Helvetica theme, and the
/// card titles its layout probe saw.
void main() {
  final now = DateTime.utc(2026, 1, 1);
  const labels = DanceExportLabels();
  final fig = FigureRenderer(contraTaxonomy);

  Dance dance({
    String callingNotes = ' The role1s lead out. ',
    String walkthrough = 'Everyone forms a big circle.',
    List<String> tunes = const ['Tune One'],
    String hook = '',
  }) => Dance(
    id: 'd1',
    title: "Rory O'More",
    callingNotes: callingNotes,
    walkthrough: walkthrough,
    tunes: tunes,
    hook: hook,
    figures: [
      Figure(move: 'swing', params: {'who': 'partners', 'beats': 16}),
    ],
    createdAt: now,
    updatedAt: now,
  );

  DanceCardContent content(
    Dance d, {
    Set<DanceShareField> fields = DanceShareField.allExceptTunes,
    Dialect? dialect,
    List<String> sourceLines = const [],
  }) => DanceCardContent.build(
    d,
    dialect: dialect ?? Dialect.canonical,
    authorNames: const ['Carol Ormand'],
    formationLabel: 'Duple improper',
    statusLabel: 'Active',
    renderer: fig,
    labels: labels,
    fields: fields,
    sourceLines: sourceLines,
  );

  /// Every string a list of widgets lays out (headers and text).
  List<String> textsOf(Iterable<pw.Widget> widgets) => [
    for (final w in widgets)
      if (w is pw.Header)
        ...textsOf([?w.child])
      else if (w is pw.RichText)
        w.text.toPlainText(),
  ];

  List<pw.Widget> danceCard(Dance d, DanceCardContent c, Dialect dialect) =>
      danceCardWidgets(d, c, fig, dialect, labels);

  group('danceCardWidgets', () {
    test('omits calling notes when the field is deselected', () {
      final d = dance();
      final withNotes = textsOf(danceCard(d, content(d), Dialect.canonical));
      expect(withNotes, contains(labels.callingNotes));
      expect(withNotes, contains('The role1s lead out.'));

      final without = textsOf(
        danceCard(
          d,
          content(d, fields: {DanceShareField.walkthrough}),
          Dialect.canonical,
        ),
      );
      expect(without, isNot(contains(labels.callingNotes)));
      expect(without, isNot(contains('The role1s lead out.')));
      expect(without, contains('Everyone forms a big circle.'));
    });

    test('renders walkthrough in the requested dialect', () {
      final d = dance(walkthrough: 'The role1s circle left.');
      final canonical = textsOf(danceCard(d, content(d), Dialect.canonical));
      final larks = textsOf(
        danceCard(
          d,
          content(d, dialect: Dialect.larksRobins),
          Dialect.larksRobins,
        ),
      );
      expect(canonical, contains('The role1s circle left.'));
      expect(larks, contains('The larks circle left.'));
      expect(larks, isNot(contains('The role1s circle left.')));
    });

    test('omits blank notes and walkthrough headings', () {
      final d = dance(callingNotes: '  ', walkthrough: '');
      final texts = textsOf(danceCard(d, content(d), Dialect.canonical));
      expect(texts, isNot(contains(labels.callingNotes)));
      expect(texts, isNot(contains(labels.walkthrough)));
    });

    test('tunes appear only when selected', () {
      final d = dance();
      expect(
        textsOf(danceCard(d, content(d), Dialect.canonical)),
        isNot(contains('Tune One')),
      );
      expect(
        textsOf(
          danceCard(
            d,
            content(d, fields: DanceShareField.all),
            Dialect.canonical,
          ),
        ),
        contains('Tune One'),
      );
    });
  });

  const sourceLines = ['Give-and-Take — A. Author, 1990 (p. 12)'];

  /// [sourceLines] without the dash, which the Helvetica theme the appendix
  /// is read back in cannot draw (`pdfText`).
  const latin1SourceLines = ['Give-and-Take, A. Author, 1990 (p. 12)'];

  /// What `buildProgramPdf` prints in its figure appendix for [d] alone: the
  /// text, read back from the PDF, and the card titles the layout probe saw.
  /// The program has no set list, so its text is the appendix's, the
  /// program title's and the page footer's. [cardLabels] builds the card (`null`: the
  /// figures-only appendix).
  Future<({String text, List<String> cardTitles})> appendixText(
    Dance d, {
    DanceCardLabels? cardLabels,
    Set<DanceShareField> fields = DanceShareField.allExceptTunes,
    Dialect? dialect,
  }) async {
    final probe = PdfLayoutProbe();
    final pdf = await buildProgramPdf(
      Program(id: 'p1', title: 'Night', createdAt: now, updatedAt: now),
      titleFor: (_) => null,
      theme: pw.ThemeData.base(),
      appendDances: [(dance: d, isAlternate: false)],
      danceLabels: labels,
      dialects: DialectsByForm.all(dialect ?? Dialect.canonical),
      renderer: fig,
      cardLabelsFor: cardLabels == null ? null : (_) => cardLabels,
      fields: fields,
      layoutProbe: probe,
    );
    return (
      // `pdfText` keeps a PDF string's escapes.
      text: pdfText(
        pdf,
      ).replaceAllMapped(RegExp(r'\\([()\\])'), (m) => m.group(1)!),
      cardTitles: [
        for (final l in probe.lines)
          if (l.kind == PdfProbeKind.cardTitle) l.text,
      ],
    );
  }

  group('hook and sources (OUT-6)', () {
    test('appear on the dance PDF only when selected', () {
      final d = dance(hook: 'Open with a long swing');
      final off = textsOf(danceCard(d, content(d), Dialect.canonical));
      expect(off, isNot(contains('${labels.hook}: Open with a long swing')));
      expect(off, isNot(contains(labels.sources)));

      final on = textsOf(
        danceCard(
          d,
          content(
            d,
            fields: {DanceShareField.hook, DanceShareField.sources},
            sourceLines: sourceLines,
          ),
          Dialect.canonical,
        ),
      );
      expect(on, contains('${labels.hook}: Open with a long swing'));
      expect(on, contains(labels.sources));
      expect(on, contains(sourceLines.single));
    });
  });

  group('credits and tune details', () {
    final english = Dance(
      id: 'e1',
      title: 'Hole in the Wall',
      form: DanceForm.ecd,
      composedOn: PartialDate(1951),
      interpretedOn: PartialDate(1916),
      meter: '3/2',
      musicalKey: 'D minor',
      barnesReference: 'BI p. 63',
      figures: [
        Figure(move: 'swing', params: {'who': 'partners', 'beats': 8}),
      ],
      createdAt: now,
      updatedAt: now,
    );
    DanceCardContent englishContent(Set<DanceShareField> fields) =>
        DanceCardContent.build(
          english,
          dialect: Dialect.canonical,
          authorNames: const ['Pat Shaw'],
          interpreterNames: const ['Cecil Sharp'],
          formationLabel: 'Duple minor',
          statusLabel: 'Active',
          renderer: fig,
          labels: labels,
          fields: fields,
        );
    const expected = [
      'Pat Shaw (1951)',
      'Interpreted by Cecil Sharp (1916)',
      'Meter: 3/2 · Key: D minor',
      'Barnes: BI p. 63',
    ];

    test('the dance PDF and the program appendix both print them', () async {
      final c = englishContent(DanceShareField.allExceptTunes);
      final card = textsOf(danceCard(english, c, Dialect.canonical));
      final appended = await appendixText(
        english,
        cardLabels: (
          authorNames: const ['Pat Shaw'],
          interpreterNames: const ['Cecil Sharp'],
          formationLabel: 'Duple minor',
          levelLabel: null,
          statusLabel: 'Active',
          sourceLines: const [],
        ),
      );
      for (final line in expected) {
        expect(card, contains(line));
        expect(appended.text, contains(line));
      }
    });

    test('the dance PDF drops meter, key and Barnes with their field', () {
      final c = englishContent(
        {...DanceShareField.allExceptTunes}..remove(DanceShareField.music),
      );
      final card = textsOf(danceCard(english, c, Dialect.canonical));
      expect(card, contains('Pat Shaw (1951)'));
      expect(card, isNot(contains('Meter: 3/2 · Key: D minor')));
      expect(card, isNot(contains('Barnes: BI p. 63')));
    });
  });

  group('the set list PDF\'s figure appendix', () {
    /// The appendix's text with [d]'s card built as [content] builds it
    /// (`withContent`), or the figures-only appendix.
    Future<({String text, List<String> cardTitles})> appendix(
      Dance d, {
      required bool withContent,
      Set<DanceShareField> fields = DanceShareField.allExceptTunes,
      Dialect? dialect,
      List<String> sources = const [],
    }) => appendixText(
      d,
      cardLabels: withContent
          ? (
              authorNames: const ['Carol Ormand'],
              interpreterNames: const <String>[],
              formationLabel: 'Duple improper',
              levelLabel: null,
              statusLabel: 'Active',
              sourceLines: sources,
            )
          : null,
      fields: fields,
      dialect: dialect,
    );

    test('program appendix card and dance PDF carry the same notes '
        'text', () async {
      for (final fields in [
        DanceShareField.allExceptTunes,
        DanceShareField.all,
        {DanceShareField.walkthrough},
        <DanceShareField>{},
      ]) {
        final d = dance();
        final c = content(d, fields: fields, dialect: Dialect.larksRobins);
        final card = textsOf(danceCard(d, c, Dialect.larksRobins));
        final appended = (await appendix(
          d,
          withContent: true,
          fields: fields,
          dialect: Dialect.larksRobins,
        )).text;
        final reason = fields.map((f) => f.name).toList().toString();
        for (final block in [
          labels.callingNotes,
          c.callingNotes,
          labels.walkthrough,
          c.walkthrough,
          'Tune One',
        ]) {
          if (block == null) continue;
          expect(
            appended.contains(block),
            card.contains(block),
            reason: '$reason: $block',
          );
        }
      }
    });

    test(
      'without card labels the appendix is title and figures only',
      () async {
        final printed = await appendix(
          dance(),
          withContent: false,
          fields: DanceShareField.all,
        );
        expect(printed.cardTitles, ["Rory O'More"]);
        // Positive control: the figures are printed.
        expect(
          printed.text,
          contains(
            fig.renderSummary(
              Figure(move: 'swing', params: {'who': 'partners', 'beats': 16}),
              Dialect.canonical,
            ),
          ),
        );
        expect(printed.text, isNot(contains(labels.callingNotes)));
        expect(printed.text, isNot(contains(labels.walkthrough)));
        expect(printed.text, isNot(contains('Carol Ormand')));
      },
    );

    group('a dance with no structured figures (OUT-10)', () {
      Dance figureless() => Dance(
        id: 'd2',
        title: 'Notes Only Reel',
        callingNotes: 'Watch the slide.',
        walkthrough: 'Circle left.',
        figures: const [],
        createdAt: now,
        updatedAt: now,
      );

      test('still gets its card when notes or a walkthrough are '
          'selected', () async {
        final printed = await appendix(
          figureless(),
          withContent: true,
          fields: DanceShareField.allExceptTunes,
        );
        expect(printed.cardTitles, ['Notes Only Reel']);
        expect(printed.text, contains('Watch the slide.'));
        expect(printed.text, contains('Circle left.'));
      });

      test('gets a card for a selected hook or source alone (OUT-6)', () async {
        final d = Dance(
          id: 'd3',
          title: 'Cited Reel',
          hook: 'Starts with a pass-through',
          figures: const [],
          createdAt: now,
          updatedAt: now,
        );
        final printed = await appendix(
          d,
          withContent: true,
          fields: {DanceShareField.hook, DanceShareField.sources},
          sources: latin1SourceLines,
        );
        expect(printed.cardTitles, ['Cited Reel']);
        expect(
          printed.text,
          contains('${labels.hook}: Starts with a pass-through'),
        );
        expect(printed.text, contains(labels.sources));
        expect(printed.text, contains(latin1SourceLines.single));
        // Deselected: nothing to put beneath the title, so no card.
        final deselected = await appendix(
          d,
          withContent: true,
          fields: {DanceShareField.formation},
          sources: latin1SourceLines,
        );
        expect(deselected.cardTitles, isEmpty);
        expect(deselected.text, isNot(contains('Cited Reel')));
      });

      test('gets no card when neither field is selected', () async {
        final printed = await appendix(
          figureless(),
          withContent: true,
          fields: {DanceShareField.formation},
        );
        expect(printed.cardTitles, isEmpty);
        expect(printed.text, isNot(contains('Notes Only Reel')));
      });

      test('gets no card in the figures-only appendix (no card '
          'content)', () async {
        final printed = await appendix(
          figureless(),
          withContent: false,
          fields: DanceShareField.all,
        );
        expect(printed.cardTitles, isEmpty);
        expect(printed.text, isNot(contains('Notes Only Reel')));
      });
    });

    test('a deselected field is absent and a selected one present', () async {
      final only = (await appendix(
        dance(),
        withContent: true,
        fields: {DanceShareField.callingNotes},
      )).text;
      expect(only, contains('The role1s lead out.'));
      expect(only, isNot(contains('Everyone forms a big circle.')));
    });
  });

  group('page format', () {
    testWidgets('buildDancePdf and buildProgramPdf accept a page format', (
      tester,
    ) async {
      final d = dance();
      expect(
        await buildDancePdf(
          d,
          dialect: Dialect.canonical,
          authorNames: const [],
          formationLabel: 'Duple improper',
          statusLabel: 'Active',
          pageFormat: PdfPageFormat.letter,
        ),
        isNotEmpty,
      );
      expect(
        await buildProgramPdf(
          Program(id: 'p1', title: 'Night', createdAt: now, updatedAt: now),
          titleFor: (_) => null,
          pageFormat: PdfPageFormat.letter,
        ),
        isNotEmpty,
      );
    });
  });
}
