import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/active_dialect_scope.dart';
import '../data/display_defaults.dart';
import '../data/keep_remarks.dart';
import '../data/repositories_scope.dart';
import '../data/show_custom_figures_scope.dart';
import '../data/unread_lines_review.dart' show LessonKept;
import '../data/wording_lessons_controller.dart';
import '../data/wording_lessons_scope.dart';
import '../editor/draft_text.dart';
import '../editor/figure_draft.dart';
import '../editor/figure_entry_controller.dart';
import '../editor/line_reading.dart' show isForLesson, shortenedLine;
import '../editor/pending_move_text_controller.dart';
import '../search/facet_labels.dart' show figureParamKeyLabel;
import '../theme/app_spacing.dart';
import '../utils/scroll_to_error.dart';
import '../widgets/app_bar_text_action.dart';
import '../widgets/bar_timing.dart';
import '../widgets/borrowed_figures_scope.dart';
import '../widgets/confirm_discard_changes.dart';
import '../widgets/figure_list_editor.dart';
import '../widgets/notice_card.dart';

/// What a caller said a line means, from [ExplainLineScreen].
typedef ExplainedLine = ({List<Figure> figures, bool exactOnly});

/// What to tell the caller once they have said what [line] means. [isPlaced] is
/// whether the figures they chose are used all the same when it can't be kept.
String lessonKeptMessage(
  AppLocalizations l10n,
  LessonKept kept,
  String line, {
  required bool isPlaced,
}) => switch (kept) {
  LessonKept.kept => l10n.explainLineRemembered(shortenedLine(line)),
  LessonKept.limitReached when !isPlaced => l10n.explainLineRuleLimitReached(
    wordingLessonMaxCount,
  ),
  LessonKept.lineLimitReached when !isPlaced =>
    l10n.explainLineRuleTotalLimitReached(wordingLessonMaxLines),
  _ when !isPlaced => l10n.eventRuleSaveFailed,
  LessonKept.limitReached => l10n.explainLineLimitReached(
    wordingLessonMaxCount,
  ),
  LessonKept.lineLimitReached => l10n.explainLineTotalLimitReached(
    wordingLessonMaxLines,
  ),
  LessonKept.failed => l10n.explainLineNotRemembered,
};

/// [text], which is in canonical role words, as the caller writes it in a dance
/// of [form].
String lineAsWritten(BuildContext context, String text, DanceForm form) =>
    FigureRenderer(
      shippedTaxonomies.forForm(form),
    ).renderFreeText(text, ActiveDialectScope.of(context).forForm(form));

/// What a line of the dance being edited goes by there: whether it is a mixer, its
/// formation, how its bars are counted and the beat the line starts at, and the
/// beats that only the app's own reader knows the line has
/// ([ExplainLineScreen.count]).
typedef LineInDance = ({
  bool mixer,
  FormationShape? formationShape,
  BarTiming? timing,
  int startBeat,
  int? count,
});

