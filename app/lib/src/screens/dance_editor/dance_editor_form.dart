import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../l10n/app_localizations.dart';
import '../../widgets/exclude_focus_when_collapsed.dart';
import '../../data/canonical_discouraged_terms_scope.dart';
import '../../data/check_choreography_scope.dart';
import '../../data/show_custom_figures_scope.dart';
import '../../data/unread_lines_review.dart';
import '../../data/validation_issue_labels.dart';
import '../../data/walkthrough_snippet_library_controller.dart';
import '../../data/walkthrough_snippet_library_scope.dart';
import '../../data/wording_lessons_scope.dart';
import '../../editor/figure_draft.dart';
import '../../editor/figure_entry_controller.dart';
import '../../editor/line_reading.dart';
import '../../search/facet_labels.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/destructive_button_style.dart';
import '../../theme/keyboard_dismiss.dart';
import '../../data/dance_side_panel_scope.dart';
import '../../theme/app_breakpoints.dart';
import '../../widgets/keep_across_layouts.dart';
import '../../widgets/bar_timing.dart';
import '../../widgets/figure_count.dart';
import '../../widgets/figure_list_editor.dart';
import '../../widgets/borrowed_figures_scope.dart';
import '../../widgets/choreography_check_chip.dart';
import '../../widgets/figure_text_sheet.dart';
import '../../widgets/section_header.dart';
import '../../widgets/synced_text_limit.dart';
import '../../widgets/warnings_card.dart';
import 'custom_field_editor.dart';
import 'dance_editor_controller.dart';
import 'editor_fields.dart';
import 'lingo_discouraged_hint.dart';
import 'links_editor.dart';
import '../../widgets/lingo_text_editing_controller.dart';
import 'name_picker.dart';
import '../../widgets/app_dropdown_field.dart';
import 'named_phrases_editor.dart';
import 'phrase_groups_editor.dart';
import 'set_fields_tile.dart';
import 'source_citations_editor.dart';
import '../explain_line_screen.dart' show LineInDance;
import '../unread_lines_screen.dart';
import '../../theme/app_shapes.dart';

/// The narrowest form on which a new dance opens its setup panel
/// ([DanceEditorForm._buildSetup]); narrower, it starts folded.
const double _setupOpenWhenNewMinWidth = 600;

/// The app's own readings of the lines of a text while it is being added, by the
/// line, whether it may be divided at its counts, whether the caller's shorthands
/// are read, and the beat it starts at where that matters. Nothing else that they
/// go by can change meanwhile.
typedef _OwnReadings =
    Map<
      (String, {bool splitCounts, bool shorthands, int startBeat}),
      List<Figure>
    >;

/// What the caller has taught the app about the dances of a form, the lessons it
/// is worked out from, and the ids of those among them that aren't kept.
typedef _TextLessons = ({
  LearnedWordings wordings,
  List<WordingLesson> all,
  Map<String, Future<bool>> notKept,
});

/// The setup panel's controller ([DanceEditorForm._buildSetup]), which also
/// remembers whether the panel has shown yet: a lazy list lets go of the panel
/// once it is scrolled far enough away, and builds it again on the way back,
/// and only its first showing may open it, so a panel the caller folded stays
/// folded.
class SetupPanelController extends ExpansibleController {
  bool _shown = false;
}

/// The dance editor's scrolling metadata form. Presentational only: it reads
/// the working draft from [controller] and routes edits back through the
/// controller's mutation methods (which own undo/autosave), plus a handful of
/// shared-entity callbacks for the inline create/edit dialogs that the
/// coordinating [DanceEditorScreen] owns (it holds the reference-data caches
/// and a [BuildContext] for the dialogs).
class DanceEditorForm extends StatelessWidget {
  const DanceEditorForm({
    super.key,
    required this.controller,
    required this.formKey,
    required this.scrollController,
    required this.figuresScrollController,
    required this.setupController,
    required this.phraseStructureController,
    required this.setFieldsController,
    required this.moreDetailsController,
    this.openPanelsInstantly = false,
    required this.taxonomy,
    required this.moveParamDefaults,
    this.shorthandMappings,
    this.compoundShorthands,
    this.userFigureShorthands,
    required this.dialect,
    required this.isNew,
    required this.authorOptions,
    required this.choreographerNames,
    required this.tagOptions,
    required this.tagNames,
    required this.publishedSources,
    required this.sourcesById,
    required this.danceOptions,
    required this.danceNamesById,
    required this.onAddAuthor,
    required this.onAddInterpreter,
    required this.onAddTag,
    required this.onAttachSource,
    required this.onCreateChoreographer,
    required this.onEditChoreographer,
    required this.onCreateSource,
    required this.onEditSource,
    required this.onCreateTag,
  });

  final DanceEditorController controller;
  final GlobalKey<FormState> formKey;

  /// The form's scroll position, so a failed Save can reveal More details and
  /// go to the field it names (the top of the page, where its message is, is
  /// the fallback).
  final ScrollController scrollController;

  /// The figures pane's scroll position, where the form shows the details
  /// beside the figures ([_DanceFormLayout]).
  final ScrollController figuresScrollController;

  /// Folds and opens the setup panel ([_buildSetup]): the screen opens it
  /// when a save finds an error in one of its fields.
  final SetupPanelController setupController;

  /// Folds and opens the Phrase structure panel inside the setup panel
  /// ([_phraseStructureTile]): the screen opens it, with the setup panel,
  /// when a save finds an error in one of its fields.
  final ExpansibleController phraseStructureController;

  /// Folds and opens the More about the set panel ([SetFieldsTile]), as
  /// [phraseStructureController] does the Phrase structure panel.
  final ExpansibleController setFieldsController;
  final ExpansibleController moreDetailsController;

  /// Whether the setup panel, its Phrase structure panel and More details
  /// open and fold without their
  /// animation: the screen sets it while it opens one to show a field's
  /// error, so the field is in its final place when it is scrolled to.
  final bool openPanelsInstantly;
  final Taxonomy taxonomy;
  final Map<String, Map<String, Object?>> moveParamDefaults;

  /// User-defined shorthand → figure(s) mappings (#420) forwarded to the figure
  /// list editor so a free-text line matching a shorthand expands to the mapped
  /// figures. `null` disables shorthand expansion.
  final ShorthandMappings? shorthandMappings;

  /// The user's compound shorthands (#709), consulted before the figure
  /// shorthands and the parser while Custom Figures is on. A figure shorthand
  /// with the same token wins.
  final CompoundShorthands? compoundShorthands;

  /// The user's shorthands for their new figures (#1023), consulted with the
  /// compound shorthands, after them, while Custom Figures is on. A figure
  /// shorthand with the same token wins here too.
  final UserFigureShorthands? userFigureShorthands;
  final Dialect dialect;
  final bool isNew;

  // Reference-data caches, owned + kept fresh by the coordinator.
  final List<NameOption> authorOptions;
  final Map<String, String> choreographerNames;
  final List<NameOption> tagOptions;
  final Map<String, String> tagNames;
  final List<PublishedSource> publishedSources;
  final Map<String, PublishedSource> sourcesById;
  final List<NameOption> danceOptions;
  final Map<String, String> danceNamesById;

  // Inline shared-entity flows (need the coordinator's context + `mounted`).
  final ValueChanged<String> onAddAuthor;

  /// Adds a person, picked or just created, to the dance's interpreters.
  final ValueChanged<String> onAddInterpreter;
  final ValueChanged<String> onAddTag;
  final ValueChanged<String> onAttachSource;

  /// Returns the id the entity actually occupies, or `null` when the create
  /// did not happen and the user has already been told why — the same
  /// contract `onCreateSource` has carried for a cancelled dialog.
  final Future<String?> Function(String name) onCreateChoreographer;
  final ValueChanged<String> onEditChoreographer;
  final Future<String?> Function(String title) onCreateSource;
  final ValueChanged<String> onEditSource;

  /// Returns the id the entity actually occupies, or `null` when the create
  /// did not happen and the user has already been told why — the same
  /// contract `onCreateSource` has carried for a cancelled dialog.
  final Future<String?> Function(String name) onCreateTag;

  /// Offers a line typed into a row's Move box to the compound and own-figure
  /// shorthands (#709, #1023), putting their rows in place of that row (#1847).
  /// Null while neither kind is usable. Returns how many rows it inserted, 0
  /// when the line is not for these shorthands.
  int Function(FigureDraft draft, String line)? _shorthandSubmit(
    BuildContext context,
  ) {
    if ((compoundShorthands == null && userFigureShorthands == null) ||
        !customFiguresShown(context)) {
      return null;
    }
    return (replacing, line) {
      // A plain shorthand that is the whole line wins before any split.
      if (_isPlainShorthand(line)) return 0;
      final draft = _shorthandDraft(line);
      if (draft != null) {
        return controller.placeShorthandDrafts([draft], replacing: replacing)
            ? 1
            : 0;
      }
      return _insertShorthandClauses(line, replacing);
    };
  }

  /// Whether [token] is a plain shorthand's: not when it is one only without the
  /// punctuation that ends it, and another kind has it with that.
  bool _isPlainShorthand(String token) {
    final mappings = shorthandMappings;
    return mappings?.resolve(token) != null &&
        (mappings!.hasToken(token) ||
            !(compoundShorthands?.hasToken(token) ?? false) &&
                !(userFigureShorthands?.hasToken(token) ?? false));
  }

  /// Whether [token] is a usable compound or own-figure shorthand's token,
  /// for the Move box's Enter (AUTH-8): one whose figure was deleted, or no
  /// longer takes its values, is read as an ordinary line, so it must not
  /// hide the box's suggestions. One a plain shorthand also has is the plain
  /// one's, which [FigureListEditor] already knows.
  bool _isOwnShorthandToken(String token) =>
      _draftForToken(token, null) != null;

  /// The row for [clause] when it is a compound or own-figure shorthand, else
  /// null. A count typed with the token (`16 grl`, `grl (16)`) is split off as
  /// it is for a plain shorthand (#1861), after the whole clause, so a token
  /// that itself holds a number still matches in full.
  FigureDraft? _shorthandDraft(String clause) {
    final split = splitShorthandCount(clause);
    return _draftForToken(clause, null) ??
        (split == null
            ? null
            : _draftForToken(split.text, split.beats, unread: split.unread));
  }

  /// The row for the compound or own-figure shorthand whose token is [token].
  /// [beats] is a count typed with it: a compound row takes its beats from the
  /// compound, so it ignores one (even for a compound of a single figure); an
  /// own figure is one figure, so it takes it as its beats, as a plain
  /// shorthand does (#1879): a count the taxonomy's beats range refuses is no
  /// shorthand match, so the line is kept custom as typed; [unread], a count
  /// that is not beats (one too long to be, or a count in bars), leaves an
  /// own figure its beats and rides in its note; a compound row ignores it,
  /// as it ignores any count.
  FigureDraft? _draftForToken(String token, int? beats, {String? unread}) {
    // Tokens are kept unique, but two devices can each add one before they
    // sync, and then the plain shorthand wins.
    if (_isPlainShorthand(token)) return null;
    final own = userFigureShorthands;
    final compound = compoundShorthands?.resolve(token);
    if (compound != null &&
        (compoundShorthands!.hasToken(token) ||
            !(own?.hasToken(token) ?? false))) {
      return controller.compoundShorthandDraft(compound);
    }
    final mine = own?.resolve(token);
    if (mine == null) return null;
    final counted = beats != null && beats > 0;
    if (counted &&
        !ParamSpec(ParamKind.beats, defaultValue: 8).validate(beats)) {
      return null;
    }
    final draft = controller.userFigureShorthandDraft(
      mine,
      beats: counted ? beats : null,
    );
    if (draft != null && unread != null) draft.note = unread;
    return draft;
  }

