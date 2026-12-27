import 'dart:convert';

import 'package:collection/collection.dart';

import '../dialect/dialect.dart';
import '../dialect/renderer.dart';
import '../model/figure.dart';
import '../model/figure_line.dart';
import '../model/phrase_structure.dart';
import '../model/step_marks.dart';
import '../taxonomy/container_destination.dart';
import '../taxonomy/param_types.dart';
import '../taxonomy/taxonomy.dart';
import '../taxonomy/user_figure_use.dart';
import 'while_container.dart' show whileConnective;

/// Maximum number of figures honoured on **either side** of [diffFigures]
/// before it declines the full O(n·m) LCS pass (issue #686, OWASP-adjacent
/// robustness).
///
/// Unlike the CC `.FMP` reader's `kMaxCcFiguresPerDance`-style parse limits,
/// there is currently **no global cap** anywhere in the domain model on
/// the length of a dance's figure list — a dance built from a generic/JSON or
/// archive import,
/// or a hostile/huge one, can carry an unbounded figure list. The diff's LCS
/// dynamic-programming table is `O(n*m)` in time *and* memory, so without its
/// own bound a sufficiently large pair of figure lists could exhaust memory or
/// stall the caller (a denial-of-service surface on untrusted import content).
/// Above this size, [diffFigures] skips the quadratic pass entirely and
/// reports "differs, too large to diff in full" via [FigureDiffResult.truncated]
/// instead of computing it. 512 mirrors the order of magnitude of the app's
/// existing per-dance figure caps without coupling to any one of them.
const int kMaxFiguresForDiff = 512;

/// Maximum number of rendered diff entries [diffFigures] returns.
///
/// This is a separate, smaller bound than [kMaxFiguresForDiff]: it caps the
/// **rendered output** of a diff that WAS computed, so a "Variation?" prompt
/// (or any other UI) never has to lay out an unbounded number of diff lines.
/// [FigureDiffResult.truncated] / [FigureDiffResult.omittedCount] tell the
/// caller how much was left out so it can say "N more differences not shown".
const int kMaxFigureDiffLines = 200;

