import '../model/bar_timing.dart';
import '../dialect/canonicalize.dart' show canonicalizeText;
import '../dialect/dialect.dart' show Dialect;
import '../dialect/dialects_by_form.dart';
import '../model/enums.dart';
import '../model/figure.dart';
import '../model/figure_line.dart';
import '../model/formation.dart';
import '../model/phrase_structure.dart';
import '../model/step_marks.dart';
import '../model/tune_place.dart';
import '../storage/figure_reparse.dart';
import '../taxonomy/contra_taxonomy.dart' show contraTaxonomy;
import '../taxonomy/dance_formation_context.dart';
import '../taxonomy/figure_counterparts.dart';
import '../taxonomy/form_figures.dart';
import '../taxonomy/param_change_rules.dart' show canonicalBeatsFor;
import '../taxonomy/taxonomy.dart';
import '../taxonomy/taxonomy_registry.dart' show TaxonomyRegistry;
import 'beat_implied_balance.dart';
import 'borrowed_figure_reading.dart';
import 'callersbox_adapter.dart'
    show
        isTcbBodyTurn,
        readTcbBorrowedFigures,
        readTcbLineAfter,
        readTcbSteps,
        readTcbStoredLineAfter,
        readTcbWhileLine,
        withoutUnstatedWaveBalance;
import 'callersbox_figure_dialect.dart';
import 'callersbox_wave_balance.dart' show tcbFormsWave;
import 'contradb_figure_dialect.dart'
    show mentionsStarPromenade, parseContraDbFigureLine;
import 'ecd_bars.dart';
import 'while_container.dart' show forwardAndBackSide, parseMeanwhileSide;
import 'ecd_figure_parser.dart';
import 'figure_front_end_fan_out.dart';
import 'heading_lines.dart';
import 'free_text_entry.dart';
import 'learned_wordings.dart';
import 'square_name_reader.dart';
import 'structured_draft.dart' show customFigure;
import 'unread_sides.dart';
import '../taxonomy/user_figure_use.dart';

/// Upper bound on the length of stored custom text we will feed back through
/// the parser. Import-gap text is a single figure line (typically a few dozen
/// characters); anything beyond this is treated as malformed/hostile stored
/// data and left untouched rather than doing unbounded recognition work. The
/// stored text may have originated from an online import, so per OWASP we treat
/// it as untrusted even though it now lives locally.
const int maxReparseTextLength = 2000;