  /// Expands a `;` line some of whose clauses are compound or own-figure
  /// shorthands (#1866), clause by clause as a plain shorthand does (#1827):
  /// all or nothing, so a clause that is neither one of these, a plain
  /// shorthand nor a figure the parser structures leaves the line to the
  /// ordinary path. Returns the rows inserted, 0 when nothing was.
  int _insertShorthandClauses(String line, FigureDraft replacing) {
    final drafts = _shorthandClauseDrafts(
      line,
      timing: _barTimingForBars,
      startAfter: (rows) =>
          figureStartBeat(
            controller.figureDrafts.takeWhile((d) => d != replacing),
            structure: controller.figurePhraseStructure,
            replacing: replacing,
          ) +
          figureStartBeat(rows),
    );
    if (drafts == null) return 0;
    return controller.placeShorthandDrafts(drafts, replacing: replacing)
        ? drafts.length
        : 0;
  }

  /// The rows for a `;` line some of whose clauses are compound or own-figure
  /// shorthands (#1866), built but not placed; null when the line is not one
  /// ([_insertShorthandClauses]). [startAfter] gives the beat a clause starts on
  /// after the line's rows before it, which a bar range counts from where the
  /// dance's [timing] needs it. A clause of several counted figures is them
  /// unless [splitCounts] is false.
  List<FigureDraft>? _shorthandClauseDrafts(
    String line, {
    bool splitCounts = true,
    required BarTiming? timing,
    required int Function(List<FigureDraft> rows) startAfter,
  }) {
    final clauses = splitShorthandClauses(line);
    if (clauses == null || clauses.length < 2) return null;
    final drafts = <FigureDraft>[];
    var anyOfOurs = false;
    // Each clause is placed after the ones before it, so a bar range counts
    // from where it will start: the figures before the line, then the rows its
    // earlier clauses become (not the beats the parser gave, which leave out
    // the count a row takes by default).
    for (final clause in clauses) {
      final draft = _shorthandDraft(clause);
      if (draft != null) {
        anyOfOurs = true;
        drafts.add(draft);
        continue;
      }
      // Anything else is read as a one-clause line, so a plain shorthand and
      // a counted figure resolve as they do on their own.
      final figures = parseFreeTextFigureEntry(
        clause,
        taxonomy: taxonomy,
        danceForm: controller.form,
        shorthands: shorthandMappings,
        splitCounts:
            splitCounts && !anyCountedFigure(clause, _isOwnShorthandToken),
        dialect: dialect,
        formationShape: controller.formationShape,
        formationDetail: controller.formationDetailController.text,
        meter: _meterForBars,
        timing: timing,
        startBeat: timing == null ? 0 : startAfter(drafts),
      );
      if (figures.isEmpty ||
          (!_isPlainShorthandClause(clause) &&
              figures.any((f) => f.isCustom))) {
        return null;
      }
      drafts.addAll(controller.draftsForFreeTextFigures(figures));
    }
    return anyOfOurs ? drafts : null;
  }

  /// Reads the text of the **Add figures from text** sheet (#2326): each
  /// figure line becomes the rows typing it in a Move box would insert,
  /// in the same order of tries ([_shorthandSubmit], then
  /// [parseFreeTextFigureEntry], with [lessons]). A contra dance's line that
  /// only says which way the dancers face is part of the figure above it instead
  /// ([_facingOf]).
  /// Builds rows without placing them, so the sheet can preview them on every
  /// change and the dance changes only on **Add figures**. Each line is placed
  /// after the lines before it, or where its own marks put it ([TuneWalk]), so
  /// a bar range counts from where it will start. A phrase label is taken off a
  /// line first. Contra and square dances, whose phrases are unnamed, drop it; an
  /// English dance's step keeps it where the editor would show another (ADR-014
  /// §6). The lines come after the rows [after], and are read with what the
  /// caller has taught the app ([_TextLessons]), and with the shorthands for their
  /// own figures where [customFigures] are shown.
  FigureTextReading _readFigureText(
    String text, {
    required bool customFigures,
    required List<FigureDraft> after,
    required _TextLessons? lessons,
    required _OwnReadings ownReadings,
  }) {
    // A text that is typed here has other lines at each letter.
    if (ownReadings.length > 4000) ownReadings.clear();
    final split = splitFigureTextLines(
      text,
      dropPhraseLabels: !controller.offersNamedPhrases,
      words: (text) => canonicalizeText(text, dialect),
    );
    final refusal = split.refusal;
    if (refusal != null) return FigureTextReading.refused(refusal);
    final ownShorthands =
        (compoundShorthands != null || userFigureShorthands != null) &&
        customFigures;
    final timing = _barTimingForBars;
    late TuneWalk walk;
    void goPast(Iterable<FigureDraft> drafts) {
      for (final draft in drafts) {
        walkDraft(walk, draft);
      }
    }

    String? label;
    final lines = <FigureTextLineReading>[];
    // Walks the dance's own rows and those of [lines].
    void restart() {
      walk = TuneWalk(
        controller.isFreeForm ? null : controller.figurePhraseStructure,
      );
      goPast(after);
      for (final line in lines) {
        goPast(line.drafts);
      }
    }

    restart();
    // Which of [lines] a facing line would join: the last that is a figure.
    int? above;
    for (final line in split.lines) {
      final uncounted = line.uncounted;
      // An English step with no label of its own is under the one above it, as
      // an import reads it ([withNeededPhraseLabels]).
      final shown = line.phraseLabel ?? label;
      // The label of the line's next step, of [beats] beats, where it needs one.
      String? labelFor(TuneWalk walk, int beats, {required bool first}) =>
          shown != null &&
              (first || controller.offersNamedPhrases) &&
              walk.needsLabel(shown, beats, uncounted: uncounted)
          ? shown
          : null;

      // Marks [rows], the line's from its first, and goes past them.
      void goPastLine(TuneWalk walk, List<FigureDraft> rows) {
        for (final (i, row) in rows.indexed) {
          row
            ..uncounted = uncounted
            ..phraseLabel = labelFor(walk, row.firstBeats, first: i == 0);
          walkDraft(walk, row);
        }
      }

      // Where the line's next step, of [beats] beats, starts after [rows]: a
      // label that such a step is given moves it.
      int startAfter(List<FigureDraft> rows, int beats) {
        final ahead = walk.copy();
        goPastLine(ahead, rows);
        return ahead
            .nextStart(
              phraseLabel: labelFor(ahead, beats, first: rows.isEmpty),
              uncounted: uncounted,
            )
            .beat;
      }

      // Read as a line whose first step has [beats] beats.
      FigureTextLineReading read(int beats) => _readFigureLine(
        line,
        ownShorthands: ownShorthands,
        lessons: lessons,
        ownReadings: ownReadings,
        timing: timing,
        startAfter: (rows) => startAfter(rows, rows.isEmpty ? beats : 1),
      );
      var reading = read(1);
      // Only a step with none is placed otherwise ([TunePlace.labelAt]).
      if (timing != null && reading.drafts.firstOrNull?.firstBeats == 0) {
        reading = read(0);
      }
      if (_facingOf(line, reading) case final facing?) {
        if (above != null) {
          final joined = _withFacing(lines[above], facing, line);
          if (joined != null) {
            lines[above] = joined;
            lines.add(
              FigureTextLineReading(
                line: line,
                drafts: const [],
                unrecognized: false,
                joinsAbove: true,
              ),
            );
            restart();
            continue;
          }
        }
        // It takes the count it states, or none, as an import has it, not a
        // text figure's default ([FigureDraft.seedTextCount]).
        reading = _readingOf(line, [
          facing.copyWith(params: {...facing.params, 'beats': facing.beats}),
        ]);
      }
      above = line.line == null ? lines.length : null;
      lines.add(reading);
      if (line.line case final written?) {
        if (written.lineKind == FigureLineKind.heading) label = null;
        goPast(reading.drafts);
        continue;
      }
      goPastLine(walk, reading.drafts);
      if (controller.offersNamedPhrases) label = shown;
    }
    return FigureTextReading(lines: lines);
  }

  /// The text of [line], read as [reading], where it is a contra dance's line
  /// that only says which way the dancers face, or null. As a line of its own,
  /// typed in the Move box, it is English's face; among a dance's lines it is part
  /// of the figure above it, as every import has it (the maintainer, 27 December
  /// 2026: "Align on a single import behavior").
  Figure? _facingOf(FigureTextLine line, FigureTextLineReading reading) {
    final figures = reading.figures;
    if (controller.form != DanceForm.contra ||
        line.line != null ||
        figures == null) {
      return null;
    }
    final facing = readContraFacingLine(
      _wordsOf(line),
      figures,
      dialect: dialect,
    );
    return facing?.copyWith(progression: line.progression);
  }

  /// [above] with [facing], the text of the line [line] after it, in its last
  /// figure, or null where that figure takes none ([addContraLine]). It doesn't
  /// say what it was read from, since that is two lines now.
  FigureTextLineReading? _withFacing(
    FigureTextLineReading above,
    Figure facing,
    FigureTextLine line,
  ) {
    final figures = above.figures;
    if (figures == null ||
        above.line.uncounted != line.uncounted ||
        line.phraseLabel != null) {
      return null;
    }
    final folded = [...figures];
    addContraLine(folded, [facing]);
    if (folded.length != figures.length) return null;
    final reading = _readingOf(above.line, folded, learned: above.learned);
    for (final draft in reading.drafts) {
      draft.uncounted = above.line.uncounted;
    }
    reading.drafts.first.phraseLabel = above.drafts.first.phraseLabel;
    return reading;
  }

  /// [line] read as [figures].
  FigureTextLineReading _readingOf(
    FigureTextLine line,
    List<Figure> figures, {
    LearnedReading? learned,
    LineReading Function()? readFrom,
    LineInDance Function()? inDance,
  }) => FigureTextLineReading(
    line: line,
    drafts: controller.draftsForFreeTextFigures(
      figures,
      taught: learned?.taught ?? const {},
      taughtSides: learned?.taughtSides ?? const {},
    ),
    figures: figures,
    learned: learned,
    readFrom: readFrom,
    inDance: inDance,
    unrecognized: figures.any(
      (f) => f.isCustom && f.customOrigin == CustomOrigin.importGap,
    ),
  );