/// Derives the **canonical figure key** used by [diffFigures] (and by any
/// caller that just wants a cheap identical/differ check) to decide whether
/// two figures represent the same choreography (issue #686, owner-locked
/// design).
///
/// `key = moveId '(' sorted "name=value" of every DECLARED taxonomy param,
/// via [Taxonomy.effectiveParams] (so a stated value and a defaulted value
/// collapse identically), MINUS `beats` ')'`. A star promenade's `who` also
/// keys `role1s` (stated or defaulted) as `unspecified`, as its display shows
/// them alike (taxonomy v41, #2789; see below). [Figure.progression] is a
/// top-level [Figure] field (not a taxonomy param), so it never enters the
/// key by construction — no special-case removal needed. A structural
/// container (`meanwhile`, `modifier` or `sequence`, including one legal
/// other-kind nested level) folds its ordered child keys into one composite
/// key. The container remains a single flat-list element, so this yields one
/// key per list position, matching [diffFigures]' one-key-per-figure sequence
/// model. (The list comparisons expand a TOP-LEVEL sequence into its steps
/// before keying, so its composite key is used only for a nested one.) A custom/free-text figure ([Figure.isCustom]) has no taxonomy
/// identity, so it keys on its own line text (`params['text']`), trimmed and
/// with internal whitespace collapsed — there is no structure to hide
/// dialect noise behind, so the text itself (once trivial formatting noise is
/// removed) IS the identity. A meanwhile whose sides are all such text keys as the
/// one line they make ([_textKey]). `params['text']` is
/// untrusted import content, so
/// a malformed/non-`String` value is treated as empty rather than thrown —
/// this must never crash the comparison.
///
/// A use of a figure of your own (#1023) is the exception among custom
/// figures: while attached it keys on its figure's id and its arguments
/// (`userFigure:<id>(<JSON of the arguments sorted by key>)`), case kept,
/// rather than its stored line, which may lag the definition until the dance
/// is next saved. Its arguments are compared as stored, so a stated value and
/// the definition's default do not collapse. A detached use keys on its line,
/// as any free-text figure.
///
/// **Deliberately excluded from the key** (owner-locked, #686): `beats`,
/// [Figure.progression], [Figure.note], [Figure.walkthroughOverride],
/// [Figure.wordingOverride],
/// [Figure.customOrigin], [Figure.assumedSubject], a step's marks
/// ([StepMarks], which the list comparisons read themselves), and — by construction,
/// since the key is built from structured params rather than rendered text —
/// all dialect/rendered wording. This means two figures differing ONLY in
/// beat count or progression-point placement compare as the SAME choreography
/// ("a 6-beat circle + 10-beat swing" and an "8 + 8" split describe the same
/// dance, not a different one — notation/bookkeeping, not choreography). This
/// is an intentional, owner-approved consequence: it is what keeps timing- or
/// progression-only edits from ever surfacing #686's "Variation?" prompt.
///
/// A container's [Figure.containerTitle] is also left out. That is not part
/// of #686, which predates titles: the change that added titles decided it,
/// because a title names a group as a note annotates a figure, and a renamed
/// group is the same choreography. Keying on it was rejected because it
/// would make a title-only edit read as a variation, the case #686 exists to
/// avoid. A container keys on its kind and its children, and on its stated
/// destination (ECD v2, #2875), which is choreography as a movement's is: a
/// movement keys on every declared param. That the destination counts is the
/// implementer's call on #2875; leaving it out, as the title is, was rejected
/// because two dances whose groups end in different places differ. It is
/// keyed as a movement's destination is ([statedContainerDestination]):
/// selector and words count only beside the value that reads them, words
/// that differ only in spacing match, and a destination that reads as no
/// words keys as none.
///
/// This is a **different, narrower-scoped-on-params-but-broader-on-set**
/// key than `figureSnippetSignature` (#411's walkthrough-snippet-library key):
/// that key only includes the move's *display-salient* params (those actually
/// referenced by its render template) and is `null` for custom/unknown moves,
/// because it exists to key a shared, human-facing snippet library. This key
/// includes **every declared param** (so a param that only affects
/// choreography but never renders in words still counts as a real
/// difference) and is never `null` — every figure, known move or not, needs a
/// comparable identity for a line-level diff. An unknown move (not in
/// [taxonomy], e.g. authored in a newer app version) is still keyed: falls
/// back to its raw [Figure.move] id plus its own declared params (minus
/// `beats`), care of [Taxonomy.effectiveParams]'s already-graceful
/// unknown-move handling (never throws, never returns null).
String figureCanonicalKey(Figure figure, Taxonomy taxonomy) {
  if (figure.isContainer) {
    final destination = statedContainerDestination(figure);
    final sides = [for (final child in figure.subFigures) ?_textOf(child)];
    if (figure.isMeanwhile &&
        destination == null &&
        sides.isNotEmpty &&
        sides.length == figure.subFigures.length) {
      return _textKey(sides);
    }
    final childKeys = figure.subFigures.map(
      (child) => figureCanonicalKey(child, taxonomy),
    );
    final key = '${figure.move}(${jsonEncode(childKeys.toList())})';
    if (destination == null) return key;
    return '$key${jsonEncode([
      for (final k in destination.keys.toList()..sort()) [k, destination[k]],
    ])}';
  }
  if (figure.isCustom) {
    // A use of a figure of your own (#1023) is keyed by the figure and its
    // arguments, not its stored line: editing the definition re-renders
    // every use without rewriting the dances (maintainer decision 2), so two
    // uses with the same arguments may store different lines.
    // The arguments are JSON-encoded, sorted by key and case kept, so no
    // value can be read as a separator: two uses share a key only when they
    // share every argument.
    final use = userFigureUseOf(figure);
    if (use != null && use.attached) {
      final keys = use.args.keys.toList()..sort();
      final args = [
        for (final key in keys)
          if (use.args[key] != null) [key, use.args[key]],
      ];
      return 'userFigure:${use.id}(${jsonEncode(args)})';
    }
    return _textKey([_textOf(figure) ?? '']);
  }
  final def = taxonomy.resolve(figure.move);
  final moveId = def?.id ?? figure.move;
  // An unknown move's params are all here, a step's marks among them, which are
  // not part of how it is danced.
  final effective = Map<String, Object?>.of(
    taxonomy.effectiveParams(figure.withoutStepMarks),
  )..remove('beats');
  // A star promenade's pick-up keys as its display shows it: the display
  // leaves out the `role1s` default, and since taxonomy v41 (#2789, the
  // maintainer's ruling 2c) a line with no subject reads back as `who:
  // unspecified`. So no `who` (a line stored before v41), `role1s` (the
  // editor's default, or larks stated in words) and `unspecified` (the same line read now) key alike,
  // and a dance stored before keeps matching a copy read now from a second
  // source. The author's call; rejected: keying only a missing `who` this
  // way, which kept an editor-entered figure apart from its own display read
  // back, and keeping the `role1s` default, which kept a line read now apart
  // from the same line stored before. Each saved a duplicate variation.
  if (moveId == 'star_promenade' && effective['who'] == 'role1s') {
    effective['who'] = ParamVocab.unspecified;
  }
  // An `other` fraction's amount (#2120) counts only while it is stated: an
  // amount left behind under a named fraction means nothing, and an unstated
  // one keeps the key every figure 8 and poussette had before taxonomy v39.
  if ((def?.params.containsKey(fractionAmountParam) ?? false) &&
      statedFractionAmount(effective) == null) {
    effective.remove(fractionAmountParam);
  }
  // A `custom` formation's words (a forward and back's, #2808, or a
  // balance's, #2809) count only while a `custom` formation states them, so
  // every figure stored before taxonomy v41 keeps its key.
  if ((def?.params.containsKey(forwardAndBackFormationTextParam) ?? false) &&
      statedFormationText(effective) == null) {
    effective.remove(forwardAndBackFormationTextParam);
  } else if (statedFormationText(effective) case final words?) {
    effective[forwardAndBackFormationTextParam] = words;
  }
  // An ECD destination's selector or words (ECD v2, #2860) likewise count
  // only beside the value that reads them, so neither changes the key of a
  // figure stored before v2.
  if (!keepsEcdDestinationOf(effective)) {
    effective.remove(ecdDestinationOfParam);
  }
  if (!keepsEcdDestinationText(effective)) {
    effective.remove(ecdDestinationTextParam);
  } else {
    // Words that differ only in their spacing are one place, as they
    // display alike.
    effective[ecdDestinationTextParam] =
        (effective[ecdDestinationTextParam]! as String).trim().replaceAll(
          RegExp(r'\s+'),
          ' ',
        );
  }
  // An ECD end facing's dancer or words (ECD v2, #2861) likewise count only
  // beside the value that reads them.
  if (!keepsEcdEndFacingWhom(effective)) {
    effective.remove(ecdEndFacingWhomParam);
  }
  if (!keepsEcdEndFacingText(effective)) {
    effective.remove(ecdEndFacingTextParam);
  } else {
    effective[ecdEndFacingTextParam] =
        (effective[ecdEndFacingTextParam]! as String).trim().replaceAll(
          RegExp(r'\s+'),
          ' ',
        );
  }
  final keys = effective.keys.toList()..sort();
  final parts = <String>[];
  for (final name in keys) {
    final value = effective[name];
    if (value == null) continue;
    parts.add('$name=${_normalizeValue(value)}');
  }
  return parts.isEmpty ? moveId : '$moveId(${parts.join(',')})';
}

