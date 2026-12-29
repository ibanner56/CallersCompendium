/// Reading The Caller's Box through `compendium_core`'s import adapter
/// (`docs/architecture.md` §9, `docs/implementation.md` §10).
///
/// This is the compiler's **second** input boundary. [parseDance] reads the
/// dance-record shape the app already stores; this file reads a foreign corpus
/// by handing it to core's [core.CallersBoxAdapter] and translating the
/// [core.Dance] that comes back. Nothing here re-implements a dialect: the
/// prose-to-figure work belongs upstream and stays there, and the only thing
/// this file owns is the translation between two structured models.
///
/// It lives in `lib/` rather than `tool/` because two callers need it — the
/// integration test in `test/io/`, and `bin/callersbox_harness.dart` — and a
/// library is the only placement that lets both import it as a package.
library;

import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:meta/meta.dart';

import '../domain/formation_type.dart';
import '../engine/compile_result.dart';
import '../engine/compiler.dart';
import '../engine/result.dart';
import '../ops/diagnostics.dart';
import '../ops/operation.dart'
    show swinglineStaplerFacing, withSwinglineStapler, withoutWholeDanceRetries;
import '../ops/params.dart'
    show FaceDirection, neighbourCountShift, withNeighboursCountedAfterOpening;
import 'dance_json.dart';

/// What became of one dance, from payload to verdict.
///
/// In [adapterFailed], [empty], [unstructured] and [unsupported] the compiler
/// never ran, and they are kept apart because they blame different things:
/// [adapterFailed] blames the payload, [empty] and [unstructured] blame the
/// source's coverage of the dance, and [unsupported] blames this compiler.
/// Collapsing them would make a coverage number unreadable — a corpus that is
/// 30% unstructured and one that is 30% unsupported call for opposite work.
/// In [noProgression] it never ran either, and that blames nothing: the dance
/// is left out by decision.
enum DanceOutcome {
  /// Ran, and landed where the dance claimed it would.
  compiled,

  /// Ran to the end, but the set landed somewhere else.
  mismatch,

  /// A figure refused to run.
  figureRefused,

  /// The compiler **threw**, which it is never supposed to do.
  ///
  /// Always a defect in this package, never a fact about the dance: a figure
  /// that cannot run is required to return an [OpError], so an exception
  /// escaping [compile] means an operation built a formation it should have
  /// refused to build. Caught here only so that one bad dance cannot end a
  /// corpus sweep, and kept as its own outcome so that catching it does not
  /// quietly bury it among the legitimate refusals.
  crashed,

  /// The record could not be read: a move this compiler does not implement, a
  /// progression tier it does not model, a non-contra form.
  unsupported,

  /// The record says the dance does not progress (Caller's Box writes its
  /// progression as `None`).
  ///
  /// Dropped, not checked *(user-ruled 2026-12-22: "just drop a dance that
  /// doesn't progress")*: what the compiler checks is that a dance ends
  /// progressed, and this one's record says it does not. That puts it outside
  /// [DanceRun.inScope] *(user-ruled the same day: of the options put,
  /// "Change the harness so they are out of scope")*.
  ///
  /// Giving it an outcome of its own, not a deferral, is the agent's call:
  /// nothing about it is waiting to be built. So is where it is counted. A
  /// record stopped before it is parsed keeps the outcome it had: one with
  /// no figures is still [empty], one with a figure left as free text or a
  /// promenade the import could not place is still [unstructured], and a
  /// Caller's Box record on a slight diagonal is still deferred there. Any
  /// other record that says it does not progress is counted here, before it
  /// is parsed, where it used to be refused (for its progression, or first
  /// for its form if it is not a contra dance); that includes one naming a
  /// move this compiler defers, which building the move would not bring into
  /// scope.
  noProgression,

  /// The adapter left at least one figure as free text, or structured one
  /// with less than the line said.
  ///
  /// Never compiled, by standing rule: a `custom` figure has no semantics, so
  /// running the dance around it would produce a confident answer about
  /// choreography nobody described. *(User-ruled.)* The same holds for a
  /// Caller's Box promenade that imports with no `where`: the line named a
  /// whole-set, counter-rotating, around-a-dancer or mixer promenade, and the
  /// import kept only the rotation. A line that does not import cleanly is the
  /// import pipeline's problem, not this compiler's. *(User-ruled
  /// 2026-11-22.)*
  unstructured,

  /// The adapter produced no figures at all.
  ///
  /// Usually a permission tier below `full`, where the source withholds the
  /// choreography. Distinct from [unstructured] because there is nothing to
  /// implement here — the dance was never in the payload.
  empty,

  /// The payload could not be read as a Caller's Box record at all.
  adapterFailed,
}

/// One dance's trip through the pipeline, with everything worth reporting.
class DanceRun {
  const DanceRun({
    required this.title,
    required this.outcome,
    required this.sourceId,
    required this.label,
    this.detail,
    this.warnings = const [],
    this.moves = const {},
    this.totalFigures = 0,
    this.customFigures = 0,
    this.blockedByDeferral = false,
    this.assumedProgressionAt,
    this.stoppedAt,
  });

  final String title;
  final DanceOutcome outcome;

  /// The source's own id (TCB's `ID`), when the payload carried one.
  final String? sourceId;

  /// Where the payload came from — a file path, or a caller-supplied name.
  final String label;

  /// Why, for the outcomes that have a reason: the parse error, the refusing
  /// figure, or the adapter's complaint.
  final String? detail;

  /// Import warnings and compile warnings, in that order.
  final List<Warning> warnings;

  /// The move ids the source named, before alias resolution.
  ///
  /// Deliberately the *source* vocabulary rather than the resolved one, because
  /// this is the set a coverage question is asked about: `see_saw` appearing in
  /// a corpus is a fact about the corpus, and that it resolves to `do_si_do`
  /// is a fact about this compiler.
  final Set<String> moves;

  /// How many figures the source wrote, counted by `compendium_core` over
  /// its top-level lines: a `sequence` container counts once here, though it
  /// is danced as its children (see [dancedFigures]).
  final int totalFigures;
  final int customFigures;

  /// Whether this dance was stopped by something **deliberately deferred**
  /// rather than by a gap in the model.
  ///
  /// True for a move this compiler has not implemented, a vocabulary value it
  /// does not model, and a parameter value inside an implemented figure that is
  /// deferred with `unsupportedParam`. False for everything else, including an
  /// unmodelled progression tier — that is a property of the dance, not of a
  /// figure in it, and folding it in here would quietly widen what "deferred"
  /// means.
  final bool blockedByDeferral;

  /// The first figure this run assumed was a progression, when it assumed
  /// any. A multiple progression's later assumed flags appear only in
  /// [warnings] (`assumedProgression`).
  ///
  /// Like every figure index this path reports (warnings, a refusal's
  /// "figure N", a parse error's `figures[N]`), it is a position in
  /// [dancedFigures], not in the source's lines: after a `sequence` the two
  /// differ, and this index can exceed [totalFigures].
  final int? assumedProgressionAt;

  /// The figure the run stopped at, when the reason names one: the refusing
  /// figure of a [DanceOutcome.figureRefused] run, the figure a
  /// [DanceOutcome.unsupported] run could not read or defers, or the first
  /// figure that makes a run [DanceOutcome.unstructured]: a free-text one, or
  /// if there is none ([customFigures] is 0) a Caller's Box promenade with no
  /// `where`. A position in [dancedFigures], like [assumedProgressionAt]. Null
  /// otherwise, including
  /// the dance-level refusal (`unperformedProgression`), which names no
  /// figure.
  final int? stoppedAt;

  bool get ran =>
      outcome == DanceOutcome.compiled || outcome == DanceOutcome.mismatch;

  /// Whether the compiler was given a chance at all.
  ///
  /// A crash counts: the compiler was handed the dance and did not compile it,
  /// and excluding it would flatter the rate by hiding this package's own bugs.
  bool get attempted =>
      ran ||
      outcome == DanceOutcome.figureRefused ||
      outcome == DanceOutcome.crashed;

  /// Whether this dance is inside the set the compiler is currently *aiming*
  /// at: it parsed with no figure left as free text, and nothing in it is
  /// deferred for later implementation. *(User-ruled scope.)* A dance whose
  /// record says it does not progress is outside it too
  /// ([DanceOutcome.noProgression]; user-ruled 2026-12-22).
  ///
  /// This is the honest denominator for a "how are we doing" number. It is not
  /// the honest denominator for "how much of the corpus can we read", which is
  /// what [CorpusReport.compileRate] answers — a deferral excluded here is
  /// still a dance nobody can compile today.
  ///
  /// **It is a slight over-estimate of the set, in the safe direction.** A
  /// dance that refuses at figure 2 for a genuine reason may still hold a
  /// deferred figure 5 that was never reached, and it counts as in scope. So
  /// the rate below is a floor, never a flattered number.
  bool get inScope =>
      !blockedByDeferral &&
      outcome != DanceOutcome.noProgression &&
      outcome != DanceOutcome.unstructured &&
      outcome != DanceOutcome.empty &&
      outcome != DanceOutcome.adapterFailed;

  @override
  String toString() =>
      '$title: ${outcome.name}${detail == null ? '' : ' ($detail)'}';
}

/// Aggregate figures over a set of runs.
///
/// Every rate here names its own denominator, because there is no single
/// honest one: a corpus is mostly dances this compiler was never given
/// ([DanceOutcome.empty], [DanceOutcome.unstructured]), and dividing by the
/// file count would report the source's coverage as though it were ours.
class CorpusReport {
  CorpusReport(List<DanceRun> runs) : runs = List.unmodifiable(runs);

  final List<DanceRun> runs;

  int get total => runs.length;

  int count(DanceOutcome outcome) =>
      runs.where((run) => run.outcome == outcome).length;

  /// Dances the compiler actually got to run against.
  int get attempted => runs.where((run) => run.attempted).length;

  int get compiled => count(DanceOutcome.compiled);

  /// Compiles as a fraction of the dances the compiler was handed. `0.0` when
  /// it was handed none — an empty corpus scores nothing, not everything.
  double get compileRate => attempted == 0 ? 0.0 : compiled / attempted;

  /// Dances in the set this compiler is currently aiming at: parsed, no free
  /// text, nothing deferred, and no record saying the dance does not
  /// progress. See [DanceRun.inScope].
  int get inScope => runs.where((run) => run.inScope).length;

  /// Dances excluded from [inScope] because something in them is deferred.
  int get deferred => runs.where((run) => run.blockedByDeferral).length;

  /// Dances excluded from [inScope] because their record says they do not
  /// progress ([DanceOutcome.noProgression]).
  int get notProgressing => count(DanceOutcome.noProgression);

  /// The headline rate: compiles as a fraction of the dances this compiler is
  /// currently *trying* to handle. *(User-ruled scope.)*
  double get inScopeRate => inScope == 0 ? 0.0 : compiled / inScope;

  /// Every move id named anywhere in the corpus, including in dances that never
  /// compiled.
  Set<String> get movesSeen => {for (final run in runs) ...run.moves};

  /// Moves the corpus names that this compiler implements.
  Set<String> get movesCovered =>
      movesSeen.intersection(supportedMoves.toSet());

  /// Moves the corpus names that this compiler does not implement — the
  /// backlog, ordered by nothing but ready to be counted.
  Set<String> get movesMissing => movesSeen.difference(supportedMoves.toSet());

  /// Implemented moves this corpus never exercised — the blind spots in the
  /// sample rather than in the compiler.
  Set<String> get movesUnexercised =>
      supportedMoves.toSet().difference(movesSeen);

  /// Share of this compiler's vocabulary the corpus exercised.
  double get vocabularyCoverage => supportedMoves.isEmpty
      ? 0.0
      : movesCovered.length / supportedMoves.length;

  /// Share of the corpus's vocabulary this compiler implements.
  double get corpusCoverage =>
      movesSeen.isEmpty ? 0.0 : movesCovered.length / movesSeen.length;
}

/// Runs every dance in a Caller's Box [payload] through the whole pipeline.
///
/// [label] names the payload in the resulting [DanceRun]s — a file path, when
/// there is one. A payload holding several dances yields several runs; the
/// adapter accepts a bare record, a bare array, or a `{dances: [...]}` wrapper.
///
/// Never throws for a bad payload: an unreadable one becomes a single
/// [DanceOutcome.adapterFailed] run, so a caller folding over a corpus keeps
/// going.
Future<List<DanceRun>> runCallersBoxPayload(
  String payload, {
  String label = '<payload>',
}) async {
  final adapter = core.CallersBoxAdapter();
  final List<core.DiscoveredRecord> discovered;
  try {
    discovered = await adapter.discover(core.ImportRequest(payload: payload));
  } on Exception catch (error) {
    return [_adapterFailure(label, error)];
  }

  final runs = <DanceRun>[];
  for (final record in discovered) {
    try {
      final draft = adapter.parse(await adapter.fetch(record));
      runs.add(runCoreDance(draft, label: label));
    } on Exception catch (error) {
      runs.add(_adapterFailure(label, error, sourceId: record.externalId));
    }
  }
  return runs;
}

DanceRun _adapterFailure(String label, Object error, {String? sourceId}) =>
    DanceRun(
      title: label,
      outcome: DanceOutcome.adapterFailed,
      sourceId: sourceId,
      label: label,
      detail: '$error',
    );

/// [draft]'s dance as the compiler reads it: the import's, except that an
/// alternating dance Caller's Box records as `Single` progresses twice.
///
/// An alternating dance goes through the tune twice, the ones active the
/// first time and the twos the second, and progresses each time: Alternating
/// Corners progresses at the ones swing in B2 and again at the twos swing in
/// 2B2. *(User-ruled 2026-12-04: "any dance marked as a single progression
/// with twice as many phrases (2A1-2B2) should be assumed to carry two
/// progressions".)* Caller's Box names the second time through's phrases
/// `2A1` to `2B2`; the import keeps only the figures, so the names are read
/// from the raw record ([isAlternating]). A record already `Double` or more is
/// left as it is, since Caller's Box counts it over both times through (Summer
/// Haze) *(agent's call)*. Measured on the 128-beat phrase structure instead,
/// which some once-through dances also have, the rule gained 21 and lost 2
/// where the phrase names gain 22 and lose none.
core.Dance danceAsDanced(core.StructuredDraft draft) {
  final dance = draft.dance;
  if (!isAlternating(draft)) return dance;
  return dance.copyWith(progression: core.Progression.double);
}

/// Whether [draft] is an alternating dance Caller's Box records as `Single`:
/// one whose phrases go through the tune exactly twice ([danceAsDanced]).
@visibleForTesting
bool isAlternating(core.StructuredDraft draft) =>
    draft.dance.progression == core.Progression.single &&
    _timesThrough(draft.raw.payload) == 2;