  /// One line of [_readFigureText].
  FigureTextLineReading _readFigureLine(
    FigureTextLine line, {
    required bool ownShorthands,
    required _TextLessons? lessons,
    required _OwnReadings ownReadings,
    required BarTiming? timing,
    required int Function(List<FigureDraft> rows) startAfter,
  }) {
    final text = line.text;
    final mayBeOwn =
        line.line == null && ownShorthands && !_isPlainShorthand(text);
    // As [_shorthandSubmit]: a plain shorthand that is the whole line wins
    // before the compound and own-figure shorthands.
    if (mayBeOwn) {
      if (_shorthandDraft(text) case final draft?) {
        return FigureTextLineReading(
          line: line,
          drafts: [draft],
          unrecognized: false,
        );
      }
    }
    // A line written as this app's own card writes one is read as the card
    // meant it (#2602); any other line as the Move box reads it.
    final startBeat = timing == null ? 0 : startAfter(const []);
    List<Figure> builtIn(
      String text, {
      required bool splitCounts,
      bool shorthands = true,
    }) =>
        ownReadings[(
          text,
          splitCounts: splitCounts,
          shorthands: shorthands,
          startBeat: startBeat,
        )] ??= parseFreeTextFigureEntry(
          text,
          taxonomy: taxonomy,
          danceForm: controller.form,
          shorthands: shorthands ? shorthandMappings : null,
          splitCounts: splitCounts,
          dialect: dialect,
          formationShape: controller.formationShape,
          formationDetail: controller.formationDetailController.text,
          meter: _meterForBars,
          timing: timing,
          startBeat: startBeat,
        );
    int? barsOf(String text) => controller.form != DanceForm.ecd
        ? null
        : ecdBarBeats(
            text,
            meter: _meterForBars,
            timing: timing,
            startBeat: startBeat,
          );
    ResolvedLine read(
      String text, {
      required bool splitCounts,
      bool shorthands = true,
    }) {
      // The reader would take a figure's words for the app's own.
      bool hasCounted(String text) =>
          ownShorthands && anyCountedFigure(text, _isOwnShorthandToken);
      bool hasOwn(String text) =>
          ownShorthands && splitTopLevel(text, ';').any(_isCountedOwnShorthand);
      final divides = splitCounts && !hasCounted(text);
      final bare = withoutRemark(text);
      List<Figure> own(String text) =>
          builtIn(text, splitCounts: divides, shorthands: shorthands);
      return lessons == null
          ? (figures: own(text), learned: null)
          : lessons.wordings.resolve(
              text,
              builtIn: own,
              barsOf: barsOf,
              shorthands: shorthands ? shorthandMappings : null,
              dialect: dialect,
              splitCounts: divides,
              inParts: !hasOwn(text),
              mayKeepRemark: bare == null || !hasCounted(bare) && !hasOwn(bare),
            );
    }

    // The words that gave the line's figures, or the last that were tried for a
    // line that can't be read, and how they were read.
    late (String, {bool splitCounts, ResolvedLine reading}) last;
    bool isExplained() => switch (last.reading.learned?.kind) {
      LearnedReadingKind.exact || LearnedReadingKind.pattern => true,
      LearnedReadingKind.words || LearnedReadingKind.parts || null => false,
    };
    final figures = readFigureTextLine(line, (text, {bool splitCounts = true}) {
      final reading = read(text, splitCounts: splitCounts);
      last = (text, splitCounts: splitCounts, reading: reading);
      return reading.figures;
    }, isExplained: (_) => isExplained());
    if (line.line != null) return _readingOf(line, figures);
    final learned = last.reading.learned;
    // The caller has said what all of a line means that has a lesson of its own,
    // so only a shorthand for the whole line comes before it.
    if (mayBeOwn && learned?.kind != LearnedReadingKind.exact) {
      final drafts = _shorthandClauseDrafts(
        text,
        splitCounts: !line.isCard,
        timing: timing,
        startAfter: startAfter,
      );
      if (drafts != null) {
        return FigureTextLineReading(
          line: line,
          drafts: drafts,
          unrecognized: false,
        );
      }
    }
    return _readingOf(
      line,
      figures,
      learned: learned,
      readFrom: lessons == null
          ? null
          : () {
              final from = lineReadingOf(
                _wordsOf(line),
                last.reading,
                taxonomy: taxonomy,
                dialect: dialect,
                lessons: lessons.all,
                withoutShorthands: shorthandMappings == null
                    ? null
                    : () => read(
                        last.$1,
                        splitCounts: last.splitCounts,
                        shorthands: false,
                      ).figures,
              );
              final awaited = [
                for (final id in learned?.lessonIds ?? const <String>{})
                  ?lessons.notKept[id],
              ];
              // There is no rule to name until each is kept.
              if (from.hasReason && awaited.isNotEmpty) {
                from.hasReason = false;
                unawaited(
                  Future.wait(awaited).then((kept) {
                    if (kept.every((kept) => kept)) {
                      controller.giveReason(from);
                    }
                  }),
                );
              }
              return from;
            },
      inDance: () {
        final words = _wordsOf(line);
        return (
          mixer: controller.mixer,
          formationShape: controller.formationShape,
          timing: timing,
          startBeat: startBeat,
          count: countInReading(
            words,
            builtIn(words, splitCounts: false),
            bars: barsOf(words),
          )?.beats,
        );
      },
    );
  }

  /// Whether [text] is a compound or own-figure shorthand, with a count or
  /// without.
  bool _isCountedOwnShorthand(String text) =>
      _isOwnShorthandToken(text) ||
      _isOwnShorthandToken(splitShorthandCount(text)?.text ?? text);

  /// Opens the **Add figures from text** sheet (#2326) and adds the rows it
  /// returns ([DanceEditorController.appendFigureDrafts]), as one undo step. Then, if the app could not read some of the
  /// lines, asks whether to go through them (ADR-015 §5.2), and reads the text
  /// again with what the caller says they mean, as another. Returns the rows
  /// added.
  Future<List<FigureDraft>> _addFromText(BuildContext context) async {
    final navigator = Navigator.of(context);
    final form = controller.form;
    final before = controller.rowsBeforeAdded;
    final customFigures = customFiguresShown(context);
    final taught = WordingLessonsScope.maybeReadOf(context);
    final _OwnReadings ownReadings = {};
    FigureTextReading read(String text, {UnreadLinesReview? review}) =>
        _readFigureText(
          text,
          ownReadings: ownReadings,
          customFigures: customFigures,
          after: before,
          lessons: taught == null
              ? null
              : review == null
              ? (
                  wordings: taught.wordingsFor(form),
                  all: taught.lessonsFor(form),
                  notKept: const {},
                )
              : (
                  wordings: review.wordingsFor(form),
                  all: review.lessonsFor(form),
                  notKept: review.notKeptFor(form),
                ),
        );
    final added = await FigureTextSheet.show(
      context,
      read: read,
      dropsPhraseLabels: !controller.offersNamedPhrases,
    );
    if (added == null) return const [];
    final rows = _rowsOf(added.reading);
    if (!controller.appendFigureDrafts(rows)) return const [];
    if (taught == null) return rows;
    final uses = taught.uses();
    void markUsed(FigureTextReading reading) {
      for (final line in reading.lines) {
        if (line.learned case final learned?) uses.add(learned);
      }
      unawaited(uses.save());
    }

    markUsed(added.reading);
    Iterable<String> unread(FigureTextReading reading) => [
      for (final line in reading.lines)
        // Which way the dancers face is no figure to choose: such a line joins
        // the one above it once that is one ([_facingOf]).
        if (line.readFrom != null) ..._askedIn(line),
    ];
    // A suggestion knows nothing of a shorthand that a line has for one of its
    // figures.
    final withShorthand = {
      for (final line in added.reading.lines)
        if (splitTopLevel(_wordsOf(line.line), ';').any(
          (part) =>
              _isPlainShorthandClause(part) ||
              customFigures && _isCountedOwnShorthand(part),
        ))
          canonicalizeText(_wordsOf(line.line), dialect),
    };
    final sides = {
      for (final line in added.reading.lines) ..._unreadSidesIn(line),
    };
    // An answer can move the lines after it.
    var latest = added.reading;
    final review = UnreadLinesReview(
      taught,
      {form: unread(latest)},
      readAgain: (_, review) =>
          unread(latest = read(added.text, review: review)),
      mayGuess: (line) => !withShorthand.contains(line.text),
      isSide: (line) => sides.contains(line.text),
    );
    try {
      await offerUnreadLines(
        navigator,
        review,
        inDance: (unread) {
          final line = latest.lines
              .where(
                (line) =>
                    line.inDance != null &&
                    _askedIn(line).contains(unread.text),
              )
              .firstOrNull;
          final inDance = line?.inDance?.call();
          if (inDance == null || line!.unrecognized) return inDance;
          // The count of the line is that of all its sides.
          return (
            mixer: inDance.mixer,
            formationShape: inDance.formationShape,
            timing: inDance.timing,
            startBeat: inDance.startBeat,
            count: null,
          );
        },
      );
      if (!review.hasAnswers) return rows;
      final reading = read(added.text, review: review);
      final again = _rowsOf(reading);
      if (!controller.replaceAppendedDrafts(rows, again)) return rows;
      markUsed(reading);
      return again;
    } finally {
      review.dispose();
    }
  }

  /// What the caller is asked about in [line], which the app could not read, in
  /// canonical role words: the sides that it is text in, or the line.
  List<String> _askedIn(FigureTextLineReading line) => line.unrecognized
      ? [canonicalizeText(_wordsOf(line.line), dialect)]
      : _unreadSidesIn(line);

  List<String> _unreadSidesIn(FigureTextLineReading line) => [
    for (final figure in line.figures ?? const <Figure>[])
      for (final (side: _, line: side) in unreadSidesOf(figure))
        canonicalizeText(side, dialect),
  ];

  /// The rows of [reading], which say what they were read from. Those that the app
  /// could not read don't ask what they are: the caller is asked about them all
  /// together.
  List<FigureDraft> _rowsOf(FigureTextReading reading) {
    for (final line in reading.lines) {
      final from = line.readFrom?.call();
      if (from == null) continue;
      from.isLeftAsText = _askedIn(line).isNotEmpty;
      controller.markRowsReadFrom(line.drafts, from);
    }
    return reading.drafts;
  }

  /// The words of [line], and the count of a card's, as [readFigureTextLine]
  /// first reads them.
  static String _wordsOf(FigureTextLine line) => switch (line) {
    FigureTextLine(:final sharedBeats?, :final cardText?) =>
      '($sharedBeats) $cardText',
    _ => line.text,
  };

  /// Whether [clause] is a plain shorthand, counted or not, whose figures may
  /// include a custom one the user chose. A count it cannot take is not one.
  bool _isPlainShorthandClause(String clause) {
    final mappings = shorthandMappings;
    if (mappings == null) return false;
    if (mappings.resolve(clause) != null) return true;
    final split = splitShorthandCount(clause);
    final figures = split == null ? null : mappings.resolve(split.text);
    if (split == null || figures == null) return false;
    // A count the beats range refuses on a one-figure shorthand made the clause
    // a custom figure the user did not choose, so the line is kept whole
    // (#1879). A shorthand of several figures ignores any count.
    return figures.length != 1 ||
        split.unread != null ||
        ParamSpec(ParamKind.beats, defaultValue: 8).validate(split.beats);
  }

  /// Where the Title field's Next goes ([figureToFill]): a new dance's first
  /// figure still to fill, or a new first figure; null on an existing dance,
  /// or when every figure is set.
  ({FigureDraft? draft})? get _titleHandsOn =>
      isNew ? figureToFill(controller.figureDrafts) : null;