/// Canonicalizes a param value to a stable string token: bools render
/// `true`/`false`, integral numbers render without a trailing `.0`, other
/// numbers trim trailing zeros, and strings (already canonical taxonomy
/// tokens) are lowercased. Mirrors `snippet_signature.dart`'s private
/// normalizer (kept as an independent copy — a shared helper would couple two
/// deliberately-different keys together for a few lines of formatting).
String _normalizeValue(Object value) {
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is num) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    var s = value.toString();
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    return s;
  }
  return value.toString().toLowerCase();
}

/// The key of a line of text, or of a meanwhile whose [sides] are all text. The two
/// are the same words: a line of two things at once (`A || B`, `A while B`) neither
/// side of which an import reads was stored as that meanwhile until the import kept
/// it whole (`withUnreadSidesWhole`). Keyed alike, a dance stored then keeps
/// matching a copy read now from a second source, as with any other change that
/// only groups the same words differently ([_comparableFigures]). *The author's
/// call.*
String _textKey(List<String> sides) =>
    'custom:${_collapseWhitespace(sides.join(' || ').replaceAll(whileConnective, ' || '))}';

/// The words of [figure], a line of text, or null when it is any other figure, a
/// use of a figure of your own included.
String? _textOf(Figure figure) {
  if (!figure.isCustom) return null;
  if (userFigureUseOf(figure)?.attached ?? false) return null;
  final text = figure.params['text'];
  return text is String ? text : '';
}

