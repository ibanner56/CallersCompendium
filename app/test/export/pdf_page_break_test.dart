import 'package:compendium_app/src/export/dance_pdf.dart';
import 'package:compendium_app/src/export/pdf_layout_probe.dart';
import 'package:compendium_app/src/export/program_pdf.dart';
import 'package:compendium_app/src/widgets/program_export_menu.dart'
    show orderedProgramExportDances;
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';

import '../support/pdf_probe.dart';

/// #3132: a dance card in a PDF stays identifiable across a page break. A
/// short dance moves whole to the next page, a long one repeats its title
/// with "continued" at the top of each page it runs onto, and a phrase
/// heading (A1, B2 …) is never the last line on a page.
///
/// Each case sweeps how much comes before the card (set-list lines, or the
/// length of the notes on a dance card), so the card meets the page boundary at
/// every position rather than at one position tuned to today's font metrics.
/// On the dance card the sweep lengthens the move notes instead.

final _now = DateTime.utc(2026, 7, 13);

String _words(int n, String word) => List.filled(n, word).join(' ');

const _who = ['neighbors', 'partners'];

/// Eight eight-beat moves (A1 to B2 of a 64-beat dance; [moves] to have
/// fewer), each with a note of [noteWords] words (0 gives no notes), the first
/// one's [firstNoteWords] longer.
Dance _dance(
  String id,
  String title, {
  int noteWords = 0,
  int firstNoteWords = 0,
  String callingNotes = '',
  int moves = 8,
}) => Dance(
  id: id,
  title: title,
  callingNotes: callingNotes,
  figures: [
    for (var i = 0; i < moves; i++)
      testFigure(
        move: 'swing',
        params: {'who': _who[i % 2], 'beats': 8},
        note: switch (noteWords + (i == 0 ? firstNoteWords : 0)) {
          0 => null,
          final n => _words(n, 'gently'),
        },
      ),
  ],
  createdAt: _now,
  updatedAt: _now,
  formation: const Formation(FormationShape.dupleImproper),
);

DanceCardLabels _cardLabels(Dance _) => (
  authorNames: const ['Jane Caller'],
  interpreterNames: const <String>[],
  formationLabel: 'Duple improper',
  levelLabel: null,
  statusLabel: 'Active',
  sourceLines: const [],
);

/// Counts [renderSummary] calls: measuring a card must not render it twice.
class _CountingRenderer extends FigureRenderer {
  _CountingRenderer() : super(contraTaxonomy);

  int summaries = 0;

  @override
  String renderSummary(
    Figure figure,
    Dialect dialect, {
    bool verbose = false,
    bool decimals = false,
  }) {
    summaries++;
    return super.renderSummary(
      figure,
      dialect,
      verbose: verbose,
      decimals: decimals,
    );
  }
}

/// A program whose set list holds [fillers] free-text lines before the slots
/// for [dances], so the figures appendix starts further down the page. The
/// free-text lines are numbered like dances (GIG-10), so the first dance is
/// number `fillers + 1`. A dance in [alternates] is an alternate slot.
Program _program(
  int fillers,
  List<Dance> dances, {
  Set<String> alternates = const {},
}) => Program(
  id: 'p1',
  title: 'Friday Contra',
  eventDate: DateTime.utc(2026, 3, 9),
  slots: [
    for (var i = 0; i < fillers; i++)
      ProgramSlot(id: 'f$i', position: i, text: 'Filler line $i'),
    for (final (i, d) in dances.indexed)
      ProgramSlot(
        id: 's$i',
        position: fillers + i,
        danceId: d.id,
        isAlt: alternates.contains(d.id),
      ),
  ],
  createdAt: _now,
  updatedAt: _now,
);

Future<PdfLayoutProbe> _layOutProgram(
  int fillers,
  List<Dance> dances, {
  PdfPageFormat pageFormat = PdfPageFormat.a4,
  Set<String> alternates = const {},
  bool withCards = false,
}) async {
  final probe = PdfLayoutProbe();
  final byId = {for (final d in dances) d.id: d};
  await buildProgramPdf(
    _program(fillers, dances, alternates: alternates),
    titleFor: (id) => byId[id]?.title,
    appendDances: [
      for (final d in dances)
        (dance: d, isAlternate: alternates.contains(d.id)),
    ],
    cardLabelsFor: withCards ? _cardLabels : null,
    pageFormat: pageFormat,
    layoutProbe: probe,
  );
  for (final line in probe.lines) {
    expect(line.page, isNotNull, reason: '$line was never laid out');
  }
  return probe;
}