/// Shows an [ExplainLineScreen] for [text], a line in canonical role words that
/// has no row in an open dance. [inDance] has what it goes by where it is about to
/// have one. The figures the caller chooses start with their own
/// defaults, as in a dance. With [isSaved], [guess] is the saved rule for [text],
/// and is shown and kept just as it was saved. Otherwise it is a suggestion, with
/// its [LearnedReading.taught], and [isExisting] says that [text] has a rule.
/// [isSide] is as for the screen.
Future<ExplainedLine?> explainLineOfNoDance(
  BuildContext context,
  String text, {
  required DanceForm form,
  List<Figure> guess = const [],
  Set<int> guessTaught = const {},
  List<UnstatedValue> leftOpen = const [],
  bool isExisting = false,
  bool isSaved = false,
  bool exactOnly = false,
  bool isSide = false,
  LineInDance? inDance,
  required List<WordingLesson> lessons,
}) async {
  final navigator = Navigator.of(context);
  final settings = RepositoriesScope.of(context).settings;
  Map<String, Map<String, Object?>> defaults;
  try {
    defaults = moveParamOverridesFromStored(
      await settings.get(kDefaultMoveParamOverridesKey),
    );
  } on Object {
    // diagnostics: silent, as in the dance editor; the app's defaults are used.
    defaults = const {};
  }
  if (!navigator.mounted) return null;
  return navigator.push<ExplainedLine>(
    MaterialPageRoute(
      builder: (context) {
        final dialects = ActiveDialectScope.of(context);
        final line = lineAsWritten(context, text, form);
        return ExplainLineScreen(
          line: line,
          form: form,
          dialect: dialects.forForm(form),
          wordingDialect: dialects.wordingFor(form),
          mixer: inDance?.mixer ?? true,
          formationShape: inDance?.formationShape,
          timing: inDance?.timing,
          startBeat: inDance?.startBeat ?? 0,
          moveParamDefaults: defaults,
          guess: guess,
          guessTaught: isSaved
              ? {for (final (i, _) in guess.indexed) i}
              : guessTaught,
          leftOpen: leftOpen,
          isExisting: isSaved || isExisting,
          isSaved: isSaved,
          isSide: isSide,
          exactOnly: exactOnly,
          // The beats of bars that the line starts with depend on the dance.
          count: inDance != null
              ? inDance.count
              : countInReading(
                  line,
                  parseFreeTextFigureEntry(
                    line,
                    danceForm: form,
                    dialect: dialects.forForm(form),
                  ),
                )?.beats,
          lessons: lessons,
        );
      },
    ),
  );
}

/// Asks which figure or figures a line of text means (ADR-015): one that the
/// app could not read, or read wrong. The figures are chosen with the
/// [FigureListEditor] of a dance, without the caller's own figures, which a
/// lesson can't hold ([canBeTaught]), and without custom text, which would say no
/// more than the line does.
///
/// Save pops the [ExplainedLine], with nothing kept yet; leaving pops null. The
/// caller of the screen uses the figures and keeps the lesson.
class ExplainLineScreen extends StatefulWidget {
  const ExplainLineScreen({
    super.key,
    required this.line,
    required this.form,
    required this.dialect,
    this.wordingDialect,
    this.mixer = true,
    this.formationShape,
    this.moveParamDefaults,
    this.guess = const [],
    this.guessTaught = const {},
    this.leftOpen = const [],
    this.isCorrection = false,
    this.isExisting = false,
    this.isSaved = false,
    this.isSide = false,
    this.exactOnly = false,
    this.count,
    this.timing,
    this.startBeat = 0,
    this.lessons = const [],
  });

  /// The line as it was typed, in the words of [dialect].
  final String line;

  /// The form of the dance the line is in, whose figures are offered.
  final DanceForm form;

  final Dialect dialect;

  /// [BorrowedFiguresScope.wordingDialect] of the dance the line is in.
  final Dialect? wordingDialect;

  /// Whether the dance is a mixer: false leaves out what only a mixer's figures
  /// can say. With no one dance to go by, everything is offered.
  final bool mixer;

  /// The formation of the dance, or null with none to go by.
  final FormationShape? formationShape;

  /// The caller's own defaults for the figures they choose, by move, as in the
  /// dance editor.
  final Map<String, Map<String, Object?>>? moveParamDefaults;

  /// The figures filled in at first, or none.
  final List<Figure> guess;

  /// [LearnedReading.taught] of [guess].
  final Set<int> guessTaught;

  /// What [guess] says that the line doesn't settle ([LearnedReading.unstated]),
  /// which the caller is asked to check.
  final List<UnstatedValue> leftOpen;

  /// Whether [guess] is what the line was read as, for the caller to correct.
  final bool isCorrection;

  /// Whether the caller has explained this line before, so that saving changes
  /// that rule.
  final bool isExisting;

  /// Whether [guess] is that rule, and not another suggestion.
  final bool isSaved;

  /// Whether the line is one side of a meanwhile, whose figures have to fit there
  /// ([figureOfSide]).
  final bool isSide;

  /// Whether the line was explained before for itself only, as the box says at
  /// first.
  final bool exactOnly;

  /// The beats that the line has in a way that only the app's own reader knows
  /// ([countInReading]): of a range of bars, or a bare `4` at its start.
  final int? count;