String _collapseWhitespace(String text) =>
    text.trim().replaceAll(RegExp(r'\s+'), ' ');

/// One line of a computed [FigureDiffResult]: either an [added] or [removed]
/// figure line, with the display text a caller should show and (when
/// derivable) the phrase label it falls under.
enum FigureDiffKind {
  /// Present in the new figures, absent (at this position) from the old ones.
  added,

  /// Present in the old figures, absent (at this position) from the new ones.
  removed,
}

/// One rendered entry of a [FigureDiffResult].
class FigureDiffEntry {
  const FigureDiffEntry({
    required this.kind,
    required this.displayText,
    required this.phraseLabel,
    this.uncounted = false,
    this.note = '',
  });

  final FigureDiffKind kind;

  /// Whether the step is left out of its dance's count. A step that differs
  /// only by this is one removed and one added line with the same words, so
  /// whatever shows the lines says which one is not counted.
  final bool uncounted;

  /// Human-readable line text, rendered via the caller's [FigureRenderer] +
  /// [Dialect] — the comparison itself is canonicalization-aware, but the
  /// user still reads the line in their own phrasing.
  final String displayText;

  /// The incoming figure's [Figure.note] on an [FigureDiffKind.added] line,
  /// trimmed, or '' (always '' on a removed line). Shown on demand next to
  /// the line (#3119 F27); never part of the comparison, which ignores notes
  /// (owner-locked, #686/#711). Imported content: display it as plain text.
  final String note;

  /// Phrase label (e.g. `A2`) the source figure falls under in whichever side
  /// (old/new) this entry came from. Empty when the source
  /// figure list was empty (no phrase to derive from).
  final String phraseLabel;
}

/// Result of [diffFigures]: whether the two figure sequences are canonically
/// [identical], and (when not) the line-level diff [entries].
class FigureDiffResult {
  const FigureDiffResult({
    required this.identical,
    required this.entries,
    required this.truncated,
    required this.omittedCount,
  });

  /// Whether the two canonical-key sequences are exactly equal (order
  /// included). When `true`, [entries] is always empty (#685 territory: a
  /// true duplicate — no reason to compute or render a diff at all).
  final bool identical;

  /// Added/removed lines, capped at [kMaxFigureDiffLines].
  final List<FigureDiffEntry> entries;

  /// Whether [entries] was truncated relative to the full computed (or, for
  /// an over-[kMaxFiguresForDiff] input, the *would-be*) diff.
  final bool truncated;

  /// How many additional diff lines were left out of [entries]. When the
  /// input exceeded [kMaxFiguresForDiff] (so the full diff was never
  /// computed), this is a coarse upper bound (`oldFigures.length +
  /// newFigures.length`) rather than an exact count — still enough to tell a
  /// user "there's more here than we're showing".
  final int omittedCount;
}

const ListEquality<String> _stringListEquality = ListEquality<String>();

