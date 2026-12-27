import 'package:collection/collection.dart';

import '../dialect/canonicalize.dart' show canonicalizeText;
import '../dialect/dialect.dart';
import '../dialect/renderer.dart';
import '../model/bar_count.dart';
import '../model/dance.dart';
import '../model/enums.dart' show DanceForm;
import '../model/figure.dart';
import '../model/figure_line.dart';
import '../imports/ecd_figure_parser.dart'
    show ecdRingDancers, foldEcdFacings, readEcdLineFigures;
import '../imports/figure_front_end_fan_out.dart' show parseFigureLinesFanOut;
import '../imports/figure_line_text.dart' show figureLineToText, stepLineLead;
import '../model/phrase_structure.dart';
import '../model/step_marks.dart';
import '../taxonomy/taxonomy_registry.dart';
import 'dance_card_content.dart';
import 'dance_share_fields.dart';
import 'export_labels.dart';

/// Renders a single [Dance] as a clean, human-readable plain-text card — the
/// single-dance analogue of [programToPlainText] and the shareable/copyable
/// companion to the dance-detail screen (`docs/design/ux.md` §2).
///
/// Like the program renderer this lives in `compendium_core` and is
/// intentionally **pure Dart** (no Flutter/intl): it can be unit-tested and is
/// reused by the app's share/copy path. It serialises a [DanceCardContent];
/// the PDF builders lay out the same [DanceCardContent], so the field gating
/// and the dialect rendering of the notes, walkthrough and tunes are computed
/// in one place.
///
/// Unlike a program set list, a dance card *is* dance-card territory, so the
/// figure table is rendered in full (unless [compactFigures] asks for the
/// set-list layout) and **dialect-aware** using the same core
/// APIs the detail and Perform screens use ([deriveSections] +
/// [FigureRenderer.renderSummary] for figures, [FigureRenderer.renderFreeText]
/// for calling notes). Using [FigureRenderer.renderSummary] (not the terse
/// [FigureRenderer.render]) is what keeps the export at parity with the screen:
/// it surfaces the ContraDB secondary modifiers the terse form omits — balance
/// prefixes, down/up-the-hall and zig-zag enders, and long-lines direction — so
/// role/move terms *and* modifiers match the on-screen output for the chosen
/// [dialect].
///
/// The caller resolves and passes in the display strings that the app owns:
/// - [authorNames] are the already-resolved choreographer *names* (privacy
///   precedent, ROADMAP 4b.4: a shared export must never carry a Choreographer
///   record, so private contact fields like email/location have no path in —
///   this renderer only ever sees names).
/// - [interpreterNames] are the already-resolved names of the people who
///   interpreted the dance, under the same contract; they print with the
///   authors, under [DanceShareField.authors], and never choose the dialect.
/// - [formationLabel], [levelLabel] and [statusLabel] are the app's
///   human-readable facet labels; [levelLabel] is `null` when unspecified and
///   the Level line is omitted. The Status line is omitted for an active dance.
///
/// [renderer] supplies the dialect rendering engine; when omitted a default
/// `FigureRenderer` over `TaxonomyRegistry.anyForm` is used, as the app
/// wires it.
///
/// [sourceLines] are the already-resolved published-source citation lines (one
/// per citation, built by the app from its localized strings); they appear
/// only when [DanceShareField.sources] is in [fields].
///
/// [compactFigures] selects the set-list figure layout: no beat or bar
/// counts, and each phrase label on a line of its own above the figures that
/// start in that phrase. Nothing relies on aligned spacing, so the layout survives a
/// proportional font. The single-dance card
/// and the dances CSV keep the default layout, which labels and times every
/// figure. See [danceCardFigureLines].
///
/// [fields] selects which non-figures fields appear (issue #1434); figures
/// are controlled separately (unaffected by this parameter). Defaults to
/// [DanceShareField.allExceptTunes]: every block this renderer emitted
/// before the picker existed, plus the meter, key and Barnes lines; tunes,
/// the hook and sources stay off until explicitly selected.
///
/// Layout:
/// ```
/// <TITLE>
/// <author, author> (<composed year>)
/// Interpreted by <interpreter, interpreter> (<interpreted year>)
/// Type: <form>
/// Formation: <formationLabel>
/// Level: <levelLabel>
/// Mixer
/// Status: <statusLabel>
/// Phrase: <phrase structure, see phraseStructureText>
/// Meter: <meter> · Counted in <beats> · Key: <key> · Tempo: <tempo> BPM
/// Barnes: <Barnes reference>
/// Hook: <hook>
///
/// Figures:
/// A1  <rendered figure> (16 beats) ¶
///     <optional per-figure note, each of its lines indented>
/// ...
///
/// With [compactFigures]:
/// Figures:
/// A1
/// <rendered figure> ¶
/// <figure starting in the same phrase>
///     <optional per-figure note>
/// A2
/// ...
///
/// Calling notes:
/// <rendered notes>
///
/// Walkthrough:
/// <rendered walkthrough>
///
/// Tunes:
/// <tune, tune, ...>
///
/// Sources:
/// <one resolved citation per line>
/// ```
/// An import of this text reads it by these labels and indents
/// ([readTextDocument]), so a change here needs one there.
///
/// Above, below or between the figures, a heading reads `— Part 2 —`, a comment
/// `» All home`, and a diagram has its rows marked ([figureLineToText]).
///
/// Absent parts are omitted. A dance with no figures renders the header (and
/// notes, if any) only.
String danceToPlainText(
  Dance dance, {
  required Dialect dialect,
  required List<String> authorNames,
  List<String> interpreterNames = const [],
  required String formationLabel,
  String? levelLabel,
  required String statusLabel,
  FigureRenderer? renderer,
  DanceExportLabels labels = const DanceExportLabels(),
  bool canonicalizeDiscouragedTerms = false,
  Set<DanceShareField> fields = DanceShareField.allExceptTunes,
  List<String> sourceLines = const [],
  bool compactFigures = false,
}) {
  final fig = renderer ?? FigureRenderer(shippedTaxonomies.anyForm);
  final content = DanceCardContent.build(
    dance,
    dialect: dialect,
    authorNames: authorNames,
    interpreterNames: interpreterNames,
    formationLabel: formationLabel,
    levelLabel: levelLabel,
    statusLabel: statusLabel,
    renderer: fig,
    labels: labels,
    canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
    fields: fields,
    sourceLines: sourceLines,
  );
  final lines = <String>[];

  lines.add(content.title);

  lines.addAll(content.creditLines);
  // The dance's type, with its formation, so a notes-document import of this
  // text knows an English dance or a square from a contra (#2602).
  if (fields.contains(DanceShareField.formation)) {
    lines.add('${labels.labelled(labels.form)}${labels.formName(dance.form)}');
  }
  lines.addAll(content.metaLines);
  lines.addAll(content.musicLines);

  if (content.hook case final hook?) {
    lines.add('${labels.labelled(labels.hook)}$hook');
  }

  if (content.figures.isNotEmpty) {
    lines.add('');
    lines.add(labels.heading(labels.figures));
    lines.addAll(
      danceCardFigureLines(
        dance,
        content,
        renderer: fig,
        labels: labels,
        canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
        compact: compactFigures,
      ),
    );
  }

  if (content.callingNotes case final notes?) {
    lines.add('');
    lines.add(labels.heading(labels.callingNotes));
    lines.add(notes);
  }

  if (content.walkthrough case final walkthrough?) {
    lines.add('');
    lines.add(labels.heading(labels.walkthrough));
    lines.add(walkthrough);
  }

  if (content.tuneNames.isNotEmpty) {
    lines.add('');
    lines.add(labels.heading(labels.tunes));
    lines.add(content.tuneNames.join(', '));
  }

  if (content.sourceLines.isNotEmpty) {
    lines.add('');
    lines.add(labels.heading(labels.sources));
    lines.addAll(content.sourceLines);
  }

  return lines.join('\n');
}