/// Re-runs the fan-out parser ([parseFigureLineFanOut]), after the Caller's
/// Box reading of a move with trailing facing or shape clauses
/// ([lineWithTrailingFacings]), over the stored text of
/// every [CustomOrigin.importGap] custom figure in [figures], upgrading any that
/// now map to a structured taxonomy move, or that the caller's [lessons] read.
/// In a Caller's Box dance ([source]) that import's own reader reads the line instead
/// ([_callersBoxLine]).
///
/// This is the local-first heart of issue #417: an import-gap custom only ever
/// existed because the parser could not map its source line at import time
/// (#398). Improved taxonomy/recognizers since then — and now the fan-out across
/// all three source front-ends (ContraDB > CallersBox > CallersCompanion) — can
/// structure some of those lines without the user deleting and re-importing
/// (which would lose their tags, ratings, notes, etc.).
///
/// Contract:
/// - A Caller's Box dance's line is read with that import's reader, so a dance
///   just imported from there has nothing to upgrade, and one imported earlier
///   gains what the import has learned since (the maintainer, 23 December 2026).
///   A line typed into such a dance is read so too: the stored text does not say
///   it was typed. One that import's own grammar reads as two figures, or a
///   balance it joins to the wave before or, where its codes don't all decode, to
///   the slide after, stays text, since a stored line cannot do either
///   *(agent's calls)*.
/// - Only figures with `isCustom && customOrigin == CustomOrigin.importGap` are
///   ever considered. [CustomOrigin.userEntered] customs and structured figures
///   pass through byte-identical — this is the whole point of the #398 flag.
/// - A figure that the caller's [lessons] read is replaced by the figures they
///   give, which can be several and move the ones after them (below).
/// - Any other figure is replaced, by one figure, ONLY when its re-parse yields a non-null, non-custom
///   figure of the dance's own form ([figureFitsForm] for [taxonomy]'s form):
///   a square's line is never upgraded to a contra call by the square
///   dance's own reading. The one exception is a figure borrowed from
///   another form (ADR-010 §4.4): a line the dance's own reading does not
///   read is read with its lending forms' grammars in turn, and replaced
///   when the first that reads the whole line reads it as that form's
///   figures, none of them shadowed in the dance ([readBorrowedFigures]):
///   `siding` in a contra dance becomes ECD's siding, and `California
///   twirl` in a square dance contra's. Squares lend a line only when
///   [readSquareCallName] reads it (ADR-010 §9): a square call's name, or
///   one of the two longer lines that reader reads.
/// - In a square dance, a line [readSquareCallName] reads (a square call's
///   name, or one of those two) is upgraded to that call (ADR-010 §9),
///   until squares have a grammar of their own (ADR-007 §9, phase 3); of
///   contra's grammar the
///   square dance's own reading keeps only what fits a square dance
///   (contra's stand still), and any other line goes to its lenders, contra
///   then English (ADR-010 §9, "Squares joining borrowing: the flip").
///   A call's name is read in the dance's dialect of [dialects] too.
///   If the re-parse still
///   degrades to custom (no confident match), the original figure is kept
///   unchanged (still import-gap). This makes the operation idempotent: a
///   second run finds nothing further to upgrade.
/// - Untrusted stored text is guarded before parsing (must be a non-empty
///   String no longer than [maxReparseTextLength]; beats coerced to a safe
///   non-negative int). [parseFigureLineFanOut] itself never throws on a line
///   it cannot read (parse-never-fails), so a malformed line degrades to custom
///   rather than crashing; an `Error` from a recognizer bug is rethrown while
///   assertions are on, which is a test run, not a release (#2998).
/// - A line naming a star promenade is read by the dance's [source] (#2891):
///   its stored text does not say whether its subject is ContraDB's center or
///   the dancer picked up (`who`), but the dance's provenance does. A ContraDB
///   dance's line is read as a ContraDB import reads it
///   ([parseContraDbFigureLine] with `fromContraDb`), and kept custom unless
///   that reading is one star promenade with no note, from a line that is not
///   a side ([_contraDbStarPromenadeLine]); a Caller's Box dance's as that
///   import reads it and a Caller's Companion dance's through the fan-out, which
///   both read the subject as `who`; any other source, or none, leaves it
///   custom.
/// - A trail buddy is read by the dance's [formation] (taxonomy v41, #2907;
///   [trailBuddyDancerSet]) in a Caller's Box dance alone: `trailBuddies` in
///   a four-face-four or three-face-three, `shadows` in any other formation
///   but `other`, where it stays custom. In any other dance, or with no
///   [formation], it stays custom: a Dance Organiser import reads it by
///   formation too, but records the same `manual` source as a dance made in
///   the app, so Re-check cannot tell its lines from typed ones. A line typed
///   into a Caller's Box dance before v41 and kept as an import gap is read
///   by the source's rule, since the stored text does not say it was typed. The
///   formation is the one the dance records now *(implementer's call;
///   rejected: reading only a four-face-four or three-face-three, which would
///   leave every pre-v41 duple import's trail buddy custom to spare the rare
///   dance whose source stated no formation, which import records as duple
///   improper and reads as none)*.
/// - When nothing changes the input list is returned unchanged (identity
///   preserved) so repository callers can cheaply skip the write.
///
/// An English line's leading bar range counts by the dance's stated
/// [beatsPerBar] (#2970), else by [meter], or, with neither stated, by
/// [phraseStructure]'s beats per bar ([ecdMeterForBars]). Where
/// [phraseStructure]'s phrases differ in beats per bar (#2303) the meter does
/// not count it: each range is counted from where its figure starts, each bar
/// as long as the phrase it falls in ([BarTiming.byPhrase]). A figure starts
/// where [TuneWalk] puts it after the figures before it, as re-read; a step of a
/// sequence where the steps before it end.
///
/// A line that re-reads as a sequence (a Caller's Box grand right and left or
/// weave the ring) is upgraded only where it is no longer than
/// [phraseStructure]'s phrase at the beat it starts; with no
/// [phraseStructure] it stays custom.
///
/// A line that re-reads as a meanwhile no side of which reads as a figure
/// stays the one custom it is.
///
/// A line, or a side, that a form's grammar does not read as stored is read by it
/// again in the role words of [dialects]' dialect for the dance's form, as a
/// spreadsheet import reads one, before the next form's is asked: the dance's
/// own, then each lender's. An import keeps an unread line in the words it was
/// given; the editor stores canonical ones.
///
/// [lessons], what the caller has taught the app about the dance's form
/// (ADR-015), are asked before all of that, as when a line is typed: a line they
/// read ([LearnedWordings.resolve]) becomes the figures they give it, which can
/// be several ([_readWithLessons]). They are for the caller's own lines, so not
/// for those of a dance from a published [source], which [externalId] still names
/// where the dance came in an app file *(author's call)*. They read a side of a
/// meanwhile that is still text too ([unreadSidesOf]), before and after the app's
/// own reading of the line, but not a step of a sequence or what is in a group
/// inside another, which the app asks nobody to explain *(author's call)*. A side
/// that the app reads is changed only in a line stored as one text, by a lesson that
/// corrects it.
///
/// With [justImported], for figures that an import has just read, nothing but the
/// lessons is asked. A line that the caller explained with its very count then has
/// the beats they gave it, as when it is typed; Re-check goes through dances they
/// aren't looking at, so there it keeps its own *(author's call)*.
///
/// [counterparts] is the shipped counterparts ([shippedCounterparts]) unless
/// a test gives others: which forms lend to the dance, in what order, and
/// which of their figures it shadows.
FigureReparseOutcome reparseImportGapFigures(
  List<Figure> figures, {
  Taxonomy? taxonomy,
  String? meter,
  PhraseStructure? phraseStructure,
  int? beatsPerBar,
  ProvenanceSource? source,
  String? externalId,
  FormationShape? formation,
  FigureCounterparts? counterparts,
  DialectsByForm? dialects,
  LearnedWordings? lessons,
  bool justImported = false,
  void Function(LearnedReading reading)? onLearned,
  OwnReadings? ownReadings,
}) {
  FigureReparseOutcome reparse() => _reparseImportGapFigures(
    figures,
    taxonomy: taxonomy,
    counterparts: counterparts,
    meter: meter,
    phraseStructure: phraseStructure,
    beatsPerBar: beatsPerBar,
    source: source,
    dialect: dialects?.forForm(taxonomy?.form ?? DanceForm.contra),
    lessons: hasCallersOwnLines(source, externalId: externalId)
        ? lessons
        : null,
    justImported: justImported,
    onLearned: onLearned,
    ownReadings: ownReadings ?? OwnReadings(),
  );
  return source == ProvenanceSource.callersbox && formation != null
      ? withDanceFormation(formation, reparse)
      : reparse();
}

/// [reparseImportGapFigures] reading each dance's stored text in its form's
/// dialect of [dialects] too, and with the lessons of [lessonsFor] its form, for
/// `DanceRepository`'s reparse methods. [onLearned] is told of each
/// line that the lessons read. With [ownReadings] the app's own readings are kept
/// for another reparser of the same lines too.
FigureReparser reparseImportGapFiguresIn(
  DialectsByForm dialects, {
  LearnedWordings Function(DanceForm form)? lessonsFor,
  bool justImported = false,
  void Function(LearnedReading reading)? onLearned,
  OwnReadings? ownReadings,
}) {
  final readings = ownReadings ?? OwnReadings();
  return (
    figures, {
    taxonomy,
    meter,
    phraseStructure,
    beatsPerBar,
    source,
    externalId,
    formation,
  }) => reparseImportGapFigures(
    figures,
    taxonomy: taxonomy,
    meter: meter,
    phraseStructure: phraseStructure,
    beatsPerBar: beatsPerBar,
    source: source,
    externalId: externalId,
    formation: formation,
    dialects: dialects,
    lessons: lessonsFor?.call(taxonomy?.form ?? DanceForm.contra),
    justImported: justImported,
    onLearned: onLearned,
    ownReadings: readings,
  );
}

/// What the app's own reader made of the lines of many dances, so that a line
/// that comes again, or a lesson's that many lines are like, isn't read again
/// (ADR-015). A line of another form, dialect or meter is another line.
///
/// It goes by none of the caller's lessons, so it can be kept while they change.
/// Nor by a dance's formation ([withDanceFormation]), which matters only to the
/// lines of The Caller's Box, and those are read without lessons.
class OwnReadings {
  /// Holds the readings of at most [limit] lines.
  OwnReadings({this.limit = 4000});