/// How many times through the tune a Caller's Box [payload]'s phrase names
/// go: the highest `N` of a phrase named `NA1`, `NB2`, ..., or 1 when no
/// phrase is numbered. A dance going through three times (Swedish Dance,
/// `3A1` to `3B2`) is not read as alternating (agent's call; no structured
/// dance in the corpus does it).
int _timesThrough(String payload) {
  final Object? decoded;
  try {
    decoded = jsonDecode(payload);
  } on FormatException {
    return 1;
  }
  if (decoded is! Map) return 1;
  final phrases = decoded['phrases'];
  if (phrases is! List) return 1;
  var times = 1;
  for (final phrase in phrases) {
    if (phrase is! Map) continue;
    final match = _numberedPhrase.firstMatch('${phrase['name'] ?? ''}');
    if (match == null) continue;
    final n = int.parse(match.group(1)!);
    if (n > times) times = n;
  }
  return times;
}

/// Whether [a] and [b] dance the same move, a container (`meanwhile`,
/// `modifier`) also holding the same moves in the same order.
bool _sameMoves(core.Figure a, core.Figure b) {
  if (a.move != b.move) return false;
  if (!a.isContainer) return true;
  final ac = a.subFigures, bc = b.subFigures;
  if (ac.length != bc.length) return false;
  for (var i = 0; i < ac.length; i++) {
    if (!_sameMoves(ac[i], bc[i])) return false;
  }
  return true;
}

/// A phrase name of a later time through the tune: `2A1`, `3B2`.
final _numberedPhrase = RegExp(r'^(\d+)[A-Z]\d*$');

/// Where an alternating dance ([isAlternating]) progresses, read as one
/// progression on the same figure each time through: the first where the
/// first mention of the next neighbours puts it, when that falls in the first
/// time through, else on the last figure of the first time through; the
/// second on the figure as far into the second time through. `null` when the
/// dance's figures do not split into two halves that dance the same moves in
/// the same order, so a time through that imports as more figures than the
/// other never pairs figures across the boundary.
///
/// From Hudson (2026-12-04): such a dance "should be assumed to carry two
/// progressions and they are likely on the same effective figure each time
/// through (both B2 swings in Alternating Corners, for example)". Reading
/// "the same figure" as the same position in two halves that dance the same
/// moves is the agent's call; [runCoreDance] tries this reading right after
/// the "face next" one and keeps it only if it compiles.
@visibleForTesting
List<int>? alternatingProgressionIndexes(core.Dance dance) {
  final figures = _requireDecoded(dance);
  if (figures.any((figure) => figure.progression)) return null;
  if (figures.length.isOdd || figures.isEmpty) return null;
  final half = figures.length ~/ 2;
  for (var i = 0; i < half; i++) {
    if (!_sameMoves(figures[i], figures[i + half])) return null;
  }
  final n2 = nextNeighborsProgressionIndex(dance);
  final first = n2 != null && n2 < half ? n2 : half - 1;
  return [first, first + half];
}

/// The figure of a Double or Triple dance that trades couples on the
/// diagonal: a right and left through on a diagonal, or a couples' slice
/// that falls back on the other diagonal. Null unless the dance is a Double
/// or a Triple, the source flags
/// no figure, no single-file promenade around the major set takes the
/// progression ([_aroundTheSetIndex]), and exactly one figure is such a
/// trade. An alternating dance is read as Double ([danceAsDanced]), so it can
/// get this reading when the same-figure one does not compile.
///
/// From Hudson's failure-sheet notes of 2026-12-05 on Creme Fraiche
/// (Caller's Box #16401): "The left diagonal right and left through carries
/// the progression here. Because it's a diagonal right+left through it
/// carries both of the progressions for this dance. A half hey or any other
/// couples trade on the diagonal does the same. A single-dancer trade along
/// the diagonal does not", and on Warren's Roadhouse Reel (#14561): "the
/// progression is just on the slice, but because it's a diagonal return
/// that slice carries both progressions". Both figures already spend two
/// progressions when flagged ([RightLeftThrough.progressionsSpent],
/// [Slice.progressionSteps]), as does a half hey on the diagonal, which
/// dances as the diagonal right and left through (user-ruled 2026-12-05),
/// and a diagonal pass through (agent's call, 2026-12-09); this places the
/// flag. Reading it
/// only in a Double or Triple dance, only when one figure qualifies, and
/// trying it right after the alternating reading, kept only if it compiles,
/// are the agent's calls. In a Triple dance the trade is two of the three
/// progressions and [bridgeCoreDance] places the third (from Hudson's
/// positioning-sheet grids for Sail the Breakers, #14276, 2026-12-09;
/// `docs/fundamentals.md` §10.16).
///
/// With no diagonal trade, the one two-place weave ([_weavesTwoPlaces]) is
/// read the same way, carrying two progressions, and in a Triple the third
/// is placed as it is for a trade (from Hudson's note on Weaving Together,
/// #10865, 2026-12-21; `docs/fundamentals.md` §10.17).
@visibleForTesting
int? diagonalTradeProgressionIndex(core.Dance dance) {
  final rounds = _progressionRounds(dance);
  if (rounds != 2 && rounds != 3) return null;
  final figures = _requireDecoded(dance);
  if (figures.any((figure) => figure.progression)) return null;
  if (_aroundTheSetIndex(figures) != null) return null;
  final at = [
    for (final (index, figure) in figures.indexed)
      if (_tradesCouplesOnTheDiagonal(figure)) index,
  ];
  if (at.isNotEmpty) return at.length == 1 ? at.single : null;
  // With no diagonal trade, a weave of two places carries couples the same
  // distance (Hudson's note on Weaving Together, 2026-12-21; see
  // [ZigZag]). Tried only when the dance has no diagonal trade, so it never
  // takes this reading from one (agent's call).
  final weaves = [
    for (final (index, figure) in figures.indexed)
      if (_weavesTwoPlaces(figure)) index,
  ];
  return weaves.length == 1 ? weaves.single : null;
}

/// Whether [figure] is a one-place-as-imported `zig_zag` whose note is a
/// two-leg pass list, "L;R to S1; R;L to partner": the weave passes one
/// couple and then the next, two places. The importer reads that list as
/// `places: 2` (#2705), but until 2026-12-29 left one ending at a partner as a
/// note, so this is for a dance imported before then. The bridge writes `places: 2` for it only on the
/// reading that makes it the progression of a multiple-progression dance,
/// and leaves the import's one place on every other reading. Reading the
/// note here is the agent's call, for Weaving Together (Caller's Box
/// #10865), whose double progression Hudson puts on that weave (positioning
/// sheet, 2026-12-21).
bool _twoLegWeaveNote(core.Figure figure) =>
    figure.move == 'zig_zag' &&
    !figure.params.containsKey('places') &&
    _twoLegPassList.hasMatch(figure.note ?? '');

final RegExp _twoLegPassList = RegExp(
  r'^\s*([RL])\s*;\s*([RL])\s+to\s+[^;]+;\s*\2\s*;\s*\1\s+to\s+[^;]+$',
  caseSensitive: false,
);

/// Whether [figure] is a `zig_zag` of two places, as imported or as
/// [_twoLegWeaveNote] reads it.
bool _weavesTwoPlaces(core.Figure figure) =>
    figure.move == 'zig_zag' &&
    (figure.params['places'] == 2 || _twoLegWeaveNote(figure));

bool _tradesCouplesOnTheDiagonal(core.Figure figure) => switch (figure.move) {
  'right_left_through' => const {
    'leftDiagonal',
    'rightDiagonal',
  }.contains(figure.params['where']),
  'slice' =>
    figure.params['return'] == 'diagonal' &&
        (figure.params['by'] ?? 'couple') == 'couple',
  // A diagonal pass through trades the same couples, faced out (`PassThrough`;
  // Hudson's note on Going Out to Denver, 2026-12-09; reading it here is the
  // agent's call, under "any other couples trade on the diagonal").
  'pass_through' => const {
    'leftDiagonal',
    'rightDiagonal',
  }.contains(figure.params['where']),
  // A diagonal half hey dances as the diagonal right and left through
  // (user-ruled 2026-12-05, `HeyForFour`); a ricochet keeps it deferred.
  'hey' =>
    const {'leftDiagonal', 'rightDiagonal'}.contains(figure.params['where']) &&
        (figure.params['length'] ?? 'half') == 'half' &&
        ![
          'rico1',
          'rico2',
          'rico3',
          'rico4',
        ].any((key) => figure.params[key] == true),
  _ => false,
};

/// Translates one [core.StructuredDraft] into a record, compiles it, and
/// reports the verdict.
DanceRun runCoreDance(core.StructuredDraft draft, {String label = '<draft>'}) =>
    _runDance(
      danceAsDanced(draft),
      callersBoxRecord: true,
      alternating: isAlternating(draft),
      countsAfterOpening: true,
      sourceId: draft.raw.externalId,
      quality: draft.quality,
      label: label,
    );

/// [runCoreDance] for a dance with no import record behind it: one stored in
/// a library, or being entered by hand.
///
/// Three things differ from an import:
///
/// - The alternating reading is skipped: an alternating dance
///   ([isAlternating]) is recognised by the source's phrase names, which a
///   stored dance does not keep, so a stored `Single` dance that goes through
///   the tune twice is read as written.
/// - The two pre-compile stops that read a Caller's Box import's own
///   conventions (a promenade with no `where`, a "slight diagonal" note) apply
///   only when the dance's provenance is The Caller's Box: another source, or
///   a dance entered by hand, may leave a promenade's `where` to the
///   taxonomy's default (`_promenadeWithNoWhere`). *(Agent's call, 2026-12-09;
///   the rejected alternative was applying them to every stored dance.)*
/// - The neighbours are never counted after the opening progression
///   (`docs/fundamentals.md` §10.18): a stored dance is checked with the
///   neighbour numbers it carries, whatever its provenance. *(Agent's call,
///   2026-12-22. The rejected alternative was reading it so here too:
///   `verifyDance` would then call a dance verified on numbers the record
///   does not carry, with no way yet to say so.)*
///
/// Its quality is counted over its top-level figures, as
/// [core.StructuredDraft] counts it by default.
DanceRun runStoredDance(core.Dance dance, {String label = '<stored>'}) =>
    _runDance(
      dance,
      callersBoxRecord:
          dance.provenance?.source == core.ProvenanceSource.callersbox,
      alternating: false,
      countsAfterOpening: false,
      sourceId: null,
      quality: core.ParseQuality.ofFigures(
        decodedFigures(dance) ?? const <core.Figure>[],
      ),
      label: label,
    );