/// [figures] as two dances' figure lists are compared: a top-level
/// `sequence` stands as its steps, in order, where the same figures written
/// in separate rows would. Grouping figures into a sequence ("balance and
/// swing" kept as one line), or naming the group, therefore never makes two
/// dances differ, as it never changes what search finds either (the search
/// indexer gives a top-level sequence's steps groups of their own).
///
/// This is the maintainer's decision, made with container titles and
/// recorded in the description of the pull request that added them: The
/// Caller's Box importer began reading a named compound as one titled
/// sequence, and without it a copy of that dance matched only by title and
/// author (from another source, or entered by hand, its compound as separate
/// rows) stopped counting as identical, so an unattended program import saved
/// a duplicate "variation" instead of reusing it. (A re-import from the same
/// source is matched by source and id and never reaches this comparison.) Only a TOP-LEVEL sequence is expanded: one nested in a
/// meanwhile or modifier is concurrent with the other side and keeps its
/// composite key ([figureCanonicalKey]), as the search indexer keeps it in
/// its parent's group.
///
/// A top-level `meanwhile` or `sequence` whose group-wide destination
/// ([groupWideDestinations], ECD v2, #2875) its last step's move could take
/// is first compared with that destination on the step
/// ([_withDestinationOnLastStep]). Before v2 the ECD line reader left
/// ", ending improper" on the last step (0.11.2 stored it there), and the
/// reader now gives it to the group; both display the same line, so a dance
/// stored by an older build keeps matching the same dance read now. Any
/// other sequence with a stated destination stands whole, keyed with its
/// destination: where the group ends belongs to no one step, so standing as
/// its steps would drop it. Both are the implementer's calls on #2875;
/// lifting a step's destination onto its group instead was rejected because
/// a contra cast stores `allImproper` on the step too, and a contra dance
/// whose steps were kept in separate rows would stop matching.
///
/// A heading, a comment or a diagram is not compared, as a note is not: two
/// versions that differ only by such lines are the same dance (ADR-014 §7). It
/// is kept here, as its place matters to the labels of the steps after it, and
/// left out by [FigureSteps.steps].
///
/// A sequence's marks go to its steps: each is left out of the count when it
/// is, and the first has its phrase label.
List<Figure> _comparableFigures(List<Figure> figures, Taxonomy taxonomy) => [
  for (final figure in [
    for (final stored in figures) _withDestinationOnLastStep(stored, taxonomy),
  ])
    if (figure.isSequence &&
        figure.subFigures.isNotEmpty &&
        statedContainerDestination(figure) == null)
      ...withMarksOfReplaced([
        for (final child in figure.subFigures) child.asStep,
      ], figure)
    else
      figure,
];

/// The keys two lists of [steps] are compared by: each step's
/// [figureCanonicalKey], and whether it is left out of the count, which makes
/// it another dance (ADR-014 §7). An author's phrase label alone does not.
List<String> _comparisonKeys(List<Figure> steps, Taxonomy taxonomy) => [
  for (final step in steps)
    '${step.isUncounted ? 'uncounted ' : ''}'
        '${figureCanonicalKey(step, taxonomy)}',
];

/// [figure] with its group-wide destination moved onto its last step, the
/// reverse of the ECD line reader's move (`recognizeEcdLine`), or [figure]
/// as it is when that cannot be done: it is not a `meanwhile` or `sequence`,
/// its destination is not group-wide, the path to its last step passes a
/// `modifier` or another group with a destination of its own, or the last
/// step already states a destination or its move ([taxonomy]) does not take
/// this one.
Figure _withDestinationOnLastStep(Figure figure, Taxonomy taxonomy) {
  if (!figure.isMeanwhile && !figure.isSequence) return figure;
  final destination = containerDestinationOf(figure);
  if (destination == null || !groupWideDestinations.contains(destination)) {
    return figure;
  }
  final lowered = _putOnLastStep(figure, destination, taxonomy);
  if (lowered == null) return figure;
  return lowered.copyWith(
    params: {...lowered.params}
      ..removeWhere((key, _) => containerDestinationKeys.contains(key)),
  );
}

Figure? _putOnLastStep(Figure figure, String destination, Taxonomy taxonomy) {
  if (figure.isMeanwhile || figure.isSequence) {
    final children = figure.subFigures;
    if (children.isEmpty) return null;
    final last = children.last;
    if (last.isContainer && containerDestinationOf(last) != null) return null;
    final lowered = _putOnLastStep(last, destination, taxonomy);
    if (lowered == null) return null;
    return figure.copyWith(
      params: {
        ...figure.params,
        'figures': List<Figure>.unmodifiable([
          ...children.take(children.length - 1),
          lowered,
        ]),
      },
    );
  }
  if (figure.isContainer) return null;
  final stated = figure.params['destination'];
  if (stated is String && stated != ParamVocab.unspecified) return null;
  final choices = taxonomy.resolve(figure.move)?.params['destination']?.choices;
  if (choices == null || !choices.contains(destination)) return null;
  return figure.copyWith(
    params: {...figure.params, 'destination': destination},
  );
}