  final int limit;
  final Map<_ReadingAs, Map<(String, int), List<Figure>>> _readings = {};
  int _count = 0;

  /// The reading of [line]. [startBeat] makes a difference only with a [timing],
  /// where the bars of a dance aren't all as long.
  List<Figure> of(
    String line, {
    required Taxonomy? taxonomy,
    required Dialect? dialect,
    required String? meter,
    required BarTiming? timing,
    required int startBeat,
    required FigureCounterparts? counterparts,
  }) {
    if (_count >= limit) {
      _readings.clear();
      _count = 0;
    }
    final readings =
        _readings[(
              taxonomy: taxonomy,
              dialect: dialect,
              meter: meter,
              timing: timing,
              counterparts: counterparts,
            )] ??=
            {};
    return readings[(line, timing == null ? 0 : startBeat)] ??= () {
      _count++;
      return parseFreeTextFigureEntry(
        line,
        taxonomy: taxonomy,
        danceForm: (taxonomy ?? contraTaxonomy).form,
        dialect: dialect,
        meter: meter,
        timing: timing,
        startBeat: startBeat,
        counterparts: counterparts,
      );
    }();
  }
}

typedef _ReadingAs = ({
  Taxonomy? taxonomy,
  Dialect? dialect,
  String? meter,
  BarTiming? timing,
  FigureCounterparts? counterparts,
});

FigureReparseOutcome _reparseImportGapFigures(
  List<Figure> figures, {
  Taxonomy? taxonomy,
  String? meter,
  PhraseStructure? phraseStructure,
  int? beatsPerBar,
  ProvenanceSource? source,
  Dialect? dialect,
  FigureCounterparts? counterparts,
  LearnedWordings? lessons,
  required bool justImported,
  void Function(LearnedReading reading)? onLearned,
  required OwnReadings ownReadings,
}) {
  final borrowFor = taxonomy?.form;
  BarTiming? timing;
  if (phraseStructure != null) {
    if (phraseStructure.hasMixedMeter) {
      timing = BarTiming.byPhrase(phraseStructure);
    } else {
      meter = ecdMeterForBars(meter, phraseStructure, beatsPerBar: beatsPerBar);
    }
  }
  // One of [figures] each, or the several that a lesson makes of one.
  final rewritten = <Figure>[];
  var upgraded = 0;
  final lessonIds = <String>{};
  // Where the next figure starts, after the earlier ones as re-read.
  final walk = TuneWalk(phraseStructure);
  // The step before this one, as re-read: what a line follows is what was
  // danced, whatever heading or comment stands between.
  Figure? previous;
  void place(List<Figure> steps) {
    for (final step in steps) {
      walk.step(
        step.beats,
        phraseLabel: step.phraseLabel,
        uncounted: step.isUncounted,
      );
      rewritten.add(previous = step);
    }
  }

  for (var i = 0; i < figures.length; i++) {
    final figure = figures[i];
    // A heading, a comment or a diagram is no unread step (ADR-014 §3.1), so
    // it is never read as one, whatever origin it was stored with.
    if (!figure.isStep) {
      walk.line(endsPassage: figure.lineKind != FigureLineKind.diagram);
      rewritten.add(figure);
      continue;
    }
    final startBeat = walk
        .nextStart(
          phraseLabel: figure.phraseLabel,
          uncounted: figure.isUncounted,
        )
        .beat;
    final after = (
      previous: previous,
      next: figures.skip(i + 1).where((f) => f.isStep).firstOrNull,
    );
    List<Figure>? readLine(
      Figure figure,
      void Function(LearnedReading reading) onLearned,
    ) => lessons == null
        ? null
        : _readWithLessons(
            figure,
            lessons,
            taxonomy: taxonomy,
            counterparts: counterparts,
            meter: meter,
            timing: timing,
            phraseStructure: phraseStructure,
            dialect: dialect,
            startBeat: startBeat,
            justImported: justImported,
            ownReadings: ownReadings,
            onLearned: onLearned,
          );
    void learnedFrom(LearnedReading reading) {
      lessonIds.addAll(reading.lessonIds);
      onLearned?.call(reading);
    }

    // [group], a meanwhile, with the sides that lessons read, how many those are,
    // and which are to stay unread, as [_readWithLessons] says.
    ({Figure group, int count, Set<int> unread}) readSides(
      Figure group, {
      String? line,
    }) {
      final sides = <int, Figure>{};
      final unread = <int>{};
      for (final (:side, :line) in unreadSidesOf(group)) {
        LearnedReading? reading;
        final read = readLine(
          // What else the side has stays with it ([withSides]).
          customFigure(line, beats: 0, origin: CustomOrigin.importGap),
          (learned) => reading = learned,
        );
        if (read != null && read.isEmpty) unread.add(side);
        final figure = read == null
            ? null
            : figureOfSide(
                read,
                groupBeats: beatsOfSide(group, side),
                taxonomy: taxonomy ?? contraTaxonomy,
              );
        if (figure == null ||
            !_fitsPhrase(figure, phraseStructure, startBeat)) {
          continue;
        }
        sides[side] = figure;
        if (reading case final reading?) learnedFrom(reading);
      }
      return (
        group: sides.isEmpty ? group : withSides(group, sides, line: line),
        count: sides.length,
        unread: unread,
      );
    }

    final learned = readLine(figure, learnedFrom);
    if (learned != null && learned.isEmpty) {
      place([figure]);
      continue;
    }
    if (learned != null) {
      place(withMarksOfReplaced(learned, figure));
      upgraded++;
      continue;
    }
    final sides = readSides(figure);
    final result = justImported
        ? null
        : figure.isContainer
        ? _tryUpgradeContainer(
            sides.group,
            taxonomy,
            staysUnread: sides.unread,
            borrowFor: borrowFor,
            counterparts: counterparts,
            after: figure.isMeanwhile ? after : null,
            containerDepth: 1,
            meter: meter,
            timing: timing,
            phraseStructure: phraseStructure,
            source: source,
            dialect: dialect,
            startBeat: startBeat,
          )
        : _tryUpgradeLeaf(
            figure,
            taxonomy,
            borrowFor: borrowFor,
            counterparts: counterparts,
            after: after,
            meter: meter,
            timing: timing,
            phraseStructure: phraseStructure,
            source: source,
            dialect: dialect,
            startBeat: startBeat,
          );
    final read = result?.figure ?? sides.group;
    place([
      // A line that the app's own reader divides can leave a side to a lesson.
      (figure.isContainer
              ? read
              : readSides(read, line: _storedLine(figure)?.text).group)
          .withMarksOf(figure),
    ]);
    upgraded += sides.count + (result?.count ?? 0);
  }

  return FigureReparseOutcome(
    figures: upgraded == 0 ? figures : rewritten,
    upgradedCount: upgraded,
    lessonIds: lessonIds,
  );
}