DanceRun _runDance(
  core.Dance dance, {
  required bool callersBoxRecord,
  required bool alternating,
  required bool countsAfterOpening,
  required String? sourceId,
  required core.ParseQuality quality,
  required String label,
}) {
  final figures = dancedFigures(dance);
  final moves = {
    for (final figure in figures ?? const <core.Figure>[]) ..._movesIn(figure),
  };

  DanceRun finish(
    DanceOutcome outcome, {
    String? detail,
    List<Warning>? extra,
    int? assumedAt,
    int? stoppedAt,
    bool deferred = false,
  }) => DanceRun(
    title: dance.title,
    outcome: outcome,
    sourceId: sourceId,
    label: label,
    detail: detail,
    warnings: extra ?? const [],
    moves: moves,
    totalFigures: quality.totalFigures,
    customFigures: quality.customFigures,
    blockedByDeferral: deferred,
    assumedProgressionAt: assumedAt,
    stoppedAt: stoppedAt,
  );

  if (figures == null) {
    // Not reachable from the Caller's Box adapter, which only ever builds a
    // decoded transcription; said rather than assumed, because the type allows
    // it and an empty list here would misreport the dance as `empty`.
    return finish(
      DanceOutcome.adapterFailed,
      detail: 'the transcription could not be decoded',
    );
  }
  if (figures.isEmpty) {
    return finish(DanceOutcome.empty, detail: 'the source carried no figures');
  }
  if (quality.customFigures > 0) {
    // Rejected before the compiler sees it, not after it fails: a `custom`
    // figure is text, and there is no reading of it that would make the dance
    // around it meaningful. *(User-ruled.)*
    return finish(
      DanceOutcome.unstructured,
      detail:
          '${quality.customFigures} of ${quality.totalFigures} '
          'figures stayed free text',
      stoppedAt: _firstFreeText(figures),
    );
  }

  final unreadPromenade = callersBoxRecord
      ? _promenadeWithNoWhere(figures)
      : null;
  if (unreadPromenade != null) {
    // An import problem, so it is reported before the compiler is asked,
    // exactly as a free-text figure is (see [DanceOutcome.unstructured]).
    return finish(
      DanceOutcome.unstructured,
      detail:
          'figure ${unreadPromenade + 1} (promenade) imported with no where; '
          'in a Caller\'s Box record that is a whole-set, counter-rotating, '
          'around-a-dancer or mixer promenade the import could not name',
      stoppedAt: unreadPromenade,
    );
  }

  final slightDiagonal = callersBoxRecord
      ? figures.indexWhere((figure) => _noteSays(figure, _slightDiagonal))
      : -1;
  if (slightDiagonal >= 0) {
    // The import writes "On slight left diagonal, …" as the plain diagonal
    // `where` and keeps "slight left diagonal" only as the note. Danced as a
    // full diagonal it would trade with the next hands four, which a slight
    // diagonal may not mean, so the dance is deferred rather than read
    // either way (agent's call, 2026-12-08, awaiting Hudson's ruling).
    return finish(
      DanceOutcome.unsupported,
      detail:
          'figure ${slightDiagonal + 1} (${figures[slightDiagonal].move}) '
          'unsupportedParam: a slight diagonal is deferred: the import keeps '
          '"slight" only as a note on a full diagonal where',
      stoppedAt: slightDiagonal,
      deferred: true,
    );
  }

  if (dance.progression == core.Progression.none) {
    // After every stop above, so each still says what it said of such a
    // record, and before the record is parsed, where it used to be refused:
    // see [DanceOutcome.noProgression].
    return finish(
      DanceOutcome.noProgression,
      detail:
          'the record says the dance does not progress, so it is not checked',
    );
  }

  bool settled(_Attempt attempt) =>
      attempt.outcome == DanceOutcome.compiled ||
      attempt.outcome == DanceOutcome.crashed;

  // The readings are tried first with only an exact end accepted
  // ([withExactEnds]), so a reading that matches exactly keeps its
  // placement. If none passed (a near miss is not a pass) and some end was
  // refused only for 1/2 numbers, they are all tried again with that end
  // accepted as the pass it is (user-ruled 2026-12-22,
  // [onlyNumbersDiffer]); otherwise the second run could not differ.
  // The second run is the agent's call.
  _Attempt ladder() {
    // One compile with the positional assumption. If the assumption is the only
    // thing in the way, try the alternative the record itself names: the N2
    // reading *(user-ruled)*, then the hey marked "~", then a role allemande
    // with the next neighbours (below). A dance may try a reading first: its
    // "face next" figures, one per progression; a multiple progression may
    // also try an alternating dance's same figure each time through, a Double
    // or Triple dance its one couples trade on the diagonal, or the N2 reading when that
    // places every progression (below); and a dance whose role allemande with
    // the next neighbours turns an odd number of quarters tries that one
    // first. The retries are deliberately not a search: each
    // reading is tried once, seven placements in all (each compiled twice at
    // most, without and then with the whole-dance retries, below, and the N2
    // and role-allemande ones up to twice more when tried first; the Swingline Stapler can
    // compile them all as often again, below, the numbers-only run above
    // all of that as often again, and an import's neighbours counted after
    // the opening progression, after both runs, those that open with it as
    // often again in each run), each chosen
    // by reading the figures rather than the formation, and a failed retry is
    // reported as the positional one's.
    //
    // A crash is never retried. The compiler throwing is a defect here, and a
    // second placement that happens to land would bury it.
    //
    // A near miss (compiled one column off, [WarningKind.endedColumnOffset],
    // or with a couple waiting out at an end changed over,
    // [WarningKind.endCoupleChangedOver]) is
    // retried too, and gives way to a retry that matches exactly: an exact
    // match on the record's own alternative is the better reading (agent's
    // call). A compile from an allemande's short waves is a plain pass
    // *(user-ruled 2026-11-25)*, as is one from a shoulder round's or a
    // hey's (agent's call, 2026-12-02), and so is one through end crossing: the
    // couples at the ends dancing with each other is expected *(user-ruled
    // 2026-12-02)*.
    //
    // Every reading is first compiled without the compiler's whole-dance
    // retries, end crossing (fundamentals §10.8) and the Ring of Power
    // (§10.9), and only when none compiles are they compiled again with them,
    // in the same order. The retries are the last resort: a reading that
    // compiles without them, such as the N2 reading, is never displaced by an
    // earlier reading that compiles only through one *(agent's call,
    // 2026-12-02: letting each reading use them moved the progression of 190
    // dances that already compiled, nearly all from the N2 reading to the last
    // figure, and of 62 more through the ring)*.
    //
    // A multiple progression is the exception: the positional rule places only
    // one of its progressions, so when the N2 reading places every one of them
    // it is tried first, and kept if it compiles (agent's call, ratified by
    // Hudson 2026-12-03, from Hudson's
    // positioning-sheet answers of 2026-12-03 on A Dance for Rose 2 and Rory
    // O'Most, both Double, both compiling positionally with the flag on the
    // last figure where he placed the first progression by the N2 mention).
    _Attempt readings() {
      // The "face next" figures, one per progression, are the dance's
      // progressions (Hudson's Spare Parts note, 2026-12-04, for a single
      // progression; for a multiple one the agent's call, ratified by Hudson
      // 2026-12-03, from his answer on Pigtown Petronella): tried before every
      // other reading, kept if it compiles.
      if (faceNextProgressionIndexes(dance) != null) {
        final first = _attempt(
          bridgeCoreDance(dance, useFaceNextReading: true),
        );
        if (!triesAnotherReading(first.outcome, first.warnings) ||
            first.outcome == DanceOutcome.crashed) {
          return first;
        }
      }
      // An alternating dance's progressions on the same figure each time
      // through (Hudson, 2026-12-04), tried before every other reading below
      // and kept if it compiles ([alternatingProgressionIndexes]).
      if (alternating && alternatingProgressionIndexes(dance) != null) {
        final first = _attempt(
          bridgeCoreDance(dance, useAlternatingReading: true),
        );
        if (!triesAnotherReading(first.outcome, first.warnings) ||
            first.outcome == DanceOutcome.crashed) {
          return first;
        }
      }
      // A Double dance's one couples trade on the diagonal carries both its
      // progressions (Hudson, 2026-12-05), and a Triple dance's two of its
      // three (agent's call), tried next and kept if it compiles
      // ([diagonalTradeProgressionIndex]).
      if (diagonalTradeProgressionIndex(dance) != null) {
        final first = _attempt(
          bridgeCoreDance(dance, useDiagonalTradeReading: true),
        );
        if (!triesAnotherReading(first.outcome, first.warnings) ||
            first.outcome == DanceOutcome.crashed) {
          return first;
        }
      }
      // An allemande of one role with the next neighbours' of an odd number
      // of quarter turns, danced one grouping over (fundamentals §10.14), is
      // the progression: tried before the positional reading and kept if it
      // compiles *(user-ruled for Mary Cay's Reel, 2026-12-01, and Half
      // Nelson, 2026-12-06; trying it first, only for those turns, is the
      // agent's call: an earlier build that tried it first for every such
      // allemande lost ten dances)*.
      if (_oddRoleAllemande(dance)) {
        final first = _attempt(
          bridgeCoreDance(dance, useRoleAllemandeFallback: true),
        );
        if (!triesAnotherReading(first.outcome, first.warnings) ||
            first.outcome == DanceOutcome.crashed) {
          return first;
        }
      }
      final positional = bridgeCoreDance(dance);
      final fallback = bridgeCoreDance(dance, useNextNeighborsFallback: true);
      if (placesEveryProgression(dance, fallback)) {
        final first = _attempt(fallback);
        if (!triesAnotherReading(first.outcome, first.warnings) ||
            first.outcome == DanceOutcome.crashed) {
          return first;
        }
      }
      var attempt = _attempt(positional);
      if (triesAnotherReading(attempt.outcome, attempt.warnings)) {
        var crashed = false;
        if (retryPlacesDifferently(positional, fallback)) {
          final retry = _attempt(fallback);
          if (retryReplaces(
            current: (attempt.outcome, attempt.warnings),
            retry: (retry.outcome, retry.warnings),
          )) {
            attempt = retry;
          }
          crashed = retry.outcome == DanceOutcome.crashed;
        }
        // A third reading: a hey whose final pass Caller's Box marks partial
        // ("~") is the progression *(user-ruled 2026-11-24)*. Tried only after
        // both readings above, so it never displaces one that compiles exactly
        // *(agent's call)*.
        // A crash on any reading stops the chain, so no later reading can bury
        // it, and a placement already tried is not compiled again.
        final tried = {
          positional.assumedProgressionAt,
          fallback.assumedProgressionAt,
        };
        if (!crashed &&
            triesAnotherReading(attempt.outcome, attempt.warnings)) {
          final partialPass = bridgeCoreDance(
            dance,
            usePartialPassFallback: true,
          );
          final at = partialPass.assumedProgressionAt;
          if (at != null && tried.add(at)) {
            final retry = _attempt(partialPass);
            if (retryReplaces(
              current: (attempt.outcome, attempt.warnings),
              retry: (retry.outcome, retry.warnings),
            )) {
              attempt = retry;
            }
            crashed = retry.outcome == DanceOutcome.crashed;
          }
        }
        // A fourth and last reading: an allemande of one role with the next
        // neighbours' is the progression (user-ruled 2026-12-01, Mary Cay's
        // Reel: "The nextRole2s allemande is the progression", and "that's not
        // always the case but it is for this dance and likely many others").
        // Tried last, so it never displaces a reading that compiles exactly
        // *(agent's call: as the positional rule it moved 69 placements and
        // gained nothing)*, unless its allemande turns an odd number of
        // quarters, when it was tried first (above).
        if (!crashed &&
            triesAnotherReading(attempt.outcome, attempt.warnings)) {
          final roleAllemande = bridgeCoreDance(
            dance,
            useRoleAllemandeFallback: true,
          );
          final at = roleAllemande.assumedProgressionAt;
          if (at != null && tried.add(at)) {
            final retry = _attempt(roleAllemande);
            if (retryReplaces(
              current: (attempt.outcome, attempt.warnings),
              retry: (retry.outcome, retry.warnings),
            )) {
              attempt = retry;
            }
          }
        }
      }
      return attempt;
    }

    var attempt = plainReadingsFirst(readings, settled: settled);
    // The Swingline Stapler (fundamentals §10.10, user-ruled 2026-12-04): a
    // dance that starts in a line of four and ends with a swing, read once
    // more from where that swing leaves the line, kept only if it compiles
    // (or crashes: a crash is reported, never hidden).
    final staple = settled(attempt) ? null : stapleLineFacing(dance);
    if (staple != null) {
      final stapled = withSwinglineStapler(
        staple,
        () => plainReadingsFirst(readings, settled: settled),
      );
      if (settled(stapled)) attempt = stapled;
    }
    return attempt;
  }

  // A full pass or a crash ends it; a near miss from the exact run is kept
  // only when the second run does no better.
  bool passed(_Attempt attempt) =>
      attempt.outcome == DanceOutcome.crashed ||
      (attempt.outcome == DanceOutcome.compiled &&
          !_isNearMiss(attempt.outcome, attempt.warnings));
  _Attempt bothRuns() {
    final (result: exact, :refusedNumbersOnly) = withExactEnds(ladder);
    if (passed(exact) || !refusedNumbersOnly) return exact;
    final relaxed = ladder();
    return passed(relaxed) || exact.outcome != DanceOutcome.compiled
        ? relaxed
        : exact;
  }

  var attempt = bothRuns();
  // Neighbours counted after the opening progression (fundamentals §10.18,
  // user-ruled 2026-12-22: the reading, and only for a dance that opens with
  // its progression): a Caller's Box record that has not compiled as
  // written, in either run, goes through both runs once more with every
  // numbered neighbour one grouping further on, where a reading's first
  // figure is its progression ([_attempt] leaves every other reading as
  // failed), and that is kept only if it compiles (or crashes: a crash is
  // reported, never hidden). The agent's calls: it is tried after
  // everything else, so it displaces nothing that compiles as written; it
  // is only for an import ([runStoredDance] never reads a stored dance so);
  // "opens" is read as the first figure carrying the progression of the
  // reading being tried; and the run carries a warning.
  if (countsAfterOpening && !settled(attempt)) {
    final counted = withNeighboursCountedAfterOpening(bothRuns);
    if (settled(counted)) attempt = counted;
  }
  return finish(
    attempt.outcome,
    detail: attempt.detail,
    extra: attempt.warnings,
    assumedAt: attempt.assumedAt,
    stoppedAt: attempt.stoppedAt,
    deferred: attempt.deferred,
  );
}

/// The figure index a [DanceParseError.path] starts with (`figures[2].move`
/// is 2), or null when the error is not about one figure.
int? _figureOfPath(String path) {
  final match = RegExp(r'^figures\[(\d+)\]').firstMatch(path);
  return match == null ? null : int.parse(match.group(1)!);
}

/// The outcome of compiling one bridged reading of a dance.
typedef _Attempt = ({
  DanceOutcome outcome,
  String? detail,
  List<Warning> warnings,
  int? assumedAt,
  int? stoppedAt,
  bool deferred,
});

/// Whether a reading that ended in [outcome], with [warnings], compiled only
/// as a near miss: one column off ([WarningKind.endedColumnOffset]), or with
/// a couple waiting out at an end changed over
/// ([WarningKind.endCoupleChangedOver], agent's call from review,
/// 2026-12-08, so that a later reading matching exactly wins). A dance
/// that compiles once an allemande (or a shoulder round or hey) is read as
/// leaving short waves ([WarningKind.allemandeWaveRetry]) is a plain pass,
/// not a near miss *(user-ruled 2026-11-25; the shoulder round and hey are
/// the agent's call, 2026-12-02)*, and so is one that compiles once a centre
/// swing is read as ending with each pair in the other's place
/// ([WarningKind.spinOrbitRetry],
/// the agent's call, 2026-12-03).
bool _isNearMiss(DanceOutcome outcome, List<Warning> warnings) =>
    outcome == DanceOutcome.compiled &&
    warnings.any(
      (w) =>
          w.kind == WarningKind.endedColumnOffset ||
          w.kind == WarningKind.endCoupleChangedOver,
    );

/// Whether [runCoreDance] tries the record's next placement after a reading
/// that ended in [outcome], with [warnings]: when it did not compile, or
/// compiled only as a near miss ([_isNearMiss]), and did not crash.
@visibleForTesting
bool triesAnotherReading(DanceOutcome outcome, List<Warning> warnings) =>
    (outcome != DanceOutcome.compiled || _isNearMiss(outcome, warnings)) &&
    outcome != DanceOutcome.crashed;

/// Whether a [retry] reading replaces the [current] best one in
/// [runCoreDance]: the retry must compile, and a near miss never replaces
/// another near miss, so the earlier reading is kept (agent's call). A retry
/// that crashed replaces a reading that did not compile, so the crash is
/// reported rather than hidden behind it; a near miss is kept over it
/// (agent's calls, 2026-12-02). Only
/// asked when [triesAnotherReading] held for [current].
@visibleForTesting
bool retryReplaces({
  required (DanceOutcome, List<Warning>) current,
  required (DanceOutcome, List<Warning>) retry,
}) =>
    (retry.$1 == DanceOutcome.crashed && current.$1 != DanceOutcome.compiled) ||
    (retry.$1 == DanceOutcome.compiled &&
        !(_isNearMiss(current.$1, current.$2) &&
            _isNearMiss(retry.$1, retry.$2)));

_Attempt _attempt(BridgedDance bridged) {
  // Under the reading that counts the numbered neighbours after the opening
  // progression (§10.18), a compile says so.
  final counted = neighbourCountShift != 0;
  final bridgeWarnings = [
    ...bridged.warnings,
    if (counted)
      const Warning(WarningKind.neighboursCountedAfterOpening, opIndex: 0),
  ];
  _Attempt done(
    DanceOutcome outcome, {
    String? detail,
    List<Warning>? extra,
    int? stoppedAt,
    bool deferred = false,
  }) => (
    outcome: outcome,
    detail: detail,
    warnings: extra ?? bridgeWarnings,
    assumedAt: bridged.assumedProgressionAt,
    stoppedAt: stoppedAt,
    deferred: deferred,
  );

  // That reading is only of a dance that opens with its progression
  // *(user-ruled 2026-12-22)*: a reading that places the progression on any
  // later figure is not compiled under it, and stays failed. Taking "opens"
  // as the first figure carrying this reading's progression, marked by the
  // record or placed there by the reading, is the agent's call.
  if (counted && !opensWithItsProgression(bridged)) {
    return done(
      DanceOutcome.figureRefused,
      detail:
          'the numbered neighbours are counted after the opening '
          'progression only where the first figure is the progression',
    );
  }

  switch (parseDance(bridged.record)) {
    case Err(:final error):
      return done(
        DanceOutcome.unsupported,
        detail: '$error',
        stoppedAt: _figureOfPath(error.path),
        deferred: error.deferred,
      );
    case Ok(:final value):
      final CompileResult result;
      try {
        result = compile(value);
      } catch (error) {
        // Deliberately unfiltered: what is being caught is "the compiler threw
        // at all", and narrowing the clause would let some other escaping type
        // end the sweep. The outcome keeps it loud.
        return done(DanceOutcome.crashed, detail: '$error');
      }
      final warnings = [...bridgeWarnings, ...result.warnings];
      return switch (result) {
        Compiled() => done(DanceOutcome.compiled, extra: warnings),
        Mismatch() => done(
          DanceOutcome.mismatch,
          detail: 'ran, but the set landed elsewhere',
          extra: warnings,
        ),
        CompileError(:final opIndex, :final opName, :final error) => done(
          DanceOutcome.figureRefused,
          detail: opIndex == null
              ? '${error.kind.name}: ${error.message}'
              : 'figure ${opIndex + 1} ($opName) '
                    '${error.kind.name}: ${error.message}',
          extra: warnings,
          stoppedAt: opIndex,
          deferred: error.kind == ErrorKind.unsupportedParam,
        ),
      };
  }
}