  /// The Title field's Next or Done ([_titleHandsOn]). Next puts the focus in
  /// the figure still to fill; the figures may not be built yet (the form is
  /// a lazy list, and the setup panel may be open above them), so it scrolls
  /// toward them a screen at a time until they are, keeping the Title, and
  /// the keyboard, focused meanwhile. Done, or Next that finds no figures to
  /// reach, moves focus on as Flutter's default would, so a keyboard user
  /// keeps their place.
  Future<void> _handOnFromTitle() async {
    final target = _titleHandsOn;
    if (target != null) {
      final entry = controller.figureEntry;
      // The figures scroll on their own where the details are beside them.
      final scroll = figuresScrollController.hasClients
          ? figuresScrollController
          : scrollController;
      while (!entry.isAttached && scroll.hasClients) {
        final position = scroll.position;
        if (position.pixels >= position.maxScrollExtent) break;
        scroll.jumpTo(
          (position.pixels + position.viewportDimension).clamp(
            position.minScrollExtent,
            position.maxScrollExtent,
          ),
        );
        await WidgetsBinding.instance.endOfFrame;
      }
      if (entry.start(target.draft)) return;
    }
    controller.titleFocusNode.nextFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Personal walkthrough-snippet library (#411), if scoped in. `maybeOf`
    // registers a rebuild dependency so learned/edited snippets re-render live.
    final snippetLib = WalkthroughSnippetLibraryScope.maybeOf(context);
    return Form(
      key: formKey,
      child: _DanceFormLayout(
        scrollController: scrollController,
        figuresScrollController: figuresScrollController,
        lead: [
          // Shown at the top of the form for the fields in More details,
          // at the far end of its lazy list, while they hold a value Save
          // refuses; each names its field (#3120, F15 and F24). Save itself
          // goes to the field.
          if (controller.fieldDefs.any((d) => d.type == CustomFieldType.number))
            // Typing in a field does not rebuild the form, so the message
            // follows the number fields themselves.
            ListenableBuilder(
              listenable: Listenable.merge([
                for (final def in controller.fieldDefs)
                  if (def.type == CustomFieldType.number)
                    controller.customTextControllers[def.id],
              ]),
              builder: (context, _) =>
                  switch (controller.firstInvalidCustomFieldNumber) {
                    final def? => _LeadError(
                      key: const ValueKey('custom-field-validation-error'),
                      message: l10n.danceEditorCustomNumberInvalidNamed(
                        def.label,
                      ),
                    ),
                    null => const SizedBox.shrink(),
                  },
            ),
          // Only a row Save has flagged and that is still unresolved: a row
          // fixed since, or one added after, does not bring the message back.
          if (controller.links.any((l) => l.unresolved && l.unresolvedShown))
            _LeadError(
              key: const ValueKey('related-dance-validation-error'),
              message: l10n.danceEditorRelatedDanceUnresolvedBanner,
            ),
        ],
        detailsHeader: SectionHeader(title: l10n.danceEditorDetailsSection),
        title: KeptSection(
          name: 'title',
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: TextFormField(
              key: const ValueKey('title-field'),
              controller: controller.titleController,
              inputFormatters: kShortTextLimit,
              focusNode: controller.titleFocusNode,
              autofocus: isNew,
              // A new dance's Title hands on to its figures: Next opens
              // the first one still to fill, or starts the first, so the
              // keyboard stays up for the Move box. What follows Title
              // in the page takes no typing (the setup panel's header,
              // or a picker), so focusing it would close the keyboard
              // under a Next key; with no figure to fill, or on an
              // existing dance, the key is Done and closes it on purpose.
              textInputAction: _titleHandsOn == null
                  ? TextInputAction.done
                  : TextInputAction.next,
              onEditingComplete: _handOnFromTitle,
              decoration: InputDecoration(
                labelText: l10n.danceEditorTitleRequiredLabel,
              ),
              onChanged: (_) => controller.onTextEdited(),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? l10n.danceEditorTitleRequired
                  : null,
            ),
          ),
        ),
        setup: KeptSection(
          name: 'setup',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: _buildSetup(context),
          ),
        ),
        figures: [
          SectionHeader(title: l10n.danceEditorFiguresSection),
          KeptSection(
            name: 'figures',
            child: Padding(
              // Keyed so a banner shown or hidden above it moves this section
              // rather than rebuilding it.
              key: const ValueKey('figures-section'),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.danceEditorFiguresHelp,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  // An empty figure list here would otherwise read as "this dance
                  // has no figures", when in fact the stored text could not be
                  // decoded and is being preserved untouched (#1347).
                  if (controller.openedWithUnreadableFigures) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      l10n.danceEditorFiguresUnreadable,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  _withBarTiming(
                    // Rows resolve a borrowed figure through its home form; figures
                    // are entered and read by name with this dance's own
                    // (ADR-010 §4.2), and a typed line they leave unrecognized
                    // with its lending forms' (§4.4).
                    BorrowedFiguresScope(
                      danceForm: controller.form,
                      entryTaxonomy: taxonomy,
                      // A borrowed figure's row names it in its home form's
                      // dialect (ADR-010 §4.7).
                      wordingDialect: controller.wordingDialect,
                      child: FigureListEditor(
                        drafts: controller.figureDrafts,
                        taxonomy: controller.figureTaxonomy,
                        // The dance editor refuses the save while a figure
                        // entered here leaves a required param unstated.
                        requireStatedParams: true,
                        phraseStructure: controller.figurePhraseStructure,
                        freeForm: controller.isFreeForm,
                        dialect: dialect,
                        mixer: controller.mixer,
                        formationShape: controller.formationShape,
                        formationDetailOf: () =>
                            controller.formationDetailController.text,
                        meterOf: () => _meterForBars,
                        barTimingOf: () => _barTimingForBars,
                        moveParamDefaults: moveParamDefaults,
                        onChanged: controller.onFiguresChanged,
                        onAdd: controller.addFigure,
                        nextOpenPlace: () => controller.nextOpenPlace,
                        onAddMeanwhile: controller.addMeanwhile,
                        onAddModifier: controller.addModifier,
                        onAddSequence: controller.addSequence,
                        onAddLine: controller.addLine,
                        onMakeLine: controller.makeLine,
                        onSetUncounted: controller.setUncounted,
                        shorthandMappings: shorthandMappings,
                        canonicalizeDiscouragedTerms:
                            CanonicalDiscouragedTermsScope.of(context),
                        onAddFromText: () => _addFromText(context),
                        figureEntryController: controller.figureEntry,
                        pendingMoveTextController: controller.pendingMoveText,
                        onReplaceWithFreeText:
                            controller.replaceWithFreeTextFigures,
                        onReplaceWithReadings: controller.replaceWithReadings,
                        onReplaceWithShorthand: _shorthandSubmit(context),
                        isOwnShorthandToken: _shorthandSubmit(context) == null
                            ? null
                            : _isOwnShorthandToken,
                        onDelete: controller.deleteFigure,
                        onDuplicate: controller.duplicateFigure,
                        onReorder: controller.reorderFigure,
                        showWordingOverride: true,
                        onGroupWithNext: controller.groupFigureWithNext,
                        onGroupWithNextAsModifier:
                            controller.groupFigureWithNextAsModifier,
                        onGroupWithNextAsSequence:
                            controller.groupFigureWithNextAsSequence,
                        onCollapseMeanwhileGroup:
                            controller.collapseMeanwhileGroup,
                        onConvertToMeanwhile:
                            controller.convertContainerToMeanwhile,
                        onConvertToModifier:
                            controller.convertContainerToModifier,
                        onConvertToSequence:
                            controller.convertContainerToSequence,
                        onUngroupContainer: controller.ungroupContainer,
                        // The user's own compounds are offered while Custom Figures
                        // is on; a placeholder already in the draft still expands
                        // with it off (#709).
                        compoundOptions: customFiguresShown(context)
                            ? controller.compoundEntries
                            : null,
                        resolveCompound: controller.resolveCompound,
                        // And so are their new figures (#1023); a use already in
                        // the draft still renders and edits with it off.
                        userFigureOptions: customFiguresShown(context)
                            ? controller.userFigureEntries
                            : null,
                        snippetLibraryDefaultFor: snippetLib == null
                            ? null
                            : (draft) {
                                // A placeholder has no walkthrough step of its own.
                                if (draft.isCompoundPlaceholder) return null;
                                final figure = draft.toFigure();
                                if (figure == null) return null;
                                return snippetLib.resolve(
                                  figureSnippetSignature(
                                    figure,
                                    controller.figureTaxonomy,
                                  ),
                                );
                              },
                        onSnippetCommitted: snippetLib == null
                            ? null
                            : (draft) => _handleWalkthroughSnippetCommit(
                                context,
                                draft,
                                controller,
                                controller.figureTaxonomy,
                                snippetLib,
                              ),
                      ),
                    ),
                  ),
                  if (controller.warnings.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    WarningsCard(
                      warnings: controller.warnings,
                      timing: _barTiming,
                    ),
                  ],
                  // The experimental choreography check (#1031, ADR-008
                  // §5.6), on the dance as Save would store it now: off by
                  // default, and only for contra dances, the one form Rubric
                  // models.
                  if (CheckChoreographyScope.of(context) &&
                      controller.form == DanceForm.contra)
                    _choreographyCheck(context),
                ],
              ),
            ),
          ),
        ],
        notes: [
          SectionHeader(title: l10n.danceEditorNotesSection),
          KeptSection(
            name: 'notes',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    key: const ValueKey('notes-field'),
                    controller: controller.notesController,
                    inputFormatters: kLongTextLimit,
                    minLines: 2,
                    maxLines: 6,
                    decoration: InputDecoration(
                      labelText: l10n.danceEditorCallingNotesLabel,
                      alignLabelWithHint: true,
                    ),
                    onChanged: (_) => controller.onTextEdited(),
                  ),
                  LingoDiscouragedHint(
                    controller: controller.notesController,
                    dialect: dialect,
                    fieldKey: 'notes',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    key: const ValueKey('hook-field'),
                    controller: controller.hookController,
                    inputFormatters: kLongTextLimit,
                    decoration: InputDecoration(
                      labelText: l10n.danceEditorHookLabel,
                      hintText: l10n.danceEditorHookHint,
                      helperText: l10n.danceEditorHookHelper,
                      helperMaxLines: 4,
                    ),
                    onChanged: (_) => controller.onTextEdited(),
                  ),
                  LingoDiscouragedHint(
                    controller: controller.hookController,
                    dialect: dialect,
                    fieldKey: 'hook',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    key: const ValueKey('walkthrough-field'),
                    controller: controller.walkthroughController,
                    minLines: 4,
                    maxLines: 12,
                    maxLength: kMaxWalkthroughLength,
                    inputFormatters: kLongTextLimit,
                    keyboardType: TextInputType.multiline,
                    decoration: InputDecoration(
                      labelText: l10n.danceEditorWalkthroughLabel,
                      helperText: l10n.danceEditorWalkthroughHelper,
                      helperMaxLines: 2,
                      alignLabelWithHint: true,
                    ),
                    onChanged: (_) => controller.onTextEdited(),
                  ),
                  LingoDiscouragedHint(
                    controller: controller.walkthroughController,
                    dialect: dialect,
                    fieldKey: 'walkthrough',
                  ),
                  if (snippetLib != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const ValueKey('fill-walkthrough-from-snippets'),
                        onPressed: () => _fillWalkthroughFromSnippets(
                          context,
                          controller,
                          controller.figureTaxonomy,
                          snippetLib,
                        ),
                        icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                        label: Text(
                          l10n.danceEditorFillWalkthroughFromSnippets,
                        ),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          KeptSection(
            name: 'more-details',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: _buildMoreDetails(context),
            ),
          ),
        ],
      ),
    );
  }

  /// The meter a typed bar range counts by: one naming the Counted in
  /// field's count, else the Meter field's, or with neither the phrase
  /// structure's beats per bar, as the bar timing does. Not read where the
  /// phrases differ in beats per bar: [_barTimingForBars] counts it.
  String get _meterForBars => ecdMeterForBars(
    controller.meterController.text,
    controller.phraseStructure,
    beatsPerBar: controller.beatsPerBar,
  );

  /// How a typed bar range is counted where the tune's phrases differ in
  /// beats per bar (#2303), else null: [_meterForBars] counts it.
  BarTiming? get _barTimingForBars =>
      barTimingForMixedMeter(controller.form, controller.phraseStructure);

  /// How the dance counts its figures in bars ([barTimingFor]), or null where
  /// it is timed in beats.
  BarTiming? get _barTiming => barTimingFor(
    controller.form,
    controller.phraseStructure,
    meter: controller.meterController.text,
    beatsPerBar: controller.beatsPerBar,
  );

  /// [child] timed in bars where the dance is ([barTimingFor]): an English
  /// dance, by one bar length where its tune has one meter and by each
  /// phrase's own where the phrases differ in beats per bar. Its sequences
  /// may state a span of their own where the form has spans
  /// ([SequenceSpanScope]): an English dance's in bars, a square's in beats.
  /// Its rows write their counts in the format chosen for the form
  /// ([FigureCountScope], #2231).
  Widget _withBarTiming(Widget child) {
    final timing = _barTiming;
    final timed = timing == null
        ? child
        : BarTimingScope(timing: timing, child: child);
    return FigureCountScope(
      form: controller.form,
      structure: controller.phraseStructure,
      child: formHasSequenceSpan(controller.form)
          ? SequenceSpanScope(child: timed)
          : timed,
    );
  }

  /// The Authors label and picker.
  List<Widget> _authorsField(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return [
      FieldLabel(l10n.danceEditorAuthorsLabel),
      NamePicker(
        key: controller.authorsPickerKey,
        fieldKey: 'author',
        selectedIds: controller.authorIds,
        namesById: choreographerNames,
        options: authorOptions,
        onAdd: onAddAuthor,
        onRemove: controller.removeAuthor,
        onCreate: onCreateChoreographer,
        onEdit: onEditChoreographer,
        sheetSemanticLabel: l10n.danceEditorAuthorsLabel,
      ),
    ];
  }

  /// The Interpreted by label and picker.
  List<Widget> _interpretersField(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return [
      FieldLabel(l10n.danceEditorInterpretedByLabel),
      NamePicker(
        key: controller.interpretersPickerKey,
        fieldKey: 'interpreter',
        selectedIds: controller.interpreterIds,
        namesById: choreographerNames,
        options: authorOptions,
        onAdd: onAddInterpreter,
        onRemove: controller.removeInterpreter,
        onCreate: onCreateChoreographer,
        onEdit: onEditChoreographer,
        sheetSemanticLabel: l10n.danceEditorInterpretedByLabel,
      ),
    ];
  }

  /// The year box's width beside a people picker, at normal text size.
  static const double _creditYearWidth = 112;

  /// The narrowest a people picker is left beside a year box, at normal text
  /// size; below it the year goes under the names instead.
  static const double _creditNamesMinWidth = 200;

  /// The choreography check's chip, under the figure list, for the dance as
  /// Save would store it now ([DanceEditorController.danceToCheck]); none
  /// while the draft cannot be built at all. The chip checks again only when
  /// an edit changes what Rubric reads (`sameChoreography`), not on the title
  /// or the calling notes.
  Widget _choreographyCheck(BuildContext context) {
    final dance = controller.danceToCheck();
    if (dance == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: ChoreographyCheckChip(
          key: const ValueKey('editor-choreography-check'),
          dance: dance,
          // In the words the rows use (ADR-010 §4.7).
          describeFigure: (index) => describeCheckedFigure(
            context,
            dance,
            controller.wordingDialect,
            index,
          ),
        ),
      ),
    );
  }

  /// An English dance's credits, up front: Authors with the Composed year on
  /// one line, and Interpreted by with the Interpreted in year on another,
  /// the two lines side by side where the form is wide enough. Each year
  /// sits beside its names where the screen has room, and under them where
  /// it does not (a narrow window or large text).
  Widget _upFrontCredits(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Both widths grow with the body text's scale. Scaling the widths
    // themselves would barely move them under Android 14's nonlinear text
    // scaling, which enlarges a large number far less than a body font size.
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final yearWidth = _creditYearWidth * textScale;
    final namesMinWidth = _creditNamesMinWidth * textScale;
    final composed = PartialDateField(
      key: controller.composedOnFieldKey,
      fieldKey: 'composed-on',
      label: l10n.danceEditorComposedLabel,
      helperText: l10n.danceEditorComposedHelper,
      value: controller.composedOn,
      onChanged: controller.setComposedOn,
      yearOnly: true,
    );
    final interpreted = PartialDateField(
      key: controller.interpretedOnFieldKey,
      fieldKey: 'interpreted-on',
      label: l10n.danceEditorInterpretedOnLabel,
      helperText: l10n.danceEditorInterpretedOnHelper,
      value: controller.interpretedOn,
      onChanged: controller.setInterpretedOn,
      yearOnly: true,
    );
    // Measured from the form's own width, not the window's: the editor can
    // share a wide window with the list beside it.
    Widget line(List<Widget> names, Widget year) => LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth - yearWidth - AppSpacing.sm >= namesMinWidth
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: names,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                SizedBox(width: yearWidth, child: year),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...names,
                const SizedBox(height: AppSpacing.md),
                year,
              ],
            ),
    );
    final authors = KeyedSubtree(
      key: const ValueKey('authors-credit-line'),
      child: line(_authorsField(context), composed),
    );
    final interpreters = KeyedSubtree(
      key: const ValueKey('interpreters-credit-line'),
      child: line(_interpretersField(context), interpreted),
    );
    // The two lines share a row where each still keeps its year beside its
    // names, and stack where they would not.
    final lineMinWidth = namesMinWidth + AppSpacing.sm + yearWidth;
    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth >= 2 * lineMinWidth + AppSpacing.md
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: authors),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: interpreters),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                authors,
                const SizedBox(height: AppSpacing.md),
                interpreters,
              ],
            ),
    );
  }

  /// The Composed date, then who interpreted the dance and when, in More
  /// details, for a form whose credits are not up front
  /// ([DanceEditorController.showsCreditsUpFront] is false).
  List<Widget> _creditFields(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return [
      PartialDateField(
        key: controller.composedOnFieldKey,
        fieldKey: 'composed-on',
        label: l10n.danceEditorComposedLabel,
        helperText: l10n.danceEditorComposedHelper,
        value: controller.composedOn,
        onChanged: controller.setComposedOn,
      ),
      const SizedBox(height: AppSpacing.md),
      ..._interpretersField(context),
      const SizedBox(height: AppSpacing.md),
      PartialDateField(
        key: controller.interpretedOnFieldKey,
        fieldKey: 'interpreted-on',
        label: l10n.danceEditorInterpretedOnLabel,
        helperText: l10n.danceEditorInterpretedOnHelper,
        value: controller.interpretedOn,
        onChanged: controller.setInterpretedOn,
      ),
    ];
  }

  /// One of the tune's fields ([_meterField], [_beatsPerBarField],
  /// [_musicalKeyField], [_barnesReferenceField], [_tempoField]), keyed
  /// `<key>-field`.
  Widget _musicField({
    required String key,
    required TextEditingController textController,
    required String label,
    required String hint,
    int? maxLength = kMaxMusicLabelLength,
    List<TextInputFormatter>? inputFormatters,
    TextInputType? keyboardType,
    String? suffixText,
    FormFieldValidator<String>? validator,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextFormField(
        key: ValueKey('$key-field'),
        controller: textController,
        maxLength: maxLength,
        inputFormatters: inputFormatters,
        keyboardType: keyboardType,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          suffixText: suffixText,
          // A field's error can be long; let it wrap in a narrow cell.
          errorMaxLines: 3,
          // The cap is generous for a short label, so the counter would
          // only be noise.
          counterText: '',
        ),
        onChanged: (_) => switch (key) {
          'meter' => controller.onMeterChanged(),
          'beats-per-bar' => controller.onBeatsPerBarChanged(),
          _ => controller.onTextEdited(),
        },
      ),
      // The Barnes reference and the tempo are plain fields, with no
      // terminology hint.
      if (textController is LingoTextEditingController)
        LingoDiscouragedHint(
          controller: textController,
          dialect: dialect,
          fieldKey: key,
        ),
    ],
  );

  /// The tune's written meter, for every form, in the Phrase structure panel
  /// ([_phraseStructureTile]).
  Widget _meterField(AppLocalizations l10n) => _musicField(
    key: 'meter',
    textController: controller.meterController,
    label: l10n.danceEditorMeterLabel,
    hint: l10n.danceEditorMeterHint,
  );

  /// An English dance's Counted in count (#2970), beside the Meter it
  /// outranks: only an English dance counts its figures in bars, so only it
  /// keeps a stated count. It is the dance's own field, not the phrase rows'
  /// Beats per bar, which is part of the phrase structure's text.
  Widget _beatsPerBarField(AppLocalizations l10n) => _musicField(
    key: 'beats-per-bar',
    textController: controller.beatsPerBarController,
    label: l10n.danceEditorBeatsPerBarLabel,
    hint: '1–$ecdMaxBeatsPerBar',
    // Two digits reach every count the range allows.
    maxLength: 2,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    keyboardType: TextInputType.number,
    suffixText: l10n.danceEditorBeatsPerBarSuffix,
    validator: (value) => danceBeatsPerBarFieldError(l10n, value ?? ''),
  );

  /// The tune's key, shown for an English dance only. Another form keeps the
  /// key it has, unshown: the editor does not clear it on save.
  Widget _musicalKeyField(AppLocalizations l10n) => _musicField(
    key: 'musical-key',
    textController: controller.musicalKeyController,
    label: l10n.danceEditorMusicalKeyLabel,
    hint: l10n.danceEditorMusicalKeyHint,
  );

  /// Where an English dance's tune is printed in the Barnes books. Only an
  /// English dance keeps one; any other form clears it on save.
  Widget _barnesReferenceField(AppLocalizations l10n) => _musicField(
    key: 'barnes-reference',
    textController: controller.barnesReferenceController,
    label: l10n.danceEditorBarnesReferenceLabel,
    hint: l10n.danceEditorBarnesReferenceHint,
    // Counted in code units, as the [Dance] constructor bounds it, not in
    // characters as `maxLength` counts, so nothing typed is cut on save.
    maxLength: null,
    inputFormatters: const [
      CodeUnitLimitInputFormatter(kMaxBarnesReferenceLength),
    ],
  );

  /// An English dance's tempo. Only an English dance keeps one; any other
  /// form clears it on save, as the Barnes reference is cleared.
  Widget _tempoField(AppLocalizations l10n) => _musicField(
    key: 'tempo',
    textController: controller.tempoController,
    label: l10n.danceEditorTempoLabel,
    hint: '$kMinDanceTempo–$kMaxDanceTempo',
    // Three digits reach every tempo the range allows.
    maxLength: 3,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    keyboardType: TextInputType.number,
    suffixText: l10n.danceEditorTempoSuffix,
    validator: (value) => danceTempoFieldError(l10n, value ?? ''),
  );

  /// A square dance's own fields (ADR-007 §8.1): what the record holds,
  /// whether it is free form, how its main part is repeated, who the new
  /// partner is, and whether it is a singing call. A text field describes
  /// `other` for the repeat order and the new partner, shown only while the
  /// dropdown says so. Shown for a square only; another form keeps them,
  /// unshown, so a form changed and back still has them.
  List<Widget> _squareFields(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget otherText({
      required String key,
      required LingoTextEditingController textController,
      required String label,
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          key: ValueKey('$key-field'),
          controller: textController,
          // Counted in code units, as the [Dance] constructor bounds it, so
          // nothing typed is cut on save.
          inputFormatters: const [
            CodeUnitLimitInputFormatter(kMaxSquareDetailLength),
          ],
          decoration: InputDecoration(labelText: label),
          onChanged: (_) => controller.onTextEdited(),
        ),
        LingoDiscouragedHint(
          controller: textController,
          dialect: dialect,
          fieldKey: key,
        ),
      ],
    );
    return [
      EnumDropdown<SquareKind>(
        fieldKey: 'square-kind',
        label: l10n.danceEditorSquareKindLabel,
        value: controller.squareKind,
        values: SquareKind.values,
        labelOf: (value) => squareKindLabel(l10n, value),
        onChanged: controller.setSquareKind,
      ),
      // Free-form patter follows no phrasing (ADR-007 §8.1). Patter starts
      // free form and the other kinds phrased; the caller can change either.
      SwitchListTile(
        key: const ValueKey('free-form-field'),
        value: controller.isFreeForm,
        onChanged: controller.setFreeForm,
        title: Text(l10n.danceEditorFreeFormLabel),
        subtitle: Text(l10n.danceEditorFreeFormSubtitle),
        contentPadding: EdgeInsets.zero,
      ),
      const SizedBox(height: AppSpacing.md),
      EnumDropdown<SquareRepeatOrder>(
        fieldKey: 'repeat-order',
        label: l10n.danceEditorRepeatOrderLabel,
        value: controller.repeatOrder,
        values: SquareRepeatOrder.values,
        labelOf: (value) => squareRepeatOrderLabel(l10n, value),
        onChanged: controller.setRepeatOrder,
      ),
      if (controller.repeatOrder == SquareRepeatOrder.other)
        otherText(
          key: 'repeat-order-text',
          textController: controller.repeatOrderTextController,
          label: l10n.danceEditorRepeatOrderOtherLabel,
        ),
      const SizedBox(height: AppSpacing.md),
      EnumDropdown<SquareNewPartner>(
        fieldKey: 'new-partner',
        label: l10n.danceEditorNewPartnerLabel,
        value: controller.newPartner,
        values: SquareNewPartner.values,
        labelOf: (value) => squareNewPartnerLabel(l10n, value, dialect),
        onChanged: controller.setNewPartner,
      ),
      if (controller.newPartner == SquareNewPartner.other)
        otherText(
          key: 'new-partner-text',
          textController: controller.newPartnerTextController,
          label: l10n.danceEditorNewPartnerOtherLabel,
        ),
      // A singing call is a main part (ADR-007 §8.1), so a break or patter
      // does not offer it; the flag is kept, as every square field is.
      if (controller.squareKind == SquareKind.main)
        CheckboxListTile(
          key: const ValueKey('singing-field'),
          value: controller.singing,
          onChanged: (v) => controller.setSinging(v ?? false),
          title: Text(l10n.danceEditorSingingLabel),
          subtitle: Text(l10n.danceEditorSingingSubtitle),
          secondary: const Icon(Icons.music_note_outlined),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
    ];
  }

  /// What the collapsed setup panel says of the dance, so a caller can see
  /// its credits, formation and music without opening it: the authors, the
  /// type, the formation (and improper, mixer), the phrase structure as typed,
  /// the meter, and an English dance's key. Fields left empty are left out,
  /// and so is the phrase structure of a free-form square, which hides it.
  String _setupSummary(AppLocalizations l10n) {
    String? text(String value) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    final authors = [
      for (final id in controller.authorIds) ?choreographerNames[id],
    ].join(', ');
    return [
      if (authors.isNotEmpty) authors,
      danceFormLabel(l10n, controller.form),
      if (controller.draftFormation.fieldsJson != null)
        formationSetLabel(l10n, controller.draftFormation)
      else ...[
        formationShapeLabel(l10n, controller.formationShape),
        if (controller.offersImproper && controller.improper)
          l10n.danceEditorImproperLabel,
      ],
      if (controller.mixer) l10n.commonMixer,
      // A free-form square keeps its phrase text hidden, so it is left out.
      if (!controller.isFreeForm) ?text(controller.phraseController.text),
      ?text(controller.meterController.text),
      if (_showsMusicalKey) ?text(controller.musicalKeyController.text),
    ].join(' · ');
  }

  /// The dance's credits, type, formation, progression, rating and phrasing,
  /// in a panel that folds away to a short summary ([_setupSummary]) so the
  /// figures are not pushed down the page by fields a caller sets once. It
  /// opens expanded on a new dance on a form at least
  /// [_setupOpenWhenNewMinWidth] wide, which has them all still to fill, and
  /// folded on an existing dance or a phone. Its fields stay mounted while it is folded,
  /// so their validators still run on save, which opens it to show an error
  /// (DanceEditorScreen); they leave the focus order while it is folded. The
  /// list lets go of the panel, with Title, once it is scrolled far enough
  /// away: Save then checks Title and the phrase structure on the draft and,
  /// if either is wrong, scrolls back to the top so the fields can show
  /// their messages.
  ///
  /// Inside, the fields sit side by side where the form is wide enough
  /// ([FieldGrid]) and one under another where it is not.
  Widget _buildSetup(BuildContext context) {
    // Decided once, as it first shows: a new dance opens the panel where the
    // form is wide enough for the fields to sit side by side, and leaves it
    // folded on a phone, where they would fill the screen before the figures.
    // Built again later, it keeps the state the controller holds.
    return LayoutBuilder(
      builder: (context, constraints) {
        final opens =
            !setupController._shown &&
            isNew &&
            constraints.maxWidth >= _setupOpenWhenNewMinWidth;
        setupController._shown = true;
        return _setupTile(context, initiallyExpanded: opens);
      },
    );
  }

  /// The setup panel itself ([_buildSetup]).
  Widget _setupTile(BuildContext context, {required bool initiallyExpanded}) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final sectionShape = RoundedRectangleBorder(
      borderRadius: AppShapes.borderRadiusMedium,
      side: BorderSide(color: colorScheme.outlineVariant),
    );
    return ExpansionTile(
      key: const ValueKey('setup-tile'),
      controller: setupController,
      // The summary stands in for the fields while they are folded away. It
      // is under the title rather than the tile's subtitle, which would keep
      // the open header two lines tall with nothing in its second.
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.danceEditorSetupTitle,
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          ListenableBuilder(
            listenable: setupController,
            builder: (context, _) => setupController.isExpanded
                ? const SizedBox.shrink()
                : Text(
                    _setupSummary(l10n),
                    key: const ValueKey('setup-summary'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
          ),
        ],
      ),
      initiallyExpanded: initiallyExpanded,
      expansionAnimationStyle: openPanelsInstantly
          ? AnimationStyle.noAnimation
          : null,
      maintainState: true,
      shape: sectionShape,
      collapsedShape: sectionShape,
      tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      childrenPadding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeFocusWhenCollapsed(
          controller: setupController,
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _setupFields(context),
          ),
        ),
      ],
    );
  }

  /// The fields of the setup panel ([_buildSetup]), in reading order.
  List<Widget> _setupFields(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return [
      // An English dance usually credits its original and a later
      // interpretation, so both are entered here, up front, each name beside
      // its year (ADR-006 §9.2, point 7), with where its tune is printed in
      // the Barnes books under them. Other forms keep the dates and
      // interpreters in More details.
      if (controller.showsCreditsUpFront) ...[
        _upFrontCredits(context),
        if (formHasBarnesReference(controller.form)) ...[
          const SizedBox(height: AppSpacing.md),
          _barnesReferenceField(l10n),
        ],
      ] else
        ..._authorsField(context),
      const SizedBox(height: AppSpacing.md),
      FieldGrid(
        children: [
          AppDropdownField<DanceForm>(
            key: const ValueKey('form-field'),
            decoration: InputDecoration(labelText: l10n.danceEditorFormLabel),
            value: controller.form,
            entries: [
              for (final form in DanceForm.values)
                AppDropdownEntry(
                  value: form,
                  label: danceFormLabel(l10n, form),
                ),
            ],
            onChanged: controller.setForm,
          ),
          AppDropdownField<FormationShape>(
            key: const ValueKey('formation-field'),
            decoration: InputDecoration(
              labelText: l10n.danceEditorFormationLabel,
            ),
            value: controller.formationChoice,
            entries: [
              for (final shape in controller.offeredFormationShapes)
                AppDropdownEntry(
                  value: shape,
                  label: formationShapeLabel(l10n, shape),
                ),
            ],
            onChanged: controller.setFormationShape,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const ValueKey('formation-detail-field'),
                controller: controller.formationDetailController,
                inputFormatters: kShortTextLimit,
                decoration: InputDecoration(
                  labelText: l10n.danceEditorFormationDetailLabel,
                ),
                onChanged: (_) => controller.onFormationDetailEdited(),
              ),
              LingoDiscouragedHint(
                controller: controller.formationDetailController,
                dialect: dialect,
                fieldKey: 'formation-detail',
              ),
            ],
          ),
          EnumDropdown<Progression>(
            fieldKey: 'progression',
            label: l10n.commonProgression,
            value: controller.progression,
            values: Progression.values,
            labelOf: (value) => progressionLabel(l10n, value),
            onChanged: controller.setProgression,
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      // The formation's two flags as toggle chips, with the rating beside
      // them where there is room and on its own line where there is not, so
      // its stars never wrap.
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.sm,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              // ECD records proper or improper apart from its shape
              // (ADR-006 §12.1, F2); proper is the default.
              if (controller.offersImproper)
                FilterChip(
                  key: const ValueKey('improper-field'),
                  label: Text(l10n.danceEditorImproperLabel),
                  tooltip: l10n.danceEditorImproperSubtitle,
                  selected: controller.improper,
                  onSelected: controller.setImproper,
                ),
              FilterChip(
                key: const ValueKey('mixer-field'),
                label: Text(l10n.commonMixer),
                tooltip: l10n.danceEditorMixerSubtitle,
                selected: controller.mixer,
                onSelected: controller.setMixer,
              ),
            ],
          ),
          RatingField(
            value: controller.rating,
            onChanged: controller.setRating,
          ),
        ],
      ),
      if (controller.offersSetFields) ...[
        const SizedBox(height: AppSpacing.md),
        SetFieldsTile(
          controller: controller,
          expansionController: setFieldsController,
          openInstantly: openPanelsInstantly,
        ),
      ],
      // A square's own fields, beside the mixer flag they refine (ADR-007
      // §8.1). Another form does not show them, though the dance keeps them.
      if (controller.showsSquareFieldsUpFront) ...[
        const SizedBox(height: AppSpacing.sm),
        ..._squareFields(context),
      ],
      // An English dance's tune is usually given with its key and tempo, so
      // they sit above its phrase structure (ADR-006 §12.1, F3). Other forms
      // show neither.
      if (_showsMusicalKey || formHasTempo(controller.form)) ...[
        const SizedBox(height: AppSpacing.md),
        FieldGrid(
          minChildWidth: 150,
          children: [
            if (_showsMusicalKey) _musicalKeyField(l10n),
            if (formHasTempo(controller.form)) _tempoField(l10n),
          ],
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      _phraseStructureTile(context),
    ];
  }

  /// Whether the editor shows the tune's key: for an English dance only.
  /// Another form keeps a key it has (an import's, or one entered before it
  /// was changed to that form), as it keeps a square's fields: nothing
  /// clears it on save.
  bool get _showsMusicalKey => controller.form == DanceForm.ecd;

  /// What the folded Phrase structure panel says: the labels and beats in
  /// all ([phraseStructureSummary]) of the structure as typed, the text
  /// itself while it does not parse, or Free form for free-form patter,
  /// which has none.
  String _phraseStructureSummary(AppLocalizations l10n) {
    if (controller.isFreeForm) return l10n.danceEditorFreeFormLabel;
    final structure = controller.typedPhraseStructure;
    if (structure == null) return controller.phraseController.text.trim();
    return phraseStructureSummary(l10n, structure);
  }

  /// The dance's phrase structure and the tune's meter, in a panel inside
  /// the setup panel that folds away to its summary
  /// ([_phraseStructureSummary]). Every form has the same fields: the phrase
  /// rows ([PhraseGroupsEditor]: Phrases, Bars per phrase, Beats per bar),
  /// the Meter, and the phrase structure's text under them. An English dance
  /// adds its Counted in count beside the Meter, and Name the phrases, which
  /// changes the rows to its named phrases ([NamedPhrasesEditor]). Free-form
  /// patter follows no phrasing (ADR-007 §8.1), so it shows only the Meter;
  /// the text is kept for when the toggle goes off.
  ///
  /// Like the setup panel, it folds without unmounting its fields, so their
  /// validators still run on save, which opens it to show an error
  /// (DanceEditorScreen); they leave the focus order while it is folded.
  Widget _phraseStructureTile(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final sectionShape = RoundedRectangleBorder(
      borderRadius: AppShapes.borderRadiusMedium,
      side: BorderSide(color: colorScheme.outlineVariant),
    );
    final named =
        controller.offersNamedPhrases &&
        controller.typedPhraseStructure?.isNamed == true;
    return ExpansionTile(
      key: const ValueKey('phrase-structure-tile'),
      controller: phraseStructureController,
      // As on the setup panel ([_setupTile]), the summary stands in for the
      // fields while they are folded away; open, the rows' own line under
      // them says the same.
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.danceEditorPhraseStructureLabel,
            style: textTheme.titleSmall,
          ),
          ListenableBuilder(
            listenable: phraseStructureController,
            builder: (context, _) => phraseStructureController.isExpanded
                ? const SizedBox.shrink()
                : Text(
                    _phraseStructureSummary(l10n),
                    key: const ValueKey('phrase-structure-summary'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
          ),
        ],
      ),
      expansionAnimationStyle: openPanelsInstantly
          ? AnimationStyle.noAnimation
          : null,
      maintainState: true,
      shape: sectionShape,
      collapsedShape: sectionShape,
      tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      childrenPadding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        0,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeFocusWhenCollapsed(
          controller: phraseStructureController,
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _phraseStructureFields(context, named: named),
          ),
        ),
      ],
    );
  }

  /// The fields of the Phrase structure panel ([_phraseStructureTile]), in
  /// reading order. [named] is whether an English dance's phrases are named
  /// now.
  List<Widget> _phraseStructureFields(
    BuildContext context, {
    required bool named,
  }) {
    final l10n = AppLocalizations.of(context);
    final freeForm = controller.isFreeForm;
    return [
      // The rows read and set the phrase structure's text; the text field
      // below stays beside them (#2304). An English dance whose phrases are
      // named shows its named phrases instead, since the rows cannot hold
      // names.
      if (!freeForm && !named)
        PhraseGroupsEditor(
          key: const ValueKey('phrase-groups'),
          structure: controller.typedPhraseStructure,
          onChanged: controller.setPhraseStructureText,
        ),
      // An English dance's phrases can be named by the caller (A, B, C, each
      // once or twice). With none named it shows only Name the phrases.
      if (!freeForm && controller.offersNamedPhrases)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: NamedPhrasesEditor(
            key: const ValueKey('named-phrases-editor'),
            structure: controller.typedPhraseStructure,
            beatsPerBar: controller.statedBeatsPerBar,
            onChanged: controller.setPhraseStructureText,
          ),
        ),
      FieldGrid(
        minChildWidth: 150,
        children: [
          _meterField(l10n),
          if (formHasBeatsPerBar(controller.form)) _beatsPerBarField(l10n),
        ],
      ),
      // The text stays for a structure the rows cannot write, such as one
      // an English dance has named while it is being typed.
      if (!freeForm && (!named || controller.phraseFocusNode.hasFocus)) ...[
        const SizedBox(height: AppSpacing.md),
        TextFormField(
          key: const ValueKey('phrase-field'),
          controller: controller.phraseController,
          inputFormatters: kShortTextLimit,
          focusNode: controller.phraseFocusNode,
          decoration: InputDecoration(
            labelText: l10n.danceEditorPhraseStructureLabel,
            hintText: l10n.danceEditorPhraseStructureHint,
          ),
          onChanged: (_) => controller.onPhraseChanged(),
          validator: (value) => phraseStructureFieldError(
            l10n,
            value ?? '',
            offersNamedPhrases: controller.offersNamedPhrases,
          ),
        ),
      ],
      if (!freeForm)
        LingoDiscouragedHint(
          controller: controller.phraseController,
          dialect: dialect,
          fieldKey: 'phrase',
        ),
    ];
  }

  /// The collapsible "More details" drawer (Tier 2). Holds the less-frequently
  /// used metadata; collapsed by default so the figures stay near the top. Its form children stay mounted while collapsed so
  /// their validators remain reachable during save; values still live in the
  /// [DanceEditorController] and are re-seeded when the section is expanded.
  Widget _buildMoreDetails(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final sectionShape = RoundedRectangleBorder(
      borderRadius: AppShapes.borderRadiusMedium,
      side: BorderSide(color: colorScheme.outlineVariant),
    );
    return ExpansionTile(
      key: const ValueKey('more-details-tile'),
      controller: moreDetailsController,
      leading: Icon(Icons.tune, color: colorScheme.primary),
      // Coloured like the setup panel ([_setupTile]): no filled background, so
      // the panel and the fields inside it sit on the page's own surface.
      title: Text(
        l10n.danceEditorMoreDetailsTitle,
        style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      initiallyExpanded: false,
      expansionAnimationStyle: openPanelsInstantly
          ? AnimationStyle.noAnimation
          : null,
      maintainState: true,
      shape: sectionShape,
      collapsedShape: sectionShape,
      tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      childrenPadding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeFocusWhenCollapsed(
          controller: moreDetailsController,
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Other names the dance goes by, one per line; a title search
              // finds the dance by any of them.
              TextFormField(
                key: const ValueKey('alternate-titles-field'),
                controller: controller.alternateTitlesController,
                minLines: 1,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                // The bounds every saved dance holds, so nothing typed here
                // is cut on save.
                inputFormatters: const [AlternateTitlesInputFormatter()],
                decoration: InputDecoration(
                  labelText: l10n.danceEditorAlternateTitlesLabel,
                  helperText: l10n.danceEditorAlternateTitlesHelper,
                ),
                onChanged: (_) => controller.onTextEdited(),
              ),
              const SizedBox(height: AppSpacing.md),
              EnumDropdown<DanceStatus>(
                fieldKey: 'status',
                label: l10n.danceEditorStatusLabel,
                value: controller.status,
                values: DanceStatus.values,
                labelOf: (value) => danceStatusLabel(l10n, value),
                onChanged: controller.setStatus,
              ),
              const SizedBox(height: AppSpacing.md),
              LevelDropdown(
                value: controller.level,
                levels: controller.difficultyLevels,
                onChanged: controller.setLevel,
              ),
              const SizedBox(height: AppSpacing.xs),
              CheckboxListTile(
                key: const ValueKey('mixed-level-field'),
                value: controller.mixedLevel,
                onChanged: (v) => controller.setMixedLevel(v ?? false),
                title: Text(l10n.commonMixedLevel),
                subtitle: Text(l10n.danceEditorMixedLevelSubtitle),
                secondary: const Icon(Icons.swap_vert),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: AppSpacing.md),
              if (!controller.showsCreditsUpFront) ...[
                ..._creditFields(context),
                const SizedBox(height: AppSpacing.md),
              ],
              PartialDateField(
                fieldKey: 'revised-on',
                label: l10n.danceEditorRevisedLabel,
                helperText: l10n.danceEditorRevisedHelper,
                value: controller.revisedOn,
                onChanged: controller.setRevisedOn,
              ),
              const SizedBox(height: AppSpacing.md),
              FieldLabel(l10n.danceEditorTagsLabel),
              NamePicker(
                fieldKey: 'tag',
                selectedIds: controller.tagIds,
                namesById: tagNames,
                options: tagOptions,
                onAdd: onAddTag,
                onRemove: controller.removeTag,
                onCreate: onCreateTag,
                sheetSemanticLabel: l10n.danceEditorTagsLabel,
              ),
              const SizedBox(height: AppSpacing.md),
              FieldLabel(l10n.danceEditorTunesLabel),
              // An empty tune list here would otherwise read as "this dance has no
              // tunes", when the stored text could not be decoded and is being
              // preserved untouched (#1347).
              if (controller.openedWithUnreadableTunes) ...[
                Text(
                  l10n.danceEditorTunesUnreadable,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              TuneEditor(
                tunes: controller.tunes,
                controller: controller.tuneController,
                onAdd: controller.addTune,
                onRemove: controller.removeTune,
              ),
              LingoDiscouragedHint(
                controller: controller.tuneController,
                dialect: dialect,
                fieldKey: 'tune',
              ),
              const SizedBox(height: AppSpacing.md),
              FieldLabel(l10n.danceEditorLinksLabel),
              LinksEditor(
                links: controller.links,
                onAdd: controller.addLink,
                onRemove: controller.removeLink,
                onChanged: controller.onLinksChanged,
              ),
              const SizedBox(height: AppSpacing.md),
              FieldLabel(l10n.danceEditorPublishedSourcesLabel),
              SourceCitationsEditor(
                citations: controller.sourceCitations,
                sourcesById: sourcesById,
                sourceOptions: publishedSources,
                onAttach: onAttachSource,
                onCreate: onCreateSource,
                onEditSource: onEditSource,
                onRemove: controller.removeSourceCitation,
                onChanged: controller.onSourceCitationsChanged,
              ),
              const SizedBox(height: AppSpacing.md),
              FieldLabel(l10n.danceEditorRelatedDancesLabel),
              RelatedDancesEditor(
                links: controller.links,
                danceOptions: danceOptions,
                danceNamesById: danceNamesById,
                onAdd: controller.addRelatedDance,
                onRemove: controller.removeLink,
                onChanged: controller.onLinksChanged,
              ),
              if (controller.fieldDefs.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                FieldLabel(l10n.danceEditorCustomFieldsLabel),
                for (final def in controller.fieldDefs)
                  CustomFieldEditor(
                    def: def,
                    dialect: dialect,
                    textController: controller.customTextControllers[def.id],
                    currentValue: controller.customValues[def.id],
                    onTextChanged: controller.onTextEdited,
                    onValueChanged: (v) => controller.setCustomValue(def.id, v),
                    onAddOption: def.type == CustomFieldType.choice
                        ? (raw) => controller.addChoiceOption(def.id, raw)
                        : null,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Walkthrough snippet flow (#411)
// ---------------------------------------------------------------------------

/// Resolves a committed per-figure walkthrough snippet edit against the global
/// snippet library (#411), implementing the owner-locked flow:
///
/// - **Custom / unknown figure** (no signature): kept as a per-dance override.
/// - **Cleared text**: drops the per-dance override (the library default, if
///   any, still applies).
/// - **Learn-on-first-entry** (no saved default): the text becomes this
///   figure's default; no override is stored.
/// - **Matches the saved default**: no override, no prompt.
/// - **Differs from the saved default**: prompts the user to *use everywhere*
///   (update the global default) or keep it *just this dance* (a per-dance
///   override). A dismissed prompt keeps it local — the shared default is never
///   silently overwritten.
Future<void> _handleWalkthroughSnippetCommit(
  BuildContext context,
  FigureDraft draft,
  DanceEditorController controller,
  Taxonomy taxonomy,
  WalkthroughSnippetLibraryController snippetLib,
) async {
  final figure = draft.toFigure();
  if (figure == null) return;
  final signature = figureSnippetSignature(figure, taxonomy);
  final text = (draft.walkthroughOverride ?? '').trim();

  if (signature == null) {
    _setOverride(draft, controller, text.isEmpty ? null : text);
    return;
  }

  final existing = snippetLib.resolve(signature);

  if (text.isEmpty) {
    _setOverride(draft, controller, null);
    return;
  }

  if (existing == null) {
    // Learn-on-first-entry: the first snippet for this figure becomes its
    // default, reused wherever the figure appears again.
    await snippetLib.setSnippet(signature, text);
    _setOverride(draft, controller, null);
    return;
  }

  if (existing.trim() == text) {
    _setOverride(draft, controller, null);
    return;
  }

  if (!context.mounted) return;
  final useEverywhere = await _promptSnippetDivergence(context);
  if (useEverywhere == true) {
    await snippetLib.setSnippet(signature, text);
    _setOverride(draft, controller, null);
  } else {
    // Explicit "just this dance" or a dismissed prompt: keep it local; never
    // silently change the shared default.
    _setOverride(draft, controller, text);
  }
}

void _setOverride(
  FigureDraft draft,
  DanceEditorController controller,
  String? value,
) {
  if (draft.walkthroughOverride == value) return;
  draft.walkthroughOverride = value;
  controller.onFiguresChanged();
}

/// Prompts whether a diverging snippet should update the global default
/// (`true`) or stay a per-dance override (`false`); `null` when dismissed.
Future<bool?> _promptSnippetDivergence(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.danceEditorSnippetDivergenceTitle),
      content: Text(l10n.danceEditorSnippetDivergenceBody),
      actions: [
        TextButton(
          key: const ValueKey('snippet-just-this-dance'),
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n.danceEditorSnippetJustThisDance),
        ),
        FilledButton(
          key: const ValueKey('snippet-use-everywhere'),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(l10n.danceEditorSnippetUseEverywhere),
        ),
      ],
    ),
    animationStyle: AppMotion.styleFor(context),
  );
}

/// Assembles a walkthrough from the dance's per-figure snippets (#411) and
/// fills the walkthrough field. When the field already has text, confirms
/// before replacing it — never silently overwriting the user's manual text.
Future<void> _fillWalkthroughFromSnippets(
  BuildContext context,
  DanceEditorController controller,
  Taxonomy taxonomy,
  WalkthroughSnippetLibraryController snippetLib,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final library = snippetLib.library;
  // Compound placeholders contribute the steps of the figures they expand to.
  // A heading, a comment or a diagram is no figure to teach (ADR-014 §7), as
  // in core's assembleWalkthrough.
  final figures = controller.builtFigures.steps;
  final lines = <String>[];
  for (final figure in figures) {
    final text = resolveFigureSnippet(figure, library, taxonomy);
    if (text != null) lines.add(text);
  }
  if (lines.isEmpty) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.danceEditorFillWalkthroughEmpty)),
    );
    return;
  }
  var assembled = lines.join('\n\n');
  if (assembled.length > kMaxWalkthroughLength) {
    assembled = assembled.substring(0, kMaxWalkthroughLength);
  }

  if (controller.walkthroughController.text.trim().isNotEmpty) {
    final replace = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.danceEditorFillWalkthroughReplaceTitle),
        content: Text(l10n.danceEditorFillWalkthroughReplaceBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            style: destructiveFilledButtonStyle(Theme.of(ctx).colorScheme),
            key: const ValueKey('fill-walkthrough-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.danceEditorFillWalkthroughReplaceConfirm),
          ),
        ],
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    if (replace != true) return;
  }

  controller.setWalkthroughText(assembled);
}