/// Whether a dance from [source] has lines the caller wrote, or had in a file of
/// their own: their lessons are not for another's wording (ADR-015 §8, question
/// 2). A dance that came in an app file from a published source still says so in its
/// [externalId] (`GenericJsonAdapter.externalIdFor`). One that another caller wrote
/// counts *(author's call: nothing stored tells it from the caller's own)*.
bool hasCallersOwnLines(ProvenanceSource? source, {String? externalId}) =>
    switch (source) {
      ProvenanceSource.callersbox ||
      ProvenanceSource.contradb ||
      ProvenanceSource.publishedCollection => false,
      ProvenanceSource.json => !_publishedIds.any(
        (prefix) => externalId?.startsWith(prefix) ?? false,
      ),
      ProvenanceSource.manual ||
      ProvenanceSource.callersCompanion ||
      null => true,
    };

final List<String> _publishedIds = [
  for (final source in ProvenanceSource.values)
    if (source != ProvenanceSource.json && !hasCallersOwnLines(source))
      '${source.name}:',
];

/// The figures the caller's [lessons] make of the line that [figure] was kept
/// from, with what it has beside its line, or null where they don't read it. None
/// where it is to stay unread: the app's own reader would read it in a way that the
/// caller has corrected.
///
/// Null too where they make it another length than it has now: its beats are
/// part of what the caller said, whether in the line or in the editor. A lesson
/// that reads it with that count is taken, and with [justImported] one for the line
/// with that very count, whatever beats it gives.
List<Figure>? _readWithLessons(
  Figure figure,
  LearnedWordings lessons, {
  required Taxonomy? taxonomy,
  required FigureCounterparts? counterparts,
  required String? meter,
  required BarTiming? timing,
  required PhraseStructure? phraseStructure,
  required Dialect? dialect,
  required int startBeat,
  required bool justImported,
  required OwnReadings ownReadings,
  required void Function(LearnedReading reading) onLearned,
}) {
  if (lessons.readsNothing) return null;
  final stored = _storedLine(figure);
  if (stored == null) return null;
  final (:text, :beats) = stored;
  final own = taxonomy ?? contraTaxonomy;
  var staysUnread = false;
  ResolvedLine? read(String line, Dialect? dialect) {
    if (!lessons.mayRead(line, dialect: dialect)) return null;
    List<Figure> builtIn(String line) => ownReadings.of(
      line,
      taxonomy: taxonomy,
      dialect: dialect,
      meter: meter,
      timing: timing,
      startBeat: startBeat,
      counterparts: counterparts,
    );
    final (:figures, :learned) = lessons.resolve(
      line,
      dialect: dialect,
      builtIn: builtIn,
      barsOf: own.form != DanceForm.ecd
          ? null
          : (line) => ecdBarBeats(
              line,
              meter: meter,
              timing: timing,
              startBeat: startBeat,
            ),
    );
    // With a side still text, it is the line's reading where the caller corrected
    // another: nothing later has the text of that one.
    final correctsSide =
        learned != null &&
        learned.taughtSides.entries.any(
          (at) => at.value.any(
            (side) => !leavesLineUnread([
              ?builtIn(
                line,
              ).elementAtOrNull(at.key)?.subFigures.elementAtOrNull(side),
            ]),
          ),
        );
    if (leavesLineUnread(figures) && !correctsSide) {
      staysUnread |= !leavesLineUnread(builtIn(line));
      return null;
    }
    // Without a remark that the caller has chosen to keep, the app's own reader
    // may read the line too.
    if (learned == null && !leavesLineUnread(builtIn(line))) return null;
    var length = 0;
    for (final figure in figures) {
      if (!_fitsPhrase(figure, phraseStructure, startBeat + length)) {
        return null;
      }
      length += _lengthOf(own, figure);
    }
    final keepsBeats =
        beats == 0 ||
        length == beats ||
        justImported &&
            learned?.kind == LearnedReadingKind.exact &&
            lineHasCount(line, beats);
    return keepsBeats ? (figures: figures, learned: learned) : null;
  }

  // As stored, then in the words of the caller's dialect ([_tryUpgrade]), where
  // that makes a difference.
  for (final dialect in {
    null,
    if (dialect != null && canonicalizeText(text, dialect) != text) dialect,
  }) {
    final counted = lineWithCount(text, beats);
    final line =
        read(text, dialect) ??
        (counted != text ? read(counted, dialect) : null);
    if (line == null) continue;
    final (:figures, :learned) = line;
    if (learned != null) onLearned(learned);
    return [
      for (final (i, read) in figures.indexed)
        // The dance's count adds up what its figures say, so where the line had
        // beats each says its own.
        read.copyWith(
          params: beats == 0 || read.beats > 0
              ? null
              : {
                  ...read.params,
                  if (_lengthOf(own, read) case final length when length > 0)
                    'beats': length,
                },
          note: i == 0 ? _mergeNotes(figure.note, read.note) : read.note,
          walkthroughOverride: i == 0
              ? figure.walkthroughOverride
              : read.walkthroughOverride,
          progression:
              read.progression || figure.progression && i == figures.length - 1,
        ),
    ];
  }
  return staysUnread ? const [] : null;
}

/// How many beats [figure] lasts: its own, or its move's default.
int _lengthOf(Taxonomy taxonomy, Figure figure) => figure.beats > 0
    ? figure.beats
    : canonicalBeatsFor(taxonomy, figure.move, figure.params) ?? 0;

/// Whether [figure], read from one line, can stand in a dance at [startBeat]: a
/// sequence must fit the phrase it starts in, as the Caller's Box importer
/// requires and the editor will not hold a longer one. With no [phraseStructure]
/// it cannot be checked *(agent's call, 2026-12-11: the fail-safe; the app's
/// Re-check always passes the dance's own)*.
bool _fitsPhrase(
  Figure figure,
  PhraseStructure? phraseStructure,
  int startBeat,
) =>
    !figure.isSequence ||
    phraseStructure != null &&
        figure.beats <= phraseStructure.phraseBeatsAt(startBeat);