/// Cheap identical/differ check (issue #686): compares [oldFigures] and
/// [newFigures] via [figureCanonicalKey] alone — an `O(n)` key computation
/// plus a list-equality check, with **no** `O(n·m)` LCS pass and no
/// rendering. Canonicalization-aware in exactly the same way [diffFigures]
/// is (dialect wording, `beats`, and progression never count as a
/// difference) since it uses the same per-figure key, and like it compares a
/// top-level sequence as its steps ([_comparableFigures]).
///
/// Non-interactive callers that only need to decide skip-vs-auto-import
/// (issue #686's program-import resolver) and never inspect
/// [FigureDiffResult.entries] should call this instead of [diffFigures] —
/// paying for a full diff (and the [FigureRenderer] calls it requires) that
/// is never rendered is wasted work, and on a large/hostile figure list it's
/// needless `O(n·m)` cost for an answer this function gives in `O(n)`.
bool figuresCanonicallyIdentical({
  required List<Figure> oldFigures,
  required List<Figure> newFigures,
  required Taxonomy taxonomy,
}) {
  List<String> keys(List<Figure> figures) =>
      _comparisonKeys(_comparableFigures(figures, taxonomy).steps, taxonomy);
  return _stringListEquality.equals(keys(oldFigures), keys(newFigures));
}

/// Compares [oldFigures] (an existing dance's figures, under [oldStructure])
/// against [newFigures] (an incoming record's figures, under [newStructure])
/// using [figureCanonicalKey] as the per-figure identity, and produces a
/// [FigureDiffResult] describing HOW they differ (issue #686).
///
/// The comparison is **canonicalization-aware**: two figures that render
/// differently under different dialects, or differ only in `beats`/
/// progression/note/etc (see [figureCanonicalKey]), compare as the identical
/// figure — a reader on a different dialect never sees a phantom
/// "variation". A top-level sequence is compared as its steps
/// ([_comparableFigures]), so a dance that only groups figures differently is
/// identical, and a changed line inside a sequence is shown as that step,
/// under the section the step starts in. [renderer] + [dialect] only control the *display* text of
/// [FigureDiffEntry.displayText]; they never affect [FigureDiffResult.identical]
/// or which lines are added/removed. The text is
/// [FigureRenderer.renderComparisonSummary] (the summary, or its
/// canonical-discouraged-terms variant when [canonicalDiscouragedTerms], with
/// [decimals] applied), so a figure whose only change is a balance flag, a
/// hall-direction ender, a hey length or a hey's second pair (#3119) reads
/// differently from its counterpart rather than as an identical
/// removed/added pair. An added line carries the incoming figure's
/// [Figure.note] as [FigureDiffEntry.note], for a reader to show on demand; a
/// note is never part of the comparison.
///
/// Bounded per the module doc of [kMaxFiguresForDiff] (comparison cost) and
/// [kMaxFigureDiffLines] (rendered output size) — a hostile/huge import can
/// never blow up this comparison or the prompt built from it.
///
/// A caller that only needs the identical/differ answer (never inspecting
/// [FigureDiffResult.entries]) should call [figuresCanonicallyIdentical]
/// instead — it never pays for the `O(n·m)` LCS pass or rendering below.
FigureDiffResult diffFigures({
  required List<Figure> oldFigures,
  required PhraseStructure oldStructure,
  required List<Figure> newFigures,
  required PhraseStructure newStructure,
  required Taxonomy taxonomy,
  required FigureRenderer renderer,
  required Dialect dialect,
  bool decimals = false,
  bool canonicalDiscouragedTerms = false,
  // Whether each side is a free-form square ([Dance.isFreeForm]), whose
  // figures have no section.
  bool oldFreeForm = false,
  bool newFreeForm = false,
}) {
  // The comparison summary, so a change the plain summary leaves out (a
  // hey's second pair, #3119) still shows on the line.
  String display(Figure figure) => renderer.renderComparisonSummary(
    figure,
    dialect,
    decimals: decimals,
    canonicalDiscouragedTerms: canonicalDiscouragedTerms,
  );
  // A top-level sequence is compared, and shown, as its steps.
  final oldLines = _comparableFigures(oldFigures, taxonomy);
  final newLines = _comparableFigures(newFigures, taxonomy);
  final oldKeys = _comparisonKeys(oldLines.steps, taxonomy);
  final newKeys = _comparisonKeys(newLines.steps, taxonomy);

  if (_stringListEquality.equals(oldKeys, newKeys)) {
    return const FigureDiffResult(
      identical: true,
      entries: [],
      truncated: false,
      omittedCount: 0,
    );
  }

  if (oldKeys.length > kMaxFiguresForDiff ||
      newKeys.length > kMaxFiguresForDiff) {
    // Bound the O(n·m) LCS cost (see [kMaxFiguresForDiff]): report "differs"
    // without ever computing the quadratic diff pass.
    return FigureDiffResult(
      identical: false,
      entries: const [],
      truncated: true,
      omittedCount: oldKeys.length + newKeys.length,
    );
  }

  List<SectionedFigure> steps(
    List<Figure> lines,
    PhraseStructure structure, {
    required bool freeForm,
  }) => [
    for (final section in deriveSections(lines, structure, freeForm: freeForm))
      if (section.figure.isStep) section,
  ];
  final oldSteps = steps(oldLines, oldStructure, freeForm: oldFreeForm);
  final newSteps = steps(newLines, newStructure, freeForm: newFreeForm);

  final ops = _lcsDiffOps(oldKeys, newKeys);
  final allEntries = <FigureDiffEntry>[];
  for (final op in ops) {
    switch (op.kind) {
      case _OpKind.unchanged:
        break;
      case _OpKind.removed:
        final step = oldSteps[op.oldIndex!];
        allEntries.add(
          FigureDiffEntry(
            kind: FigureDiffKind.removed,
            displayText: display(step.figure),
            phraseLabel: step.label,
            uncounted: step.figure.isUncounted,
          ),
        );
      case _OpKind.added:
        final step = newSteps[op.newIndex!];
        allEntries.add(
          FigureDiffEntry(
            kind: FigureDiffKind.added,
            displayText: display(step.figure),
            phraseLabel: step.label,
            uncounted: step.figure.isUncounted,
            note: step.figure.note?.trim() ?? '',
          ),
        );
    }
  }

  final truncated = allEntries.length > kMaxFigureDiffLines;
  final entries = truncated
      ? allEntries.sublist(0, kMaxFigureDiffLines)
      : allEntries;
  return FigureDiffResult(
    identical: false,
    entries: entries,
    truncated: truncated,
    omittedCount: truncated ? allEntries.length - kMaxFigureDiffLines : 0,
  );
}