/// A [core.Dance] rendered as a record this compiler can read, with whatever
/// the translation had to assume.
class BridgedDance {
  const BridgedDance({
    required this.record,
    this.warnings = const [],
    this.assumedProgressionAt,
    this.laterProgressionsAt = const [],
  });

  final Map<String, Object?> record;
  final List<Warning> warnings;

  /// The first assumed progression: a position in [dancedFigures], as is
  /// every index in [record]'s figures.
  final int? assumedProgressionAt;

  /// The second and later assumed progressions of a multiple progression,
  /// in order (`laterNeighborsProgressionIndex`); empty for a single one.
  final List<int> laterProgressionsAt;
}

/// Whether [bridged]'s first figure is a progression: marked so by the
/// source, or placed there by the reading [bridged] is. The one kind of
/// reading [runCoreDance] compiles with the numbered neighbours counted
/// after the opening progression (`docs/fundamentals.md` §10.18).
@visibleForTesting
bool opensWithItsProgression(BridgedDance bridged) =>
    switch (bridged.record['figures']) {
      [final Map<String, Object?> first, ...] => first['progression'] == true,
      _ => false,
    };

/// The figures a [dance] progresses on by its "face next" notes: every
/// top-level figure whose note has the clause `face next` alone, when there
/// are exactly as many as the dance progresses; otherwise `null`, as for a
/// dance with a flagged figure, or a "face next" spoken of only some dancers
/// ("ones face next").
///
/// From Hudson's positioning-sheet answers on Pigtown Petronella (Caller's
/// Box #10654, Double, 2026-12-03): after each "Petronella turn; face next"
/// the dancers "turn away from the first ring and face the next", so each
/// is a progression. Reading every multiple-progression dance's "face next"
/// figures the same way, when their count matches, was the agent's call,
/// ratified by Hudson 2026-12-03. A single progression reads its one "face
/// next" figure the same way, from Hudson's failure-sheet note on Spare
/// Parts (#12030, Becket, 2026-12-04): "The progression is after figure 7 -
/// the petronella turn with the 'face next' annotation". Where the source
/// writes "face next", that outranks the positional rule, in any formation:
/// the last figure, or in a Becket dance the obvious move (not a later
/// petronella, user-ruled 2026-11-23), which still holds where it writes
/// none.
@visibleForTesting
List<int>? faceNextProgressionIndexes(core.Dance dance) {
  final rounds = _progressionRounds(dance);
  final figures = _requireDecoded(dance);
  if (figures.any((figure) => figure.progression)) return null;
  final at = [
    for (final (index, figure) in figures.indexed)
      if ((figure.note ?? '')
          .split(';')
          .any((clause) => clause.trim().toLowerCase() == 'face next'))
        index,
  ];
  return at.length == rounds ? at : null;
}

/// How many times [dance] progresses: 2 for a Double, 3 for a Triple, 4 for
/// a Quadruple, otherwise 1.
int _progressionRounds(core.Dance dance) => switch (dance.progression) {
  core.Progression.double => 2,
  core.Progression.triple => 3,
  core.Progression.quadruple => 4,
  _ => 1,
};

/// Whether the N2 reading [fallback] of a multiple-progression [dance] places
/// every one of its progressions, which the positional reading, placing one,
/// never does; [runCoreDance] then tries it first.
@visibleForTesting
bool placesEveryProgression(core.Dance dance, BridgedDance fallback) {
  final rounds = _progressionRounds(dance);
  return rounds >= 2 &&
      fallback.assumedProgressionAt != null &&
      1 + fallback.laterProgressionsAt.length == rounds;
}

/// The danced figure that the source's `~` places the progression on: the
/// last `hey` whose final pass Caller's Box marks partial (`Hey 1/2
/// (ML;PR;WL;N0R~)`), which the import keeps as the note clause
/// [_partialLastPassNote] *(user-ruled 2026-11-24: a "~" on a hey pass marks
/// that last pass as the progression)*. Null when the source flags a figure
/// itself or marks no hey.
///
/// The **last** such hey, not the first, is the agent's call: in Haven't We
/// Met Before? (Caller's Box #10129) both halves of the hey carry a `~` and
/// the second is the one that progresses, as the maintainer describes it
/// ("second half hey with couple B again progresses them to D"). It is tried
/// only when the positional and next-neighbours readings both fail.
int? partialPassProgressionIndex(core.Dance dance) {
  final figures = _requireDecoded(dance);
  if (figures.any((figure) => figure.progression)) return null;
  final at = figures.lastIndexWhere(
    (figure) =>
        figure.move == 'hey' &&
        (figure.note ?? '')
            .split(';')
            .any((clause) => clause.trim() == _partialLastPassNote),
  );
  return at < 0 ? null : at;
}

/// The note clause `compendium_core`'s Caller's Box import puts on a hey whose
/// last pass carries the `~` marker.
const _partialLastPassNote = 'last pass partial';

/// Whether the N2 retry [fallback] reads the dance differently from the
/// positional [attempt], and so is worth compiling: it places a progression,
/// and either its first one differs or it adds later ones.
bool retryPlacesDifferently(BridgedDance attempt, BridgedDance fallback) =>
    fallback.assumedProgressionAt != null &&
    (fallback.assumedProgressionAt != attempt.assumedProgressionAt ||
        fallback.laterProgressionsAt.isNotEmpty);

/// Translates a [core.Dance] into the dance-record shape [parseDance] reads.
///
/// The translation is deliberately thin: the five fields [parseDance] reads
/// (title, form, formation, progression and figures). Its figures are
/// [dancedFigures], so a `sequence`
/// arrives as its children (and a flagged sequence's flag on its last child).
/// Beyond that it does things the source did not, these among them: it may
/// supply the progression flag (see [assumedProgressionIndex]), it reads a slide
/// after a balanced long wave as the Rory O'More it is (see
/// [_slidesTheWave]), it reads a single-file circle around the major set to
/// N2 as the promenade along the set it is (see [_promenadesAroundTheSet]),
/// it reads a hall figure noted "backwards" as a line backing along the hall
/// (see [_hallBackwards]), it reads a swing noted "face up" or "finish
/// proper" as finishing facing up (see [_swingNoteFacing]), and it reads a
/// half hey noted "face N2" as three passes stopping at the next neighbours
/// (see [_heyStopsAtNextNeighbours]), and, on the reading that makes it the
/// progression, it reads a weave noted with two legs of passes as weaving two
/// places (see [_twoLegWeaveNote]). The import writes those last three into
/// params itself since 2026-12-29 (taxonomy v42), so the note readings are for
/// dances imported before. It also marks a roll away where the
/// guiding dancer stays put, which a figure in memory tells by its flag alone
/// and a record by a marker (see [_staysPutMarker]).
///
/// A single-file promenade around the major set, when the dance has one, is
/// the progression on every reading, so no retry below moves it (agent's
/// call).
///
/// Set [useNextNeighborsFallback] to place the progression by
/// [nextNeighborsProgressionIndex] instead. That is the retry
/// [runCoreDance] makes when the positional rule does not compile; it is not a
/// better rule, only a second guess, and it warns just as loudly. On that
/// retry a Double or Triple dance also gets its later progressions by
/// [laterNeighborsProgressionIndex] (N3, then N4), reported in
/// [BridgedDance.laterProgressionsAt], and its last one by
/// [lastProgressionIndex] when those placed every progression but it. A
/// Quadruple gets its fourth that way only after N3 and N4.
///
/// Set [usePartialPassFallback] instead to place it by
/// [partialPassProgressionIndex], the hey marked "~": the third reading
/// [runCoreDance] tries. Set [useRoleAllemandeFallback] to place it by
/// [roleAllemandeProgressionIndex], the fourth and last. Neither places later
/// progressions.
///
/// Set [useFaceNextReading] to place the progressions on the "face next"
/// figures ([faceNextProgressionIndexes]), which [runCoreDance] tries
/// before every other reading.
///
/// Set [useAlternatingReading] to place an alternating dance's two
/// progressions on the same figure each time through
/// ([alternatingProgressionIndexes]), which [runCoreDance] tries next.
///
/// Set [useDiagonalTradeReading] to place both progressions of a Double
/// dance on its one couples trade on the diagonal, or with none, on its one
/// two-place weave ([diagonalTradeProgressionIndex]), which [runCoreDance]
/// tries after that.
/// A Triple dance's trade takes two, and its third is placed by the first
/// mention of the fourth neighbours after it, or else by
/// [lastProgressionIndex].
BridgedDance bridgeCoreDance(
  core.Dance dance, {
  bool useNextNeighborsFallback = false,
  bool usePartialPassFallback = false,
  bool useRoleAllemandeFallback = false,
  bool useFaceNextReading = false,
  bool useAlternatingReading = false,
  bool useDiagonalTradeReading = false,
}) {
  assert(
    [
          useNextNeighborsFallback,
          usePartialPassFallback,
          useRoleAllemandeFallback,
          useFaceNextReading,
          useAlternatingReading,
          useDiagonalTradeReading,
        ].where((on) => on).length <=
        1,
    'the retries are separate readings',
  );
  final figures = _requireDecoded(dance);
  final flagged = figures.any((figure) => figure.progression);
  // A single-file promenade around the major set is the progression on every
  // reading, so a retry never moves the progression off it (agent's call).
  final aroundAt = flagged ? null : _aroundTheSetIndex(figures);
  final faceNextAt = useFaceNextReading && !flagged && aroundAt == null
      ? faceNextProgressionIndexes(dance)
      : null;
  final alternatingAt = useAlternatingReading && !flagged && aroundAt == null
      ? alternatingProgressionIndexes(dance)
      : null;
  final diagonalAt = useDiagonalTradeReading && !flagged && aroundAt == null
      ? diagonalTradeProgressionIndex(dance)
      : null;
  final assumedAt = flagged
      ? null
      : faceNextAt?.first ??
            alternatingAt?.first ??
            diagonalAt ??
            aroundAt ??
            (useRoleAllemandeFallback
                ? roleAllemandeProgressionIndex(dance)
                : usePartialPassFallback
                ? partialPassProgressionIndex(dance)
                : useNextNeighborsFallback
                ? nextNeighborsProgressionIndex(dance)
                : assumedProgressionIndex(dance));
  // A double progression places its second progression by the first N3
  // mention, and a triple its third by N4, on the same retry (user-ruled
  // 2026-11-23); the last one no mention places is the "~" hey or the last
  // figure ([lastProgressionIndex], agent's call ratified 2026-12-03).
  final rounds = _progressionRounds(dance);
  final laterAt = <int>[...?faceNextAt?.skip(1), ...?alternatingAt?.skip(1)];
  final laterWhy = <String>[
    for (final _ in laterAt)
      alternatingAt != null
          ? 'the dance goes through the tune twice and progresses on the '
                'same figure each time through'
          : 'the source ends this figure "face next" too, as it ends one for '
                'each progression',
  ];
  // A Triple dance's diagonal couples trade carries two of its progressions;
  // the third is placed as a multiple progression's last one is: by the
  // first mention of the fourth neighbours after it, or else the "~" hey or
  // the last figure ([lastProgressionIndex]) *(agent's call, 2026-12-09,
  // from Hudson's positioning-sheet grids for Sail the Breakers, Caller's
  // Box 14276)*.
  if (diagonalAt != null && rounds == 3) {
    final carrier = figures[diagonalAt].move == 'zig_zag'
        ? 'the two-place weave'
        : 'the couples trade on the diagonal';
    final byN4 = laterNeighborsProgressionIndex(dance, n: 4, after: diagonalAt);
    final last = byN4 == null
        ? lastProgressionIndex(dance, after: diagonalAt)
        : null;
    if (byN4 != null) {
      laterAt.add(byN4);
      laterWhy.add(
        '$carrier carries two progressions of this '
        'Triple dance, and this is where the first mention of '
        '${_laterNeighbours[4]!.label} (${_laterNeighbours[4]!.key}) puts '
        'the third',
      );
    } else if (last != null) {
      laterAt.add(last.at);
      laterWhy.add(
        '$carrier carries two progressions of this '
        'Triple dance, and ${last.why}',
      );
    }
  }
  // A dance with several progressions and one such allemande for each
  // progresses on every one of them (user-ruled 2026-12-06 for Half Nelson,
  // which no longer compiles now that "next" counts from the start;
  // fundamentals §10.14).
  if (useRoleAllemandeFallback && assumedAt != null && rounds >= 2) {
    final later = roleAllemandeIndexes(dance).skip(1).toList();
    if (later.length == rounds - 1) {
      for (final at in later) {
        laterAt.add(at);
        laterWhy.add(
          'the dance has one allemande of a role with the next neighbours '
          'for each progression',
        );
      }
    }
  }
  if (useNextNeighborsFallback && assumedAt != null) {
    var previous = assumedAt;
    for (var n = 3; n <= 4 && n <= rounds + 1; n++) {
      final at = laterNeighborsProgressionIndex(dance, n: n, after: previous);
      if (at == null) break;
      laterAt.add(at);
      laterWhy.add(
        'this is where the first mention of '
        '${_laterNeighbours[n]!.label} (${_laterNeighbours[n]!.key}) puts it',
      );
      previous = at;
    }
    final last = aroundAt == null
        ? lastProgressionIndex(dance, after: previous)
        : null;
    if (laterAt.length == rounds - 2 && last != null) {
      laterAt.add(last.at);
      laterWhy.add(last.why);
    }
  }
  final warnings = <Warning>[
    if (assumedAt != null)
      Warning(
        WarningKind.assumedProgression,
        opIndex: assumedAt,
        detail:
            'the source flagged no figure as the progression, so figure '
            '${assumedAt + 1} '
            '(${assumedAt == aroundAt ? 'promenade' : figures[assumedAt].move}) '
            'was assumed '
            'to be it'
            '${aroundAt != null ? ', because a single-file promenade around '
                      'the major set carries every dancer on to the next '
                      'neighbours' : ''}'
            '${useNextNeighborsFallback && aroundAt == null ? ', because ${laterAt.length + 1 == rounds && rounds > 1 ? 'this reading places every progression of the dance' : 'the positional rule did not compile'} '
                      'and this is where the first mention of the '
                      'next neighbours (nextNeighbors, N2) puts it' : ''}'
            '${faceNextAt != null ? ', because the source ends it "face next", and ends one '
                      'figure so for each progression the dance makes' : ''}'
            '${alternatingAt != null ? ', because the dance goes through the tune twice and '
                      'progresses once each time, on the same figure' : ''}'
            '${diagonalAt != null ? ', because ${figures[diagonalAt].move == 'zig_zag' ? 'it weaves two places' : 'it trades couples on the diagonal'}, which '
                      '${rounds == 3 ? 'carries two progressions of a Triple dance' : 'carries both progressions of a Double dance'}' : ''}'
            '${usePartialPassFallback && aroundAt == null ? ', because the earlier placements '
                      'did not compile and this is the last hey whose final '
                      'pass the source marks partial ("~")' : ''}',
      ),
    for (final (step, at) in laterAt.indexed)
      Warning(
        WarningKind.assumedProgression,
        opIndex: at,
        detail:
            'the source flagged no figure as the progression, so figure '
            '${at + 1} (${figures[at].move}) was assumed to be progression '
            '${step + (diagonalAt != null ? 3 : 2)}, because ${laterWhy[step]}',
      ),
  ];

  return BridgedDance(
    record: {
      'title': dance.title,
      'form': dance.form.name,
      'formation': {'shape': rubricFormationKey(dance.formation)},
      'progression': dance.progression.name,
      'figures': [
        for (var index = 0; index < figures.length; index++)
          {
            'move': _slidesTheWave(figures, index)
                ? 'rory_o_more'
                : index == aroundAt
                ? 'promenade'
                : figures[index].move,
            'params': _slidesTheWave(figures, index)
                ? _roryParams(figures, index)
                : index == aroundAt
                ? _aroundTheSetParams(figures[index])
                : {
                    ..._recordParams(figures[index].params),
                    ..._staysPutMarker(figures[index]),
                    'eighths': ?_circleEighths(figures[index]),
                    if (figures[index].move == 'star_promenade')
                      ..._starCentre(figures[index]),
                    if (figures[index].move == 'zig_zag' &&
                        _noteSays(figures[index], _twoFacedLine))
                      'ender': 'allemande',
                    if (_twoLegWeaveNote(figures[index]) &&
                        (index == diagonalAt ||
                            (figures[index].progression &&
                                rounds >= 2 &&
                                figures.where((f) => f.progression).length ==
                                    1)))
                      'places': 2,
                    if (_hallBackwards(figures[index])) 'facing': 'backward',
                    'endFacing':
                        ?_swingNoteFacing(figures[index]) ??
                        _staplerEndFacing(figures, index),
                    if (_heyStopsAtNextNeighbours(figures[index])) ...{
                      'length': 'lessThanHalf',
                      'meetTarget': 'nextNeighbors',
                    },
                  },
            if (figures[index].progression ||
                index == assumedAt ||
                laterAt.contains(index))
              'progression': true,
          },
      ],
    },
    warnings: warnings,
    assumedProgressionAt: assumedAt,
    laterProgressionsAt: laterAt,
  );
}

