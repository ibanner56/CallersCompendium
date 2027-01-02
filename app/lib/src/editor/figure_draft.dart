// Editor model: the mutable working draft for a single figure in the dance
// editor. Extracted from figure_list_editor.dart so model consumers (codec,
// snapshot, controller, settings) can depend on the model without importing
// the large widget file. Pure data — no Flutter/UI dependencies.

import 'package:compendium_core/compendium_core.dart';

import 'line_reading.dart';

/// Mutable working state for a single figure while it is being edited in the
/// dance editor. Committed to immutable figures on save via [toFigures]: the
/// one figure [toFigure] builds, or a compound placeholder's expansion.
class FigureDraft {
  FigureDraft({
    String? id,
    this.move,
    Map<String, Object?>? params,
    this.note = '',
    this.progression = false,
    this.schemaVersion = figureSchemaVersion,
    this.beatsTouched = false,
    this.assumedSubject = false,
    this.enteredNew = false,
    this.placeBeats,
    this.customOrigin = CustomOrigin.userEntered,
    this.uncounted = false,
    this.phraseLabel,
    this.walkthroughOverride,
    this.wordingOverride,
    this.meanwhileSides,
    this.modifierFigures,
    this.sequenceFigures,
    this.compound,
    this.readFrom,
  }) : _id = id ?? uuidV4(),
       params = params ?? <String, Object?>{};

  /// Seeds a draft from an existing figure, keeping its params/note/flags.
  ///
  /// [beatsTouched] is set only when the loaded figure carries an explicit
  /// `beats` value — that authored count is user-owned and never auto-filled
  /// over (see [beatsTouched]). A figure with no `beats` (older/partial data)
  /// stays untouched so it can still adopt the taxonomy default on the next
  /// resync rather than remaining stuck at 0. A group's count is its sides'
  /// to follow ([syncContainerBeats]) unless it differs from what they call
  /// for ([sidesBeats]): a count that matches them, or a group's 0, is not
  /// one the caller typed, so the group keeps following its sides after the
  /// dance is saved and reopened.
  ///
  /// [assumedSubject] is preserved so an imported figure whose subject the
  /// parser DEFAULTED (#460) keeps its non-authoritative marker across an
  /// open/save round-trip; it is cleared the moment the user explicitly picks a
  /// move or edits the subject, which makes the subject a stated choice.
  ///
  /// When [figure] is a structural container, the draft is seeded from
  /// [Figure.subFigures] while preserving its container kind.
  factory FigureDraft.fromFigure(Figure figure) {
    final draft = FigureDraft._fromFigure(figure);
    // AUTH-11: see above.
    if (draft.isSequenceGroup) {
      // A sequence states a span of its own only where its steps don't add
      // up to it, or some step has no timing ([sequenceSpanStated]).
      final steps = figure.subFigures;
      final total = steps.fold(0, (sum, step) => sum + step.beats);
      draft.beatsTouched =
          figure.params['beats'] is int &&
          (figure.beats != total || !steps.every(stepStatesTiming));
      // A step left untimed under a span is the caller's choice: nothing
      // fills in a count for it.
      if (draft.beatsTouched) {
        for (final step in draft.sequenceFigures!) {
          if (step.untimed) step.beatsTouched = true;
        }
      }
    } else if (draft.isContainerDraft) {
      draft.beatsTouched = figure.beats > 0 && figure.beats != draft.sidesBeats;
    }
    return draft;
  }

  factory FigureDraft._fromFigure(Figure figure) => FigureDraft(
    move: figure.move,
    params: {
      // Its marks are the row's own ([uncounted], [phraseLabel]).
      ...figure.withoutStepMarks.params,
      // A diagram with no caption stores a word in its place, which the draft
      // leaves out and [_canonicalParams] puts back.
      if (figure.lineKind == FigureLineKind.diagram) 'text': figure.lineText,
    },
    note: figure.note ?? '',
    progression: figure.progression,
    schemaVersion: figure.schemaVersion,
    beatsTouched: figure.params.containsKey('beats'),
    assumedSubject: figure.assumedSubject,
    customOrigin: figure.customOrigin,
    uncounted: figure.isUncounted,
    phraseLabel: figure.phraseLabel,
    walkthroughOverride: figure.walkthroughOverride,
    wordingOverride: figure.wordingOverride,
    meanwhileSides: figure.isMeanwhile
        ? [for (final side in figure.subFigures) FigureDraft._fromChild(side)]
        : null,
    modifierFigures: figure.isModifier
        ? [for (final child in figure.subFigures) FigureDraft._fromChild(child)]
        : null,
    sequenceFigures: figure.isSequence
        ? [for (final child in figure.subFigures) FigureDraft._fromChild(child)]
        : null,
  );

  /// A row inside a group. It is a step there whatever an older build put in it,
  /// so a diagram with no caption shows the word stored for it, as its text, and
  /// a step's marks mean nothing ([StepMarks]).
  factory FigureDraft._fromChild(Figure child) {
    final draft = FigureDraft.fromFigure(child.withoutStepMarks);
    if (child.lineKind == FigureLineKind.diagram) {
      draft.params['text'] = child.params['text'];
    }
    return draft;
  }

  /// A blank row for a heading, a comment or a diagram of the dance's own list
  /// ([figureLineOf]).
  factory FigureDraft.line(FigureLineKind kind) =>
      FigureDraft.fromFigure(figureLineOf(kind));

  /// Seeds a draft from a figure parsed out of a free-text entry line (#419).
  ///
  /// The parser leaves `beats` absent when the line states no count, so that
  /// the count is derived on read. A draft reads [beats] straight from its
  /// params and would show 0, so each ordinary structured figure (and each
  /// such child of a meanwhile/modifier container) has its params filled from
  /// [Taxonomy.effectiveParams], `beats` included, the way picking a move in
  /// the editor does. [beatsTouched] stays false for a derived count, so a
  /// later param change still re-derives it; a stated count stays touched.
  ///
  /// [moveParamDefaults] are the user's Move defaults (DD.3), by move id, as
  /// picking a move applies them (AUTH-7): each fills a parameter the line
  /// did not state, and a stated one (`half hey`, `16 hey`) is kept. A
  /// default count is the user's own, so it is touched. A custom keeps its
  /// text as parsed, and gets its default count here ([seedTextCount]) rather
  /// than when its row is first drawn: by then the total and the warnings have
  /// been worked out, and a save can already have been made. A container's
  /// sides each take their own move's defaults, and its own shared count,
  /// unstated, follows them ([syncContainerBeats]).
  ///
  /// With [isTaught], [figure] is one that the caller chose for a line (ADR-015),
  /// not one the parser made: no Move default stands in for a value it lacks, and
  /// a sequence that has a span keeps it, and its steps without a count. Of a
  /// meanwhile, [taughtSides] are those figures, and the others the parser's.
  factory FigureDraft.fromFreeTextFigure(
    Figure figure,
    Taxonomy taxonomy, {
    Map<String, Map<String, Object?>>? moveParamDefaults,
    bool requireStatedParams = false,
    bool isTaught = false,
    Set<int> taughtSides = const {},
  }) {
    final draft = FigureDraft.fromFigure(figure);
    _fillDerivedParams(
      draft,
      figure,
      taxonomy,
      isTaught ? null : moveParamDefaults,
      requireStatedParams,
      isTaught,
      taughtSides: taughtSides,
    );
    draft.seedTextCount(taxonomy);
    return draft;
  }

  /// After [_fillDerivedParams] has given a typed English sequence's steps
  /// their counts. A line typed with no count of its own has the span the
  /// parser derives, its steps' counts at the taxonomy's defaults: such a
  /// sequence counts its steps, at the counts just filled in (the user's Move
  /// defaults included), as it reads back once saved
  /// ([FigureDraft.fromFigure]). Any other span the line stated ("… back to
  /// place (16)"), so each step the line gave no count is left untimed under
  /// it, as the parser read it (ADR-006 §5.5).
  ///
  /// The parser gives a typed count and a derived one the same shape, so a
  /// typed count equal to the steps' default total is read as no count: with
  /// a Move default that changes a step's count, the sequence then counts
  /// its steps rather than keeping the typed total. Telling the two apart
  /// needs the parser to say whether the line stated its count.
  static void _keepUntimedUnderSpan(
    FigureDraft draft,
    List<Figure> sources,
    int span,
    Taxonomy taxonomy, {
    required bool isTaught,
  }) {
    final steps = draft.sequenceFigures!;
    final derived = sources.fold(
      0,
      (sum, source) =>
          sum +
          (source.isContainer || stepStatesTiming(source)
              ? source.beats
              : (taxonomy.effectiveParams(source)['beats'] as int? ?? 0)),
    );
    if (span == derived && !isTaught) {
      draft.beatsTouched = false;
      draft.syncContainerBeats();
      return;
    }
    for (var i = 0; i < steps.length; i++) {
      if (sources[i].isContainer || stepStatesTiming(sources[i])) continue;
      steps[i].params.remove('beats');
      steps[i].beatsTouched = true;
    }
  }