/// Whether [text] fits the bounds every [Dance] holds for its other titles:
/// at most [kMaxAlternateTitles] lines of at most [kMaxAlternateTitleLength]
/// code units each.
bool _alternateTitlesFit(String text) {
  final lines = text.split('\n');
  return lines.length <= kMaxAlternateTitles &&
      lines.every((line) => line.length <= kMaxAlternateTitleLength);
}

/// [newValue] made to [fits] without losing any of [oldValue]'s text, when
/// [oldValue] fits and the edit only inserted text at a collapsed cursor
/// (typing, or a paste with nothing selected): the longest part of the
/// insertion that fits is kept, cut on a character boundary, and nothing
/// already there is cut. A keystroke at the bound is refused, as
/// `LengthLimitingTextInputFormatter` refuses it. Null for any other edit,
/// and when [oldValue] is empty, since then there is nothing to keep and the
/// caller's own cut (line by line, for other titles) loses less of a paste.
TextEditingValue? _fitInsertion(
  TextEditingValue oldValue,
  TextEditingValue newValue,
  bool Function(String text) fits,
) {
  final old = oldValue.text;
  final next = newValue.text;
  final at = oldValue.selection.start;
  if (old.isEmpty ||
      !fits(old) ||
      !oldValue.selection.isValid ||
      !oldValue.selection.isCollapsed ||
      at > old.length ||
      next.length <= old.length) {
    return null;
  }
  final before = old.substring(0, at);
  final after = old.substring(at);
  if (!next.startsWith(before) || !next.endsWith(after)) return null;
  final inserted = next.substring(at, next.length - after.length);
  // Growing the insertion never makes the text fit again (it adds lines and
  // length, never removes them), so the longest fitting prefix is found by
  // halving.
  var low = 0;
  var high = inserted.length;
  while (low < high) {
    final mid = (low + high + 1) ~/ 2;
    if (fits(before + truncateOnRuneBoundary(inserted, mid) + after)) {
      low = mid;
    } else {
      high = mid - 1;
    }
  }
  final kept = truncateOnRuneBoundary(inserted, low);
  return TextEditingValue(
    text: before + kept + after,
    selection: TextSelection.collapsed(offset: at + kept.length),
  );
}