/// Whether [figure] is a half hey Caller's Box writes as "Hey 1/2 (…); face
/// N2", which the import kept until 2026-12-29 as a half hey whose note ends
/// with the clause `face N2`; it now writes the length and target. Hudson ruled (2026-11-24) that this wording, and only this one,
/// is a less-than-half hey stopping at the next neighbours. A hey with a
/// ricochet on either centre meeting, or with its last pass marked partial
/// ("~", [_partialLastPassNote]), is left as the import read it (agent's
/// call).
bool _heyStopsAtNextNeighbours(core.Figure figure) {
  if (figure.move != 'hey' || figure.params['length'] != 'half') return false;
  if (figure.params['rico1'] == true || figure.params['rico2'] == true) {
    return false;
  }
  final clauses = [
    for (final clause in (figure.note ?? '').split(';')) clause.trim(),
  ];
  return clauses.last == 'face N2' && !clauses.contains(_partialLastPassNote);
}

/// Whether [figure] is a single-file promenade around the major set to the
/// next neighbours, which the Caller's Box import reads as a single-file
/// circle noted "around the major set to N2", or, since the taxonomy-v40
/// sync, as a single-file `promenade` along the set with `destination:
/// nextNeighbors` and the note "around the major set" ([_promenadeAroundTheSet]).
///
/// Hudson ruled (2026-11-24) that it is a promenade along the set, single
/// file, and the bridge writes it as one ([_aroundTheSetParams]). A note
/// naming a counter-rotation ("women ccw in center, men cw on outside") is a
/// different figure and is left alone (agent's call).
///
/// The note must be that phrase alone, or the phrase and one bracketed
/// annotation, in any letter case, and the circle must not name a number of
/// places: other words after the phrase are figures or counts this reading
/// would drop, so such a circle is left as it is (agent's call). For the same
/// reason an annotation that names a place in the set ("center", "inside",
/// "ring"), a rotation ("cw", "ccw", "counter…") or a count ("twice", "2x",
/// "all the way") leaves it alone too. That keeps the count only for the
/// circle the import wrote before v40; the import's own promenade
/// ([_promenadeAroundTheSet]) left alone is not placed as the progression
/// but is still danced to its stated destination, one place to the next
/// neighbours, so its count is dropped (agent's call, 2026-11-25, from
/// Hudson's ruling that the destination says how far it travels).
///
/// Only a top-level figure is read this way, and only the first: the bridge
/// rewrites that one figure, the one it takes as the progression, and leaves
/// any other noted circle, one inside a `modifier` included, as the import
/// read it.
bool _promenadesAroundTheSet(core.Figure figure) {
  if (figure.move == 'promenade') return _promenadeAroundTheSet(figure);
  if (figure.move != 'circle' ||
      figure.params['singleFile'] != true ||
      figure.params['places'] != null) {
    return false;
  }
  final match = _aroundTheSetNote.firstMatch((figure.note ?? '').trim());
  if (match == null) return false;
  return !_otherAnnotation.hasMatch(match.group(1) ?? match.group(2) ?? '');
}

/// The import's own shape for the same line since the taxonomy-v40 sync: a
/// single-file promenade along the set to the next neighbours, noted "around
/// the major set", after any annotation the line kept. The same annotations
/// that leave the circle alone leave this one unplaced too (agent's call);
/// see [_promenadesAroundTheSet] for what then happens to it.
bool _promenadeAroundTheSet(core.Figure figure) {
  final params = figure.params;
  if (params['singleFile'] != true ||
      params['where'] != 'along' ||
      params['destination'] != 'nextNeighbors' ||
      params['places'] != null) {
    return false;
  }
  final clauses = [
    for (final clause in (figure.note ?? '').split(';')) clause.trim(),
  ];
  if (clauses.last.toLowerCase() != 'around the major set') return false;
  return clauses.length <= 2 &&
      !clauses.take(clauses.length - 1).any(_otherAnnotation.hasMatch);
}

final _aroundTheSetNote = RegExp(
  r'^around the major set to N2'
  r'(?:\s*(?:\(([^()\[\]]*\S[^()\[\]]*)\)|\[([^()\[\]]*\S[^()\[\]]*)\]))?$',
  caseSensitive: false,
);

final _otherAnnotation = RegExp(
  r'\b(?:center|centre|middle|inside|outside|rings?|cw|ccw|counter\w*|'
  r'clockwise|twice|\d+\s*x|all the way)\b',
  caseSensitive: false,
);

/// The first top-level figure that is a single-file promenade around the
/// major set ([_promenadesAroundTheSet]), or `null`.
int? _aroundTheSetIndex(List<core.Figure> figures) {
  for (var index = 0; index < figures.length; index++) {
    if (_promenadesAroundTheSet(figures[index])) return index;
  }
  return null;
}

/// The promenade [figure] is danced as: the import's own promenade as it
/// stands, or one built from the circle the import wrote before v40, which
/// states the next neighbours its line names ("to N2"), since the destination
/// says how far the promenade travels *(user-ruled 2026-11-25)*.
Map<String, Object?> _aroundTheSetParams(core.Figure figure) =>
    figure.move == 'promenade'
    ? _recordParams(figure.params)
    : _circleAroundTheSetParams(figure);

Map<String, Object?> _circleAroundTheSetParams(core.Figure figure) => {
  'where': 'along',
  'singleFile': true,
  'direction': (figure.params['direction'] ?? 'left') == 'right'
      ? 'counterclockwise'
      : 'clockwise',
  'destination': 'nextNeighbors',
  'beats': ?figure.params['beats'],
};

/// Whether figure [index] is a slide along the set straight after a balance
/// in a long wave, which is a Rory O'More *(user-ruled 2026-11-23)*.
///
/// Caller's Box writes the figure as two lines, "Balance long wave" and
/// "Slide right (past N)", and the import reads them as `form_long_waves`
/// and `slide_along_set`. Danced from the wave, the slide is each dancer
/// sliding past to their own side: `rory_o_more`, which slides a set already
/// in a wave as it stands. Its own balance is already danced by the
/// `form_long_waves` before it, so the record states `balance: false`. See
/// [_roryParams] for the rest of the record.
bool _slidesTheWave(List<core.Figure> figures, int index) =>
    index > 0 &&
    figures[index].move == 'slide_along_set' &&
    figures[index - 1].move == 'form_long_waves' &&
    figures[index - 1].params['balance'] == true;

/// The `rory_o_more` params for the slide at [index], which
/// [_slidesTheWave] has matched.
///
/// The direction is the slide's own, with `slide_along_set`'s default of
/// `left` written out, because `rory_o_more` defaults to `right`. A wave
/// formed with a later neighbour set ("N2R") passes that set on as `who`, so
/// the slide is checked and danced as any figure naming that set is: in place
/// once the progressions have brought those couples together, and refused
/// while they still stand a grouping apart. *(Agent's call: measured on the
/// corpus, carrying it compiled four dances that dropping it did not, and lost
/// none.)*
Map<String, Object?> _roryParams(List<core.Figure> figures, int index) {
  final slide = figures[index].params;
  final whom = figures[index - 1].params['whom'];
  return {
    'balance': false,
    'slide': slide['slide'] == 'right' ? 'right' : 'left',
    'beats': ?slide['beats'],
    if (whom is String && whom.endsWith('Neighbors')) 'who': whom,
  };
}

/// [params] as the record carries them: a container's child figures become
/// figure records in their own right, as [parseDance] reads them.
Map<String, Object?> _recordParams(Map<String, Object?> params) => {
  for (final entry in params.entries)
    entry.key: entry.key == 'figures' && entry.value is List
        ? [
            for (final child in entry.value! as List)
              if (child is core.Figure)
                {
                  'move': child.move,
                  'params': {
                    ..._recordParams(child.params),
                    ..._staysPutMarker(child),
                    if (_hallBackwards(child)) 'facing': 'backward',
                    'endFacing': ?_swingNoteFacing(child),
                  },
                  if (child.progression) 'progression': true,
                }
              else
                child,
          ]
        : entry.value,
};

/// The marker a stay-put roll away carries in a record, for a [figure] that
/// is one. In a [core.Figure], `halfSashay: false` on a `roll_away` says the
/// guiding dancer stays put (taxonomy v41, #2736). A record can also hold
/// that `false` from a build before v41, where it was the plain default, and
/// [parseDance] tells the two apart by the marker core's figure codec stores
/// beside a stay put ([core.rollAwayStaysPutMarker]), which a figure in
/// memory never holds. Without it the parser read every stay-put roll away
/// the import produced as an ordinary one and danced it as a trade.
Map<String, Object?> _staysPutMarker(core.Figure figure) =>
    figure.move == 'roll_away' && figure.params['halfSashay'] == false
    ? const {core.rollAwayStaysPutMarker: true}
    : const {};

/// The figure that stands for [figure] when the importer asks what move a line
/// is: a `modifier`'s main figure, its first child, which the later ones only
/// change the styling of; otherwise [figure] itself.
///
/// So "slice left while partner roll away" opens a Becket dance with a slice,
/// and is where it progresses *(user-ruled 2026-11-23: a modifier carrying the
/// progression carries it for its main figure)*.
core.Figure _mainFigure(core.Figure figure) =>
    figure.move == 'modifier' && figure.subFigures.isNotEmpty
    ? figure.subFigures.first
    : figure;

/// The danced figure that the role-allemande reading places the progression
/// on: the first allemande of one role with the next neighbours' dancers of
/// that role (`who: nextRole1s` or `nextRole2s`), on its own line, as a
/// modifier's main figure, or as a part of a meanwhile *(user-ruled 2026-12-01: in Mary Cay's Reel "the
/// nextRole2s allemande is the progression", not always but "likely many
/// others")*. The first rather than the last, and only an allemande, are the
/// agent's calls. Null when the source flags a figure itself or has no such
/// allemande. It is tried first when that allemande turns an odd number of
/// quarters, and so is danced one grouping over (fundamentals §10.14);
/// otherwise only when none of the three readings before it compiled as a
/// full pass.
int? roleAllemandeProgressionIndex(core.Dance dance) {
  final figures = _requireDecoded(dance);
  if (figures.any((figure) => figure.progression)) return null;
  return roleAllemandeIndexes(dance).firstOrNull;
}

/// Every danced figure that is, or holds, an allemande of one role with the
/// next neighbours' dancers of that role ([_roleAllemandeIn]), in order.
List<int> roleAllemandeIndexes(core.Dance dance) {
  final figures = _requireDecoded(dance);
  return [
    for (var index = 0; index < figures.length; index++)
      if (_roleAllemandeIn(figures[index]) != null) index,
  ];
}

/// The allemande of one role with the next neighbours' that [figure] is, or
/// holds as a modifier's main figure or as a part of a meanwhile (Mary Cay's
/// "N2 women allemande left 3/4 || Men shift left"), or `null`.
core.Figure? _roleAllemandeIn(core.Figure figure) {
  bool isOne(core.Figure f) =>
      f.move == 'allemande' &&
      (f.params['who'] == 'nextRole1s' || f.params['who'] == 'nextRole2s');
  final main = _mainFigure(figure);
  if (isOne(main)) return main;
  final parts = figure.params['figures'];
  if (figure.move == 'meanwhile' && parts is List) {
    for (final part in parts) {
      if (part is core.Figure && isOne(part)) return part;
    }
  }
  return null;
}