  static void _fillDerivedParams(
    FigureDraft draft,
    Figure figure,
    Taxonomy taxonomy,
    Map<String, Map<String, Object?>>? moveParamDefaults,
    bool requireStatedParams,
    bool isTaught, {
    Set<int> taughtSides = const {},
  }) {
    if (figure.isContainer) {
      final children = draft.containerChildren;
      final sources = figure.subFigures;
      if (children == null || children.length != sources.length) return;
      final span = draft.sequenceSpanStated ? draft.beats : null;
      for (var i = 0; i < children.length; i++) {
        final isTaughtSide = taughtSides.contains(i);
        _fillDerivedParams(
          children[i],
          sources[i],
          taxonomy,
          isTaughtSide ? null : moveParamDefaults,
          requireStatedParams,
          isTaught || isTaughtSide,
        );
      }
      if (span != null) {
        _keepUntimedUnderSpan(
          draft,
          sources,
          span,
          taxonomy,
          isTaught: isTaught,
        );
        return;
      }
      // A group typed with no count of its own follows its sides (AUTH-11).
      if (draft.beats <= 0) {
        draft.beatsTouched = false;
        draft.syncContainerBeats();
      }
      return;
    }
    final defaults = _unstatedDefaults(figure, taxonomy, moveParamDefaults);
    if (figure.isCustom) {
      // Only a count: the text is what was typed.
      if (defaults['beats'] case final beats?) {
        draft.params['beats'] = beats;
        draft.beatsTouched = true;
      }
      return;
    }
    if (figure.params.containsKey('beats')) {
      draft.params.addAll(defaults);
      // A saved default may hold a value kept only while stated.
      taxonomy.dropUnstatedParams(figure.move, draft.params);
    } else {
      draft.params
        ..clear()
        ..addAll(
          taxonomy.effectiveParams(
            figure.copyWith(params: {...figure.params, ...defaults}),
          ),
        );
      // As picking the move does: no `amount` or `double` the line left unstated.
      taxonomy.dropUnstatedParams(figure.move, draft.params);
      draft.beatsTouched = defaults.containsKey('beats');
    }
    // As picking the move does in the dance editor (taxonomy v40): with
    // [requireStatedParams], a param a new figure must state starts unstated
    // unless the line or a saved default states it, so a typed "pass by" asks
    // who passes rather than assuming neighbors. Elsewhere (Settings'
    // figure lists) the line keeps what leaving the param out means.
    final def = requireStatedParams ? taxonomy.resolve(figure.move) : null;
    for (final MapEntry(:key, :value)
        in def?.params.entries ?? const <MapEntry<String, ParamSpec>>[]) {
      if (value.requiredOnEntry &&
          !figure.params.containsKey(key) &&
          !defaults.containsKey(key)) {
        draft.params[key] = ParamVocab.unspecified;
      }
    }
    // A default `who` is the user's stated choice, as picking the move makes
    // it (#460), not one the parser assumed.
    if (defaults.containsKey('who')) draft.assumedSubject = false;
    // As picking the move does (#976): a default `who` brings its hand.
    if (defaults.containsKey('who') &&
        !defaults.containsKey('hand') &&
        !figure.params.containsKey('hand')) {
      seedChainHand(figure.move, draft.params);
    }
  }

  /// The user's Move defaults for [figure]'s move that the line left unstated,
  /// limited to the move's own parameters, as picking it applies them. A
  /// default count goes with the defaults it was saved beside: when the line
  /// states one of them itself (`half hey` against a full-hey default of 16
  /// beats), the count is left to follow what was typed. A subject the parser
  /// assumed ([Figure.assumedSubject], #460) was not stated either.
  static Map<String, Object?> _unstatedDefaults(
    Figure figure,
    Taxonomy taxonomy,
    Map<String, Map<String, Object?>>? moveParamDefaults,
  ) {
    final overrides = moveParamDefaults?[figure.move];
    final schema = taxonomy.resolve(figure.move)?.params;
    if (overrides == null || schema == null) return const {};
    final applicable = {
      for (final entry in overrides.entries)
        if (schema.containsKey(entry.key) &&
            entry.key != 'text' &&
            !skipsMoveDefault(figure.move, entry.key, entry.value))
          entry.key: entry.value,
    };
    bool stated(String key) =>
        figure.params.containsKey(key) &&
        !(key == 'who' && figure.assumedSubject);
    final overruled = applicable.keys.any(
      (key) => key != 'beats' && stated(key),
    );
    return {
      for (final entry in applicable.entries)
        if (!stated(entry.key) && !(entry.key == 'beats' && overruled))
          entry.key: entry.value,
    };
  }

  /// Gives the rows [rows] that replaced the row [replaced], whose move was
  /// retyped, what it had beside its move, as picking a new move keeps them
  /// (AUTH-9): its note goes on the first row, after a note typed with the
  /// line, its walkthrough step too unless that row has one or is a
  /// combination's (which has none of its own), and its progression mark on
  /// the last row, unless a row already has one. Its phrase label goes on the
  /// first, and each is left out of the count if it was. This is how a
  /// combination's row passes them on when it expands on Save.
  ///
  /// The first row also takes over its [id], so to the editor it is the same row
  /// and what was just pressed in it, such as its ⋮ menu, is still there after
  /// that press took focus from the Move box and so entered the line.
  ///
  /// This is for a list whose rows don't know the line they were read from, as in
  /// Settings. The dance editor uses [carryLineExtras].
  static void carryRowExtras(FigureDraft replaced, List<FigureDraft> rows) {
    final first = rows.first;
    first._id = replaced.id;
    final note = replaced.note.trim();
    if (note.isNotEmpty) {
      final own = first.note.trim();
      first.note = own.isEmpty ? note : '$own; $note';
    }
    if (replaced.walkthroughOverride case final step?
        when first.walkthroughOverride == null &&
            !first.isCompoundPlaceholder) {
      first.walkthroughOverride = step;
    }
    if (replaced.progression && !rows.any((row) => row.progression)) {
      rows.last.progression = true;
    }
    replaced.passMarksTo(rows);
  }

  /// [carryRowExtras] for the rows [replaced]: several when they came from one
  /// line, which now reads as [rows]. What each had beside its move goes to the
  /// row that takes its place ([_placesIn]). One with no place any more leaves its
  /// note and its progression mark to another, and its walkthrough step only to a
  /// move that the line didn't have before. Of the note of a row that was read from a
  /// line ([readFrom]), what goes on is what the caller added: the rest was the
  /// line's.
  static void carryLineExtras(
    List<FigureDraft> replaced,
    List<FigureDraft> rows,
  ) {
    final places = _placesIn(rows, replaced);
    final hadMark = rows.any((row) => row.progression);
    for (final (i, row) in replaced.indexed) {
      final place = places[i];
      final to = rows[place ?? (i < rows.length ? i : rows.length - 1)];
      final from = row.readFrom;
      final note = from == null
          ? row.note.trim()
          : splitRowNote(row.note, from).own;
      if (note.isNotEmpty) {
        final own = to.note.trim();
        to.note = own.isEmpty ? note : '$own; $note';
      }
      // The same line, corrected: its figure's wording is still the caller's.
      if (place != null && _isSameLine(row, to)) _carryWording(row, to);
      if (row.walkthroughOverride case final step?
          when to.walkthroughOverride == null &&
              !to.isCompoundPlaceholder &&
              (place != null ||
                  !replaced.any((other) => other.move == to.move))) {
        to.walkthroughOverride = step;
      }
      if (row.progression &&
          !hadMark &&
          (place != null || !rows.any((row) => row.progression))) {
        (i == replaced.length - 1 ? rows.last : to).progression = true;
      }
      if (place != null) {
        to
          .._id = row.id
          ..uncounted = row.uncounted && !to.isLine;
      }
      // A label is where the line starts, whatever figure is first now.
      if (i == 0) {
        rows.first.phraseLabel ??= row.phraseLabel;
      } else if (place != null) {
        to.phraseLabel ??= row.phraseLabel;
      }
    }
    if (replaced.every((row) => row.uncounted)) {
      for (final row in rows) {
        row.uncounted = !row.isLine;
      }
    }
  }

  static bool _isSameLine(FigureDraft a, FigureDraft b) =>
      a.readFrom != null &&
      a.readFrom?.reading.line == b.readFrom?.reading.line;