/// Keeps the editor's "Other titles" text inside the bounds every [Dance]
/// holds: at most [kMaxAlternateTitles] lines of at most
/// [kMaxAlternateTitleLength] code units each, so what the person sees is
/// what [normalizeAlternateTitles] keeps on save. Typing or pasting at the
/// cursor keeps what is already there and cuts only what was inserted (a
/// line break at 20 titles is refused); any other edit that goes past the
/// bounds is cut back to them.
@visibleForTesting
class AlternateTitlesInputFormatter extends TextInputFormatter {
  const AlternateTitlesInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (_alternateTitlesFit(newValue.text)) return newValue;
    final insertion = _fitInsertion(oldValue, newValue, _alternateTitlesFit);
    if (insertion != null) return insertion;
    final text = [
      for (final line in newValue.text.split('\n').take(kMaxAlternateTitles))
        truncateOnRuneBoundary(line, kMaxAlternateTitleLength),
    ].join('\n');
    final end = newValue.selection.end.clamp(0, text.length);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: end),
    );
  }
}

/// Keeps a field's text to at most [maxLength] UTF-16 code units, the unit
/// the model's bounds count in. `TextField.maxLength` counts characters
/// instead, so text made of characters outside the Basic Multilingual Plane
/// could pass it and still be cut on save. Typing or pasting at the cursor
/// keeps what is already there and cuts only what was inserted (a keystroke
/// at the bound is refused); any other edit past the bound is cut back to it
/// on a character boundary.
@visibleForTesting
class CodeUnitLimitInputFormatter extends TextInputFormatter {
  const CodeUnitLimitInputFormatter(this.maxLength);