/// Which figure to treat as the progression when the source never said.
///
/// The Caller's Box has nowhere to record this. Its figure lines are prose, and
/// unlike ContraDB's markup — which the sibling adapter reads for an explicit
/// marker — there is no structural marker to carry across, so every dance
/// imported from it arrives with no figure flagged.
///
/// The rule is a rule rather than a search on purpose: it never tries a
/// placement to see what compiles. First, in any formation, a **single-file
/// promenade around the major set to N2** progresses: Hudson ruled
/// (2026-11-24) that it carries every dancer on to the next neighbours, and
/// taking it as the progression is the agent's call. Outside Becket the rule
/// is otherwise positional, apart
/// from an arch and dive after a hall figure (below). **The last figure
/// progresses**, which is where contra choreography
/// overwhelmingly puts it — the dance ends standing with the next couple. In
/// Becket it reads only which move a figure is, never what it does to the set.
///
/// The exception is a **Becket dance**, whose dancers progress along the set
/// rather than through it, on the obvious move:
///
/// - One that **opens with a slide left** (or a slice left, which lands
///   exactly like one) progresses on it. A slide left at the top of the dance
///   *is* the progression: it hands the couple to the next one, and everything
///   after it is danced with the new neighbours. Reading the final figure there
///   would place the progression a full time through the dance away from where
///   it happens.
/// - Otherwise its **first diagonal chain or pass through along the set**
///   progresses (user-ruled 2026-11-23), or its first diagonal right and left
///   through (agent's call 2026-11-24), diagonal half hey or diagonal pass
///   through (agent's call 2026-12-09).
/// - In a **single-progression dance whose only slide or slice** (counting
///   those inside containers, but not a Rory O'More's slide) is one couple
///   sliding once along the set, a `slide_along_set` or a straight slice by
///   couple, that slide counts as a move along the set too, in either
///   direction and wherever it falls, so the first of it and the moves above
///   progresses. Hudson ruled this for Apogee (report note, 2026-11-24: "the
///   slide_along_set right is the progression"); applying it to every such
///   dance, with its limits, was the agent's proposal, ratified by the user
///   2026-11-24. A dance whose source
///   states no progression tier imports as single and is included.
///
/// Only a Becket dance with none of these falls back to the last figure.
///
/// Outside Becket, an **arch and dive straight after a hall figure**
/// progresses (user-ruled 2026-11-24): "in a line of four, go up the hall;
/// ones arch, twos dive" bends the line into a ring and trades the couples on
/// to their next neighbours. The first such arch is the one taken. Every
/// other non-Becket dance falls back to the last figure.
///
/// Returns `null` only for a dance with no figures. *(User-ruled.)*
int? assumedProgressionIndex(core.Dance dance) {
  final figures = _requireDecoded(dance);
  if (figures.isEmpty) return null;

  // A single-file promenade around the major set to N2 carries everyone on
  // to the next neighbours (user-ruled 2026-11-24), so it is the progression
  // wherever it falls (agent's call).
  final aroundAt = _aroundTheSetIndex(figures);
  if (aroundAt != null) return aroundAt;

  final shape = dance.formation.shape;
  final isBecket =
      shape == core.FormationShape.becketCw ||
      shape == core.FormationShape.becketCcw;
  if (isBecket) {
    final opener = _mainFigure(figures.first);
    // `slide` defaults to `left` upstream, so an unparameterised slide is a
    // slide left and must be read as one.
    // A slice lands like a slide (user-ruled 2026-11-22), so a Becket dance
    // opening with a slice left progresses there too. Its direction is
    // carried under `slice` rather than `slide`, defaulting to `left` as well.
    final direction = switch (opener.move) {
      'slide_along_set' => opener.params['slide'] ?? 'left',
      // Only a straight return, which is one slide. A diagonal return (a
      // "Double slice") flagged is two progressions (user-ruled 2026-11-23),
      // and single-progression dances open with one too, so it is not
      // assumed here (agent's call).
      'slice' when (opener.params['return'] ?? 'straight') == 'straight' =>
        opener.params['slice'] ?? 'left',
      _ => null,
    };
    if (direction == 'left') return 0;

    // Otherwise a Becket dance progresses on its first move along the set:
    // a diagonal chain, which sends the chainers to the next hands four, a
    // diagonal right and left through (agent's call 2026-11-24, by analogy:
    // it trades whole couples with the next hands four), or a pass through
    // along the set. (User-ruled 2026-11-23: Becket progressions
    // are usually the obvious move.) The couples may not stand together at an
    // end until a figure or two later; the compiler holds the progression
    // until they do (`OperationInvocation.applyHolding`); a diagonal right and
    // left through is its own progression and is never held.
    //
    // In a single-progression dance whose only slide or slice is one couple
    // sliding once, that slide is a move along the set too, in either
    // direction (Hudson's Apogee note, 2026-11-24; generalising it, with
    // these limits, was ratified by the user 2026-11-24). Slides inside
    // containers count towards "only"; a Rory O'More's slide does not count
    // at all, since a Rory O'More is not its own progression.
    var slideCount = 0;
    int? slideIndex;
    for (var index = 0; index < figures.length; index++) {
      if (_slidesTheWave(figures, index)) continue;
      final here = _slidesIn(figures[index]);
      if (here > 0) slideIndex = index;
      slideCount += here;
    }
    final soleSlide =
        dance.progression == core.Progression.single &&
            slideCount == 1 &&
            _slidesAlongTheSet(_mainFigure(figures[slideIndex!]))
        ? slideIndex
        : null;
    for (var index = 0; index < figures.length; index++) {
      if (index == soleSlide) return index;
      if (_movesAlongTheSet(_mainFigure(figures[index]))) return index;
    }
  }

  // Outside Becket, an arch and dive straight after a hall figure progresses
  // (user-ruled 2026-11-24: the line bends into a ring and the arch and dive
  // carries the couples on). Testing for any hall figure, whatever its ender
  // or leaders, rather than for a line of four, is the agent's call: the
  // bridge reads which move a figure is, never what it leaves.
  if (isBecket) return figures.length - 1;
  for (var index = 1; index < figures.length; index++) {
    final before = _mainFigure(figures[index - 1]).move;
    if (_mainFigure(figures[index]).move == 'arch_and_dive' &&
        (before == 'up_the_hall' || before == 'down_the_hall')) {
      return index;
    }
  }

  return figures.length - 1;
}

/// Whether [figure] is a Becket progression move: a `chain` or
/// `right_left_through` on either diagonal, a half `hey` on either diagonal
/// without a ricochet (danced as that right and left through, user-ruled
/// 2026-12-05), or a `pass_through` along the set or on either diagonal.
/// The direction is carried under `where` upstream; `pass_through` defaults to
/// `along` (as the compiler's `PassThrough` does).
bool _movesAlongTheSet(core.Figure figure) => switch (figure.move) {
  'chain' => switch (figure.params['where']) {
    'leftDiagonal' || 'rightDiagonal' => true,
    _ => false,
  },
  'pass_through' =>
    (figure.params['where'] ?? 'along') == 'along' ||
        _tradesCouplesOnTheDiagonal(figure),
  'right_left_through' => switch (figure.params['where']) {
    'leftDiagonal' || 'rightDiagonal' => true,
    _ => false,
  },
  'hey' => _tradesCouplesOnTheDiagonal(figure),
  _ => false,
};

/// Whether [figure] is one couple sliding once along the set: a
/// `slide_along_set`, or a `slice` by couple with a straight return (a
/// diagonal return is a double slice, and a slice by dancer is deferred).
bool _slidesAlongTheSet(core.Figure figure) => switch (figure.move) {
  'slide_along_set' => true,
  'slice' =>
    (figure.params['return'] ?? 'straight') == 'straight' &&
        (figure.params['by'] ?? 'couple') == 'couple',
  _ => false,
};

/// How many `slide_along_set` and `slice` figures [figure] is or contains,
/// counting every child of a container.
int _slidesIn(core.Figure figure) =>
    (const {'slide_along_set', 'slice'}.contains(figure.move) ? 1 : 0) +
    figure.subFigures.fold(0, (sum, child) => sum + _slidesIn(child));

/// The one alternative placement the *record itself* suggests, for when the
/// positional rule of [assumedProgressionIndex] does not compile.
///
/// A figure that reaches for `nextNeighbors` is naming the couple this hands
/// four has not met yet, so the progression must already have happened when it
/// is danced. The figure **immediately before the first such mention** is
/// therefore the latest point the progression can sit and still leave that
/// reach meaning what it says. *(User-ruled.)*
///
/// **Notes count as well as params** *(user-ruled 2026-11-23)*. Caller's Box
/// uses N2 for the rest of a dance after its progression, and the import keeps
/// some of those mentions only as the figure's note:
/// - a note that dances *with* the next neighbours ("[with N2]", which the
///   import writes `with nextNeighbors`) reaches for them, as a param does;
/// - a note that ends *facing* them ("face N2") says the progression is done by
///   the end of that figure, so the figure itself is the placement; a walk
///   forward to them ("Walk forward to N2", [_walksToNextNeighbours]) does
///   the same;
/// - a weave the line to them ("R;L to N2; L", [_weavesToNextNeighbours], or
///   since taxonomy v41 a one-place weave with `destination: nextNeighbors`)
///   is the progression itself, unless the figure also names `nextNeighbors`
///   in another param, which places the progression before it as above; it
///   is never skipped as an excursion.
///
/// A dance that names the next neighbours and later names plain `neighbors`
/// again has left its minor set and come back, so that N2 is not a
/// progression marker: a note-only mention other than a weave to N2 followed
/// by such a figure is skipped, and the scan goes on to the next mention. A mention carried in a
/// param keeps its earlier ruling and is never skipped. A hey's `meetTarget`
/// is the exception, whatever the dance came from: it says whom the hey ends
/// facing, so it is read as the note "face N2" is ([_heyEndsFacing]; agent's
/// call, 2026-12-29). A note clause that
/// speaks of only some dancers or of other neighbours too is not a mention
/// (see [_partialMention]).
///
/// This reads the figures' parameters and notes, not the compiled state: it is
/// the same kind of positional reasoning as [assumedProgressionIndex], with the
/// record supplying the landmark instead of the formation. Nothing here
/// inspects where dancers ended up, which the compiler forbids as a basis for
/// progression.
///
/// Returns `null` when no figure mentions the next neighbours (or every
/// note mention is an excursion), or when the first mention reaches for them
/// in the opening figure and so has nothing before it.
int? nextNeighborsProgressionIndex(core.Dance dance) {
  final figures = _requireDecoded(dance);
  for (var index = 0; index < figures.length; index++) {
    final figure = figures[index];
    if (_namesNextNeighbors(figure)) return index == 0 ? null : index - 1;
    final reaches = _noteReaches(figure);
    if (_weavesToNextNeighbours(figure)) return index;
    final faces = _noteFaces(figure) || _walksToNextNeighbours(figure);
    if (!reaches && !faces) continue;
    if (figures.skip(index + 1).any(_namesNeighbors)) continue;
    if (reaches) return index == 0 ? null : index - 1;
    return index;
  }
  return null;
}

/// Whether [figure], or any figure inside it, names `nextNeighbors` in a param.
///
/// A container's children are danced in its slot, so a roll away with the next
/// neighbours inside a modifier reaches for them as surely as one on its own
/// line. *(Agent's call, 2026-11-23.)*
///
/// A weave's `destination` (taxonomy v41, #2705) is not such a mention: it is
/// where the weave ends, the weave to them that [_weavesToNextNeighbours]
/// reads as the progression itself, as the note "R;L to N2" was before v41.
/// *(Agent's call, 2026-12-12.)*
bool _namesNextNeighbors(core.Figure figure) =>
    _mentionValues(
      figure,
    ).any((value) => value == 'nextNeighbors' || value == 'nextNeighbor') ||
    figure.subFigures.any(_namesNextNeighbors);

/// [figure]'s own param values that can mention a neighbour set: every one
/// but a weave's `destination` (taxonomy v41, #2705), which is where the
/// weave ends, read by [_weavesTo] as the progression itself rather than as a
/// figure danced with those neighbours *(agent's call, 2026-12-12)*, and a
/// hey's `meetTarget`, whom it ends facing ([_heyEndsFacing]).
Iterable<Object?> _mentionValues(core.Figure figure) => [
  for (final MapEntry(key: key, value: value) in figure.params.entries)
    if (!(figure.move == 'zig_zag' && key == 'destination') &&
        !(figure.move == 'hey' && key == 'meetTarget'))
      value,
];

/// Whether [figure], or a figure inside it, is a hey whose `meetTarget` is
/// [neighbours]: the import's reading, since taxonomy v42, of "Hey …; face
/// N2", which it kept as the note "face N2" before. A partial hey stops as it
/// meets them and a half or full one ends facing them, so either is read as
/// that note was. *(Agent's call, 2026-12-29.)*
bool _heyEndsFacing(core.Figure figure, String neighbours) =>
    (figure.move == 'hey' && figure.params['meetTarget'] == neighbours) ||
    figure.subFigures.any((child) => _heyEndsFacing(child, neighbours));

/// Whether [figure], or a figure inside it, is a one-place weave whose
/// `destination` is [neighbours] (taxonomy v41, #2705): the import's reading
/// of "(R;L to N2)", which until v41 it kept as the note "R;L to N2".
bool _weavesTo(core.Figure figure, String neighbours) =>
    (figure.move == 'zig_zag' &&
        figure.params['destination'] == neighbours &&
        (figure.params['places'] ?? 1) == 1) ||
    figure.subFigures.any((child) => _weavesTo(child, neighbours));

/// Whether [figure], or any figure inside it, names plain `neighbors`.
bool _namesNeighbors(core.Figure figure) =>
    _mentionValues(
      figure,
    ).any((value) => value == 'neighbors' || value == 'neighbor') ||
    figure.subFigures.any(_namesNeighbors);

/// A note clause that dances with the next neighbours: "with N2", or the
/// import's `with nextNeighbors`, possibly with other dancers listed
/// alongside ("with N2, shadow", "with shadow and N2"). Only a list of names
/// may sit between "with" and N2, so "with partner, to N2" is not a mention.
final _withNextNeighbors = RegExp(
  r'\bwith\s+(?:\w+\s*(?:,|\band\b)\s*)*(N2|nextNeighbors?)\b',
);

/// The amount a `circle`'s note states in eighths of a turn ("3/8" is 3),
/// when it is an odd number of eighths that the import rounded to the
/// figure's `places` (`docs/fundamentals.md` §8.5.13), else `null`.
int? _circleEighths(core.Figure figure) {
  if (figure.move != 'circle') return null;
  final match = _eighthsNote.firstMatch((figure.note ?? '').trim());
  if (match == null) return null;
  final eighths =
      int.parse(match.group(1) ?? '0') * 8 + int.parse(match.group(2)!);
  if (eighths.isEven) return null;
  final places = figure.params['places'];
  if (places is! int || places != (eighths + 1) ~/ 2) return null;
  return eighths;
}

