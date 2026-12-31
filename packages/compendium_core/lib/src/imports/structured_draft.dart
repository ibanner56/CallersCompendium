import 'package:meta/meta.dart';

import '../model/dance.dart';
import '../model/figure.dart';
import '../model/figure_line.dart';
import '../model/figure_source.dart';
import '../model/step_marks.dart';
import '../model/tune_place.dart' show withNeededPhraseLabels;
import '../storage/figure_reparse.dart';
import '../taxonomy/taxonomy_registry.dart';
import 'raw_record.dart';
import 'repeated_passages.dart';

/// Severity of a non-fatal note surfaced while parsing a record.
enum ImportIssueSeverity { info, warning }

/// A non-fatal note attached to a [StructuredDraft] (e.g. "3 figures fell back
/// to custom", "unknown formation string"). Parsing never fails a dance
/// (`docs/design/imports.md`), so problems surface here rather than as thrown
/// errors.
@immutable
class ImportIssue {
  const ImportIssue({
    required this.severity,
    required this.code,
    required this.message,
    this.figureIndex,
    this.data = const <String, Object?>{},
  });

  final ImportIssueSeverity severity;

  /// Stable machine code (e.g. `custom_figure_fallback`).
  final String code;

  /// Human-readable description in canonical vocabulary.
  ///
  /// This is an **internal/diagnostic** string (used by [toString], logging,
  /// and tests) — it is deliberately English and is **not** rendered directly
  /// in a localized UI. The presentation layer localizes from [code] (+ [data])
  /// instead (`app/lib/src/data/import_diagnostic_labels.dart`).
  final String message;

  /// Index into [Dance.figuresSource] this issue concerns, if figure-specific.
  final int? figureIndex;

  /// Structured interpolation values for the presentation-layer localizer,
  /// keyed by name. Carries only the diagnostic's **own safe** structured data
  /// (e.g. the `composed`/`revised` date-field name, a recovered year, or a
  /// taxonomy parameter name) — never raw untrusted external text (source move
  /// names, pasted values) or opaque parser output, which stay only in
  /// [message] (logs).
  final Map<String, Object?> data;

  @override
  String toString() => '[${severity.name}] $code: $message';
}

/// The parse-quality score for a draft: what fraction of its figures were
/// mapped to structured taxonomy moves versus falling back to [customMove].
///
/// A dance with no figures (a metadata-only stub) scores [perfect] (1.0) — an
/// empty transcription is not a parse *failure*. A dance that is entirely
/// custom scores 0.0 and is still a valid, committable draft.
@immutable
class ParseQuality {
  const ParseQuality({required this.totalFigures, required this.customFigures})
    : assert(totalFigures >= 0),
      assert(customFigures >= 0),
      assert(customFigures <= totalFigures);

  /// A draft with no figures to evaluate: full score, no penalty.
  static const ParseQuality perfect = ParseQuality(
    totalFigures: 0,
    customFigures: 0,
  );

  final int totalFigures;
  final int customFigures;

  int get structuredFigures => totalFigures - customFigures;

  /// Fraction of figures that are structured, in `0.0..1.0`. Empty → 1.0.
  double get score =>
      totalFigures == 0 ? 1.0 : structuredFigures / totalFigures;

  /// True when every figure fell back to custom (and there is at least one).
  bool get isFullyCustom => totalFigures > 0 && customFigures == totalFigures;

  /// Computes the quality of an already-built figure list recursively: a
  /// top-level figure counts as custom if it is directly custom, or if any
  /// descendant of any structural container kind is custom. A heading, a
  /// comment or a diagram is neither a figure nor a line the import failed to
  /// read, so it isn't counted (ADR-014 §1).
  factory ParseQuality.ofFigures(List<Figure> figures) {
    final steps = figures.steps;
    return ParseQuality(
      totalFigures: steps.length,
      customFigures: steps.where(_containsCustomFigure).length,
    );
  }

  static bool _containsCustomFigure(Figure figure) =>
      figure.isCustom ||
      (figure.isContainer && figure.subFigures.any(_containsCustomFigure));

  @override
  bool operator ==(Object other) =>
      other is ParseQuality &&
      other.totalFigures == totalFigures &&
      other.customFigures == customFigures;

  @override
  int get hashCode => Object.hash(totalFigures, customFigures);

  @override
  String toString() =>
      'ParseQuality($structuredFigures/$totalFigures structured, '
      '${(score * 100).toStringAsFixed(0)}%)';
}