/// A line break of any style, each of which the importers end a line at.
final RegExp _lineBreak = RegExp('\r\n|[\n\r\u2028\u2029\u0085]');

/// The figures an import reads in [text], a line of this export holding
/// [beats]: [dance]'s form's reader ([readEcdLineFigures] for an English dance,
/// the fan-out for any other), and again in [dialect]'s role words when the line
/// does not read as written (`follows chain` in Leads/Follows).
List<Figure> _readBack(String text, int beats, Dialect dialect, Dance dance) {
  List<Figure> parse(String text) => dance.form == DanceForm.ecd
      ? readEcdLineFigures(
          text,
          beats: beats,
          ringDancers: ecdRingDancers(
            dance.formation.shape,
            detail: dance.formation.detail,
          ),
          meter: dance.meter,
        )
      : parseFigureLinesFanOut(
          text,
          beats: beats,
          laterClausesShareLineCount: true,
        );
  final read = parse(text);
  if (!read.any((f) => f.isCustom)) return read;
  final again = parse(canonicalizeText(text, dialect));
  return again.any((f) => f.isCustom) ? read : again;
}

/// Whether [texts] joined with `; ` read back ([_readBack], the first figure's
/// count shared) as [figures]' moves, one figure each and none unrecognized (in
/// an English dance, a stored facing counts as part of the figure before it, as
/// the reader takes it: [foldEcdFacings]). A figure whose text holds a
/// comma or a dash (a hey's `… - rights in center`, a mad robin's `…, role1s
/// in front`) can read alone but not beside another, and a custom figure's
/// text reads back as a custom, so those keep a line of their own.
bool _readsBackJoined(
  List<Figure> figures,
  List<String> texts,
  Dialect dialect,
  Dance dance,
) {
  final read = _readBack(texts.join('; '), figures.first.beats, dialect, dance);
  // An earlier build stored `fall back; face down` as a fall back and a `face`
  // figure sharing its count. The pair stays on one line.
  final stored = dance.form == DanceForm.ecd
      ? foldEcdFacings(figures, texts)
      : figures;
  if (read.length != stored.length || read.any((f) => f.isCustom)) {
    return false;
  }
  String id(String move) => shippedTaxonomies.anyForm.resolve(move)?.id ?? move;
  for (final (i, f) in stored.indexed) {
    if (id(read[i].move) != id(f.move)) return false;
  }
  return true;
}