  /// How the dance's bars are counted, or null where it is timed in beats, and
  /// the beat that the line's figures start at.
  final BarTiming? timing;
  final int startBeat;

  /// The lessons of [form] so far, which have a say in what another teaches.
  final List<WordingLesson> lessons;

  @override
  State<ExplainLineScreen> createState() => _ExplainLineScreenState();
}

class _ExplainLineScreenState extends State<ExplainLineScreen> {
  /// Reads the line, and enters figures by name; [_figureTaxonomy] also has
  /// those that dances of the form borrow from another (ADR-010).
  late final Taxonomy _taxonomy = shippedTaxonomies.forForm(widget.form);
  late final Taxonomy _figureTaxonomy = shippedCounterparts.figureTaxonomy(
    widget.form,
  );
  late final List<FigureDraft> _drafts;
  late final List<Figure> _initialFigures;
  late bool _exactOnly = widget.exactOnly;

  /// Whether the guess lacked a value, which leaving it that way doesn't lose.
  late final bool _startedIncomplete;

  /// The beats that the line says it has, or null.
  late final int? _count = widget.count ?? countOfLine(widget.line);

  /// The move that [_count] was given to ([_giveCount]).
  String? _countedMove;

  /// What is wrong with the figures, shown above them, or null.
  String? _figuresError;

  /// The parts of the line that similar lines can say otherwise, once this is
  /// saved, and the figures that was worked out for.
  List<LearnedPiece> _changing = const [];
  List<Figure> _taughtFigures = const [];

  /// Works out [_changing] once the caller stops typing a note.
  Timer? _relearning;

  final _scroll = ScrollController();

  /// Lets Save settle a Move box still being typed in, as leaving it would.
  final _pendingMoveText = PendingMoveTextController();
  final _figuresErrorKey = GlobalKey();
  final _figureEntry = FigureEntryController();