/// The centre pair a `star_promenade` states, as the record's `centre` and
/// `centreHand`, or nothing when it states none (§8.5.16). Caller's Box writes
/// it as "(WR)": since `compendium_core`'s taxonomy v41 (#2789) the import
/// fills the figure's `center` and `centerHand` params; before that it kept
/// the note "role2s by the right in the center", which is still read for a
/// figure stored that way. Only a role centre is read, as before.
Map<String, String> _starCentre(core.Figure figure) {
  final centre = figure.params['center'];
  final hand = figure.params['centerHand'];
  if ((centre == 'role1s' || centre == 'role2s') &&
      (hand == 'right' || hand == 'left')) {
    return {'centre': centre! as String, 'centreHand': hand! as String};
  }
  final stated = {
    for (final match in _starCentreNote.allMatches(figure.note ?? ''))
      (match.group(1)!, match.group(2)!),
  };
  // Two different centres in one note say nothing usable.
  if (stated.length != 1) return const {};
  final (noteCentre, noteHand) = stated.single;
  return {'centre': noteCentre, 'centreHand': noteHand};
}

final _starCentreNote = RegExp(
  r'\b(role1s|role2s) by the (right|left) in the center\b',
);

/// A note that is only an amount in eighths: "3/8", "1 & 3/8".
final _eighthsNote = RegExp(r'^(?:([0-9]+)\s*(?:&|and)\s*)?([0-9]+)\s*/\s*8$');

/// A note clause saying a weave ends in a two-faced line ("Weave the line
/// ...; form two-faced line"), which lands as `ender: allemande` does
/// (`docs/fundamentals.md` §8.5.12).
final _twoFacedLine = RegExp(r'\bform two-faced line\b');

/// A note clause that ends facing the next neighbours: "face N2".
final _faceNextNeighbors = RegExp(r'\bface\s+(N2|nextNeighbors?)\b');

/// A clause that speaks of only some dancers, or of other neighbours too, so
/// does not say the whole hands four has progressed: another neighbour
/// number ("M1 with N2, W1 with N1"), a role or group as the subject of
/// "with" ("Heads with N2"), one dancer of N2 ("face N2 M2"), or phantoms.
final _partialMention = RegExp(
  r'\b(N0|N1|N3|N4|phantoms?)\b'
  r'|\b(M|W|M1|M2|W1|W2|men|women|heads|sides|larks|robins)\s+with\b'
  r'|\bN2\s+[MW]\d',
  caseSensitive: false,
);

/// The note clause the import adds to a figure read from "On slight left
/// diagonal, …": `slight left diagonal` (or right).
final RegExp _slightDiagonal = RegExp(
  r'^\s*slight\s+(left|right)\s+diagonal\s*$',
  caseSensitive: false,
);

/// Whether a `;`-separated clause of [figure]'s note, or of a note inside it,
/// matches [pattern] and speaks of the whole hands four. A container's
/// children are danced in its slot, as for [_namesNextNeighbors] *(agent's
/// call, 2026-11-23)*.
bool _noteSays(core.Figure figure, RegExp pattern, {RegExp? partial}) =>
    (figure.note ?? '')
        .split(';')
        .any(
          (clause) =>
              pattern.hasMatch(clause) &&
              !(partial ?? _partialMention).hasMatch(clause),
        ) ||
    figure.subFigures.any(
      (child) => _noteSays(child, pattern, partial: partial),
    );

bool _noteReaches(core.Figure figure) =>
    _noteSays(figure, _withNextNeighbors) || _namesNextNeighbourRole(figure);

/// Whether [figure], or any figure inside it, names a role among the next
/// neighbours (`nextRole1s`, `nextRole2s`, taxonomy v40) in a param.
///
/// The import used to keep `N2 Men allemande left` as a role figure with the
/// note "with N2"; since v40 it writes `who: nextRole1s` and no note when the
/// two of that role do the figure together (a turn alone keeps the note). It is
/// read as that note was, a note mention that a later plain-neighbours figure
/// can skip as an excursion, so placement is what it was before the sync.
/// *(Agent's call, 2026-12-01.)*
bool _namesNextNeighbourRole(core.Figure figure) =>
    figure.params.values.any(
      (value) => value == 'nextRole1s' || value == 'nextRole2s',
    ) ||
    figure.subFigures.any(_namesNextNeighbourRole);

bool _noteFaces(core.Figure figure) =>
    _noteSays(figure, _faceNextNeighbors) ||
    _heyEndsFacing(figure, 'nextNeighbors');

/// Whether [figure], or any figure inside it, is a walk forward to the next
/// neighbours: "Walk forward to N2", which the import keeps as a
/// `pass_through` noted `to n2`, with the subject who walks if one is stated
/// (`role2s to n2`), any neighbour word the line used (`to neighbor n2`), and
/// any annotation as later `;` clauses. The walk ends facing them, as "face
/// N2" does, so it is read the same way, whichever dancers the line says walk
/// *(agent's call, 2026-12-05, from Hudson's note on Mountains in Sunny
/// Windows, whose neighbour swing after its pass through along is still with
/// the original neighbours)*. Only the N2 reading reads walks; the N3 and N4
/// readings do not (agent's call: no corpus dance depends on one).
bool _walksToNextNeighbours(core.Figure figure) =>
    (figure.move == 'pass_through' &&
        (figure.note ?? '')
            .split(';')
            .any((clause) => _walkToNextNeighbours.hasMatch(clause.trim()))) ||
    figure.subFigures.any(_walksToNextNeighbours);

/// Whether [figure], or a figure inside it, is a weave the line that takes
/// the whole hands four to the next neighbours: "Weave the line with partner
/// (R;L to N2; L)", whose pass list the import keeps in the note, with a
/// clause "to N2" that speaks of no one dancer or other neighbours
/// ([_partialMention]). The weave is the progression *(Hudson's
/// failure-sheet note on Ebb and Flow, Caller's Box #10408, 2026-12-08:
/// "Progression is on figure 1"; reading every such weave this way is the
/// agent's call)*. Since taxonomy v41 (#2705) the import reads a bracket
/// that is only the path, "(L;R to N2)", into `destination: nextNeighbors`
/// and keeps no note, so a one-place weave stating that destination counts
/// too.
bool _weavesToNextNeighbours(core.Figure figure) =>
    (figure.move == 'zig_zag' && _noteSays(figure, _toNextNeighbours)) ||
    _weavesTo(figure, 'nextNeighbors') ||
    figure.subFigures.any(_weavesToNextNeighbours);

final _toNextNeighbours = RegExp(r'\bto\s+N2\b', caseSensitive: false);

/// The note clause the import writes for "Walk forward to N2".
final _walkToNextNeighbours = RegExp(
  r'^(?:\w+\s+)?to\s+(?:(?:neighbou?rs?|n)\s+)?n2$',
  caseSensitive: false,
);

/// The spellings of the farther neighbour sets that mark a later progression:
/// N3 (`thirdNeighbors`) the second, N4 (`fourthNeighbors`) the third.
const _laterNeighbours = {
  3: (label: 'N3', key: 'thirdNeighbors'),
  4: (label: 'N4', key: 'fourthNeighbors'),
};

/// A note clause that dances with the [n]th neighbours ("with N3", or the
/// import's `with thirdNeighbors`), possibly with other dancers listed.
RegExp _withNthNeighbors(int n) => RegExp(
  r'\bwith\s+(?:\w+\s*(?:,|\band\b)\s*)*'
  '(${_laterNeighbours[n]!.label}|${_laterNeighbours[n]!.key}?)'
  r'\b',
);

/// A note clause that ends facing the [n]th neighbours: "face N3".
RegExp _faceNthNeighbors(int n) => RegExp(
  r'\bface\s+'
  '(${_laterNeighbours[n]!.label}|${_laterNeighbours[n]!.key}?)'
  r'\b',
);

/// [_partialMention] for N[n]: another neighbour number, a role or group as
/// the subject of "with", one dancer of N[n], or phantoms.
RegExp _partialNthMention(int n) => RegExp(
  '\\b(${[for (var k = 0; k <= 4; k++)
    if (k != n) 'N$k'].join('|')}'
  r'|phantoms?)\b'
  r'|\b(M|W|M1|M2|W1|W2|men|women|heads|sides|larks|robins)\s+with\b'
  '|\\bN$n\\s+[MW]\\d',
  caseSensitive: false,
);

/// Whether [figure], or any figure inside it, names the [n]th neighbours.
bool _namesNthNeighbors(core.Figure figure, int n) =>
    _mentionValues(figure).any(
      (value) =>
          value == _laterNeighbours[n]!.key ||
          value ==
              _laterNeighbours[n]!.key.substring(
                0,
                _laterNeighbours[n]!.key.length - 1,
              ),
    ) ||
    figure.subFigures.any((child) => _namesNthNeighbors(child, n));

/// Whether [figure], or any figure inside it, names a neighbour set nearer
/// than the [n]th: plain neighbours, N2, ..., N(n-1).
bool _namesNearerNeighbors(core.Figure figure, int n) =>
    _namesNeighbors(figure) ||
    _namesNextNeighbors(figure) ||
    [for (var k = 3; k < n; k++) k].any((k) => _namesNthNeighbors(figure, k));

/// The figure that is a multiple progression's **(n-1)th** progression, by
/// the first mention of the [n]th neighbours (N3 for the second, N4 for the
/// third) after [after], the previous progression's figure; or `null` when
/// there is none.
///
/// The later steps of [nextNeighborsProgressionIndex]'s rule *(user-ruled
/// 2026-11-23: "N3 marks the second", "N4 marks a third")*. A figure naming
/// that set, or whose note dances "with N3", puts the progression on the
/// figure before; a note ending "face N3", or a one-place weave whose
/// `destination` is them (taxonomy v41), puts it on that figure. As with
/// N2, a note-only mention followed later by a figure naming a nearer
/// neighbour set is an excursion and is skipped *(agent's call, mirroring
/// the N2 rule)*, and a clause about only some dancers does not count. Each
/// progression must come after the previous one; a mention that would put it
/// on or before [after] gives `null`.
int? laterNeighborsProgressionIndex(
  core.Dance dance, {
  required int n,
  required int after,
}) {
  final figures = _requireDecoded(dance);
  final withPattern = _withNthNeighbors(n);
  final facePattern = _faceNthNeighbors(n);
  final partial = _partialNthMention(n);
  int? later(int index) => index > after ? index : null;
  for (var index = after + 1; index < figures.length; index++) {
    final figure = figures[index];
    if (_namesNthNeighbors(figure, n)) return later(index - 1);
    // A one-place weave to them is the progression itself, as a weave to
    // N2 is ([_weavesToNextNeighbours]). *(Agent's call, 2026-12-12.)*
    if (_weavesTo(figure, _laterNeighbours[n]!.key)) return later(index);
    final reaches = _noteSays(figure, withPattern, partial: partial);
    final faces =
        _noteSays(figure, facePattern, partial: partial) ||
        _heyEndsFacing(figure, _laterNeighbours[n]!.key);
    if (!reaches && !faces) continue;
    if (figures
        .skip(index + 1)
        .any((later) => _namesNearerNeighbors(later, n))) {
      continue;
    }
    return later(reaches ? index - 1 : index);
  }
  return null;
}

/// The last progression of a multiple progression, when the farther
/// neighbours ([laterNeighborsProgressionIndex]) placed every progression but
/// it: the last hey whose final pass the source marks partial ("~",
/// [partialPassProgressionIndex]) when it comes after [after], the previous
/// progression's figure, or else the dance's last figure, as the positional
/// rule takes it; `null` when neither comes after [after].
///
/// From Hudson's positioning-sheet answers (2026-12-03) on two Double
/// dances whose second progression no N3 mention marks: A Dance for Rose 2
/// (Caller's Box #12615), "The dance is marked as a double progression, so
/// these are the correct end positions", on its last figure, and Rory
/// O'Most (#17848), "The half hey is the second progression", on its hey
/// marked "~". Making that the rule for every such dance was the agent's
/// call, ratified by Hudson 2026-12-03.
({int at, String why})? lastProgressionIndex(
  core.Dance dance, {
  required int after,
}) {
  final figures = _requireDecoded(dance);
  final partial = partialPassProgressionIndex(dance);
  if (partial != null && partial > after) {
    return (
      at: partial,
      why:
          'no farther neighbours are named after the previous one, and this '
          'is the last hey whose final pass the source marks partial ("~")',
    );
  }
  final last = figures.length - 1;
  if (last > after) {
    return (
      at: last,
      why:
          'no farther neighbours are named after the previous one, so the '
          'last figure is taken, as the positional rule takes it',
    );
  }
  return null;
}

/// [dance]'s figures when its transcription decoded, or `null` when it did not.
///
/// `compendium_core` holds a transcription as a sealed [core.FigureSource]
/// rather than a bare list, so that an undecodable one cannot be read as an
/// empty dance by accident; this keeps that distinction instead of flattening
/// it.
List<core.Figure>? decodedFigures(core.Dance dance) =>
    switch (dance.figuresSource) {
      core.DecodedFigures(:final figures) => figures,
      core.UnreadableFigures() => null,
    };

/// The position in [figures] of the first `promenade` that states no `where`,
/// or `null` when every promenade states one.
///
/// **Caller's Box only.** The taxonomy's default `where` is `across`, and
/// another source may rely on it: ContraDB's `partners promenade on the left`
/// imports with a rotation and no `where`, and is a promenade across. Caller's
/// Box never does. It writes every promenade across as `… promenade across`,
/// which imports with `where: across`, and the lines that import with none are
/// the promenades its vocabulary cannot name: `around the major set`, the
/// counter-rotating rings (`inner ring cw, outer ring ccw`), `3/4 around
/// neighbor`, and the mixers' `P2 partner promenade counterclockwise`.
/// Compiling those as the default would dance a promenade across that the
/// source never called, so the run stops before it is bridged and is reported
/// as [DanceOutcome.unstructured]: the line did not import cleanly, which is
/// the import pipeline's problem rather than this compiler's. *(User-ruled
/// 2026-11-22; measured on the 24,107-file mirror.)*
///
/// A promenade inside a container counts, and the position is the container's:
/// it is danced in that slot, and compiling it as `across` there would be the
/// same guess.
int? _promenadeWithNoWhere(List<core.Figure> figures) {
  for (var index = 0; index < figures.length; index++) {
    if (_hasPromenadeWithNoWhere(figures[index])) return index;
  }
  return null;
}