/// [text], the line [render] writes for [figure], with the count of each side of
/// a meanwhile that differs from the group's after that side: `larks allemande
/// left (4) while robins orbit`. The number stands alone, since a sheet reads a
/// side's count in no other language of the app. [text] itself in an English
/// dance, whose reader takes no side's count, and where contra's grammar does
/// not read each count on its side ([_readBack]).
String _withSideCounts(
  Figure figure,
  String text,
  String Function(Figure figure) render,
  Dialect dialect,
  Dance dance,
) {
  if (!figure.isMeanwhile || dance.form == DanceForm.ecd) return text;
  final counts = [
    for (final side in figure.subFigures)
      side.beats == figure.beats ? 0 : side.beats,
  ];
  if (counts.every((count) => count == 0)) return text;
  // The renderer writes a side's note in one pair of brackets.
  Figure counted(Figure side, int count) {
    final note = side.note?.trim() ?? '';
    return side.copyWith(note: note.isEmpty ? '$count' : '$note) ($count');
  }

  final written = render(
    figure.copyWith(
      params: {
        ...figure.params,
        'figures': List<Figure>.unmodifiable([
          for (final (i, side) in figure.subFigures.indexed)
            counts[i] == 0 ? side : counted(side, counts[i]),
        ]),
      },
    ),
  );
  final read = _readBack(written, figure.beats, dialect, dance);
  final back =
      read.length == 1 &&
      const ListEquality<int>().equals([
        for (final side in read.single.subFigures) side.beats,
      ], counts);
  return back ? written : text;
}