/// The line to ask the caller about for [figure], an entry of a dance's own list,
/// with the count it has: one that an import or free-text entry couldn't read
/// (ADR-015). Null for any other, and for one that reads as a heading
/// ([readsAsHeading]), which is no figure to choose.
String? unreadLineOf(Figure figure) {
  if (!figure.isStep || readsAsHeading(figure)) return null;
  final stored = _storedLine(figure);
  if (stored == null) return null;
  final (:text, :beats) = stored;
  return lineWithCount(text, beats);
}

/// The line that [figure] was kept from and the beats it has, 0 for none, where
/// it is one an import or free-text entry couldn't read; else null.
({String text, int beats})? _storedLine(Figure figure) {
  if (!figure.isCustom || figure.customOrigin != CustomOrigin.importGap) {
    return null;
  }
  // A use of a figure of your own (#1023) is never an import gap, whatever
  // its origin says: re-parsing its line would drop the reference.
  if (hasUserFigureReferenceKeys(figure)) return null;

  final rawText = figure.params['text'];
  if (rawText is! String) return null;
  // Reject an oversized raw string BEFORE trimming/copying it: `trim()` on a
  // multi-megabyte malformed value would already do the unbounded work we want
  // to avoid. Guard on the raw length first, then normalise.
  if (rawText.length > maxReparseTextLength) return null;
  final text = rawText.trim();
  if (text.isEmpty) return null;

  final rawBeats = figure.params['beats'];
  return (text: text, beats: rawBeats is int && rawBeats > 0 ? rawBeats : 0);
}

/// Recurses into any structural container, calling [_tryUpgrade] on each
/// leaf and itself on each legal other-kind child. If any descendant
/// upgrades, rebuilds the container preserving the container's [Figure.beats] —
/// the group total is the authoritative section-math count and must not be
/// replaced by child beats.
///
/// A replacement that would create same-kind or deeper nesting is **declined**
/// (left unchanged) rather than nested or flattened. Flattening would splice
/// children that share a different beat total into this container, silently
/// corrupting section maths.
///
/// [upgradedCount] in the returned record counts upgraded custom descendants,
/// consistent with the top-level counter semantics.
///
/// Returns `null` when [figure] is not a container, or when no child upgrades.
({Figure figure, int count})? _tryUpgradeContainer(
  Figure figure,
  Taxonomy? taxonomy, {
  Set<int> staysUnread = const {},
  DanceForm? borrowFor,
  FigureCounterparts? counterparts,
  _After? after,
  required int containerDepth,
  String? meter,
  BarTiming? timing,
  PhraseStructure? phraseStructure,
  ProvenanceSource? source,
  Dialect? dialect,
  int startBeat = 0,
}) {
  if (!figure.isContainer) return null;
  final children = figure.subFigures;
  // Halves of one figure stay as they are stored: read in the caller's dialect,
  // the second is a figure beside the one it is part of.
  var childDialect = figure.isMeanwhile && children.any(_isFirstHalf)
      ? null
      : dialect;
  List<Figure>? newChildren;
  var upgraded = 0;
  // A sequence's steps follow one another; a meanwhile's sides and a
  // modifier's parts all start with the container.
  var childStart = startBeat;
  for (var i = 0; i < children.length; i++) {
    final child = children[i];
    if (staysUnread.contains(i)) continue;
    final result = child.isContainer
        ? _tryUpgradeContainer(
            child,
            taxonomy,
            borrowFor: borrowFor,
            counterparts: counterparts,
            containerDepth: containerDepth + 1,
            meter: meter,
            timing: timing,
            phraseStructure: phraseStructure,
            source: source,
            dialect: childDialect,
            startBeat: childStart,
          )
        : _tryUpgradeLeaf(
            child,
            taxonomy,
            borrowFor: borrowFor,
            counterparts: counterparts,
            allowContainerReplacement: containerDepth < kMaxContainerDepth,
            // A side is upgraded in place: the container keeps its kind. A
            // stored meanwhile does not say whether it was a `||` line or a
            // `while` line (in any import or typed), and only the second becomes a
            // modifier on a fresh import (`whileModifierContainer`), so Re-check does
            // not rebuild one.
            side: !figure.isSequence,
            after: after,
            meter: meter,
            timing: timing,
            phraseStructure: phraseStructure,
            source: source,
            dialect: childDialect,
            startBeat: childStart,
          );
    final replacement = result?.figure;
    // A side of a meanwhile or a part of a modifier is not read on import
    // as a sequence of passes: a grand right and left or weave the ring
    // there stays custom (dance 1834, `Square through 4 (…) || Grand right
    // and left (…)`). Re-check keeps it so too, rather than give it a
    // sequence of the side's 0 beats that no even split checked. Other
    // sequences (an ECD line's bars, a side a lender reads as `set and turn
    // single`) are not affected.
    final declined =
        replacement == null ||
        (!figure.isSequence &&
            borrowFor != DanceForm.ecd &&
            isBorrowedFacing(replacement)) ||
        (replacement.isContainer &&
            (containerDepth >= kMaxContainerDepth ||
                !_isLegalContainerChild(figure, replacement) ||
                (!figure.isSequence && isPassListSequence(replacement))));
    // The next step starts where this one ends as it will be saved: a
    // replacement that is declined leaves the step as it was.
    if (figure.isSequence) {
      childStart += (declined ? child : replacement).beats;
    }
    if (declined) {
      if (i == 0 && figure.isMeanwhile && _isTitled(child)) childDialect = null;
      continue;
    }
    newChildren ??= List<Figure>.of(children);
    newChildren[i] = replacement;
    upgraded += result!.count;
  }
  if (newChildren == null) return null;
  return (
    // Use copyWith so every field the container may carry — walkthroughOverride,
    // customOrigin, assumedSubject, schemaVersion, and any future params — is
    // preserved by construction rather than by remembering to name it.
    // Only params['figures'] is replaced; beats lives at params['beats'] and
    // comes through the spread automatically.
    figure: figure.copyWith(
      params: {
        ...figure.params,
        'figures': List<Figure>.unmodifiable(newChildren),
      },
    ),
    count: upgraded,
  );
}