/// The output of an adapter's `parse` step: a parsed [Dance] draft together
/// with the [raw] record it came from, a [quality] score, and any non-fatal
/// [issues].
///
/// The draft's [dance] carries no provenance yet — the pipeline attaches
/// provenance (derived from [raw]) at commit time, so the same draft can be
/// re-targeted (new vs re-import vs link) without rebuilding it.
@immutable
class StructuredDraft {
  StructuredDraft({
    required Dance dance,
    required this.raw,
    ParseQuality? quality,
    List<ImportIssue> issues = const [],
    List<String> authorNames = const [],
    List<String> interpreterNames = const [],
    this.difficultyLevelLabel,
    this.difficultyLevelIdIsCanonical = false,
    List<Figure>? labelledFigures,
    this.leftOut = const {},
    this.lessonIds = const {},
  }) : dance = _withoutEmptyLines(dance),
       quality =
           quality ??
           ParseQuality.ofFigures(switch (dance.figuresSource) {
             DecodedFigures(:final figures) => figures,
             UnreadableFigures() => const [],
           }),
       issues = List.unmodifiable(issues),
       authorNames = List.unmodifiable(authorNames),
       interpreterNames = List.unmodifiable(interpreterNames),
       _labelledFigures = labelledFigures,
       repeatedPassages = List.unmodifiable(
         labelledFigures == null
             ? const <RepeatedPassage>[]
             : passagesUsedAgain(labelledFigures),
       );

  /// [dance] without a heading, a comment or a diagram that holds nothing,
  /// which no source's import keeps (ADR-014 §3.4). Done here, before a draft
  /// is compared, reviewed or committed, so every importer agrees.
  static Dance _withoutEmptyLines(Dance dance) => switch (dance.figuresSource) {
    DecodedFigures(:final figures)
        when figures.any((figure) => figure.isEmptyLine) =>
      dance.copyWith(figures: withoutEmptyLines(figures)),
    _ => dance,
  };

  /// The parsed dance. Figures that could not be structured are present as
  /// [customMove] figures carrying their beats + text (the parse-never-fails
  /// invariant); the draft is valid even if 100% custom.
  final Dance dance;
  final RawRecord raw;
  final ParseQuality quality;
  final List<ImportIssue> issues;

  /// Raw author/choreographer display names carried by the source, in order,
  /// with blanks dropped. Adapters populate this WITHOUT fabricating ids: the
  /// [ImportPipeline] resolves each name to an existing [Choreographer] (exact,
  /// case- and whitespace-normalized match) or creates a new one at commit,
  /// then writes the resulting ids to [Dance.authorIds]. Names are data, not a
  /// parse failure — the draft is valid whether or not any resolve.
  final List<String> authorNames;

  /// Raw display names of the people who interpreted the dance, in order,
  /// resolved by the [ImportPipeline] exactly as [authorNames] are and written
  /// to [Dance.interpreterIds]. The draft's own `interpreterIds` are never
  /// written: they are the sender's ids.
  final List<String> interpreterNames;

  /// Source label used to resolve legacy difficulty vocabulary against the
  /// receiver's live configuration, when an adapter provides one.
  final String? difficultyLevelLabel;

  /// Whether [Dance.difficultyLevelId] is a stable archive identity rather
  /// than an adapter-derived mapping from an external label.
  final bool difficultyLevelIdIsCanonical;

  /// The dance's figures, each with the phrase label its source gives it, where
  /// the import keeps a source's labels. [dance] stores only the ones the app
  /// wouldn't show by itself, and which those are depends on [leftOut].
  final List<Figure>? _labelledFigures;

  /// The passages of the dance that may not add to its count, which the person
  /// importing is asked about (ADR-014 §7).
  final List<RepeatedPassage> repeatedPassages;

  /// Which of [repeatedPassages], by index, [dance] leaves out of the count:
  /// none until the person importing says so ([leavingOut]).
  final Set<int> leftOut;

  /// The caller's lessons that read some of the dance's lines ([reparsedBy]).
  final Set<String> lessonIds;

  /// This draft with exactly the [passages] of [repeatedPassages], by index,
  /// left out of the dance's count. Its phrase labels are worked out again,
  /// since a passage left out has a place in the tune of its own (ADR-014 §6,
  /// rules 4 and 5).
  StructuredDraft leavingOut(Set<int> passages) {
    final labelled = _labelledFigures;
    if (labelled == null) return this;
    final out = <int>{
      for (final passage in passages)
        for (
          var i = repeatedPassages[passage].start;
          i < repeatedPassages[passage].end;
          i++
        )
          i,
    };
    return copyWith(
      dance: dance.copyWith(
        figures: withNeededPhraseLabels(
          [
            for (final (i, figure) in labelled.indexed)
              out.contains(i) && figure.isStep
                  ? figure.withStepMarks(
                      uncounted: true,
                      phraseLabel: figure.phraseLabel,
                    )
                  : figure,
          ],
          dance.isFreeForm ? null : dance.phraseStructure,
          carriedOn: true,
        ),
      ),
      leftOut: Set.unmodifiable(passages),
    );
  }