  /// Which of [rows] takes the place of each of [replaced], or null for one that
  /// none does: one with the same move, if the line is the same, before any other,
  /// and the one at the same place before those.
  static List<int?> _placesIn(
    List<FigureDraft> rows,
    List<FigureDraft> replaced,
  ) {
    final places = List<int?>.filled(replaced.length, null);
    bool isFree(int at) => at < rows.length && !places.contains(at);
    bool isSame(int i, int at) =>
        rows[at].move == replaced[i].move && _isSameLine(replaced[i], rows[at]);
    void place(int? Function(int i) find) {
      for (final i in replaced.indexed.map((row) => row.$1)) {
        places[i] ??= find(i);
      }
    }

    final all = Iterable<int>.generate(rows.length);
    place((i) => isFree(i) && isSame(i, i) ? i : null);
    place((i) => all.where((at) => isFree(at) && isSame(i, at)).firstOrNull);
    place((i) => isFree(i) ? i : null);
    place((i) => all.where(isFree).firstOrNull);
    return places;
  }

  /// Gives [row] the wording and walkthrough step that were written for
  /// [replaced], and its parts those of the parts, where the move is the same.
  static void _carryWording(FigureDraft replaced, FigureDraft row) {
    if (row.move != replaced.move) return;
    row.wordingOverride ??= replaced.wordingOverride;
    row.walkthroughOverride ??= replaced.walkthroughOverride;
    final (from, to) = (replaced.containerChildren, row.containerChildren);
    if (from == null || to == null) return;
    for (final (i, part) in to.indexed) {
      if (i < from.length) _carryWording(from[i], part);
    }
  }

  /// Gives [rows], which stand in this row's place in the dance's own list, its
  /// marks: its phrase label goes on the first, and each is left out of the
  /// count if it was (ADR-014 §5).
  void passMarksTo(List<FigureDraft> rows) {
    rows.first.phraseLabel ??= phraseLabel;
    if (!uncounted) return;
    for (final row in rows) {
      row.uncounted = !row.isLine;
    }
  }

  /// The typed line this row was read from (ADR-015), or null for one that came
  /// another way. It is why the row is the figure it is, and a row that holds its
  /// line as text, since the app could not read it, asks which figure it is. Kept
  /// across undo, and left out of an autosaved draft and of [clone]: it is about
  /// the row that was typed.
  RowReading? readFrom;

  /// Marks this row as read from the line of [reading], and as it is now.
  void markReadFrom(LineReading reading) {
    readFrom = (reading: reading, note: note, figure: _bareFigure);
  }

  /// Whether the caller has made this row another figure since its line was read.
  bool get isChangedSinceRead =>
      readFrom != null && readFrom!.figure != _bareFigure;

  Figure? get _bareFigure => switch (toFigure()) {
    final figure? => withoutOwnWords(figure),
    null => null,
  };

  /// Stable identity for widget keys across reorders/rebuilds. The first of the
  /// rows a retyped row becomes takes its over ([carryRowExtras], [carryLineExtras]).
  String get id => _id;
  String _id;

  /// Canonical move (or alias) id, or `null` until the user picks one.
  String? move;
  final Map<String, Object?> params;
  String note;
  bool progression;
  final int schemaVersion;

  /// Whether the user has explicitly taken ownership of the `beats` value.
  ///
  /// Beats are auto-filled from the taxonomy: picking a move seeds the move's
  /// canonical default and clears this flag. Once the user edits the beats
  /// field directly (or the draft is seeded from a loaded figure that already
  /// carries an explicit `beats` via [FigureDraft.fromFigure], except a group
  /// whose count is 0 or matches what its sides call for ([sidesBeats]),
  /// which keeps following them, AUTH-11), this becomes `true` and the editor
  /// stops auto-filling beats so a manual override is never silently
  /// overwritten. (Exception: toggling a `balance` flag shifts
  /// the count by 4 either way; see core's `applyParamChange`.)
  bool beatsTouched;

  /// Whether this figure's subject was ASSUMED by the import parser (the source
  /// omitted it) rather than stated (#460). Carried through the editor so an
  /// open/save round-trip preserves the provenance marker; the editor clears it
  /// as soon as the user picks a move or edits the `who` param, since either is
  /// an explicit, authoritative choice of subject.
  bool assumedSubject;

  /// Whether this edit entered the figure's move: it was picked, or read from a
  /// typed line, rather than loaded with the dance. Such a figure
  /// must state every [ParamSpec.requiredOnEntry] param before the dance saves
  /// (taxonomy v40: a pass by's or pass through's `who` and `where`); one
  /// loaded unstated saves as it is. Never stored on the figure; kept across
  /// undo/redo, autosave and duplication.
  bool enteredNew;

  /// The count of a stand still that a new dance started with, which only holds
  /// a place in it; null for any other row. Never stored on the figure; kept
  /// across undo/redo and autosave, and not copied to a duplicate, which the
  /// caller made. See [isOpenPlace].
  int? placeBeats;

  /// Sets the count to [beats], the same time counted another way, which the
  /// caller did not ask for of this row: a held place stays one, and a stand
  /// still they changed can't become one by its new count.
  void convertBeats(int beats) {
    placeBeats = isOpenPlace ? beats : null;
    params['beats'] = beats;
  }

  /// Whether this row is still just the place a new dance started with
  /// ([placeBeats]), so a figure added to the dance can take it: once the caller
  /// has given it a move, a count, a note, a mark or words of its own, it is a
  /// figure they chose.
  bool get isOpenPlace =>
      placeBeats != null &&
      beats == placeBeats &&
      move == standStillMove &&
      !enteredNew &&
      !isContainerDraft &&
      note.trim().isEmpty &&
      !progression &&
      !uncounted &&
      phraseLabel == null &&
      walkthroughOverride == null &&
      wordingOverride == null &&
      params.keys.every((key) => key == 'beats');

  /// A row that only holds a place of [beats] in a new dance ([isOpenPlace]).
  factory FigureDraft.openPlace(int beats) => FigureDraft(
    move: standStillMove,
    params: {'beats': beats},
    beatsTouched: true,
    placeBeats: beats,
  );

  /// The row a new dance starts with for [figure] of its starting figures: a
  /// plain stand still only holds a place ([isOpenPlace]).
  factory FigureDraft.fromStartingFigure(Figure figure) {
    final draft = FigureDraft.fromFigure(figure);
    final place = FigureDraft.openPlace(draft.beats);
    return draft.beats > 0 && place.toFigure() == draft.toFigure()
        ? place
        : draft;
  }

  /// How this figure originated when it is a [customMove] custom (see
  /// [CustomOrigin]). Carried through the editor so a custom figure produced by
  /// the free-text entry path (or an import) that the parser could not
  /// map keeps its [CustomOrigin.importGap] flag across open/save and
  /// undo/autosave round-trips — which is what keeps it showing the #398
  /// parser-gap marker and eligible for the reparse-customs upgrade (#419/#417).
  /// Only meaningful when the draft is a custom; explicitly choosing a move or
  /// authoring a custom in the structured editor resets it to
  /// [CustomOrigin.userEntered] (a stated, user-authored choice).
  CustomOrigin customOrigin;

  /// Whether this row of the dance's own list is left out of the dance's count
  /// ([StepMarks.isUncounted]). It is about the row's place in the dance, so it
  /// stays when another move is picked. Not used on a row inside a group.
  bool uncounted;

  /// The phrase label the dance's author gave this row, or null
  /// ([StepMarks.phraseLabel]). It stays, and is not used, as [uncounted] is.
  String? phraseLabel;

  /// The per-dance, per-figure-instance **walkthrough snippet override** (#411):
  /// the step text to use for THIS occurrence, taking precedence over the global
  /// snippet library default (keyed by figure signature). `null` means "no
  /// override" — the figure falls back to the library default when a walkthrough
  /// is assembled. Holds ONLY the per-dance override; "use everywhere" edits
  /// update the library and leave this `null`.
  String? walkthroughOverride;

  /// The per-dance, per-figure-instance display wording override. `null` means
  /// the figure uses the renderer's normal wording.
  String? wordingOverride;

  /// Non-`null` ⇒ this draft is a **meanwhile group** (#590/#593): the
  /// concurrent sides being authored, in order. `move`/most `params` are
  /// unused for a group — `params['beats']` instead holds the single SHARED
  /// beat count for the whole group (read via [beats], same as any other
  /// draft). `null` (the default) means an ordinary, non-grouped figure —
  /// today's ubiquitous case.
  ///
  /// A child may itself be a container of another kind.
  List<FigureDraft>? meanwhileSides;

  /// Non-null when this draft is a modifier container. The first child is the
  /// core figure; later children are modifiers.
  List<FigureDraft>? modifierFigures;

  /// Non-null when this draft is a sequence container: children danced in
  /// order and shown on one line. Unlike the other two kinds, a sequence's
  /// count is normally not edited on the container: [beats] is the sum of its
  /// children's, and `params['beats']` is not read. The exception is an
  /// English dance's or a square's sequence that states its own span
  /// ([sequenceSpanStated]).
  ///
  /// At most one of [meanwhileSides], [modifierFigures] and [sequenceFigures]
  /// is non-null; [setContainer] keeps it so.
  List<FigureDraft>? sequenceFigures;