List<PdfProbeLine> _card(PdfLayoutProbe probe, int card) => [
  for (final l in probe.lines)
    if (l.card == card) l,
];

/// Every phrase heading is on the same page as the line after it (its first
/// move).
void _expectHeadingsKeptWithMoves(PdfLayoutProbe probe, String where) {
  final lines = probe.lines;
  for (var i = 0; i < lines.length; i++) {
    if (lines[i].kind != PdfProbeKind.phraseHeading) continue;
    expect(i + 1, lessThan(lines.length), reason: '$where: heading is last');
    expect(
      lines[i + 1].page,
      lines[i].page,
      reason: '$where: ${lines[i]} is the last line on its page',
    );
  }
}

/// Every page a card runs onto repeats, in its header, the phrase its first
/// line belongs to when that line is not the phrase's own heading (F2 on
/// #3147), and no other page repeats one. Returns how many pages began
/// part-way through a phrase, for a positive control.
int _expectPhrasesContinued(PdfLayoutProbe probe, String where) {
  final expected = <int, String>{};
  final cards = {for (final l in probe.lines) l.card};
  for (final card in cards) {
    final lines = _card(probe, card);
    final firstPage = lines.first.page;
    final seen = <int>{?firstPage};
    String? phrase;
    for (final line in lines) {
      final page = line.page!;
      // The first of the card's lines on a page it runs onto.
      if (seen.add(page) && line.kind != PdfProbeKind.phraseHeading) {
        if (phrase != null) expected[page] = phrase;
      }
      if (line.kind == PdfProbeKind.phraseHeading) phrase = line.text;
    }
  }
  expect(probe.continuedPhrases, expected, reason: where);
  return expected.length;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // About two A4 pages of set-list lines, so every position of the card
  // relative to the first page break is covered.
  const sweep = 80;

  test('a short dance moves whole to the next page', () async {
    final short = _dance('d1', 'Short Dance', noteWords: 6);
    final pagesSeen = <int>{};
    for (var fillers = 0; fillers <= sweep; fillers++) {
      final probe = await _layOutProgram(fillers, [short]);
      final card = _card(probe, 0);
      final pages = {for (final l in card) l.page};
      expect(pages, hasLength(1), reason: 'fillers $fillers: $card');
      pagesSeen.addAll(pages.whereType<int>());
      _expectHeadingsKeptWithMoves(probe, 'fillers $fillers');
      expect(probe.continuedTitles, isEmpty, reason: 'fillers $fillers');
    }
    // Positive control: the sweep did push the card past a page break.
    expect(pagesSeen, containsAll([1, 2]));
  });

  test('a long dance repeats its title, continued, on every page it runs '
      'onto', () async {
    final long = _dance('d1', 'Long Dance', noteWords: 140);
    for (var fillers = 0; fillers <= sweep; fillers += 3) {
      final probe = await _layOutProgram(fillers, [long]);
      final card = _card(probe, 0);
      final pages = [for (final l in card) ?l.page];
      final first = pages.first;
      final runOnto = pages.toSet()..remove(first);
      // Positive control: the fixture is longer than a page.
      expect(runOnto, isNotEmpty, reason: 'fillers $fillers: $card');
      for (final page in runOnto) {
        expect(
          probe.continuedTitles[page],
          '${fillers + 1}. Long Dance',
          reason: 'fillers $fillers, page $page',
        );
      }
      expect(
        probe.continuedTitles.keys.toSet(),
        runOnto,
        reason: 'fillers $fillers: no other page says continued',
      );
      _expectHeadingsKeptWithMoves(probe, 'fillers $fillers');
    }
  });

  test('a page a dance runs onto holds at least two of its moves', () async {
    // Agent's call (#3132): a continuation never repeats a title over a
    // single move. Notes of this length make the card a little longer than a
    // page, so some starting position leaves only its last move over.
    final long = _dance('d1', 'Long Dance', noteWords: 70);
    var continued = 0;
    for (var fillers = 0; fillers <= sweep; fillers++) {
      final probe = await _layOutProgram(fillers, [long]);
      final card = _card(probe, 0);
      final first = card.first.page;
      final last = card.last.page;
      if (last == first) continue;
      continued++;
      final carried = card.where(
        (l) => l.page == last && l.kind == PdfProbeKind.move,
      );
      expect(
        carried.length,
        greaterThanOrEqualTo(2),
        reason: 'fillers $fillers: $card',
      );
    }
    // Positive control: the card did run over a page.
    expect(continued, greaterThan(0));
  });

  test('a page a dance runs onto part-way through a phrase repeats the '
      'phrase, continued', () async {
    final long = _dance('d1', 'Long Dance', noteWords: 140);
    var midPhrase = 0;
    for (var fillers = 0; fillers <= sweep; fillers++) {
      final probe = await _layOutProgram(fillers, [long]);
      midPhrase += _expectPhrasesContinued(probe, 'fillers $fillers');
    }
    // Positive control: some position broke the card inside a phrase.
    expect(midPhrase, greaterThan(0));
  });

  test('a phrase heading in the appendix is never the last line on a '
      'page', () async {
    final long = _dance('d1', 'Long Dance', noteWords: 140);
    for (var fillers = 0; fillers <= sweep; fillers++) {
      _expectHeadingsKeptWithMoves(
        await _layOutProgram(fillers, [long]),
        'fillers $fillers',
      );
    }
  });

  test('the dance after a long one is not marked continued', () async {
    final long = _dance('d1', 'Long Dance', noteWords: 140);
    final short = _dance('d2', 'Short Dance', noteWords: 6);
    for (var fillers = 0; fillers <= sweep; fillers += 4) {
      final probe = await _layOutProgram(fillers, [long, short]);
      final shortPages = {for (final l in _card(probe, 1)) l.page};
      expect(shortPages, hasLength(1), reason: 'fillers $fillers');
      final longPages = {for (final l in _card(probe, 0)) l.page};
      for (final page in shortPages.whereType<int>()) {
        if (longPages.contains(page)) continue;
        expect(
          probe.continuedTitles[page],
          isNull,
          reason: 'fillers $fillers: page $page starts with the short dance',
        );
      }
    }
  });

  test('the dance PDF keeps each phrase heading with its first move', () async {
    final pagesSeen = <int>{};
    // A longer first note moves every later heading down the page a fraction
    // of a line at a time.
    for (var extra = 0; extra <= 480; extra += 4) {
      final probe = PdfLayoutProbe();
      await buildDancePdf(
        _dance('d1', 'Long Dance', noteWords: 40, firstNoteWords: extra),
        dialect: Dialect.canonical,
        authorNames: const ['Jane Caller'],
        formationLabel: 'Duple improper',
        statusLabel: 'Active',
        layoutProbe: probe,
      );
      pagesSeen.addAll(probe.lines.map((l) => l.page).whereType<int>());
      _expectHeadingsKeptWithMoves(probe, 'first note +$extra');
    }
    expect(pagesSeen, containsAll([1, 2]));
  });

  test('the dance PDF repeats the phrase a page begins part-way '
      'through', () async {
    var midPhrase = 0;
    for (var extra = 0; extra <= 480; extra += 4) {
      final probe = PdfLayoutProbe();
      await buildDancePdf(
        _dance('d1', 'Long Dance', noteWords: 40, firstNoteWords: extra),
        dialect: Dialect.canonical,
        authorNames: const ['Jane Caller'],
        formationLabel: 'Duple improper',
        statusLabel: 'Active',
        layoutProbe: probe,
      );
      midPhrase += _expectPhrasesContinued(probe, 'first note +$extra');
    }
    // Positive control: some length broke the table inside a phrase.
    expect(midPhrase, greaterThan(0));
  });

  group('cards close to a page tall still lay out', () {
    // Each of these once made `MultiPage` start page after page without
    // placing the block: a hang in a release build, where its page cap is an
    // assert.
    test('a first card with the Figures heading above it', () async {
      for (final fillers in [0, 40]) {
        for (var extra = 140; extra <= 240; extra += 2) {
          await _layOutProgram(fillers, [
            _dance('d1', 'Tall Dance', noteWords: 40, firstNoteWords: extra),
          ]);
        }
      }
    });

    test('a long card whose last two moves have long notes', () async {
      for (var words = 380; words <= 480; words += 20) {
        await _layOutProgram(0, [
          _dance('d0', 'Tiny Dance'),
          _dance('d1', 'Long Dance', noteWords: words),
        ]);
      }
    });
  });

  test('an alternate whose calling notes run over a page repeats its '
      'labelled title', () async {
    final long = _dance(
      'd1',
      'Long Dance',
      callingNotes: _words(3000, 'swing'),
    );
    final probe = await _layOutProgram(
      0,
      [long],
      alternates: {'d1'},
      withCards: true,
    );
    expect(probe.continuedTitles, isNotEmpty);
    expect(probe.continuedTitles.values.toSet(), {'Alternate: Long Dance'});
    // The figures ended on the first page: the calling notes belong to no
    // phrase.
    expect(probe.continuedPhrases, isEmpty);
  });

  group('calling notes that run over a page after a move part-way through a '
      'phrase repeat no phrase', () {
    // The last figure group is mid-phrase: in the set list, the last two of
    // seven moves (B1's second and B2's first) kept together; on the dance
    // card, B2's second move.
    test('set list PDF', () async {
      final probe = await _layOutProgram(0, [
        _dance(
          'd1',
          'Long Dance',
          moves: 7,
          callingNotes: _words(3000, 'swing'),
        ),
      ], withCards: true);
      // Positive control: the calling notes ran on, under the card's title.
      expect(probe.continuedTitles, isNotEmpty);
      expect(probe.continuedPhrases, isEmpty);
    });

    test('dance PDF', () async {
      final probe = PdfLayoutProbe();
      final pdf = await buildDancePdf(
        _dance('d1', 'Long Dance', callingNotes: _words(3000, 'swing')),
        dialect: Dialect.canonical,
        authorNames: const ['Jane Caller'],
        formationLabel: 'Duple improper',
        statusLabel: 'Active',
        layoutProbe: probe,
      );
      // Positive control: the figures ended on page 1, and the calling notes
      // ran on past it.
      expect({for (final l in probe.lines) l.page}, {1});
      expect(pdfPageCount(pdf), greaterThan(1));
      expect(probe.continuedPhrases, isEmpty);
    });
  });

  test('a short dance moves whole on Letter paper too', () async {
    final short = _dance('d1', 'Short Dance', noteWords: 6);
    final pagesSeen = <int>{};
    for (var fillers = 0; fillers <= sweep; fillers++) {
      final probe = await _layOutProgram(fillers, [
        short,
      ], pageFormat: PdfPageFormat.letter);
      final pages = {for (final l in _card(probe, 0)) l.page};
      expect(pages, hasLength(1), reason: 'fillers $fillers');
      pagesSeen.addAll(pages.whereType<int>());
    }
    expect(pagesSeen, containsAll([1, 2]));
  });

  test('measuring a card renders each figure once', () async {
    // A short card and a long one: both are measured before they are placed.
    final dances = [
      _dance('d1', 'Short Dance', noteWords: 6),
      _dance('d2', 'Long Dance', noteWords: 140),
    ];
    final spy = _CountingRenderer();
    final byId = {for (final d in dances) d.id: d};
    await buildProgramPdf(
      _program(0, dances),
      titleFor: (id) => byId[id]?.title,
      appendDances: [for (final d in dances) (dance: d, isAlternate: false)],
      renderer: spy,
    );
    expect(spy.summaries, 16);
  });

  group('appendix cards carry their set-list number (#3132, maintainer '
      'ruling 2026-12-19)', () {
    test('a card shows its slot number, and continues with it', () async {
      final short = _dance('d1', 'Short Dance', noteWords: 6);
      final long = _dance('d2', 'Long Dance', noteWords: 140);
      final probe = await _layOutProgram(4, [short, long]);
      final titles = [
        for (final l in probe.lines)
          if (l.kind == PdfProbeKind.cardTitle) l.text,
      ];
      expect(titles, ['5. Short Dance', '6. Long Dance']);
      expect(probe.continuedTitles.values.toSet(), {'6. Long Dance'});
    });

    test('a dance in two slots takes its first slot\'s number', () async {
      // Agent's call: the appendix prints a dance once, so it takes the
      // number of the first slot it fills.
      final short = _dance('d1', 'Short Dance', noteWords: 6);
      final other = _dance('d2', 'Other Dance', noteWords: 6);
      final probe = PdfLayoutProbe();
      final program = Program(
        id: 'p1',
        title: 'Friday Contra',
        slots: [
          ProgramSlot(id: 's0', position: 0, danceId: 'd2'),
          ProgramSlot(id: 's1', position: 1, text: 'Break'),
          ProgramSlot(id: 's2', position: 2, danceId: 'd1'),
          ProgramSlot(id: 's3', position: 3, danceId: 'd2'),
          ProgramSlot(id: 's4', position: 4, danceId: 'd1'),
        ],
        createdAt: _now,
        updatedAt: _now,
      );
      await buildProgramPdf(
        program,
        titleFor: (id) => {'d1': short, 'd2': other}[id]?.title,
        appendDances: [
          (dance: other, isAlternate: false),
          (dance: short, isAlternate: false),
        ],
        layoutProbe: probe,
      );
      final titles = [
        for (final l in probe.lines)
          if (l.kind == PdfProbeKind.cardTitle) l.text,
      ];
      // The break is not numbered: Other Dance is 1, Short Dance 2.
      expect(titles, ['1. Other Dance', '2. Short Dance']);
    });

    test('each card is labelled as the calling cards label it: by its first '
        'slot', () async {
      // Slots: a leading alternate (no dance above it), then 1. Main, an
      // alternate Late, 2. Other, and 3. Late again. Alternates are not
      // counted, so Other is 2, as on the set list. Late's first slot is an
      // alternate, so its card says so (as its calling card does), and the
      // leading alternate is marked too.
      final dances = {
        for (final (id, title) in [
          ('lead', 'Lead Dance'),
          ('main', 'Main Dance'),
          ('late', 'Late Dance'),
          ('other', 'Other Dance'),
        ])
          id: _dance(id, title, noteWords: 6),
      };
      final program = Program(
        id: 'p1',
        title: 'Friday Contra',
        slots: [
          ProgramSlot(id: 's0', position: 0, danceId: 'lead', isAlt: true),
          ProgramSlot(id: 's1', position: 1, danceId: 'main'),
          ProgramSlot(id: 's2', position: 2, danceId: 'late', isAlt: true),
          ProgramSlot(id: 's3', position: 3, danceId: 'other'),
          ProgramSlot(id: 's4', position: 4, danceId: 'late'),
        ],
        createdAt: _now,
        updatedAt: _now,
      );
      final probe = PdfLayoutProbe();
      await buildProgramPdf(
        program,
        titleFor: (id) => dances[id]?.title,
        // The entries the export menu appends.
        appendDances: orderedProgramExportDances(program, (id) => dances[id]),
        layoutProbe: probe,
      );
      final titles = [
        for (final l in probe.lines)
          if (l.kind == PdfProbeKind.cardTitle) l.text,
      ];
      expect(titles, [
        'Alternate: Lead Dance',
        '1. Main Dance',
        'Alternate: Late Dance',
        '2. Other Dance',
      ]);
    });

    test('an alternate keeps its label and takes no number', () async {
      final main = _dance('d1', 'Main Dance', noteWords: 6);
      final alt = _dance('d2', 'Alt Dance', noteWords: 6);
      final probe = await _layOutProgram(0, [main, alt], alternates: {'d2'});
      final titles = [
        for (final l in probe.lines)
          if (l.kind == PdfProbeKind.cardTitle) l.text,
      ];
      expect(titles, ['1. Main Dance', 'Alternate: Alt Dance']);
    });
  });
}