  /// This draft with its dance's figures read again by [reparse], as
  /// `DanceRepository`'s reparse methods read a stored dance's. The labels its
  /// source gives and [repeatedPassages] are worked out again with them, and
  /// nothing is left out of the count any more.
  StructuredDraft reparsedBy(FigureReparser reparse) {
    final labelled = _labelledFigures;
    final figures =
        labelled ??
        switch (dance.figuresSource) {
          DecodedFigures(:final figures) => figures,
          UnreadableFigures() => const <Figure>[],
        };
    final read = reparse(
      figures,
      taxonomy: shippedTaxonomies.forForm(dance.form),
      meter: dance.meter,
      phraseStructure: dance.phraseStructure,
      beatsPerBar: dance.beatsPerBar,
      source: raw.source,
      externalId: raw.externalId,
      formation: dance.formation.shape,
    );
    if (read.upgradedCount == 0) return this;
    final draft = StructuredDraft(
      dance: dance.copyWith(figures: read.figures),
      raw: raw,
      issues: issues,
      authorNames: authorNames,
      interpreterNames: interpreterNames,
      difficultyLevelLabel: difficultyLevelLabel,
      difficultyLevelIdIsCanonical: difficultyLevelIdIsCanonical,
      labelledFigures: labelled == null ? null : read.figures,
      lessonIds: {...lessonIds, ...read.lessonIds},
    );
    return draft.leavingOut(const {});
  }

  StructuredDraft copyWith({
    Dance? dance,
    RawRecord? raw,
    ParseQuality? quality,
    List<ImportIssue>? issues,
    List<String>? authorNames,
    List<String>? interpreterNames,
    String? difficultyLevelLabel,
    bool? difficultyLevelIdIsCanonical,
    Set<int>? leftOut,
  }) => StructuredDraft(
    dance: dance ?? this.dance,
    raw: raw ?? this.raw,
    quality: quality ?? this.quality,
    issues: issues ?? this.issues,
    authorNames: authorNames ?? this.authorNames,
    interpreterNames: interpreterNames ?? this.interpreterNames,
    difficultyLevelLabel: difficultyLevelLabel ?? this.difficultyLevelLabel,
    difficultyLevelIdIsCanonical:
        difficultyLevelIdIsCanonical ?? this.difficultyLevelIdIsCanonical,
    labelledFigures: _labelledFigures,
    leftOut: leftOut ?? this.leftOut,
    lessonIds: lessonIds,
  );

  @override
  String toString() =>
      'StructuredDraft(${dance.title}, $quality, ${issues.length} issues)';
}

/// Builds a [customMove] [Figure] for a source line kept as free text,
/// preserving its beats and text so nothing is ever dropped (the
/// parse-never-fails invariant, `docs/design/imports.md`). Adapters (6.2+)
/// call this whenever a figure line is represented as a custom figure.
///
/// [text] is stored in `params['text']` (the taxonomy's [customMove] `text`
/// parameter — this is what the renderer reads to feed canonical/search text);
/// [beats] (when > 0) is stored in `params['beats']` so the custom figure still
/// contributes to the dance's timing.
///
/// [origin] defaults to [CustomOrigin.userEntered] — the safe, less-privileged
/// classification. Callers pass [CustomOrigin.importGap] ONLY at genuine
/// parser-gap sites (an unparseable line / unknown-or-missing move), so an
/// explicitly source-authored custom is never mislabeled as a parse failure.
/// Under-flagging a gap is the safe direction; over-flagging authored content
/// is the defect this guards against (and matters for the #417 re-parse offer).
Figure customFigure(
  String text, {
  int beats = 0,
  bool progression = false,
  CustomOrigin origin = CustomOrigin.userEntered,
}) {
  if (beats < 0) {
    throw ArgumentError.value(beats, 'beats', 'must be non-negative');
  }
  return Figure(
    move: customMove,
    params: {'text': text, if (beats > 0) 'beats': beats},
    progression: progression,
    customOrigin: origin,
  );
}