enum _OpKind { unchanged, removed, added }

class _DiffOp {
  const _DiffOp.unchanged(this.oldIndex, this.newIndex)
    : kind = _OpKind.unchanged;
  const _DiffOp.removed(this.oldIndex)
    : kind = _OpKind.removed,
      newIndex = null;
  const _DiffOp.added(this.newIndex) : kind = _OpKind.added, oldIndex = null;

  final _OpKind kind;
  final int? oldIndex;
  final int? newIndex;
}

/// Classic LCS-based line diff: an `O(n*m)` dynamic-programming pass over
/// [a]/[b] (bounded by [kMaxFiguresForDiff] before this is ever called),
/// producing an ordered list of unchanged/removed/added ops that reconstructs
/// both sequences when replayed.
List<_DiffOp> _lcsDiffOps(List<String> a, List<String> b) {
  final n = a.length;
  final m = b.length;
  // dp[i][j] = length of the LCS of a[i:] and b[j:].
  final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      dp[i][j] = a[i] == b[j]
          ? dp[i + 1][j + 1] + 1
          : (dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
    }
  }
  final ops = <_DiffOp>[];
  var i = 0;
  var j = 0;
  while (i < n && j < m) {
    if (a[i] == b[j]) {
      ops.add(_DiffOp.unchanged(i, j));
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      ops.add(_DiffOp.removed(i));
      i++;
    } else {
      ops.add(_DiffOp.added(j));
      j++;
    }
  }
  while (i < n) {
    ops.add(_DiffOp.removed(i));
    i++;
  }
  while (j < m) {
    ops.add(_DiffOp.added(j));
    j++;
  }
  return ops;
}