  /// Non-null when this row is one of the user's own compound figures (#709),
  /// picked in the dance editor and not yet expanded. A placeholder exists only
  /// in the editor and its autosave draft: [toFigures] expands it into the
  /// figures it stands for when the dance is built, so it never reaches stored
  /// dance data. While it is set, [move] is null and [params] holds nothing.
  CompoundPlaceholder? compound;

  /// Whether this draft is a compound placeholder; see [compound].
  bool get isCompoundPlaceholder => compound != null;

  /// A group's optional title as typed, or `''` for none: the name shown
  /// before the group's own wording (`"<title> - <rest>"`). It is kept in
  /// [params] under [containerTitleKey], as the built [Figure] keeps it, so
  /// the autosave draft and every copy of [params] carry it with no field of
  /// its own. Meaningless outside a group; turning a group back into one
  /// figure replaces [params], which drops it.
  String get containerTitle => switch (params[containerTitleKey]) {
    final String title => title,
    _ => '',
  };

  /// Sets the group's title; a blank [value] removes it.
  set containerTitle(String value) {
    if (value.trim().isEmpty) {
      params.remove(containerTitleKey);
    } else {
      params[containerTitleKey] = value;
    }
  }

  /// Whether this draft is a meanwhile group. Mirrors [Figure.isMeanwhile].
  bool get isMeanwhileGroup => meanwhileSides != null;

  /// Whether this draft is a modifier group. Mirrors [Figure.isModifier].
  bool get isModifierGroup => modifierFigures != null;

  /// Whether this draft is a sequence group. Mirrors [Figure.isSequence].
  bool get isSequenceGroup => sequenceFigures != null;

  /// Whether this draft is any structural container kind.
  bool get isContainerDraft => containerKind != null;

  /// The container move id of this draft ([meanwhileMove], [modifierMove] or
  /// [sequenceMove]), or null for an ordinary figure.
  String? get containerKind => isMeanwhileGroup
      ? meanwhileMove
      : isModifierGroup
      ? modifierMove
      : isSequenceGroup
      ? sequenceMove
      : null;

  /// The ordered children of a container draft, or null for an ordinary one.
  List<FigureDraft>? get containerChildren =>
      meanwhileSides ?? modifierFigures ?? sequenceFigures;

  /// Before this group is taken apart into [children] (all of them, or the
  /// one side left), moves its destination onto the child that takes it: a
  /// modifier's core (its first child), else the last child
  /// ([moveContainerDestinationOnto], #2875). Nothing moves when that child
  /// could not show it the same way.
  void moveDestinationOntoChild(List<FigureDraft> children, Taxonomy taxonomy) {
    if (children.isEmpty) return;
    final target = isModifierGroup && children.length > 1
        ? children.first
        : children.last;
    moveContainerDestinationOnto(
      group: params,
      target: target.params,
      targetMove: target.move,
      targetIsContainer: target.isContainerDraft,
      taxonomy: taxonomy,
    );
  }

  /// Makes this draft a container of [kind] holding [children], or an ordinary
  /// draft when [kind] is null, clearing the other kinds' lists.
  void setContainer(String? kind, List<FigureDraft>? children) {
    meanwhileSides = kind == meanwhileMove ? children : null;
    modifierFigures = kind == modifierMove ? children : null;
    sequenceFigures = kind == sequenceMove ? children : null;
  }

  /// Whether any descendant of this draft is a structural container.
  bool get hasNestedContainer {
    final children = containerChildren;
    return children?.any(
          (child) => child.isContainerDraft || child.hasNestedContainer,
        ) ??
        false;
  }

  /// Whether this draft can be a direct child of a container of [parentKind]
  /// (a container move id).
  ///
  /// A nested container must be of another kind than its parent and may not
  /// introduce a third container level.
  ///
  /// A compound placeholder never can: it stands for several figures, which
  /// are not one side or one modifier child (#709). Nor can a heading, a
  /// comment or a diagram, which only the dance's own list holds: inside a
  /// group it would read as a step (ADR-014 §3.1).
  bool canNestInContainer(String parentKind) {
    if (isCompoundPlaceholder || isLine) return false;
    final kind = containerKind;
    if (kind == null) return true;
    return kind != parentKind && !hasNestedContainer;
  }

  /// Whether [first] and [second], adjacent rows, can be grouped into a new
  /// container of [kind]. A sequence must also fit in [sequenceBeatLimit]
  /// beats, the phrase of the dance that [first] starts in.
  ///
  /// A group is counted or left out of the count whole, and has one phrase
  /// label, so both must be alike in that and [second] have no label of its own
  /// (ADR-014 §5).
  static bool canGroup(
    String kind,
    FigureDraft first,
    FigureDraft second, {
    required int sequenceBeatLimit,
  }) =>
      first.canNestInContainer(kind) &&
      second.canNestInContainer(kind) &&
      first.uncounted == second.uncounted &&
      second.phraseLabel == null &&
      (kind != sequenceMove || first.beats + second.beats <= sequenceBeatLimit);

  /// A new container of [kind] holding [first] and [second]. A meanwhile's or
  /// modifier's shared count follows its children until the user types one
  /// ([syncContainerBeats]); a new sequence's count is its children's sum,
  /// until an English or square sequence states a span ([setSequenceSpan]).
  /// The group takes the marks of [first], which are a row's of the dance and
  /// not a child's, and ungrouping gives them back ([passMarksTo]).
  static FigureDraft group(String kind, FigureDraft first, FigureDraft second) {
    final group = FigureDraft(
      uncounted: first.uncounted,
      phraseLabel: first.phraseLabel,
    )..setContainer(kind, [first, second]);
    for (final child in [first, second]) {
      child
        ..uncounted = false
        ..phraseLabel = null;
    }
    if (kind != sequenceMove) {
      group.params['beats'] = first.beats;
      group.syncContainerBeats();
    }
    return group;
  }

  /// Whether this container draft can become a container of [kind] in place:
  /// it is another kind, its children fit [kind]'s cap and none of them is
  /// itself a [kind] container, and, for a sequence, their counts fit in
  /// [sequenceBeatLimit] beats.
  bool canConvertContainerTo(String kind, {required int sequenceBeatLimit}) {
    final children = containerChildren;
    if (children == null || containerKind == kind) return false;
    if (children.length > maxContainerChildren(kind)) return false;
    if (children.any((child) => child.containerKind == kind)) return false;
    return kind != sequenceMove ||
        children.fold(0, (sum, child) => sum + child.beats) <=
            sequenceBeatLimit;
  }

  /// Makes this container draft a [kind] container with the same children.
  /// The shared count then follows the children as for any group
  /// ([syncContainerBeats]); leaving a sequence, whose count nobody typed, it
  /// starts from the total the sequence showed and follows them too.
  /// Callers check [canConvertContainerTo] first.
  ///
  /// A sequence's own span ([sequenceSpanStated]) does not carry across: its
  /// untimed steps take their default counts when it becomes another kind,
  /// and another kind's typed count is not taken for a span when it becomes
  /// a sequence, which then counts its steps.
  void convertContainerTo(String kind) {
    final children = containerChildren;
    if (children == null) return;
    if (isSequenceGroup) {
      timeUntimedSteps();
      params['beats'] = beats;
      beatsTouched = false;
    } else if (kind == sequenceMove) {
      params.remove('beats');
      beatsTouched = false;
    }
    setContainer(kind, children);
    syncContainerBeats();
  }

  /// Whether this sequence states a span of its own, "A, B and C in bars
  /// 1–4", rather than counting its steps (ADR-006 §5.5): its
  /// `params['beats']`, once set by hand ([beatsTouched]). Its steps may then
  /// carry no timing of their own. Only an English dance's or a square's
  /// editor offers a span (`formHasSequenceSpan`, ADR-007 Q10), and the dance
  /// editor clears it from a contra dance's sequences, so a contra sequence
  /// always counts its steps.
  bool get sequenceSpanStated =>
      isSequenceGroup && beatsTouched && params['beats'] is int;

  /// Sets this sequence's own span to [beats], or with null goes back to
  /// counting its steps ([sequenceSpanStated]).
  ///
  /// Without a span, steps left untimed take their default counts
  /// ([timeUntimedSteps]), so the total the sequence shows is what it saves.
  void setSequenceSpan(int? beats) {
    if (beats == null) {
      params.remove('beats');
      beatsTouched = false;
      timeUntimedSteps();
    } else {
      params['beats'] = beats;
      beatsTouched = true;
    }
  }