/// Whether [side] is the first half of a figure this app words with a `while` of
/// its own: `box circulate - leads cross while follows loop left`, or `follows
/// dance out while leads dance in to a long wave in the center`. A sheet in a
/// dialect's role words that an older version imported has the two halves as the
/// sides of a meanwhile.
bool _isFirstHalf(Figure side) {
  final text = side.isCustom ? side.params['text'] : null;
  return side.move == 'box_circulate' ||
      text is String && text.trimRight().endsWith(' dance out');
}

/// Whether [side], which does not read, is a titled sequence without its last
/// step, which this app words with a `while`: `Spin the top - partner allemande
/// right ½ and leads allemande left ¾ while follows orbit clockwise ¼`.
bool _isTitled(Figure side) {
  final text = side.isCustom ? side.params['text'] : null;
  return text is String && text.contains(' - ');
}

bool _isLegalContainerChild(Figure parent, Figure child) {
  if (!child.isContainer || child.move == parent.move) return false;
  return child.subFigures.every((grandchild) => !grandchild.isContainer);
}

({Figure figure, int count})? _tryUpgradeLeaf(
  Figure figure,
  Taxonomy? taxonomy, {
  DanceForm? borrowFor,
  FigureCounterparts? counterparts,
  bool allowContainerReplacement = true,
  bool side = false,
  _After? after,
  String? meter,
  BarTiming? timing,
  PhraseStructure? phraseStructure,
  ProvenanceSource? source,
  Dialect? dialect,
  int startBeat = 0,
}) {
  final replacement = _tryUpgrade(
    figure,
    taxonomy,
    borrowFor: borrowFor,
    counterparts: counterparts,
    side: side,
    after: after,
    meter: meter,
    timing: timing,
    phraseStructure: phraseStructure,
    source: source,
    dialect: dialect,
    startBeat: startBeat,
  );
  if (replacement == null ||
      (!allowContainerReplacement && replacement.isContainer)) {
    return null;
  }
  // A line read as a meanwhile or modifier can leave a side custom that the
  // reading of a stored side upgrades (a Caller's Companion `… star promenade …
  // while …` line, whose star promenade side the ContraDB front end in the
  // fan-out leaves custom, #2891). Read its sides now, so one run finds what
  // a second would. A side is upgraded only to a figure here, never to a
  // container, so no deeper nesting is built; a side that reads only as a
  // container (a borrowed English sequence, `women set and turn single`) is
  // left custom here and, where another side read, read by a second run, which
  // has room for it.
  final sides = replacement.isContainer
      ? _tryUpgradeContainer(
          replacement,
          taxonomy,
          // The sides of a `while` line are read as the line was: a half only
          // a lending form reads ("twos siding") is borrowed here, not left
          // for a second run (#3158).
          borrowFor: borrowFor,
          counterparts: counterparts,
          after: replacement.isMeanwhile ? after : null,
          containerDepth: kMaxContainerDepth,
          meter: meter,
          timing: timing,
          phraseStructure: phraseStructure,
          source: source,
          dialect: dialect,
          startBeat: startBeat,
        )
      : null;
  final read = sides?.figure ?? replacement;
  // A line of a contra dance that only says which way the dancers face stays
  // text, as an import leaves one it cannot fold into the figure above it (the
  // maintainer, 25 December 2026). A line typed as `Face down` is English's
  // face, since a figure was asked for there.
  if (borrowFor == DanceForm.contra && isBorrowedFacing(read)) {
    return null;
  }
  // A line no side of which reads as a figure stays the one line it is (the
  // maintainer, 23 December 2026): split, it is still only text, and it may
  // not be two groups at all (`"Tag the line": as couples, trade while facing
  // down; individually, turn alone`). A side that reads only as a sequence is
  // still text here and does not count: no line of the Caller's Box corpus has
  // one beside a side of text.
  if (read.isMeanwhile && read.subFigures.every((side) => side.isCustom)) {
    return null;
  }
  return (figure: read, count: 1);
}

/// Returns a structured replacement for [figure] if it is an import-gap custom
/// whose stored text now parses to a structured move, else `null` (leave as-is).
///
/// The line is read with [taxonomy]'s grammar first. With [borrowFor], the
/// form of the dance it is in, a line that grammar leaves unread is read
/// with each lending form's in turn, and taken when the first that reads the
/// whole line reads it as that form's figures, none shadowed in the dance
/// (ADR-010 §4.4, [readBorrowedFigures]).
Figure? _tryUpgrade(
  Figure figure,
  Taxonomy? taxonomy, {
  DanceForm? borrowFor,
  FigureCounterparts? counterparts,
  bool side = false,
  _After? after,
  String? meter,
  BarTiming? timing,
  PhraseStructure? phraseStructure,
  ProvenanceSource? source,
  Dialect? dialect,
  int startBeat = 0,
}) {
  final stored = _storedLine(figure);
  if (stored == null) return null;

  final line = splitForReparse(stored.text, stored.beats);
  if (line == null) return null;

  Figure? readLine(({String text, int beats}) line, Taxonomy? taxonomy) {
    final read = _upgradeFromLine(
      figure,
      line,
      taxonomy,
      side: side,
      after: after,
      meter: meter,
      timing: timing,
      phraseStructure: phraseStructure,
      source: source,
      startBeat: startBeat,
    );
    // A sequence made of a side has the side's own count, stored or stated in
    // its words, as an import gives it (the maintainer, 23 December 2026), not
    // the lender's default.
    return side && read != null && read.isSequence
        ? read.copyWith(params: {...read.params, 'beats': line.beats})
        : read;
  }

  // As stored, then in the words of the caller's dialect, as an import reads a
  // line.
  Figure? readWith(Taxonomy? taxonomy) {
    final read = readLine(line, taxonomy);
    if (read != null || dialect == null) return read;
    final text = canonicalizeText(line.text, dialect);
    return text == line.text
        ? null
        : readLine((text: text, beats: line.beats), taxonomy);
  }

  // A square call's name, read as free-text entry reads one (ADR-010 §9): the
  // note, the walkthrough and the progression mark the custom carries go with
  // it, as with any upgrade.
  Figure? squareCall({TaxonomyRegistry? registry}) {
    final call = readSquareCallName(
      line.text,
      beats: line.beats,
      dialect: dialect,
      registry: registry,
    );
    return call?.copyWith(
      note: _mergeNotes(figure.note, call.note),
      walkthroughOverride: figure.walkthroughOverride,
      progression: figure.progression || call.progression,
    );
  }

  // A square dance's line that is a square call's name is that call, until
  // squares have a grammar of their own (ADR-007 §9, phase 3).
  if (taxonomy?.form == DanceForm.square) {
    if (squareCall() case final call?) return call;
  }
  final own = readWith(taxonomy);
  if (own != null) return own;
  final callersBox = source == ProvenanceSource.callersbox;
  Figure? asRead(Figure? read) => read?.copyWith(
    note: _mergeNotes(figure.note, read.note),
    walkthroughOverride: figure.walkthroughOverride,
    progression: figure.progression,
  );
  // Another form's dance does not take contra's own figures as steps: its lenders'
  // figures must not be ones the dance has its own of (ADR-010 §4.4).
  Figure? steps() => callersBox && borrowFor == DanceForm.contra
      ? readTcbSteps(line.text, beats: line.beats, danceForm: borrowFor)
      : null;
  if (side && callersBox) {
    // As that import borrows a side: where it reads as one figure, or, in a
    // meanwhile that is a line of its own, as the steps of one sequence.
    final borrowed = readTcbBorrowedFigures(
      line.text,
      beats: line.beats,
      danceForm: borrowFor,
      counterparts: counterparts,
    );
    if (borrowed?.length == 1) return asRead(borrowed!.single);
    return after == null ? null : asRead(steps());
  }
  // A line contra reads as figures of their own (`Ones arch, twos dive; ones turn
  // alone`, dance 11456) is no sequence on import, and stays text here.
  if (callersBox &&
      leavesLineUnread(
        parseFigureLines(line.text, frontEnd: tcbFigureFrontEnd),
      )) {
    if (asRead(steps()) case final read?) return read;
  }
  final borrowed = readUnreadLine(
    borrowFor,
    line: line.text,
    counterparts: counterparts,
    (lender) {
      switch (lender.form) {
        case DanceForm.contra || DanceForm.ecd:
          if (callersBox &&
              lender.form == DanceForm.ecd &&
              isTcbBodyTurn(line.text)) {
            return null;
          }
          final read = readWith(lender);
          return read == null ? null : [read];
        // No square grammar yet (ADR-007 §9, phase 3): the line is read by
        // the square-call name reader, or not at all (ADR-010 §9).
        case DanceForm.square:
          final read = squareCall(
            registry: (counterparts ?? shippedCounterparts).registry,
          );
          return read == null ? null : [read];
      }
    },
  )?.single;
  if (borrowed != null || side || !callersBox) return borrowed;
  return asRead(
    readTcbWhileLine(line.text, beats: line.beats, danceForm: borrowFor),
  );
}