/// The figure lines of [dance]'s card: by default one per step with its
/// phrase label (none for a free-form dance), beat or bar count and
/// progression mark, each followed by its indented note when it
/// has one.
///
/// A figure that stores a count of 0 (the later clause of a `;` line, which
/// shares that line's count, #2602) is written on the line of the figure
/// before it, `Partner swing; cast down (8 beats)`, as its source wrote it, so
/// an import reads it back sharing that count rather than taking its move's
/// default. It stays on a line of its own after a figure with a note or a
/// progression mark (the note or mark would read back as the later figure's),
/// after one that stores no count, when it would be a free-form dance's only
/// line (an unlabelled one-line cell a spreadsheet import splits at its
/// `;`s), or when the joined line would not read back as
/// those figures, compared as [_readsBackJoined] does. They are worded in [content]'s dialect, exactly as
/// [danceToPlainText] words them: that renderer writes these lines under its
/// Figures heading, and the dances CSV export (#2332) writes them in its Figures
/// cell, so the two cannot drift.
///
/// With [compact] (the set-list layout, [danceToPlainText]'s
/// `compactFigures`) the beat and bar counts are left off, and each phrase label gets
/// a line of its own, written once above the figures that start in that
/// phrase, and again wherever [phraseHeadings] has it.
///
/// A heading, a comment or a diagram is written with no label and no count, as
/// [figureLineToText] writes one, in both layouts, and an import reads it back
/// as what it was (ADR-014 §7).
///
/// With [mixedMeterInBeats] (the dances CSV export) an English dance whose
/// phrases differ in meter counts its figures in beats rather than in each
/// phrase's own bars: the sheet holds no phrase structure, so an import could
/// read its bars only by the one meter its row states, and get the others
/// wrong (#2602).
///
/// [content] must be built from [dance] with the same [renderer] and
/// [canonicalizeDiscouragedTerms]. Empty when the dance has no readable
/// figures.
List<String> danceCardFigureLines(
  Dance dance,
  DanceCardContent content, {
  required FigureRenderer renderer,
  DanceExportLabels labels = const DanceExportLabels(),
  bool canonicalizeDiscouragedTerms = false,
  bool compact = false,
  bool mixedMeterInBeats = false,
}) {
  if (content.figures.isEmpty) return const [];
  final cardDialect = content.dialect;
  final lines = <String>[];
  final sectioned = deriveSections(
    content.figures,
    dance.phraseStructure,
    freeForm: dance.isFreeForm,
  );
  final timing = mixedMeterInBeats && dance.phraseStructure.hasMixedMeter
      ? null
      : barTimingForDance(dance);
  String render(Figure figure) => canonicalizeDiscouragedTerms
      ? renderer.renderSummaryWithCanonicalDiscouragedTerms(figure, cardDialect)
      : renderer.renderSummary(figure, cardDialect);
  String words(String text) => canonicalizeDiscouragedTerms
      ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(text, cardDialect)
      : renderer.renderFreeText(text, cardDialect);
  // Each line's figures: the first, then any that share its count. A heading, a
  // comment or a diagram is a group of its own, and has no text here.
  final groups = <List<({SectionedFigure sf, String text})>>[];
  for (final sf in sectioned) {
    if (!sf.figure.isStep) {
      groups.add([(sf: sf, text: '')]);
      continue;
    }
    var text = render(sf.figure);
    if (!compact) {
      text = _withSideCounts(sf.figure, text, render, cardDialect, dance);
    }
    final group = groups.isEmpty ? null : groups.last;
    final previous = group?.last;
    final shares =
        previous != null &&
        previous.sf.figure.isStep &&
        sf.figure.params['beats'] == 0 &&
        // A line's marks are read as all its figures', and its label as the
        // first one's.
        sf.figure.isUncounted == previous.sf.figure.isUncounted &&
        sf.figure.phraseLabel == null &&
        // A line of a figure with no stored count reads back with none, as
        // its two lines would; joined, it would only read `(0 beats)`.
        (group!.first.sf.figure.params['beats'] as int? ?? 0) > 0 &&
        !previous.sf.figure.progression &&
        (previous.sf.figure.note?.trim() ?? '').isEmpty &&
        _readsBackJoined(
          [...group.map((g) => g.sf.figure), sf.figure],
          [...group.map((g) => g.text), text],
          cardDialect,
          dance,
        );
    if (shares) {
      group.add((sf: sf, text: text));
    } else {
      groups.add([(sf: sf, text: text)]);
    }
  }
  // A free-form dance's lines carry no phrase label, so a joined line that is
  // its only line would be one cell a spreadsheet import splits at its `;`s,
  // and the count would land on the last figure: it stays one line a figure.
  // Among other lines, a cell with line breaks reads a joined one back.
  // A note after it puts the cell on two lines, which reads the line whole.
  if (dance.isFreeForm &&
      groups.length == 1 &&
      groups.single.length > 1 &&
      (groups.single.last.sf.figure.note?.trim() ?? '').isEmpty) {
    final only = groups.single;
    groups
      ..clear()
      ..addAll([
        for (final g in only) [g],
      ]);
  }
  final headings = phraseHeadings([for (final group in groups) group.first.sf]);
  for (final (i, group) in groups.indexed) {
    final sf = group.first.sf;
    if (!sf.figure.isStep) {
      lines.addAll(figureLineToText(sf.figure, words: words));
      continue;
    }
    final last = group.last.sf.figure;
    final text = group.map((g) => g.text).join('; ');
    final marker = last.progression ? ' ¶' : '';
    // A free-form dance's figures have no phrase label to lead with.
    if (compact) {
      // The compact layout heads each phrase with its label on a line of its
      // own; no column alignment, which a proportional font would not keep.
      if (headings[i] case final label?) lines.add(label);
      lines.add('$text$marker');
    } else {
      final lead = stepLineLead(sf.label, authors: sf.hasAuthorsLabel);
      // The figures after the first store 0, so the line's count is its own.
      final count = labels.count(sf.figure.beats, timing, sf.startBeat);
      final beatsLabel = sf.figure.isUncounted
          ? labels.notCounted(count)
          : count;
      lines.add('$lead$text ($beatsLabel)$marker');
    }
    // Each of its lines is indented, or an import takes the next for a step.
    for (final row in words(last.note ?? '').split(_lineBreak)) {
      if (row.trim().isNotEmpty) lines.add('    ${row.trim()}');
    }
  }
  return lines;
}
