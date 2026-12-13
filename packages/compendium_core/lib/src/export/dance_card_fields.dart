/// Pure field-gating logic for a dance card (issue #1434): which of the
/// share-fields picker's [DanceShareField] values turn each line on or off.
///
/// `DanceCardContent.build` is the single caller of these helpers; the text
/// card (`danceToPlainText`) and the PDF builders consume its result, so they
/// can't drift on which fields a selection emits, but for the text card's own
/// Type line, which `danceToPlainText` writes with the formation (#2602).
/// Figures are handled separately (unaffected by this parameter).
library;

import '../model/bar_count.dart';
import '../model/dance.dart';
import '../model/enums.dart';
import '../model/phrase_structure.dart';
import '../model/tunes_source.dart';
import 'dance_share_fields.dart';
import 'export_labels.dart';

/// The formation/level/mixer/status/phrase lines, gated by [fields] and in
/// the same order `danceToPlainText` emits them. Each caller wraps the
/// result in its own `pw.Text` widgets.
List<String> danceCardMetaLines(
  Dance dance, {
  required String formationLabel,
  String? levelLabel,
  required String statusLabel,
  required DanceExportLabels labels,
  required Set<DanceShareField> fields,
}) => [
  if (fields.contains(DanceShareField.formation) && _has(formationLabel))
    '${labels.labelled(labels.formation)}${formationLabel.trim()}',
  if (fields.contains(DanceShareField.level) && _has(levelLabel))
    '${labels.labelled(labels.level)}${levelLabel!.trim()}',
  if (fields.contains(DanceShareField.mixer) &&
      dance.mixer &&
      _has(labels.mixer))
    labels.mixer.trim(),
  // Mirrors the on-screen card / text export: only a non-active dance shows
  // a Status line.
  if (fields.contains(DanceShareField.status) &&
      dance.status != DanceStatus.active &&
      _has(statusLabel))
    '${labels.labelled(labels.status)}${statusLabel.trim()}',
  // A free-form square (ADR-007 §8.1) keeps a phrase structure it does not
  // use, so it prints none.
  if (fields.contains(DanceShareField.phraseStructure) &&
      !dance.isFreeForm &&
      _has(dance.phraseStructure.raw))
    '${labels.labelled(labels.phrase)}${phraseStructureText(dance.phraseStructure, labels, english: dance.form == DanceForm.ecd)}',
];

/// How a card prints [structure]. Named phrases (an English dance's A, B and
/// C, ADR-006 §9.2 point 8) read the way English callers write them: the
/// phrases in playing order, then each one's bars, so `A:2*4*2 + B:1*8*2`
/// prints `AAB (A 4 bars, B 8 bars)`. Bars use [DanceExportLabels.bars], as
/// a figure's count does, and the punctuation is the locale's
/// ([DanceExportLabels.namedPhrases], [DanceExportLabels.namedPhraseSeparator]),
/// so Japanese prints `AAB（A 4小節、B 8小節）`. Where the phrases differ in
/// beats to the bar, each one's bars say how many
/// ([DanceExportLabels.barsOfBeats]): `A:2*4*3 + B:1*8*2` prints
/// `AAB (A 4 bars of 3 beats, B 8 bars of 2 beats)`.
///
/// An [english] dance's structure that is not named prints in words too,
/// each run of phrases as [DanceExportLabels.phrasesOfBars], so the `4*8*3`
/// an import writes for a tune in triple time prints `4 phrases of 8 bars`
/// (pre-release audit finding A2-05). Any other structure prints as stored,
/// trimmed, so a contra card keeps The Caller's Box formula as it is; the
/// editor sets that text as rows (#2304) and the card still prints it.
String phraseStructureText(
  PhraseStructure structure,
  DanceExportLabels labels, {
  bool english = false,
}) {
  final mixed = structure.hasMixedMeter;
  String barsOf(int bars, int beatsPerBar) {
    final text = labels.bars('$bars', bars * 2);
    return mixed ? labels.barsOfBeats(text, beatsPerBar) : text;
  }

  final named = structure.namedPhrases;
  if (named == null) {
    if (!english) return structure.raw.trim();
    return structure.components
        .map(
          (c) => labels.phrasesOfBars(
            c.phraseCount,
            barsOf(c.bars, c.beatsPerBar),
          ),
        )
        .join(labels.namedPhraseSeparator);
  }
  final order = named.map((p) => p.name * p.plays).join();
  final bars = named
      .map((p) => '${p.name} ${barsOf(p.bars, p.beatsPerBar)}')
      .join(labels.namedPhraseSeparator);
  return labels.namedPhrases(order, bars);
}