  /// Gives each of this group's children that states no timing ([untimed])
  /// its move's default count, as a figure picked outside a span gets: for
  /// a step that leaves a sequence's span, by ungrouping or conversion, or
  /// when the span is cleared or the dance's form has none. A child whose
  /// move has no default count (a custom figure) stays untimed.
  void timeUntimedSteps() {
    for (final child in containerChildren ?? const <FigureDraft>[]) {
      child.timeIfUntimed();
    }
  }

  /// Gives this row its move's default count when it states no timing
  /// ([timeUntimedSteps]).
  void timeIfUntimed() {
    final move = this.move;
    if (!untimed || move == null) return;
    // The move may be another form's, kept as it is.
    final spec = shippedTaxonomies.anyForm.resolve(move)?.params['beats'];
    if (spec?.defaultValue case final int beats) {
      params['beats'] = beats;
      beatsTouched = false;
    }
  }

  /// Gives this row, if it is a custom figure that carries no count, the
  /// default one of [taxonomy], and so each such step of a sequence. The row
  /// shows that count, so it is saved too, not left to read as 0 (#795). A
  /// heading, a comment or a diagram takes no time, and a sequence with a span
  /// of its own lets its steps go untimed, so those get none. The count isn't
  /// one the user typed, so [beatsTouched] stays as it is.
  void seedTextCount(Taxonomy taxonomy) {
    final beats = taxonomy.resolve(customMove)?.params['beats']?.defaultValue;
    if (beats == null || isLine || sequenceSpanStated) return;
    for (final row in [this, ...?sequenceFigures]) {
      if (row.move == customMove) row.params.putIfAbsent('beats', () => beats);
    }
  }

  /// Whether this ordinary row states no timing: a step of a sequence with
  /// a span, entered without bars of its own ([stepStatesTiming]).
  bool get untimed =>
      !isContainerDraft && compound == null && params['beats'] is! int;

  /// The count of the first figure Save writes for this row, which its phrase
  /// label goes by ([TunePlace.labelAt]).
  int get firstBeats => compound?.figureBeats.first ?? beats;

  /// The draft's beat count. A compound placeholder's is the count its
  /// expansion last had ([CompoundPlaceholder.beats]); a sequence's is its
  /// span when it states one ([sequenceSpanStated]), otherwise the sum of its
  /// children's ([sequenceFigures]).
  int get beats {
    if (compound case final compound?) return compound.beats;
    if (sequenceFigures case final steps?) {
      if (sequenceSpanStated) return params['beats']! as int;
      return steps.fold(0, (sum, step) => sum + step.beats);
    }
    return (params['beats'] as int?) ?? 0;
  }

  /// The beats this row adds to its dance: [beats] for a step, and none for one
  /// left out of the count, a heading, a comment or a diagram
  /// ([FigureLines.countedBeats]). For a row of the dance's own list only:
  /// inside a group every row is a step.
  int get countedBeats => isLine || uncounted ? 0 : beats;

  /// Whether this row of the dance's own list is a heading, a comment or a
  /// diagram, not a step ([FigureLines.isStep]).
  bool get isLine => lineKind != null;

  /// What kind of line this row of the dance's own list is, or null for a step
  /// ([FigureLines.lineKind]).
  FigureLineKind? get lineKind => move == customMove
      ? Figure(
          move: customMove,
          params: {lineKindParam: params[lineKindParam]},
        ).lineKind
      : null;

  /// Whether this row of the dance's own list is free text that could be made a
  /// heading or a comment ([makeLine]): not one already, nor a use of one of the
  /// user's own figures, whose text is that figure's wording.
  bool get isFreeTextStep =>
      move == customMove &&
      !isLine &&
      !isContainerDraft &&
      userFigureUseOf(Figure(move: customMove, params: params))?.attached !=
          true;

  /// Makes this free-text row a heading or a comment ([figureAsLine]): it keeps
  /// its words and note, with its walkthrough step after the note, and loses its
  /// count, progression mark and phrase label, which such a line has no place
  /// for.
  void makeLine(FigureLineKind kind) {
    final line = figureAsLine(
      Figure(
        move: customMove,
        params: {'text': params['text']},
        note: note,
        walkthroughOverride: walkthroughOverride,
      ),
      kind,
    );
    note = line.note ?? '';
    walkthroughOverride = line.walkthroughOverride;
    params
      ..clear()
      ..addAll(line.params);
    beatsTouched = true;
    progression = false;
    uncounted = false;
    phraseLabel = null;
    wordingOverride = null;
    customOrigin = line.customOrigin;
  }

  /// A heading's or a comment's words, or a diagram's caption, as typed.
  ///
  /// Unlike [FigureLines.lineText], a caption that so far reads "Diagram" is
  /// that word, not a missing caption: it may be the start of "Diagram of the
  /// hey", and a field shown `''` in its place would lose it.
  String get lineText => switch (params['text']) {
    final String text when isLine => text,
    _ => '',
  };

  set lineText(String text) => params['text'] = text;

  /// A diagram's picture as typed, or `''`: spaces alone too, which draw
  /// nothing and aren't saved, but may be the indent of the next character.
  String get drawing => switch (params[drawingParam]) {
    final String drawing when lineKind == FigureLineKind.diagram => drawing,
    _ => '',
  };

  set drawing(String drawing) => drawing.isEmpty
      ? params.remove(drawingParam)
      : params[drawingParam] = clampDrawing(drawing);

  /// The count a group's sides call for (AUTH-11): a modifier group's core's,
  /// since the other figures say how the core is danced, or while the core
  /// has none yet the longest side's; a meanwhile group's longest side's,
  /// since its sides are danced at once. 0 for an ordinary row, for a
  /// sequence (whose count is its steps' sum or its stated span, [beats]), or
  /// for a group none of whose sides has a count yet.
  int get sidesBeats {
    final sides = meanwhileSides ?? modifierFigures;
    if (sides == null || sides.isEmpty) return 0;
    if (isModifierGroup && sides.first.beats > 0) return sides.first.beats;
    return sides.fold(
      0,
      (longest, side) => side.beats > longest ? side.beats : longest,
    );
  }

  /// Sets a group's shared count to [sidesBeats], while the caller has not
  /// typed a count of their own ([beatsTouched]) and the sides call for one,
  /// so the group follows its sides (AUTH-11). Returns whether the count
  /// changed. Does nothing for an ordinary row.
  bool syncContainerBeats() {
    if (!isContainerDraft || beatsTouched) return false;
    final derived = sidesBeats;
    if (derived <= 0 || derived == beats) return false;
    params['beats'] = derived;
    return true;
  }

  /// Returns an independent copy with a FRESH [id] (the stable-identity
  /// contract: a duplicate is a distinct row) and every other field copied
  /// verbatim but [readFrom] — the `params` map is deep-copied, and
  /// provenance/ownership flags ([assumedSubject], [beatsTouched]) are carried
  /// over so a duplicate behaves exactly like its source. Centralizing cloning
  /// here keeps the duplicate paths (dance editor and settings template) from
  /// silently dropping newly-added fields — the bug that lost [assumedSubject]
  /// on duplicate (#460).
  FigureDraft clone() => FigureDraft(
    move: move,
    params: Map<String, Object?>.of(params),
    note: note,
    progression: progression,
    schemaVersion: schemaVersion,
    beatsTouched: beatsTouched,
    assumedSubject: assumedSubject,
    enteredNew: enteredNew,
    customOrigin: customOrigin,
    uncounted: uncounted,
    phraseLabel: phraseLabel,
    walkthroughOverride: walkthroughOverride,
    wordingOverride: wordingOverride,
    meanwhileSides: meanwhileSides
        ?.map((side) => side.clone())
        .toList(growable: true),
    modifierFigures: modifierFigures
        ?.map((child) => child.clone())
        .toList(growable: true),
    sequenceFigures: sequenceFigures
        ?.map((child) => child.clone())
        .toList(growable: true),
    compound: compound?.copy(),
  );

  /// Whether this draft holds any content worth preserving even though it
  /// has no [move] chosen yet (used by [toFigure] to decide whether an
  /// in-progress meanwhile side should be best-effort materialized rather
  /// than silently dropped — see [_bestEffortFigure]). A freshly-added blank
  /// placeholder side (no note, no params, no walkthrough override) has
  /// nothing to lose and is the only case still skipped.
  bool get _hasUnsavedContent =>
      note.trim().isNotEmpty ||
      params.isNotEmpty ||
      walkthroughOverride != null ||
      wordingOverride != null;

  /// Whether this is a row with no [move] but a note, such as one whose Move
  /// box was cleared while retyping. [toFigures] keeps the note as a custom
  /// figure rather than dropping the row and its note, as [toFigure] does for
  /// such a side (#679 review). [toFigure] itself still returns null for it,
  /// because callers read that as "no move chosen yet".
  bool get keepsNoteWithoutMove =>
      move == null &&
      compound == null &&
      !isContainerDraft &&
      note.trim().isNotEmpty;