  final int maxLength;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.length <= maxLength) return newValue;
    final insertion = _fitInsertion(
      oldValue,
      newValue,
      (text) => text.length <= maxLength,
    );
    if (insertion != null) return insertion;
    final text = truncateOnRuneBoundary(newValue.text, maxLength);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: newValue.selection.end.clamp(0, text.length),
      ),
    );
  }
}

/// Why the Tempo field's [text] cannot be saved, or null when it can: empty
/// (not stated), or a whole number from [kMinDanceTempo] to
/// [kMaxDanceTempo]. The field's own validator, which Save also asks of the
/// draft when the list has let go of the field (DanceEditorScreen).
String? danceTempoFieldError(AppLocalizations l10n, String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return null;
  final bpm = int.tryParse(trimmed);
  if (bpm != null && isDanceTempoInRange(bpm)) return null;
  return l10n.danceEditorTempoOutOfRange(kMinDanceTempo, kMaxDanceTempo);
}

/// Why the Counted in field's [text] cannot be saved, or null when it can:
/// empty (counted by the meter), or a whole number from 1 to
/// [ecdMaxBeatsPerBar] (#2970). The field's own validator, which Save also
/// asks of the draft when the list has let go of the field
/// (DanceEditorScreen).
String? danceBeatsPerBarFieldError(AppLocalizations l10n, String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return null;
  final beats = int.tryParse(trimmed);
  if (beats != null && isDanceBeatsPerBarInRange(beats)) return null;
  return l10n.danceEditorBeatsPerBarOutOfRange(1, ecdMaxBeatsPerBar);
}