  @override
  void initState() {
    super.initState();
    if (widget.guess.isEmpty) {
      // The caller came to choose a figure, so the first is there to fill in.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _figureEntry.start(null);
      });
    }
    _drafts = [
      for (final (i, figure) in widget.guess.indexed)
        FigureDraft.fromFreeTextFigure(
          figure,
          _figureTaxonomy,
          moveParamDefaults: widget.moveParamDefaults,
          requireStatedParams: true,
          isTaught: widget.guessTaught.contains(i),
        ),
    ];
    // These stand for figures the caller chooses here, so they have to state what
    // those do.
    markEnteredNew(_drafts);
    convertDraftText(_drafts, _shown);
    _countedMove = _drafts.singleOrNull?.move;
    if (_withoutRemark.isEmpty) _giveRemark();
    _initialFigures = _figures();
    _startedIncomplete = _isIncomplete;
    _relearn(_initialFigures);
  }

  @override
  void dispose() {
    _relearning?.cancel();
    _scroll.dispose();
    _pendingMoveText.dispose();
    super.dispose();
  }

  late final FigureRenderer _proseRenderer = FigureRenderer(_figureTaxonomy);

  /// [text], stored with canonical role words, in those of the dialect.
  String _shown(String text) =>
      _proseRenderer.renderFreeText(text, widget.dialect);

  /// The words in brackets that end the line, or null.
  late final String? _remark = remarkOf(widget.line);

  /// The caller's lessons, or null where there are none to change what the app
  /// does with [_remark].
  late final WordingLessonsController? _lessons = _remark == null
      ? null
      : WordingLessonsScope.maybeReadOf(context);

  /// Whether to offer to keep words in brackets as a note from now on: for a line
  /// that has some, until the caller has chosen that.
  late final bool _offersToKeep = !(_lessons?.keepRemarks.value ?? true);

  /// Whether they are to be kept.
  late bool _keepsRemark = _lessons?.keepRemarks.value ?? false;

  /// The figure whose note is [_remark], once one has been given it or had it.
  FigureDraft? _remarked;

  /// Whether that note was there already, and not given by [_giveRemark].
  bool _hadRemark = false;

  /// The figures the screen opened with when the last had no such note: that is
  /// what the caller said the line means, `(no balance)` included, so while any of
  /// them is here no figure is given one.
  late final Set<FigureDraft> _withoutRemark = {
    if (_remark != null && !_isRemark(_drafts.lastOrNull?.note ?? ''))
      ..._drafts,
  };

  /// Whether [note] is [_remark], which the line may have in other capitals.
  bool _isRemark(String note) {
    String said(String text) =>
        canonicalizeText(text.trim(), widget.dialect).toLowerCase();
    return said(note) == said(_remark!);
  }

  /// Gives the last figure [_remark] as its note where they are to be kept, once
  /// it has a move, unless it has a note: the note is that of the whole line, so it
  /// moves on when another figure becomes the last. A lesson with that note says
  /// what the line means without them too.
  void _giveRemark() {
    final last = _drafts.lastOrNull;
    if (!_keepsRemark ||
        last == null ||
        last.move == null && !last.isContainerDraft ||
        _drafts.any(_withoutRemark.contains)) {
      return;
    }
    final given = _remarked;
    // The caller may have changed the note, or removed it.
    if (last == given || given != null && !_isRemark(given.note)) return;
    // A copy of the figure that has it comes with it.
    if (_isRemark(last.note)) {
      _hadRemark = given == null || _hadRemark;
    } else if (last.note.trim().isNotEmpty) {
      return;
    }
    given?.note = '';
    last.note = _remark!.trim();
    _remarked = last;
  }

  /// Whether [_remark] is to be kept, as the caller chose here.
  void _setKeepsRemark(bool value) => _changed(() {
    _keepsRemark = value;
    if (value) return;
    // The note that this gave goes again, unless the caller has changed it.
    if (_remarked case final draft? when !_hadRemark && _isRemark(draft.note)) {
      draft.note = '';
    }
    _remarked = null;
  });

  /// The figures as a lesson keeps them, without the rows that have no move.
  List<Figure> _figures() => [
    for (final draft in _drafts)
      ?draft.toFigure(
        canonicalizeNote: (note) =>
            canonicalizeText(note.trim(), widget.dialect),
      ),
  ];

  /// Whether a row was started that [_figures] leaves out, or lacks what the
  /// dance editor would not save it without.
  bool get _isIncomplete => _drafts.any(
    (draft) =>
        draft.isIncomplete ||
        draft.keepsNoteWithoutMove ||
        draftNeedsValues(draft, _figureTaxonomy, orChildren: true),
  );

  void _changed([VoidCallback? change]) => setState(() {
    change?.call();
    _figuresError = null;
    _giveCount();
    _giveRemark();
    final figures = _figures();
    _relearning?.cancel();
    // All the caller's lessons are gone through for this, so not at each letter
    // of a note, which rarely matters to it.
    if (_areSameButNotes(figures, _taughtFigures)) {
      _relearning = Timer(const Duration(milliseconds: 300), () {
        setState(() => _relearn(_figures()));
      });
    } else {
      _relearn(figures);
    }
  });

  /// Whether [a] and [b] are the same figures, whatever their notes.
  static bool _areSameButNotes(List<Figure> a, List<Figure> b) =>
      a.length == b.length &&
      a.indexed.every((entry) {
        final (i, figure) = entry;
        final other = b[i];
        return figure.isContainer && other.isContainer
            ? figure.move == other.move &&
                  _areSameButNotes(figure.subFigures, other.subFigures)
            : Figure(move: figure.move, params: figure.params) ==
                  Figure(move: other.move, params: other.params);
      });

  /// Gives a figure that the caller chose the beats of the line, when it is the
  /// only one and can have that many.
  void _giveCount() {
    final draft = _drafts.singleOrNull;
    if (draft == null || draft.move == _countedMove) return;
    _countedMove = draft.move;
    if (_count == null ||
        draft.move == null ||
        !ParamSpec(ParamKind.beats, defaultValue: 8).validate(_count)) {
      return;
    }
    draft.params['beats'] = _count;
    draft.beatsTouched = true;
  }

  /// [ExplainLineScreen.leftOpen], as the figure editor labels it.
  Set<String> _leftOpen(AppLocalizations l10n) => {
    for (final (:figure, :param) in widget.leftOpen)
      if (widget.guess.elementAtOrNull(figure) case final guessed?)
        param == 'note'
            ? l10n.explainLineNoteOption
            : figureParamKeyLabel(
                l10n,
                param,
                moveId: guessed.move,
                params: _figureTaxonomy.effectiveParams(guessed),
                dialect: widget.dialect,
              ),
  };

  /// What [_relearn] built last, to build the next from.
  LearnedWordings? _learned;

  /// Works out [_changing] for [figures].
  void _relearn(List<Figure> figures) {
    if (listEquals(figures, _taughtFigures)) return;
    _taughtFigures = figures;
    // No lesson has an empty id.
    const id = '';
    final lesson = WordingLesson(
      id: id,
      text: canonicalizeText(widget.line, widget.dialect),
      figures: figures,
    );
    _changing = figures.isEmpty
        ? const []
        : [
            for (final piece in (_learned = LearnedWordings(
              [...widget.lessons, lesson],
              taxonomy: _taxonomy,
              previous: _learned,
            )).learnedFrom(id))
              if (piece.param != null) piece,
          ];
  }

  void _save() {
    // Tapping Save does not always take focus from a Move box (AUTH-1), so
    // text typed there and not yet applied is settled first.
    _pendingMoveText.settle();
    final l10n = AppLocalizations.of(context);
    final figures = _figures();
    // A row that builds no figure isn't in [figures]: a group short of one, or
    // one whose Move box just dropped words that name no move. Saving without it
    // would teach less than the caller entered.
    final error =
        _isIncomplete ||
            figures.isNotEmpty && figures.length < _drafts.length ||
            !figures.every((figure) => isForLesson(figure, _taxonomy))
        ? l10n.explainLineErrorIncomplete
        : figures.isEmpty
        ? l10n.explainLineErrorNoFigures
        : widget.isSide &&
              figureOfSide(figures, groupBeats: 0, taxonomy: _figureTaxonomy) ==
                  null
        ? l10n.explainLineErrorSide
        : null;
    if (error != null) {
      setState(() => _figuresError = error);
      scrollToError(context, _figuresErrorKey);
      return;
    }
    if (_offersToKeep && _keepsRemark) {
      unawaited(setKeepRemarks(context, value: true));
    }
    Navigator.of(context).pop((figures: figures, exactOnly: _exactOnly));
  }

  Future<String?> _addGroup(FigureDraft group) async {
    _changed(() => _drafts.add(group));
    return group.id;
  }

  /// [list] as the dance editor has it for a dance of the form: with the
  /// figures it borrows from another, a sequence that can have a count of its own
  /// where the form's dances use one, and bars where they are counted in bars.
  Widget _forForm(Widget list) {
    final scoped = BorrowedFiguresScope(
      danceForm: widget.form,
      entryTaxonomy: _taxonomy,
      wordingDialect: widget.wordingDialect,
      child: list,
    );
    final spanned = formHasSequenceSpan(widget.form)
        ? SequenceSpanScope(child: scoped)
        : scoped;
    return switch (widget.timing) {
      null => spanned,
      final timing => BarTimingScope(
        timing: timing,
        child: FigureStartScope(startBeat: widget.startBeat, child: spanned),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final figures = _figures();
    final changing = _exactOnly ? const <LearnedPiece>[] : _changing;
    final beats = _drafts.fold(0, (sum, draft) => sum + draft.beats);
    final leftOpen = _leftOpen(l10n);
    return DiscardChangesGuard(
      dirty:
          _exactOnly != widget.exactOnly ||
          _offersToKeep && _keepsRemark ||
          _isIncomplete && !_startedIncomplete ||
          !listEquals(figures, _initialFigures),
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.isExisting
                ? l10n.explainLineEditTitle
                : l10n.explainLineTitle,
          ),
          actions: [
            AppBarTextAction(
              key: const ValueKey('explain-line-save'),
              label: l10n.commonSave,
              icon: Icons.check,
              onPressed: _save,
            ),
          ],
        ),
        body: ListView(
          controller: _scroll,
          padding: const EdgeInsets.all(AppSpacing.md),
          // An error is scrolled to by its key, and a lazily built list has no
          // element for a child far outside the viewport. Enough to keep the
          // whole form built; an infinite extent breaks semantics.
          scrollCacheExtent: const ScrollCacheExtent.pixels(4000),
          children: [
            Text(
              widget.line.trim(),
              key: const ValueKey('explain-line-text'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              widget.guess.isEmpty
                  ? l10n.explainLineHelp
                  : widget.isCorrection
                  ? l10n.explainLineCorrectHelp
                  : widget.isSaved
                  ? l10n.explainLineLessonHelp
                  : l10n.explainLineGuessHelp,
              style: theme.textTheme.bodyMedium,
            ),
            if (customFiguresShown(context)) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.explainLineOwnFigures,
                key: const ValueKey('explain-line-own-figures'),
                style: theme.textTheme.bodyMedium,
              ),
            ],
            if (leftOpen.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.explainLineLeftOpen(
                  leftOpen.join(l10n.commonListSeparator),
                ),
                key: const ValueKey('explain-line-left-open'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            if (_figuresError case final error?)
              Padding(
                key: _figuresErrorKey,
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    key: const ValueKey('explain-line-error'),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              ),
            _forForm(
              FigureListEditor(
                drafts: _drafts,
                pendingMoveTextController: _pendingMoveText,
                figureEntryController: _figureEntry,
                taxonomy: _figureTaxonomy,
                requireStatedParams: true,
                mixer: widget.mixer,
                formationShape: widget.formationShape,
                moveParamDefaults: widget.moveParamDefaults,
                phraseStructure: PhraseStructure.standard,
                // A line is a part of a dance: phrase labels and the beat total
                // belong to whole ones only (#1830).
                showPhraseStructure: false,
                allowCustom: false,
                // A lesson doesn't keep it ([figureOfLesson]).
                allowProgression: false,
                dialect: widget.dialect,
                onChanged: _changed,
                onAdd: () => _changed(() => _drafts.add(FigureDraft())),
                // A side has none of its own.
                onAddMeanwhile: widget.isSide
                    ? null
                    : () => _addGroup(
                        FigureDraft(
                          meanwhileSides: [FigureDraft(), FigureDraft()],
                        )..params['beats'] = 0,
                      ),
                onAddModifier: () => _addGroup(
                  FigureDraft(modifierFigures: [FigureDraft(), FigureDraft()])
                    ..params['beats'] = 0,
                ),
                onAddSequence: () => _addGroup(
                  FigureDraft(sequenceFigures: [FigureDraft(), FigureDraft()]),
                ),
                onDelete: (draft) => _changed(() => _drafts.remove(draft)),
                onDuplicate: (draft) => _changed(
                  () =>
                      _drafts.insert(_drafts.indexOf(draft) + 1, draft.clone()),
                ),
                onReorder: (from, to) =>
                    _changed(() => _drafts.insert(to, _drafts.removeAt(from))),
              ),
            ),
            if (_count case final count?
                when figures.isNotEmpty && !_isIncomplete && beats != count)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.explainLineCountDiffers(count, beats),
                    key: const ValueKey('explain-line-count'),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            CheckboxListTile(
              key: const ValueKey('explain-line-exact-only'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(l10n.wordingLessonOnlyThisLine),
              subtitle: Text(l10n.explainLineOnlyThisLineHelp),
              value: _exactOnly,
              onChanged: (value) => setState(() => _exactOnly = value ?? false),
            ),
            if (_offersToKeep)
              CheckboxListTile(
                key: const ValueKey('explain-line-keep-remarks'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(l10n.explainLineKeepRemarks),
                subtitle: Text(l10n.explainLineKeepRemarksHelp),
                value: _keepsRemark,
                onChanged: (value) => _setKeepsRemark(value ?? false),
              ),
            if (figures.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              NoticeCard(
                key: const ValueKey('explain-line-learned'),
                kind: NoticeKind.info,
                icon: Icons.lightbulb_outline,
                child: Text(
                  changing.isEmpty
                      ? l10n.explainLineLearnsLine
                      : l10n.explainLineLearnsPattern(
                          changing
                              .map(
                                (piece) =>
                                    l10n.explainLineWord(_shown(piece.words)),
                              )
                              .toSet()
                              .join(l10n.commonListSeparator),
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