  /// Whether Save writes this row as a figure (or keeps its note as one), so
  /// that its beats count towards where the figures after it start
  /// ([countedBeats]). A row
  /// with no move and no note, a heading, a comment or a diagram with nothing in
  /// it, a group short of two sides, or a modifier group
  /// with a blank core builds no figure, and counting its beats would put a
  /// figure the saved dance lacks into the count.
  bool get savesAsFigure => switch (toFigure()) {
    null => keepsNoteWithoutMove,
    final figure => !figure.isEmptyLine,
  };

  /// Whether Save leaves this row out although it is more than a blank row
  /// (AUTH-2): a group that is not complete (a meanwhile, modifier or sequence
  /// with fewer than two of its figures filled in, a modifier group with no
  /// Core, or a group holding such a group), or a row with no move that holds
  /// something other than a note. The editor marks the row and lists it under
  /// Warnings. A blank row, with nothing chosen or typed, has nothing to lose
  /// and is not counted.
  bool get isIncomplete =>
      toFigure() == null &&
      !keepsNoteWithoutMove &&
      (isContainerDraft || _hasUnsavedContent);

  /// Best-effort immutable figure for a meanwhile side that has no [move]
  /// chosen yet but does have [_hasUnsavedContent] (#679 review): rather than
  /// silently dropping the side out of the persisted container — losing the
  /// user's partial authoring the moment an autosave/undo snapshot fires —
  /// represent it as a [customMove] figure carrying whatever was entered so
  /// far, except [wordingOverride]: a custom figure never renders one, so it is
  /// not carried (see [toFigure]). Never called for a side whose [toFigure] already succeeds.
  ///
  /// [canonicalizeNote] mirrors the parameter of the same name on [toFigure]
  /// — see its doc comment for why this is a callback rather than a direct
  /// dialect dependency.
  Figure _bestEffortFigure(String Function(String) canonicalizeNote) {
    final trimmedNote = canonicalizeNote(note);
    return Figure(
      schemaVersion: schemaVersion,
      move: customMove,
      params: _canonicalParams(customMove, canonicalizeNote),
      note: trimmedNote.isEmpty ? null : trimmedNote,
      progression: progression,
      customOrigin: customOrigin,
      assumedSubject: false,
      walkthroughOverride: walkthroughOverride,
    );
  }

  /// Copy of [params] for persistence. A custom figure's `params['text']`,
  /// and a forward and back's `custom` words (#2808), are figure-like (one
  /// line beside structured figures), so they go through the same
  /// [canonicalizeNote] chokepoint as [note], unlike the dance-level prose
  /// fields, which stay verbatim (#613). Re-saving already-canonical text is
  /// idempotent (DIA-02).
  Map<String, Object?> _canonicalParams(
    String moveId,
    String Function(String) canonicalizeNote,
  ) {
    final copy = Map<String, Object?>.of(params);
    // A use of one of the user's own figures (#1023) keeps its line as the
    // figure rendered it, canonical already: canonicalizing it again could
    // change it, and a changed line no longer matches its check.
    if (moveId == customMove &&
        copy['text'] is String &&
        userFigureUseOf(Figure(move: customMove, params: copy))?.attached !=
            true) {
      final text = copy['text']! as String;
      if (text.isNotEmpty) {
        copy['text'] = canonicalizeNote(text);
      }
    }
    // A diagram's two parts as a dance stores them ([figureLineOf]).
    if (lineKind == FigureLineKind.diagram) {
      if (lineText.trim().isEmpty) copy['text'] = uncaptionedDiagramText;
      if (drawing.trim().isEmpty) copy.remove(drawingParam);
    }
    // A `custom` formation's words (a forward and back's, #2808, or a
    // balance's shape, #2809) are one line of figure text too, stored with their role words canonical (`robins` as `role2s`), as
    // an import and a typed line store them.
    final words = copy[forwardAndBackFormationTextParam];
    if (words is String && words.isNotEmpty) {
      copy[forwardAndBackFormationTextParam] = canonicalizeNote(words);
    }
    return copy;
  }

  /// [child] of a group whose count is [groupBeats]: a use of one of the
  /// user's own figures (#1023) takes the group's count, the one its side
  /// shows, so a `{beats}` in its wording reads the same in every render of
  /// the dance and in the line it stores.
  static Figure _withGroupBeats(Figure child, int groupBeats) =>
      userFigureUseOf(child)?.attached == true &&
          child.params['beats'] != groupBeats
      ? child.copyWith(params: {...child.params, 'beats': groupBeats})
      : child;

  /// Builds the immutable figure, or `null` when no move is chosen yet (or,
  /// for a structural container, when fewer than 2 children can be
  /// materialized — an in-progress container never corrupts the saved dance; it
  /// simply isn't written until it is ready).
  ///
  /// [canonicalizeNote] is applied to [note] (after trimming, if the default
  /// is used) before it is persisted onto the built [Figure]. This model is
  /// pure data with no [Dialect] dependency (see the file header), so the
  /// canonicalization chokepoint itself lives with the caller — the dance
  /// editor controller passes its own dialect-aware canonicalizer (mirroring
  /// how `hook`/`callingNotes`/`walkthrough` are canonicalized at the same
  /// `buildDance` boundary, issue #613/#715) while the default keeps today's
  /// plain-trim behavior for any other caller.
  ///
  /// A compound placeholder builds the figure it falls back to when it cannot
  /// be expanded ([toFigures] expands it).
  Figure? toFigure({String Function(String) canonicalizeNote = _trimNote}) {
    if (compound case final compound?) {
      return _compoundFallback(compound, canonicalizeNote);
    }
    final children = containerChildren;
    final kind = containerKind;
    if (children != null && kind != null) {
      // Never silently drop a child that the user has started authoring
      // (#679 review): only a genuinely untouched placeholder side (no move,
      // no note/params/walkthrough override) is skipped. An incomplete nested
      // container cannot be represented as a custom leaf without losing its
      // structure, so it keeps the parent draft editor-only until complete.
      final readyChildren = <Figure>[];
      for (var index = 0; index < children.length; index++) {
        final child = children[index];
        final figure = child.toFigure(canonicalizeNote: canonicalizeNote);
        if (figure != null) {
          readyChildren.add(figure);
        } else if (modifierFigures != null && index == 0) {
          // The first modifier child is the core; skipping it would promote a
          // later child into the core slot when the draft is saved.
          return null;
        } else if (child.isContainerDraft) {
          return null;
        } else if (child._hasUnsavedContent) {
          readyChildren.add(child._bestEffortFigure(canonicalizeNote));
        }
      }
      if (readyChildren.length < 2) return null;
      // Defensive clamp mirroring the codec's untrusted-input behavior: the
      // UI never lets the side count exceed the cap, but this keeps toFigure()
      // from ever throwing even if that invariant is somehow violated.
      final cap = maxContainerChildren(kind);
      final cappedChildren = readyChildren.length > cap
          ? readyChildren.sublist(0, cap)
          : readyChildren;
      // A sequence's children keep their own counts, which are its total
      // unless it states a span of its own; the other kinds share one count
      // that each child's use takes.
      final groupBeats = kind == sequenceMove && !sequenceSpanStated
          ? cappedChildren.fold(0, (sum, child) => sum + child.beats)
          : beats;
      final figures = [
        for (final child in cappedChildren)
          kind == sequenceMove ? child : _withGroupBeats(child, groupBeats),
      ];
      final trimmedNote = canonicalizeNote(note);
      final extraParams = Map<String, Object?>.of(params)
        ..remove('beats')
        ..remove('figures');
      // The title is figure-like text, like a custom figure's, so it goes
      // through the same [canonicalizeNote] chokepoint; the factory then
      // stores it normalized, or drops it when nothing is left.
      final rawTitle = extraParams.remove(containerTitleKey);
      final build = switch (kind) {
        modifierMove => Figure.modifier,
        sequenceMove => Figure.sequence,
        _ => Figure.meanwhile,
      };
      final rebuilt = build(
        figures: figures,
        beats: groupBeats,
        extraParams: extraParams,
        note: trimmedNote.isEmpty ? null : trimmedNote,
        progression: progression,
        wordingOverride: _trimOptionalOverride(wordingOverride),
        title: rawTitle is String ? canonicalizeNote(rawTitle) : null,
      );
      final trimmedWalkthrough = walkthroughOverride?.trim();
      return rebuilt.copyWith(
        schemaVersion: schemaVersion,
        customOrigin: customOrigin,
        assumedSubject: assumedSubject,
        walkthroughOverride:
            trimmedWalkthrough == null || trimmedWalkthrough.isEmpty
            ? null
            : trimmedWalkthrough,
      );
    }
    final id = move;
    if (id == null) return null;
    final trimmedNote = canonicalizeNote(note);
    final trimmedOverride = walkthroughOverride?.trim();
    return Figure(
      schemaVersion: schemaVersion,
      move: id,
      // Without the value an alias listed as a move pins: a long lines the
      // editor seeded with `formation: longLines` stores none (taxonomy v39).
      params: shippedTaxonomies.anyForm.withoutListedAliasPins(
        id,
        _canonicalParams(id, canonicalizeNote),
      ),
      note: trimmedNote.isEmpty ? null : trimmedNote,
      progression: progression,
      assumedSubject: assumedSubject,
      customOrigin: customOrigin,
      walkthroughOverride: (trimmedOverride == null || trimmedOverride.isEmpty)
          ? null
          : trimmedOverride,
      // A custom figure renders its own text and never applies a wording
      // override (`renderer.dart`: `figure.isCustom ? null : ...`); the editor
      // offers no field for one, so none is persisted (#1394).
      wordingOverride: id == customMove
          ? null
          : _trimOptionalOverride(wordingOverride),
    );
  }