/// Why the phrase-structure field's [text] cannot be saved, or null when it
/// can: the field's own validator, which Save also asks of the draft when
/// the list has let go of the field (DanceEditorScreen).
String? phraseStructureFieldError(
  AppLocalizations l10n,
  String text, {
  required bool offersNamedPhrases,
}) {
  try {
    final structure = PhraseStructure.parse(text);
    // Named phrases are for English dances only (Hudson, 20 November 2026).
    if (structure.isNamed && !offersNamedPhrases) {
      return l10n.validationPhraseNamedEnglishOnly;
    }
    return null;
  } on FormatException catch (e) {
    // diagnostics: silent — FormatException is the expected signal from PhraseStructure.parse
    // for invalid user input; this is intentional validation control flow, not an unexpected error
    return phraseStructureErrorMessage(l10n, e);
  }
}

/// A message at the top of the form about a field further down it.
class _LeadError extends StatelessWidget {
  const _LeadError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    );
  }
}

/// The form: [lead] (the messages naming a custom number or related-dance row
/// further down), the Details section
/// ([detailsHeader], [title] and the [setup] panel), [figures] and [notes]
/// (Notes and More details). One list in that order, or, with Settings ›
/// Appearance › "Dance details beside the figures" on and the form at least
/// [AppBreakpoints.sidePanel] wide, two panes (#2231, maintainer): Title above
/// the figures on the left, and on the right those messages, the
/// Details heading over the setup panel (credits, formation and music kept
/// together), Notes and More details.
///
/// Split, the left pane scrolls by [figuresScrollController] and the right by
/// [scrollController], so a failed Save can reveal More details and go to the
/// field in it. The left pane comes first in focus order: a new dance's
/// Title is first, its Next opens the first figure, and Tab goes on through
/// the figures before the right pane.
///
/// The sections that hold state (Title, the setup panel, Figures, Notes and
/// More details, each a [KeptSection]) are kept across a change of layout (a
/// window crossing the cut, or the setting changing) by [keepAcrossLayouts],
/// so an open figure, what is typed in it and the focus stay put.
class _DanceFormLayout extends StatefulWidget {
  const _DanceFormLayout({
    required this.scrollController,
    required this.figuresScrollController,
    required this.lead,
    required this.detailsHeader,
    required this.title,
    required this.setup,
    required this.figures,
    required this.notes,
  });

  final ScrollController scrollController;
  final ScrollController figuresScrollController;
  final List<Widget> lead;
  final Widget detailsHeader;
  final Widget title;
  final Widget setup;
  final List<Widget> figures;
  final List<Widget> notes;

  @override
  State<_DanceFormLayout> createState() => _DanceFormLayoutState();
}

class _DanceFormLayoutState extends State<_DanceFormLayout> {
  final _keys = <String, GlobalKey>{};

  /// Whether the last frame was split; null before the first.
  bool? _wasSplit;

  /// Set for the one frame in which the layout changes: the new lists build
  /// every item, not only those near the top, so each [KeptSection] is moved
  /// into them rather than dropped with its state and focus (a lazy list
  /// starts at its top, and Notes below a long dance's figures is far from
  /// it). The frame after shows the focused field and goes back to building
  /// lazily.
  bool _buildingAll = false;

  void _onLayoutChanged() {
    _buildingAll = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final focus = FocusManager.instance.primaryFocus?.context;
      if (focus != null &&
          focus.mounted &&
          focus.findAncestorStateOfType<_DanceFormLayoutState>() == this &&
          _laidOutInItsList(focus)) {
        unawaited(Scrollable.ensureVisible(focus, alignment: 0.5));
      }
      setState(() => _buildingAll = false);
    });
  }

  /// Whether [context] is laid out inside its nearest list's viewport, not
  /// in an overlay above it (a menu a field of the form opened), where
  /// [Scrollable.ensureVisible] has nothing to reveal it in.
  static bool _laidOutInItsList(BuildContext context) {
    final viewport = Scrollable.maybeOf(context)?.context.findRenderObject();
    RenderObject? node = context.findRenderObject();
    while (node != null) {
      if (identical(node, viewport)) return true;
      node = node.parent;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // Section headers carry their own padding; each section's content is
    // wrapped in horizontal AppSpacing.md so headers align with the fields
    // they label. Nothing floats over the form, so the trailing gap is an
    // ordinary section gap.
    const padding = EdgeInsets.only(bottom: AppSpacing.lg);
    final lead = keepAcrossLayouts(_keys, widget.lead);
    final [title, setup] = keepAcrossLayouts(_keys, [
      widget.title,
      widget.setup,
    ]);
    final figures = keepAcrossLayouts(_keys, widget.figures);
    final notes = keepAcrossLayouts(_keys, widget.notes);
    final sidePanel = DanceSidePanelScope.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final split =
            sidePanel && constraints.maxWidth >= AppBreakpoints.sidePanel;
        if (_wasSplit != null && _wasSplit != split) _onLayoutChanged();
        _wasSplit = split;
        // Large enough to build the whole form; finite, as a viewport needs.
        final cacheExtent = _buildingAll
            ? const ScrollCacheExtent.pixels(1e6)
            : null;
        if (!split) {
          return ListView(
            controller: widget.scrollController,
            scrollCacheExtent: cacheExtent,
            keyboardDismissBehavior: textEntryKeyboardDismiss(),
            padding: padding,
            children: [
              ...lead,
              widget.detailsHeader,
              // One item, as before the split existed: the lazy list keeps
              // or lets go of Title and the panel together.
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [title, setup],
              ),
              ...figures,
              ...notes,
            ],
          );
        }
        return FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(0),
                  child: FocusTraversalGroup(
                    child: ListView(
                      key: const ValueKey('dance-editor-figures-pane'),
                      controller: widget.figuresScrollController,
                      scrollCacheExtent: cacheExtent,
                      keyboardDismissBehavior: textEntryKeyboardDismiss(),
                      padding: padding,
                      children: [
                        // No heading over Title: Details heads the other
                        // pane, over the setup panel.
                        const SizedBox(height: AppSpacing.md),
                        title,
                        ...figures,
                      ],
                    ),
                  ),
                ),
              ),
              const VerticalDivider(width: 1),
              SizedBox(
                width: dancePageSidePanelWidth(constraints.maxWidth),
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(1),
                  child: FocusTraversalGroup(
                    child: ListView(
                      key: const ValueKey('dance-editor-side-pane'),
                      controller: widget.scrollController,
                      scrollCacheExtent: cacheExtent,
                      keyboardDismissBehavior: textEntryKeyboardDismiss(),
                      padding: padding,
                      children: [
                        ...lead,
                        widget.detailsHeader,
                        setup,
                        ...notes,
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