/// [names] joined by [separator] for one line, or by `"; "` when a name
/// holds the separator's own mark, so two people stored family name first,
/// "Sharp, Cecil" and "Shaw, Pat", read as two, not four
/// (`Sharp, Cecil; Shaw, Pat`).
String joinPersonNames(Iterable<String> names, {String separator = ', '}) {
  final list = names.toList();
  final mark = separator.trim();
  final clashes = mark.isNotEmpty && list.any((n) => n.contains(mark));
  return list.join(clashes ? '; ' : separator);
}

/// Resolved, non-blank author names for the dance card, gated on
/// [DanceShareField.authors]. Returns the empty list when the field isn't
/// selected or every provided name is blank/empty.
List<String> danceCardAuthorNames(
  List<String> authorNames,
  Set<DanceShareField> fields,
) {
  if (!fields.contains(DanceShareField.authors)) return const [];
  return authorNames.map((n) => n.trim()).where((n) => n.isNotEmpty).toList();
}

/// The credit lines for the dance card, gated on [DanceShareField.authors]:
/// the authors with the year the dance was composed (`Pat Shaw (1951)`), then
/// the interpreters with the year of the interpretation
/// (`Interpreted by Cecil Sharp (1916)`). Each line leaves out the names or
/// the year when either is missing and is itself left out with neither, as on
/// the dance detail screen. Blank names are dropped.
List<String> danceCardCreditLines(
  Dance dance, {
  required List<String> authorNames,
  required List<String> interpreterNames,
  required DanceExportLabels labels,
  required Set<DanceShareField> fields,
}) {
  if (!fields.contains(DanceShareField.authors)) return const [];
  String names(List<String> raw) =>
      joinPersonNames(raw.map((n) => n.trim()).where((n) => n.isNotEmpty));
  final authors = names(authorNames);
  final composed = dance.composedOn?.year.toString();
  final interpreters = names(interpreterNames);
  final interpreted = dance.interpretedOn?.year.toString();
  return [
    ?switch ((authors.isEmpty, composed)) {
      (true, null) => null,
      (false, null) => authors,
      (true, final year?) => labels.composedYear(year),
      (false, final year?) => labels.authorsWithYear(authors, year),
    },
    ?switch ((interpreters.isEmpty, interpreted)) {
      (true, null) => null,
      (false, null) => labels.interpretedBy(interpreters),
      (true, final year?) => labels.interpretedYear(year),
      (false, final year?) => labels.interpretedByWithYear(interpreters, year),
    },
  ];
}

/// The tune-detail lines for the dance card, gated on
/// [DanceShareField.music]: the meter, key and tempo on one line
/// (`Meter: 6/8 · Key: G minor · Tempo: 112 BPM`, each part left out when
/// not given, and `Counted in 2` after the meter where the dance states a
/// beats per bar its meter does not, `danceBeatsPerBarToShow`), then the Barnes reference (`Barnes: BIII p. 92`). [render] is applied to the typed
/// meter and key, not to the labels, so the caller can pass the card's
/// discouraged-term rendering. The Barnes reference is printed as typed, as
/// the title is: it names a book and often a tune, whose name that rendering
/// would reword (the maintainer, decision sheet question 18).
List<String> danceCardMusicLines(
  Dance dance, {
  required DanceExportLabels labels,
  required Set<DanceShareField> fields,
  required String Function(String value) render,
}) {
  if (!fields.contains(DanceShareField.music)) return const [];
  final meter = dance.meter.trim();
  final key = dance.musicalKey.trim();
  final barnes = dance.barnesReference.trim();
  final tempo = dance.tempo;
  final countedIn = danceBeatsPerBarToShow(dance);
  final meterAndKey = [
    if (meter.isNotEmpty) labels.meter(render(meter)),
    if (countedIn != null) labels.countedIn(countedIn),
    if (key.isNotEmpty) labels.musicalKey(render(key)),
    if (tempo != null) labels.tempo(tempo),
  ];
  return [
    if (meterAndKey.isNotEmpty) meterAndKey.join(' · '),
    if (barnes.isNotEmpty) labels.barnes(barnes),
  ];
}

/// Resolved, non-blank tune names for the dance card, gated on
/// [DanceShareField.tunes]. Unreadable stored tunes
/// render as absent, same as an unreadable figures
/// list.
List<String> danceCardTuneNames(Dance dance, Set<DanceShareField> fields) {
  if (!fields.contains(DanceShareField.tunes)) return const [];
  final tuneList = switch (dance.tunesSource) {
    DecodedTunes(:final tunes) => tunes,
    UnreadableTunes() => const <String>[],
  };
  return tuneList.map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
}

/// Resolved, non-blank source-citation lines for the dance card, gated on
/// [DanceShareField.sources]. The caller resolves each citation (title,
/// author/year, page, number) to one display line, as it does for author names.
List<String> danceCardSourceLines(
  List<String> sourceLines,
  Set<DanceShareField> fields,
) {
  if (!fields.contains(DanceShareField.sources)) return const [];
  return sourceLines.map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
}

bool _has(String? value) => value != null && value.trim().isNotEmpty;