/// [figure]'s stored [line], read with [taxonomy]'s grammar alone, as its
/// structured replacement, or null when that grammar does not read it as a
/// figure of [taxonomy]'s form. See [_tryUpgrade].
Figure? _upgradeFromLine(
  Figure figure,
  ({String text, int beats}) line,
  Taxonomy? taxonomy, {
  required bool side,
  required _After? after,
  String? meter,
  BarTiming? timing,
  PhraseStructure? phraseStructure,
  ProvenanceSource? source,
  required int startBeat,
}) {
  // An English dance's line is read by the ECD grammar, never into a contra
  // move (ADR-006 §5.1, W6); a contra figure borrowed into it is read after
  // this, with contra's grammar ([_tryUpgrade]). It does not see the dance's
  // formation, so a ring's fraction ("circle half way") stays a note rather
  // than a guessed count of places. A leading bar range counts in bars of
  // [meter].
  if (taxonomy?.form == DanceForm.ecd) {
    final read = parseEcdFigureLine(
      line.text,
      beats: line.beats,
      progression: figure.progression,
      meter: meter,
      timing: timing,
      startBeat: startBeat,
    );
    if (read == null || read.isCustom) return null;
    return read.copyWith(
      note: _mergeNotes(figure.note, read.note),
      walkthroughOverride: figure.walkthroughOverride,
    );
  }
  // A star promenade's subject is read by the dance's source (#2891): the
  // stored text does not say whose wording it is, and ContraDB's subject names
  // the dancers in the center where The Caller's Box's and Caller's
  // Companion's name the dancer picked up (`who`), as the fan-out reads it.
  // A ContraDB line is read as its import reads it (the maintainer's ruling
  // on #2891, 2026-12-13, which retires #2789's acceptance criterion 5 for
  // the re-check). Any other source, or none, keeps the line custom (the
  // same ruling): CSV, JSON and published-collection text may be worded
  // either way, and from v26 to v40 the fan-out put ContraDB's center in
  // `who`.
  final starPromenade = mentionsStarPromenade(line.text);
  if (starPromenade && !_readsStarPromenadeSubject(source)) return null;

  final read = source == ProvenanceSource.callersbox
      ? _callersBoxLine(
          line,
          side: side,
          after: after,
          progression: figure.progression,
          taxonomy: taxonomy,
        )
      : starPromenade && source == ProvenanceSource.contradb
      ? _contraDbStarPromenadeLine(
          line.text,
          side: side,
          beats: line.beats,
          progression: figure.progression,
          taxonomy: taxonomy,
        )
      // Same rule as free-text entry: a saved import-gap custom whose line only
      // parses with a leftover move/`and back`/number note must stay custom, or
      // this upgrade would undo the demotion that made it one.
      : parseTypedFigureLine(
          line.text,
          beats: line.beats,
          progression: figure.progression,
          taxonomy: taxonomy,
          frontEnds: !side && _readsWaveBalance(after)
              ? typedFigureFrontEnds
              : figureFanOutFrontEnds,
        );
  // A side of a meanwhile, or a part of a modifier, reads a forward and back
  // as an import now reads that side ([forwardAndBackSide], #2808), so a
  // side stored before then as custom text is upgraded too.
  final parsed = side && (read == null || read.isCustom)
      ? forwardAndBackSide(line.text, taxonomy: taxonomy) ?? read
      : read;

  // Keep the original when the re-parse is empty or still custom: an import-gap
  // figure that re-parses to custom stays exactly as it was (idempotent).
  if (parsed == null || parsed.isCustom) return null;
  // Only the calls of [taxonomy]'s form, the dance's own or, for a line read
  // as borrowed figures, the lender's (Hudson, 24 November 2026): contra's
  // grammar reads a square's line into contra's calls, so until squares have
  // a grammar of their own a square dance's own reading leaves such a line
  // as it is, and [_tryUpgrade] passes it to the contra lender (one that is
  // a square call's name was read before this, by [_tryUpgrade]).
  if (taxonomy != null && !figureFitsForm(parsed, taxonomy.form)) return null;
  // A grand right and left or a weave the ring reads as a sequence.
  if (!_fitsPhrase(parsed, phraseStructure, startBeat)) return null;

  // Carry the authored per-figure walkthrough snippet across the upgrade: the
  // editor persists one for a custom figure, and an "upgrade" must not discard
  // user text. (A `wordingOverride` is never persisted on a custom, #1394, so
  // there is nothing of it to carry.)
  // The stored custom is a whole import line, so unless it is a `;` line its
  // beats are the figure's own and imply a box circulate's or square
  // through's balance as they do on import (#1975).
  return beatImpliedBalance(line.text, parsed).copyWith(
    note: _mergeNotes(figure.note, parsed.note),
    walkthroughOverride: figure.walkthroughOverride,
  );
}