  /// The figures this draft stands for when the dance is built: a compound
  /// placeholder's expansion, or else the one figure [toFigure] builds (none
  /// for a row with nothing chosen yet).
  ///
  /// [resolveCompound] looks a compound up by id, as it is now — an edit made
  /// in the Glossary since the row was picked applies. A placeholder whose
  /// compound is gone, no longer valid, or no longer accepts the row's
  /// arguments becomes one custom figure bearing the compound's name, its last
  /// beat count, and the row's note and progression mark, so the row is not
  /// dropped; the values chosen for its parameters are not kept (#709). The
  /// placeholder's [note] and [phraseLabel] go on the first expanded figure and
  /// its [progression] mark on the last; [uncounted] goes on each.
  List<Figure> toFigures({
    required CompoundResolver resolveCompound,
    String Function(String) canonicalizeNote = _trimNote,
  }) {
    final compound = this.compound;
    if (compound == null) {
      final figure =
          toFigure(canonicalizeNote: canonicalizeNote) ??
          (keepsNoteWithoutMove ? _bestEffortFigure(canonicalizeNote) : null);
      // A heading or a comment with no words, or a diagram with neither a
      // picture nor a caption, holds nothing, and would be an empty line on
      // every screen (ADR-014 §3.4).
      if (figure == null || figure.isEmptyLine) return const [];
      return _marked([figure]);
    }
    final expanded = expandPlaceholder(compound, resolveCompound);
    if (expanded == null) {
      return _marked([_compoundFallback(compound, canonicalizeNote)]);
    }
    final placed = [...expanded];
    final note = canonicalizeNote(this.note);
    if (note.isNotEmpty) {
      final first = placed.first;
      final own = first.note;
      placed[0] = first.copyWith(
        note: own == null || own.isEmpty ? note : '$own; $note',
      );
    }
    if (progression) {
      placed[placed.length - 1] = placed.last.copyWith(progression: true);
    }
    return _marked(placed);
  }

  /// [figures], this row's, with its marks ([withStepMarksOn]): the ones of a
  /// row of the dance's own list, so [toFigure], which also builds a row inside
  /// a group, leaves them out.
  List<Figure> _marked(List<Figure> figures) => isLine
      ? figures
      : withStepMarksOn(
          figures,
          uncounted: uncounted,
          phraseLabel: phraseLabel,
        );

  /// The custom figure a placeholder becomes when it cannot be expanded.
  ///
  /// Its text is the compound's stored name, which is already canonical
  /// glossary text: it does not go through [canonicalizeNote], whose rules
  /// differ from glossary canonicalization and would alter it (#709).
  Figure _compoundFallback(
    CompoundPlaceholder compound,
    String Function(String) canonicalizeNote,
  ) {
    final note = canonicalizeNote(this.note);
    return Figure(
      schemaVersion: schemaVersion,
      move: customMove,
      params: {
        ...shippedTaxonomies.anyForm.effectiveParams(Figure(move: customMove)),
        'text': compound.name,
        if (compound.beats > 0) 'beats': compound.beats,
      },
      note: note.isEmpty ? null : note,
      progression: progression,
    );
  }
}

/// Default [FigureDraft.toFigure]/[FigureDraft._bestEffortFigure] note
/// transform: today's plain-trim behavior, used by any caller that doesn't
/// supply a dialect-aware canonicalizer.
String _trimNote(String note) => note.trim();