/// The position in [figures] of the first that is free text or, as
/// [core.ParseQuality.ofFigures] counts one, contains some; `null` when none
/// does.
int? _firstFreeText(List<core.Figure> figures) {
  final index = figures.indexWhere(
    (figure) => core.ParseQuality.ofFigures([figure]).customFigures > 0,
  );
  return index < 0 ? null : index;
}

// `compendium_core` has neither a legacy `dir` spelling nor an `unspecified`
// value for `promenade.where`, so absence is the only case.
bool _hasPromenadeWithNoWhere(core.Figure figure) =>
    (figure.move == 'promenade' && figure.params['where'] == null) ||
    figure.subFigures.any(_hasPromenadeWithNoWhere);

/// [figure]'s move and those of every figure inside it.
Iterable<String> _movesIn(core.Figure figure) => [
  figure.move,
  for (final child in figure.subFigures) ..._movesIn(child),
];

/// [dance]'s figures as the compiler dances them: [decodedFigures] with every
/// top-level `sequence` container replaced by its children (and an open
/// chain's closing allemande turned in full, [_openChainChildren]), or `null`
/// when the transcription did not decode.
///
/// `compendium_core` defines a sequence as figures "danced one after another
/// and shown on one line", and says ordinary sequence is still just the order
/// of a dance's figures: the container exists so a run can sit where one figure
/// must (one side of a `meanwhile`), not to change what is danced. Splicing the
/// children in place is therefore that definition read literally, and it
/// happens before anything positional reads the list, so the progression rules
/// below see the figures that are actually danced rather than the line they
/// were written on.
///
/// Only a top-level sequence is spliced. A sequence inside a `meanwhile` or
/// `modifier` stays inside it, and the parser builds those containers
/// (`docs/taxonomy.md`, "Containers"). A sequence with no readable children
/// (core's own constructor requires two, so only a malformed record gets here)
/// is left in place and refused by the parser, rather than silently
/// vanishing.
///
/// A heading, a comment or a diagram (`compendium_core`'s `isStep`) isn't
/// danced, so it is left out: a dance with one is checked as the same dance
/// without it, instead of being turned away as holding free text (the main
/// repository's ADR-014 §7). So is a step left out of the count (`isCounted`):
/// another ending, or a passage danced only some times through, isn't part of
/// the one time through that is checked.
///
/// Every figure index reported downstream counts positions in this list, not
/// the source's lines.
///
/// A sequence the source flagged as the progression hands the flag to its
/// **last** child: the container's figure ends when its last child ends, which
/// is the same reading [assumedProgressionIndex] gives a dance whose final
/// figure is the progression. *(Agent's call, not yet ruled; the alternative
/// was refusing a flagged sequence, which no Caller's Box record can carry.)*
///
/// A progression marked on a figure inside a `meanwhile` or `modifier` is
/// accepted *(user-ruled 2026-12-14: "We absolutely need to accept a
/// progression on a meanwhile or modifier")* by reading it as that
/// container's mark: the container is the one slot the dance gives its
/// figures, and the parser takes the flag only there *(agent's call; the
/// alternative, progressing at the child's own place, needs the engine to see
/// inside a container, which it does not)*. The figure keeps its place; only
/// the flag moves up ([_hoistProgression]).
///
/// An open chain's closing allemande is danced as a full turn: see
/// [_openChainChildren].
List<core.Figure>? dancedFigures(core.Dance dance) {
  final figures = decodedFigures(dance);
  if (figures == null) return null;
  return [
    for (final figure in figures.where((figure) => figure.isCounted))
      if (figure.isSequence && figure.subFigures.isNotEmpty)
        for (final (i, child) in _openChainChildren(figure).indexed)
          // In a sequence a marked child is a step like any other (`asStep`).
          _hoistProgression(
            figure.progression && i == figure.subFigures.length - 1
                ? child.asStep.copyWith(progression: true)
                : child.asStep,
          )
      else
        _hoistProgression(figure),
  ];
}

/// [figure] with any progression marked inside it, at any depth, moved onto
/// it, when it is a container; any other figure unchanged. Several marks
/// inside one container become its one mark, which spends what the
/// container spends ([Operation.progressionsSpent]) *(agent's call)*.
core.Figure _hoistProgression(core.Figure figure) {
  if (!figure.isContainer || !figure.subFigures.any(_marksWithin)) {
    return figure;
  }
  return figure.copyWith(
    progression: true,
    params: {
      ...figure.params,
      'figures': figure.subFigures.map(_unmarked).toList(),
    },
  );
}

/// Whether [figure] or a figure inside it marks a progression.
bool _marksWithin(core.Figure figure) =>
    figure.progression || figure.subFigures.any(_marksWithin);

/// [figure] with its own progression mark and every one inside it cleared.
core.Figure _unmarked(core.Figure figure) => figure.copyWith(
  progression: false,
  params: figure.isContainer
      ? {...figure.params, 'figures': figure.subFigures.map(_unmarked).toList()}
      : null,
);

/// [sequence]'s children, with an open chain's closing allemande turned
/// once around in full.
///
/// Caller's Box writes an open chain as a titled line ("Open ladies chain to
/// neighbor:") over two allemandes, the chainers' half and then the courtesy
/// allemande "3/4". Hudson's report note on Every Second Counts (10417,
/// 2026-11-24) says that last allemande should be a full allemande, and that
/// the source uses quarter allemandes inconsistently. Generalising it, with
/// these limits, was the agent's proposal, ratified by the user 2026-11-24: it applies only to a top-level
/// sequence whose title contains "chain" and whose exactly two children are a
/// `role1s` or `role2s` allemande of `0.5` (or, since taxonomy v40, the same
/// role among the previous or next neighbours) and then an allemande of `0.75`.
/// Anything else, including the same chain as one side of a `meanwhile` or
/// `modifier` (which is not spliced here), is danced as written.
List<core.Figure> _openChainChildren(core.Figure sequence) {
  final children = sequence.subFigures;
  final title = sequence.containerTitle?.toLowerCase() ?? '';
  if (!title.contains('chain') || children.length != 2) return children;
  final [chainers, courtesy] = children;
  final isOpenChain =
      chainers.move == 'allemande' &&
      const {
        'role1s',
        'role2s',
        // Taxonomy v40: "N2 Women allemande right 1/2" (agent's call,
        // 2026-12-01, as the "with N2" note it replaced).
        'prevRole1s',
        'prevRole2s',
        'nextRole1s',
        'nextRole2s',
      }.contains(chainers.params['who']) &&
      chainers.params['travel'] == 0.5 &&
      courtesy.move == 'allemande' &&
      courtesy.params['travel'] == 0.75;
  if (!isOpenChain) return children;
  return [
    chainers,
    courtesy.copyWith(params: {...courtesy.params, 'travel': 1.0}),
  ];
}

List<core.Figure> _requireDecoded(core.Dance dance) =>
    dancedFigures(dance) ??
    (throw ArgumentError.value(
      dance.title,
      'dance',
      'has an undecodable transcription',
    ));

/// Whether [figure] is a hall figure whose note says the line backs along
/// the hall: one clause of the note reads just "backwards".
///
/// Caller's Box writes "In a line of four, go up the hall (backwards)", and
/// the import states that facing. An older import kept the "(backwards)" only as
/// the figure's note, beside any other clause ("backwards; with
/// nextNeighbors"), and dances still hold it so. Read as `facing: backward`,
/// the line travels with its back to the way it goes, as written, instead of
/// turning round first. A figure that already states a facing keeps it, and
/// a lead by part of the set ("ones lead down") is left alone, since a lead
/// takes only `forward`. A hall figure inside a container is read the same
/// way. *(Agent's call, 2026-11-24.)*
bool _hallBackwards(core.Figure figure) =>
    (figure.move == 'up_the_hall' || figure.move == 'down_the_hall') &&
    figure.params['facing'] == null &&
    (figure.params['who'] ?? 'everyone') == 'everyone' &&
    (figure.note ?? '')
        .split(';')
        .any((clause) => clause.trim().toLowerCase() == 'backwards');

/// The finishing facing a swing's note states, as the swing's `endFacing`, or
/// null when the note states none or the swing already carries one (as
/// `endFacing` or `face`).
///
/// Caller's Box writes a swing's ending as a note clause after the swing
/// ("Ones swing; face up", "Ones swing; finish proper"). The import writes
/// `endFacing` from it (`face up` since 2026-12-12, `finish proper` since
/// 2026-12-29); before, the clause was only the swing's note. Read here, it
/// finishes the swing facing up the hall, which on a side line is also what
/// leaves the couple proper: facing up, the lark on the left stands in c0.
///
/// Only the exact clauses `face up` and `finish proper` are read. *(Agent's
/// call 2026-11-24, measured on the corpus. Reading `face down` as well
/// compiled two more dances and lost three Becket dances whose partner swing
/// ends "face down" in a line of four across the hall, which a swing on the
/// side line does not model.)*
String? _swingNoteFacing(core.Figure figure) {
  if (figure.move != 'swing' ||
      figure.params['endFacing'] != null ||
      figure.params['face'] != null) {
    return null;
  }
  for (final clause in (figure.note ?? '').split(';')) {
    switch (clause.trim().toLowerCase()) {
      case 'face up' || 'finish proper':
        return 'up';
    }
  }
  return null;
}

/// The way the line of four a dance starts in faces, for the Swingline
/// Stapler (`docs/fundamentals.md` §10.10), or `null` when the Stapler does
/// not apply: the record must be improper or Becket (Becket is the agent's
/// call, 2026-12-22, from Hudson's note on The Dance Gypsy, #10371: "a dance
/// that starts in a line of four can validly end in a line of four with next
/// neighbours"), its formation detail must state a
/// line of four facing up or down, and the dance's last figure must be a
/// swing, not a same-role one, that states no other finish, as a parameter
/// or a note clause (`face …`, `finish …`) *(user-ruled 2026-12-04, Hudson on Ups and Downs:
/// a dance that starts in lines of four and ends with a swing; agent's call
/// to read the line's facing from the formation detail)*.
@visibleForTesting
FaceDirection? stapleLineFacing(core.Dance dance) {
  final figures = dancedFigures(dance);
  if (figures == null || figures.isEmpty) return null;
  final last = figures.last;
  if (last.move != 'swing') return null;
  if (dance.formation.shape != core.FormationShape.dupleImproper &&
      dance.formation.shape != core.FormationShape.becketCw &&
      dance.formation.shape != core.FormationShape.becketCcw) {
    return null;
  }
  // An Indecent Becket is not stapled: the Stapler's line is where a swing
  // leaves the set, every couple normalized, which is the plain Becket's
  // line, and the plain Becket start is not tried for a record that says
  // Indecent ([rubricFormationKey]; agent's call).
  if (_saysIndecent(dance.formation)) return null;
  // A same-role swing is not modelled (`Swing.staplerStart`).
  final who = last.params['who'];
  if (who == 'role1s' || who == 'role2s') return null;
  final match = RegExp(
    r'\bline of four facing (up|down)\b',
    caseSensitive: false,
  ).firstMatch(dance.formation.detail ?? '');
  if (match == null) return null;
  final facing = match.group(1)!.toLowerCase() == 'up'
      ? FaceDirection.up
      : FaceDirection.down;
  final stated = last.params['endFacing'] ?? last.params['face'];
  if (stated != null && stated != facing.key) return null;
  // Any note clause stating a finish ("face up", "face in", "finish
  // proper", ...) other than the line's own facing.
  for (final clause in (last.note ?? '').split(';')) {
    final text = clause.trim().toLowerCase();
    if (!text.startsWith('face ') && !text.startsWith('finish ')) continue;
    if (text != 'face ${facing.key}') return null;
  }
  return facing;
}

/// The formation key the bridge writes into the record for [formation]: its
/// shape's name, except that a Becket whose detail says it is **Indecent**
/// (Caller's Box's "Indecent becket") is an Indecent Becket
/// (`FormationType.startsCrossed`, `docs/fundamentals.md` §9), which the core
/// shapes have no name for *(Hudson, 2026-12-22: read it strictly; a record
/// that only compiles from the plain Becket start is not tried from it)*.
/// Reading the word from the formation's free-text detail, as
/// [stapleLineFacing] reads a line of four's facing, is the agent's call.
@visibleForTesting
String rubricFormationKey(core.Formation formation) {
  final indecent = _saysIndecent(formation);
  return switch (formation.shape) {
    core.FormationShape.becketCw when indecent =>
      FormationType.indecentBecketCw.key,
    core.FormationShape.becketCcw when indecent =>
      FormationType.indecentBecketCcw.key,
    final shape => shape.name,
  };
}

/// Whether [formation]'s free-text detail holds the word "indecent", in any
/// case, with no letter on either side of it ("Indecent becket",
/// "indecent_becket", "Wave of four; INDECENT"; not "indecently").
///
/// Only the word is looked for, not what is said about it: a detail reading
/// "not indecent" says Indecent too. The detail is free text, typed by a
/// source or by the app's user, and no Caller's Box record negates the word.
bool _saysIndecent(core.Formation formation) => RegExp(
  r'(?<![a-z])indecent(?![a-z])',
  caseSensitive: false,
).hasMatch(formation.detail ?? '');

/// The finishing facing the Swingline Stapler (§10.10) gives the dance's last
/// figure when it is a swing stating none: the way the starting line faces,
/// so that the swing leaves the set where the dance began. `null` outside the
/// Stapler and for every other figure.
String? _staplerEndFacing(List<core.Figure> figures, int index) {
  final facing = swinglineStaplerFacing;
  if (facing == null || index != figures.length - 1) return null;
  final figure = figures[index];
  if (figure.move != 'swing' ||
      figure.params['endFacing'] != null ||
      figure.params['face'] != null) {
    return null;
  }
  return facing.key;
}

/// Runs [readings] without the compiler's whole-dance retries (end crossing,
/// the Ring of Power and an end trade before an earlier figure,
/// `withoutWholeDanceRetries`), and, unless that
/// result is [settled], once more with them, keeping the second result only
/// if it is [settled]. A compile or a crash settles a run in
/// [runCoreDance], so a crash on the second pass is reported, not hidden.
@visibleForTesting
T plainReadingsFirst<T>(
  T Function() readings, {
  required bool Function(T attempt) settled,
}) {
  final plain = withoutWholeDanceRetries(readings);
  if (settled(plain)) return plain;
  final retried = readings();
  return settled(retried) ? retried : plain;
}

/// Whether [dance]'s role-allemande reading ([roleAllemandeProgressionIndex])
/// places its progression on an allemande of an odd number of quarter turns,
/// which is tried before the positional reading (fundamentals §10.14).
bool _oddRoleAllemande(core.Dance dance) {
  final at = roleAllemandeProgressionIndex(dance);
  if (at == null) return false;
  final travel = _roleAllemandeIn(_requireDecoded(dance)[at])?.params['travel'];
  return travel is num && (travel * 4).round().isOdd;
}