/// Where a stored line stands: [previous] is the step before it or, for a
/// side of a meanwhile, before the meanwhile; null at the start of the dance.
/// [next] is the step after it, or after the meanwhile, as stored.
/// A line with no such place is a step of a sequence or a part of a modifier.
typedef _After = ({Figure? previous, Figure? next});

/// Whether a balance-wave line is read as a wave: not straight after a figure
/// that forms one, which would double the formation (#3023). A Caller's Box
/// dance's line is read by [_callersBoxLine] instead.
bool _readsWaveBalance(_After? after) {
  if (after == null) return false;
  final previous = after.previous;
  return previous == null || !tcbFormsWave(previous);
}

/// A Caller's Box dance's stored [line] read as that import reads it (the
/// maintainer, 23 December 2026): as a line of its own, or as a [side] of a
/// meanwhile, then as its passes over the lines together read one left as text
/// ([readTcbStoredLineAfter], [readTcbLineAfter]). Null where the import's own
/// grammar reads more than one figure in the line, which one stored figure
/// cannot become. Words in brackets that reader leaves out (`(W1 to M3, W2 to
/// M2, W3 to M1)`) are kept as a note ([withAsidesReadPast]): the stored text is
/// their only copy.
Figure? _callersBoxLine(
  ({String text, int beats}) line, {
  required bool side,
  required _After? after,
  required bool progression,
  Taxonomy? taxonomy,
}) {
  final figures = withAsidesReadPast(
    line.text,
    (text) => [
      ?_callersBoxFigure(
        (text: text, beats: line.beats),
        side: side,
        after: after,
        progression: progression,
        taxonomy: taxonomy,
      ),
    ],
    beats: line.beats,
    progression: progression,
  );
  return figures.length == 1 ? figures.single : null;
}

Figure? _callersBoxFigure(
  ({String text, int beats}) line, {
  required bool side,
  required _After? after,
  required bool progression,
  required Taxonomy? taxonomy,
}) {
  final Figure? read;
  if (side) {
    read = parseMeanwhileSide(
      line.text,
      taxonomy: taxonomy,
      scrub: null,
      frontEnd: tcbFigureFrontEnd,
    );
  } else {
    final figures = parseFigureLines(
      line.text,
      beats: line.beats,
      progression: progression,
      taxonomy: taxonomy,
      frontEnd: tcbFigureFrontEnd,
    );
    read = figures.length == 1 ? figures.single : null;
  }
  final figure = after == null || read == null || !read.isCustom
      ? read
      : side
      ? readTcbLineAfter(read, after.previous, side: true)
      : readTcbStoredLineAfter(read, after.previous, after.next);
  return figure == null ? null : withoutUnstatedWaveBalance(figure);
}

/// Combines the [original] custom figure's note with the newly structured
/// figure's recognizer [parsed] note so neither is silently dropped when a
/// figure is upgraded. Keeps the single note when only one is present (or they
/// are equal), and joins two distinct notes with `'; '` in a stable order
/// (original first) when both exist.
String? _mergeNotes(String? original, String? parsed) {
  if (original == null || original == parsed) return parsed;
  if (parsed == null) return original;
  return '$original; $parsed';
}

/// A ContraDB dance's star promenade line read as the ContraDB HTML import
/// reads it, or null unless that reading is one star promenade with nothing
/// left in its note, from a line that is not a side of a meanwhile or a
/// modifier (#2891).
///
/// A ContraDB dance's import-gap customs are not all ContraDB's HTML prose,
/// and only a whole line of ContraDB's own shape is safe to read its way:
/// - The JSON import stores a move it cannot map as the move name followed
///   by its values (`star promenade twos right 0.5 8`). The HTML grammar
///   cannot find that center: it reads the missing leading subject as
///   libfigure's omitted gentlespoons (`role1s`) and leaves the rest as a
///   note.
/// - Free-text entry stores a typed line it keeps custom as an import-gap
///   custom too: a whole line for a leftover tail (`and back`), which leaves
///   a note, or one which reads as a meanwhile; and a typed `A while B`
///   becomes a meanwhile whose star promenade side is stored as custom text
///   with no tail at all (`role2s star promenade right ½`), indistinguishable
///   from a ContraDB side. In the app's wording the subject is `who`.
///
/// So a side, a container (a `while` line), and a reading with a note all
/// stay custom. The cost: a real ContraDB `while` line or line with a tail
/// stays custom too, and a re-import structures it (the agent's call;
/// rejected: keeping the tail as a note and reading containers and sides, as
/// the import does, which gave typed lines and the JSON text a wrong center).
Figure? _contraDbStarPromenadeLine(
  String text, {
  required bool side,
  required int beats,
  required bool progression,
  required Taxonomy? taxonomy,
}) {
  if (side) return null;
  final read = parseContraDbFigureLine(
    text,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    fromContraDb: true,
  );
  if (read == null ||
      read.move != 'star_promenade' ||
      (read.note?.trim().isNotEmpty ?? false)) {
    return null;
  }
  return read;
}

/// Whether the re-check reads a star promenade line of a dance from [source]
/// (#2891): ContraDB's by its own reading, The Caller's Box's by that import's
/// reader and Caller's Companion's by the fan-out, which both put the dancer
/// picked up first.
bool _readsStarPromenadeSubject(ProvenanceSource? source) => switch (source) {
  ProvenanceSource.contradb ||
  ProvenanceSource.callersbox ||
  ProvenanceSource.callersCompanion => true,
  ProvenanceSource.manual ||
  ProvenanceSource.json ||
  ProvenanceSource.publishedCollection ||
  null => false,
};