String? _trimOptionalOverride(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

/// Looks one of the user's compound figures up by its glossary entry id: its
/// definition as it is now, or null when it is gone or no longer decodes.
typedef CompoundResolver = CompoundDefinition? Function(String id);

/// [compound]'s expansion with its arguments, or null when its compound is
/// gone, invalid, or does not accept them.
List<Figure>? expandPlaceholder(
  CompoundPlaceholder compound,
  CompoundResolver resolveCompound,
) {
  final definition = resolveCompound(compound.id);
  if (definition == null) return null;
  final expanded = expandCompound(
    definition,
    compound.args,
    shippedTaxonomies.anyForm,
  );
  return expanded == null || expanded.isEmpty ? null : expanded;
}

/// One of the user's compound figures, as a dance-editor row holds it until
/// the dance is saved (#709).
class CompoundPlaceholder {
  CompoundPlaceholder({
    required this.id,
    required this.name,
    Map<String, Object?>? args,
    int beats = 0,
  }) : args = args ?? <String, Object?>{},
       figureBeats = [beats];

  /// The compound's glossary entry id ([UserGlossaryEntry.id]).
  final String id;

  /// The compound's name when it was picked, as stored: canonical glossary
  /// text. It is what the row falls back to if the compound is deleted.
  String name;

  /// The value the row gives each of the compound's parameters, by key.
  final Map<String, Object?> args;

  /// The beats of the expansion when the row last expanded, so a fallback, the
  /// phrase labels and the beat total have a count while the compound cannot
  /// be read.
  int get beats => figureBeats.fold(0, (sum, beats) => sum + beats);

  /// [beats], figure by figure, because Save writes the figures and what
  /// follows them goes by where the last one is ([walkDraft]). One count for
  /// the whole row while it has not expanded ([count]).
  List<int> figureBeats;

  /// Takes the counts of [expanded], this compound's figures now. Null when it
  /// cannot be read: its count stays, as that of the one figure Save writes.
  void count(List<Figure>? expanded, Taxonomy taxonomy) => figureBeats = [
    if (expanded == null)
      beats
    else
      for (final figure in expanded)
        CompoundDefinition.beatsOf([figure], taxonomy),
  ];

  CompoundPlaceholder copy() => CompoundPlaceholder(
    id: id,
    name: name,
    args: Map<String, Object?>.of(args),
  )..figureBeats = figureBeats;
}

/// The beats at which each child of [container], a group draft, starts, its
/// own start being [containerStart]: a sequence's steps one after another (a
/// step with no timing of its own adding none), and a meanwhile's sides and a
/// modifier's parts with the group ([childStartBeats]).
List<int> childStartBeatsOfDraft(FigureDraft container, int containerStart) {
  final children = container.containerChildren ?? const <FigureDraft>[];
  var start = containerStart;
  return [
    for (final child in children)
      () {
        final childStart = start;
        if (container.containerKind == sequenceMove) start += child.beats;
        return childStart;
      }(),
  ];
}

/// Goes past [draft], a row of a dance's own list, and gives its place in the
/// tune, as `deriveSections` places the figure Save writes for it: the first,
/// where it writes several ([FigureDraft.toFigures]). A row Save writes no
/// figure for ([FigureDraft.savesAsFigure]) takes no time.
TunePlace walkDraft(TuneWalk walk, FigureDraft draft) {
  if (!draft.savesAsFigure) return walk.nextStart();
  if (draft.isLine) {
    return walk.line(endsPassage: draft.lineKind != FigureLineKind.diagram);
  }
  final uncounted = draft.uncounted;
  final figureBeats = draft.compound?.figureBeats ?? [draft.beats];
  final place = walk.step(
    figureBeats.first,
    phraseLabel: draft.phraseLabel,
    uncounted: uncounted,
  );
  for (final beats in figureBeats.skip(1)) {
    walk.step(beats, uncounted: uncounted);
  }
  return place;
}

/// The phrase labels of the figures Save writes for [draft], a figure's row at
/// [place] ([walkDraft]): more than one only for a combination that goes on into
/// another phrase.
Set<String> phraseLabelsOf(FigureDraft draft, TunePlace place) {
  var beat = place.beat;
  final labels = <String>{};
  for (final beats in draft.compound?.figureBeats ?? [draft.beats]) {
    labels.add(place.labelAt(beat, beats));
    beat += beats;
  }
  return labels;
}

/// The beat at which a figure placed after [drafts] starts in [structure]
/// ([walkDraft]). A bar range in an English dance whose phrases differ in beats
/// per bar counts from here (#2303). [structure] is left out where no row has a
/// phrase label to move the place. What replaces a row is counted from where
/// that row's own marks put it: [replacing], the row after [drafts].
int figureStartBeat(
  Iterable<FigureDraft> drafts, {
  PhraseStructure? structure,
  FigureDraft? replacing,
}) {
  final walk = TuneWalk(structure);
  for (final draft in drafts) {
    walkDraft(walk, draft);
  }
  return walk
      .nextStart(
        phraseLabel: replacing?.phraseLabel,
        uncounted: replacing?.uncounted ?? false,
      )
      .beat;
}

/// What [rescaleFigureBars] did to an English dance's counts.
enum FigureBarsRescale {
  /// No count needed changing: the bars are counted as they were, or none of
  /// the rows holds a count other than 0.
  unchanged,

  /// Every count now holds the same number of bars in the new bars.
  rescaled,

  /// Some count could not keep its length in bars as a whole number of beats,
  /// so none was changed: the figures now read in the new bars.
  notExact,
}

/// [beats] counted from [fromStart] in bars of [from], as beats counted from
/// [toStart] in bars of [to]: the same number of bars. Null when that is not
/// exact: [beats] is not a whole or half number of bars where it falls
/// ([BarTiming.barsTextAt]), the bars are no whole number of beats where they
/// now fall ([BarTiming.beatsForHalfBars]), or the count would pass the 64
/// beats a figure can hold.
int? beatsInOtherBars(
  int beats, {
  required BarTiming from,
  required int fromStart,
  required BarTiming to,
  required int toStart,
}) {
  final halfBars = from.barsTextAt(fromStart, beats)?.halfBars;
  if (halfBars == null) return null;
  final result = to.beatsForHalfBars(toStart, halfBars);
  return result == null || result > 64 ? null : result;
}

/// The counts [rescaleFigureBars] reads in [drafts], each with its row's id,
/// in order: two lists are equal only while no row, and no row's count, has
/// changed.
List<Object?> figureCounts(Iterable<FigureDraft> drafts) => [
  for (final draft in drafts) ...[
    draft.id,
    draft.compound?.beats,
    draft.params['beats'],
    draft.sequenceSpanStated,
    ...figureCounts(draft.containerChildren ?? const <FigureDraft>[]),
    '/',
  ],
];

/// Gives every count [drafts] store the beats that keep its length in bars
/// when an English dance's bars go from being counted by [from] to [to]: its
/// Meter typed or corrected after the figures were entered (pre-release audit
/// finding A2-02, decision sheet question 14), or a phrase edit that changes
/// how the figures are counted in bars (question 48, and the maintainer's
/// ruling, 2026-11-28, for every such edit). The counts are stored in beats
/// and shown in bars,
/// so without this a caller's "4 bars" would read differently in the new
/// bars.
///
/// Each count is read where it falls: a row from its place in the tune, which
/// the rows before it and its own marks give ([walkDraft], in [fromPhrases]
/// before the change and [toPhrases] after it, by whose names a phrase label
/// moves the place; left out where no row has one), a meanwhile's sides and a modifier's parts from
/// where their group starts, and a sequence's steps one after another
/// ([childStartBeatsOfDraft]), before the change by the old counts and after
/// it by the new, so where the phrases differ in beats to the bar
/// ([BarTiming.byPhrase]) each count keeps the bars of the phrase it falls
/// in.
///
/// A count is a row's `beats` (an ordinary row, a meanwhile's or modifier's
/// shared count, a sequence's own span when it states one), and each of a
/// group's children's; a sequence that counts its steps is their sum, and a
/// step with no timing of its own stays so. All or nothing: when any count is
/// not exact ([beatsInOtherBars]), or a row is one of the caller's compound
/// figures with a count (#709: its count is its expansion's, not the row's to
/// change), no count changes and the result is [FigureBarsRescale.notExact].
/// The rows' [FigureDraft.beatsTouched] are kept, so a count still follows
/// its move's default as it did before. Each count changed is recorded in
/// [originals] with the value it had, unless it is there already.
FigureBarsRescale rescaleFigureBars(
  List<FigureDraft> drafts, {
  required BarTiming from,
  required BarTiming to,
  PhraseStructure? fromPhrases,
  PhraseStructure? toPhrases,
  Map<FigureDraft, int>? originals,
}) {
  if (from == to) return FigureBarsRescale.unchanged;
  final writes = <(FigureDraft, int)>[];

  // The beats [draft] spans before and after, read from [fromStart] and
  // [toStart], or null when one of its counts is not exact.
  (int, int)? collect(FigureDraft draft, int fromStart, int toStart) {
    if (draft.compound case final compound?) {
      return compound.beats == 0 ? (0, 0) : null;
    }
    final counted = !draft.isSequenceGroup || draft.sequenceSpanStated;
    var span = (0, 0);
    if (draft.params['beats'] case final int beats when counted) {
      final scaled = beatsInOtherBars(
        beats,
        from: from,
        fromStart: fromStart,
        to: to,
        toStart: toStart,
      );
      if (scaled == null) return null;
      if (scaled != beats) writes.add((draft, scaled));
      span = (beats, scaled);
    }
    final children = draft.containerChildren;
    if (children == null) return span;
    var (childFrom, childTo) = (fromStart, toStart);
    for (final child in children) {
      final childSpan = collect(child, childFrom, childTo);
      if (childSpan == null) return null;
      if (draft.isSequenceGroup) {
        childFrom += childSpan.$1;
        childTo += childSpan.$2;
      }
    }
    return draft.isSequenceGroup && !draft.sequenceSpanStated
        ? (childFrom - fromStart, childTo - toStart)
        : span;
  }

  final (walkFrom, walkTo) = (TuneWalk(fromPhrases), TuneWalk(toPhrases));
  for (final draft in drafts) {
    // A heading, a comment or a diagram has no time to convert, whatever count
    // an older build gave it.
    if (draft.isLine) {
      walkDraft(walkFrom, draft);
      walkDraft(walkTo, draft);
      continue;
    }
    final FigureDraft(:phraseLabel, :uncounted) = draft;
    int start(TuneWalk walk) =>
        walk.nextStart(phraseLabel: phraseLabel, uncounted: uncounted).beat;
    final span = collect(draft, start(walkFrom), start(walkTo));
    if (span == null) return FigureBarsRescale.notExact;
    if (draft.savesAsFigure) {
      // Its new count isn't the draft's until every count is known.
      walkFrom.step(span.$1, phraseLabel: phraseLabel, uncounted: uncounted);
      walkTo.step(span.$2, phraseLabel: phraseLabel, uncounted: uncounted);
    }
  }
  if (writes.isEmpty) return FigureBarsRescale.unchanged;
  for (final (draft, beats) in writes) {
    originals?.putIfAbsent(draft, () => draft.params['beats']! as int);
    draft.convertBeats(beats);
  }
  return FigureBarsRescale.rescaled;
}

/// The params [draft] must state before the dance editor saves it
/// ([Taxonomy.unstatedRequiredParams]). A figure entered in this edit
/// ([FigureDraft.enteredNew]) must state all of them, as taxonomy v40 asks; a
/// figure already in the dance need only give a `custom` formation its words
/// (a forward and back's, #2808, or a balance's, #2809), which it can lack only if the formation was
/// changed in this edit: no import, and no app before taxonomy v41, stores
/// one without them. A use of a compound is never held back.
List<String> unstatedParamsBlockingSave(FigureDraft draft, Taxonomy taxonomy) {
  final move = draft.move;
  if (move == null || draft.compound != null) return const [];
  final missing = taxonomy.unstatedRequiredParams(
    Figure(move: move, params: draft.params),
  );
  if (draft.enteredNew) return missing;
  return [
    for (final key in missing)
      if (key == forwardAndBackFormationTextParam) key,
  ];
}

/// Whether [draft] leaves a param it must state before saving unstated
/// ([unstatedParamsBlockingSave]); with [orChildren], whether any figure of a
/// group it is does.
bool draftNeedsValues(
  FigureDraft draft,
  Taxonomy taxonomy, {
  bool orChildren = false,
}) {
  if (unstatedParamsBlockingSave(draft, taxonomy).isNotEmpty) return true;
  if (!orChildren) return false;
  return draft.containerChildren?.any(
        (child) => draftNeedsValues(child, taxonomy, orChildren: true),
      ) ??
      false;
}

/// Marks [drafts], and every figure inside a group among them, as entered in
/// this edit ([FigureDraft.enteredNew]), so that they must state their required
/// params.
void markEnteredNew(Iterable<FigureDraft> drafts) {
  for (final draft in drafts) {
    draft.enteredNew = true;
    markEnteredNew(draft.containerChildren ?? const []);
  }
}
