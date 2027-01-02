import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/compendium_core.dart'
    as core
    show ecdFormationFromContra, offeredFormationShapes;
import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter/widgets.dart';

import '../../data/editor_draft_shutdown_scope.dart';
import '../../data/display_defaults.dart';
import '../../data/validation_issue_labels.dart'
    show incompleteFigureValidationCode, otherFormFiguresValidationCode;
import '../../diagnostics/error_log.dart';
import '../../editor/draft_save_health.dart';
import '../../editor/draft_text.dart';
import '../../editor/editor_draft_codec.dart';
import '../../editor/editor_snapshot.dart';
import '../../editor/editor_undo_stack.dart';
import '../../editor/figure_draft.dart';
import '../../editor/figure_entry_controller.dart';
import '../../editor/line_reading.dart';
import '../../editor/pending_move_text_controller.dart';
import '../../editor/user_figure_draft.dart';
import '../../widgets/lingo_text_editing_controller.dart';
import 'choice_option.dart';
import 'link_draft.dart';
import 'source_citation_draft.dart';

export 'choice_option.dart' show AddChoiceResult;

/// Owns the dance editor's mutable working draft, its bounded [EditorUndoStack],
/// and the debounced undo/autosave machinery.
///
/// This is a plain [ChangeNotifier] with no dependency on the widget tree
/// (no [BuildContext]), so it can be unit-tested directly: construct it with a
/// set of repositories, [load] a dance (or `null` for a new dance), then drive
/// edits through its mutation methods and assert on [canUndo]/[buildDance]/etc.
///
/// Behavioural note: every public mutation method performs its edit, updates
/// the undo stack + autosave timers, and emits a single change notification —
/// mirroring the original screen's `setState` + `_pushUndoNow`/`_scheduleUndoPush`
/// + `_scheduleAutosave` chokepoints exactly.
class DanceEditorController extends ChangeNotifier {
  DanceEditorController({
    required CompendiumRepositories repositories,
    required this.danceId,
    required DialectsByForm dialects,
    this.initialTitle,
    this._debounce = const Duration(milliseconds: 500),
  }) : _repos = repositories,
       _dialects = dialects,
       // A new dance starts as contra until [load] reads its form.
       _activeDialect = dialects.forForm(DanceForm.contra),
       titleController = TextEditingController(),
       hookController = _lingo(dialects),
       notesController = _lingo(dialects),
       walkthroughController = _lingo(dialects),
       phraseController = _lingo(dialects),
       formationDetailController = _lingo(dialects),
       meterController = _lingo(dialects),
       musicalKeyController = _lingo(dialects),
       alternateTitlesController = TextEditingController(),
       barnesReferenceController = TextEditingController(),
       tempoController = TextEditingController(),
       finishingOrderController = TextEditingController(),
       beatsPerBarController = TextEditingController(),
       repeatOrderTextController = _lingo(dialects),
       newPartnerTextController = _lingo(dialects),
       tuneController = _lingo(dialects),
       _draftKey = danceId == null
           ? danceEditorDraftKey('$kNewDanceDraftIdPrefix${uuidV4()}')
           : danceEditorDraftKey(danceId) {
    pendingMoveText.addListener(_notify);
    _openDraftKeys.add(_draftKey);
  }

  static LingoTextEditingController _lingo(DialectsByForm dialects) =>
      LingoTextEditingController(dialect: dialects.forForm(DanceForm.contra));

  final CompendiumRepositories _repos;

  /// How long an edit must sit idle before the undo snapshot is pushed and the
  /// autosave draft is written. Tests inject a short one.
  final Duration _debounce;
  final String? danceId;

  /// The dialect of every dance form. The editor shows the dance in its own
  /// form's ([_activeDialect]), and follows the form when it changes
  /// (ADR-006 §9.1, point 1).
  DialectsByForm _dialects;

  /// The dialect of the dance's form, which the text on screen is in.
  Dialect _activeDialect;

  /// The dialect of the dance's form, which the text on screen is in.
  Dialect get dialect => _activeDialect;

  /// A title to seed a **new** dance's title field with (issue #881's
  /// "create a dance from this" program-slot action). Ignored when
  /// [danceId] is non-null (editing an existing dance never reseeds its
  /// title). Applied in [load]'s new-dance branch, in the same position as
  /// the figures-template seed. A seeded dance is the slot's own, so [load]
  /// offers it no other new dance's draft to restore (AUTH-10).
  final String? initialTitle;

  /// Renders canonical stored note text back into the active dialect for
  /// editing. Only [FigureRenderer.renderFreeText] (roles-only, case-preserving)
  /// is used, so the taxonomy is irrelevant here — any instance works.
  static final FigureRenderer _noteRenderer = FigureRenderer(
    shippedTaxonomies.anyForm,
  );

  /// Renders a canonical stored figure note into the active dialect so the
  /// editor shows the caller's own terms rather than canonical role tokens.
  /// Inverse of [_canonicalizeNote].
  ///
  /// Deliberately NOT applied to `hook`/`callingNotes`/`walkthrough`: those are
  /// stored exactly as typed (see [_canonicalizeNote] for why).
  String _renderNote(String stored) =>
      _noteRenderer.renderFreeText(stored, _activeDialect);

  /// Routes a typed figure note through the canonicalization chokepoint before
  /// persistence, so notes stay dialect-agnostic and re-render under each
  /// reader's active dialect. Inverse of [_renderNote]. Trims first.
  ///
  /// Notes are canonicalized because they carry modifiers and clarifiers for
  /// the figure text beside them, and that language must stay consistent with
  /// the figure — importers already store note text canonically via
  /// `scrubFigureText`.
  ///
  /// The dance-level prose fields deliberately do NOT go through here. Role
  /// canonicalization is a word-boundary substitution over an always-on synonym
  /// set that includes ordinary English and proper nouns (`man`, `men`, `lady`,
  /// `ladies`, `lark(s)`, `robin(s)`, …), so in long-form prose it corrupts
  /// dance titles, tune names and people's names — "Lady of the Lake" becomes
  /// "role2 of the Lake" and re-renders as "robin of the Lake". Free prose is
  /// therefore stored verbatim (issue #613).
  String _canonicalizeNote(String typed) =>
      canonicalizeText(typed.trim(), _activeDialect);

  /// Renders every [FigureDraft.note] (and custom figures' `params['text']`,
  /// and groups' [FigureDraft.containerTitle]) in [drafts] (recursing into structural
  /// container children) from canonical storage into the active
  /// dialect via [_renderNote], so `draft.note` holds active-dialect text while
  /// being edited. Called once, right after each site that seeds `figureDrafts`
  /// via [FigureDraft.fromFigure] (issue #715 — figure notes were previously
  /// outside the canonicalization chokepoint entirely).
  void _renderDraftTextRecursively(Iterable<FigureDraft> drafts) =>
      convertDraftText(drafts, _renderNote);

  /// [drafts] with their note, custom-figure text and group title rewritten from [from]
  /// into [to], the same text [_renderDraftTextRecursively] renders and Save
  /// canonicalizes (AUTH-17). Canonicalizing against the dialect the text was
  /// written in, rather than the one active at Save, is what keeps a custom
  /// dialect's role words from being stored literally.
  static List<FigureDraftSnapshot> _convertDraftText(
    List<FigureDraftSnapshot> drafts, {
    required Dialect from,
    required Dialect to,
  }) {
    final converted = [for (final d in drafts) d.toDraft()];
    convertDraftText(
      converted,
      (text) => _noteRenderer.renderFreeText(canonicalizeText(text, from), to),
    );
    return [for (final d in converted) FigureDraftSnapshot.fromDraft(d)];
  }

  /// Whether text written in [a] reads the same in [b]: the conversion reads
  /// only role terms.
  static bool _sameRoles(Dialect a, Dialect b) => mapEquals(a.roles, b.roles);

  /// The figure drafts [s] holds, with their text in the active dialect.
  /// Text written in the active dialect's own role terms is kept as typed.
  List<FigureDraft> _draftsInActiveDialect(EditorSnapshot s) {
    final from = s.textDialect;
    final snapshots = from == null || _sameRoles(from, _activeDialect)
        ? s.figureDrafts
        : _convertDraftText(s.figureDrafts, from: from, to: _activeDialect);
    return [for (final d in snapshots) d.toDraft()];
  }

  bool _disposed = false;

  // ---- Prose text controllers: lingo-styled, except the plain ones whose
  // docs say so (the title, other titles and the Barnes reference) ----

  /// The dance's title, a plain field: a title names the dance, so a word
  /// the dialect discourages in it is part of a name, not the caller's own
  /// wording, and is neither struck nor hinted (decision sheet question 65;
  /// pre-release audit finding GAPE-04). Every display shows it as typed.
  final TextEditingController titleController;

  /// Focus node for the title field, so the screen can request focus on a new
  /// dance once the form has built (the field's own `autofocus` loses to the
  /// screen's shortcut `Focus(autofocus: true)`, which claims focus on the
  /// spinner frame).
  final FocusNode titleFocusNode = FocusNode(debugLabel: 'dance-title');

  /// The phrase-structure field's focus. An English dance's named structure
  /// hides the field, but not while the caller is typing in it, so a
  /// structure that becomes named mid-entry (`A:2*8*2`, before `+ B:…`) can
  /// still be finished; leaving the field then hides it.
  late final FocusNode phraseFocusNode = FocusNode(debugLabel: 'dance-phrase')
    ..addListener(_notify);
  final LingoTextEditingController hookController;
  final LingoTextEditingController notesController;

  /// Editor for the free-form [Dance.walkthrough] (issue #370); a taller,
  /// dedicated field distinct from the short [notesController] (calling notes).
  final LingoTextEditingController walkthroughController;
  final LingoTextEditingController phraseController;
  final LingoTextEditingController formationDetailController;

  /// Editors for the tune's written meter and key ([Dance.meter],
  /// [Dance.musicalKey]): free text, ADR-006 §12.1 F3.
  final LingoTextEditingController meterController;
  final LingoTextEditingController musicalKeyController;

  /// Editor for the dance's other titles ([Dance.alternateTitles]), one per
  /// line; saving drops blank lines and repeats ([normalizeAlternateTitles]).
  /// A plain field, as the title is (decision sheet question 65).
  final TextEditingController alternateTitlesController;

  /// Editor for where the tune is printed in the Barnes books
  /// ([Dance.barnesReference]), free text kept and shown as typed. A plain
  /// field, not a terminology one: it names a tune's printing, so a word the
  /// dialect discourages in it ("Gypsy", "Ladies") is part of a name, not
  /// the user's own wording (the maintainer's ruling, 2026-11-28).
  final TextEditingController barnesReferenceController;

  /// Editor for an English dance's tempo in beats per minute
  /// ([Dance.tempo]). The field takes digits only and its validator asks
  /// for [kMinDanceTempo] to [kMaxDanceTempo]; empty means not stated. It is
  /// shown for [DanceForm.ecd] only, and [Dance] drops the value for any
  /// other form, so the text the draft keeps returns if the form is switched
  /// back before saving.
  final TextEditingController tempoController;

  /// The order an English set's couples finish in, as typed
  /// ([core.EcdFormationFields.permutation]). Save refuses one
  /// [core.isEcdPermutation] does not read.
  final TextEditingController finishingOrderController;

  /// Editor for the beats a bar an English dance is counted in, as its
  /// source states it ([Dance.beatsPerBar], the Counted in field, #2970).
  /// The field takes digits only and its validator asks for 1 to
  /// [ecdMaxBeatsPerBar]; empty means the bars are counted by the Meter. Shown
  /// for [DanceForm.ecd] only, as the tempo is. A value in range outranks the
  /// Meter in counting the bars ([statedBeatsPerBar]), and an edit to it sets
  /// the phrases' beats to the bar as a Meter edit does
  /// ([onBeatsPerBarChanged]).
  final TextEditingController beatsPerBarController;

  /// Editors for what `other` means for a square's repeat order and new
  /// partner ([Dance.repeatOrderText], [Dance.newPartnerText]). Kept as typed
  /// whatever the dropdown holds; only `other` saves them.
  final LingoTextEditingController repeatOrderTextController;
  final LingoTextEditingController newPartnerTextController;
  final LingoTextEditingController tuneController;

  /// The user's Move defaults (DD.3), by move id, which a typed line's rows
  /// take for what it leaves unstated, as picking a move takes them (AUTH-7).
  /// The screen sets them once it has read them; empty until then.
  Map<String, Map<String, Object?>> moveParamDefaults = const {};

  /// Custom text/number field editors, keyed by field id. Text fields get lingo
  /// styling; number fields carry the same controller type but never match a
  /// discouraged/role term, so they render as plain text.
  final Map<String, LingoTextEditingController> customTextControllers = {};

  /// Every lingo-styled prose controller, including the per-custom-field ones,
  /// so a dialect change can restyle them all in one pass.
  Iterable<LingoTextEditingController> get _proseLingoControllers => [
    hookController,
    notesController,
    walkthroughController,
    phraseController,
    formationDetailController,
    meterController,
    musicalKeyController,
    repeatOrderTextController,
    newPartnerTextController,
    tuneController,
    ...customTextControllers.values,
  ];

  // ---- Enum / scalar draft fields ----
  DanceForm _form = DanceForm.contra;
  FormationShape _formationShape = FormationShape.dupleImproper;

  /// What the draft's formation was given beyond [_formationShape], as
  /// [Formation.fieldsJson]: the stored dance's, or the More about the set
  /// panel's. [_draftFormation] is what they come to beside the checkbox, the
  /// detail and the finishing order as they now stand.
  String? _formationFields;
  Progression _progression = Progression.single;
  DanceStatus _status = DanceStatus.active;
  DifficultyLevel? _level;
  List<DifficultyLevel> _difficultyLevels = DifficultyLevel.shipped;
  bool _mixedLevel = false;
  bool _mixer = false;
  SquareKind _squareKind = SquareKind.main;
  SquareRepeatOrder _repeatOrder = SquareRepeatOrder.unstated;
  SquareNewPartner _newPartner = SquareNewPartner.unstated;
  bool _singing = false;
  bool? _freeForm;
  int? _rating;
  PartialDate? _composedOn;
  PartialDate? _revisedOn;
  bool _improper = false;
  PartialDate? _interpretedOn;

  DanceForm get form => _form;

  /// The taxonomy this dance's figures are entered and checked with: its
  /// form's (ADR-006 §12.1, F6). It follows a change of form at once.
  Taxonomy get taxonomy => shippedTaxonomies.forForm(_form);

  /// The taxonomy this dance's figures are shown, edited and checked with,
  /// one by one: [taxonomy] with the figures of the form it borrows from
  /// laid under it, so a borrowed figure keeps its home form's parameters,
  /// defaults and checks (ADR-010 §4.2). Text is read with [taxonomy]
  /// first, then a line it leaves unrecognized with the form it borrows
  /// from (§4.4); the rows a typed line gives are built with this one.
  Taxonomy get figureTaxonomy => shippedCounterparts.figureTaxonomy(_form);

  /// The shapes the formation field offers: the dance form's own
  /// ([offeredFormationShapes]), plus the dance's current shape when that is
  /// not one of them, such as an ECD dance imported with a contra shape, so
  /// the field still shows it and saving keeps it.
  List<FormationShape> get offeredFormationShapes {
    final offered = core.offeredFormationShapes(_form);
    final chosen = formationChoice;
    return offered.contains(chosen) ? offered : [chosen, ...offered];
  }

  /// The draft's shape, as a save would store it.
  FormationShape get formationShape => _draftFormation.shape;

  /// What the Formation field shows: [formationShape], except that an English
  /// set of trios or single dancers shows the set it is
  /// ([core.EcdFormationFields.namedShape]) rather than "Other".
  FormationShape get formationChoice {
    final formation = _draftFormation;
    return formation.fieldsJson == null || !offersSetFields
        ? formation.shape
        : formation.fields.namedShape;
  }

  /// Whether the editor shows the More about the set panel: for an English
  /// dance (ADR-009), unless it still has a shape English does not offer or
  /// fields only a newer build can read. The panel can show neither, and
  /// setting a field would lose it.
  bool get offersSetFields =>
      _form == DanceForm.ecd &&
      ecdFormationShapes.contains(_formationShape) &&
      (_formationFields == null ||
          EcdFormationFields.tryDecode(_formationFields) != null);

  /// What the draft's formation states, field by field.
  EcdFormationFields get setFields => _draftFormation.fields;

  /// The draft's formation: the shape, the checkbox and the detail as they
  /// stand, with what an English one states beyond them.
  ///
  /// The checkbox and the detail's Becket words are read here rather than
  /// written into [_formationFields], so turning the checkbox off and on, or
  /// passing through "Beck" on the way to "Becket", loses nothing.
  Formation get draftFormation => _draftFormation;

  Formation get _draftFormation {
    final detail = _formationDetailOrNull;
    final plain = Formation(
      _formationShape,
      detail: detail,
      // A form without the checkbox stores proper: `Dance` clears the flag
      // for it anyway, and the draft keeps it, so switching back restores it.
      improper: offersImproper && _improper,
    );
    if (_form != DanceForm.ecd) return plain;
    final typedOrder = finishingOrderController.text.trim();
    final order = isEcdPermutation(typedOrder) ? typedOrder : '';
    final given = EcdFormationFields.tryDecode(_formationFields);
    if (!offersSetFields || (given == null && order.isEmpty)) {
      // Fields only a newer build can read stay while what they were stored
      // beside does.
      final was = _original?.formation;
      return _formationFields != null && was?.fieldsJson == _formationFields
          ? plain.keepingFieldsOf(was!)
          : plain;
    }
    // Fields for another shape, such as before a change of form, are ignored.
    final base = given != null && given.derivedShape == _formationShape
        ? given.withImproper(_improper).withBecketOf(detail)
        : EcdFormationFields.ofFormation(plain);
    final fields = base.copyWith(permutation: order);
    return Formation(
      fields.derivedShape,
      detail: detail,
      improper: fields.improper,
      fieldsJson: fields.encode(),
    ).normalizedEcd();
  }

  Progression get progression => _progression;
  DanceStatus get status => _status;
  DifficultyLevel? get level => _level;
  List<DifficultyLevel> get difficultyLevels =>
      List.unmodifiable(_difficultyLevels);
  bool get mixedLevel => _mixedLevel;
  bool get mixer => _mixer;

  /// The square fields (ADR-007 §8.1). Kept whatever the form, as the dance
  /// keeps them, so changing the form and back loses nothing.
  SquareKind get squareKind => _squareKind;
  SquareRepeatOrder get repeatOrder => _repeatOrder;
  SquareNewPartner get newPartner => _newPartner;
  bool get singing => _singing;

  /// Whether the dance is free-form patter (ADR-007 §8.1), as
  /// [Dance.isFreeForm] reads it: a square whose toggle is on, or left to its
  /// kind and patter. Its figures then have no phrase labels, no phrase
  /// checks and no phrase limit on a sequence, and the phrase structure is
  /// kept but not shown.
  bool get isFreeForm =>
      _form == DanceForm.square &&
      (_freeForm ?? _squareKind == SquareKind.patter);

  /// What [setFreeForm] has set, or `null` while the toggle follows the kind.
  bool? get freeForm => _freeForm;
  int? get rating => _rating;
  PartialDate? get composedOn => _composedOn;
  PartialDate? get revisedOn => _revisedOn;

  /// Whether the dance starts improper ([Formation.improper]). Offered, and
  /// saved, only for a form that records it apart from its shape
  /// ([formHasImproperFlag]): ECD (ADR-006 §12.1, F2).
  bool get improper => _improper;

  /// Whether this dance's form records proper or improper as a flag of its own,
  /// which the editor shows as the Starts improper chip.
  bool get offersImproper => formHasImproperFlag(_form);

  /// When the dance was interpreted ([Dance.interpretedOn]).
  PartialDate? get interpretedOn => _interpretedOn;

  /// Keys for the Composed and Interpreted in fields, which move between
  /// More details and the top of the form when the form changes
  /// ([showsCreditsUpFront]): a global key carries a half-entered date (a
  /// month picked before its year) across the move instead of losing it.
  final GlobalKey composedOnFieldKey = GlobalKey(debugLabel: 'composed-on');
  final GlobalKey interpretedOnFieldKey = GlobalKey(
    debugLabel: 'interpreted-on',
  );

  /// Keys for the Authors and Interpreted by pickers, so a picker keeps its
  /// state (an open list's link to it, its focus) when an English dance's
  /// credit line flips between names beside the year and names above it (a
  /// text size change), or moves when the form changes.
  final GlobalKey authorsPickerKey = GlobalKey(debugLabel: 'authors-picker');
  final GlobalKey interpretersPickerKey = GlobalKey(
    debugLabel: 'interpreters-picker',
  );

  /// Whether the interpretation credits (Interpreted by, Interpreted in) and
  /// the Composed date are shown up front, beside the authors, rather than
  /// in More details: for ECD, where most dances credit both an original and
  /// an interpreter (ADR-006 §9.2, point 7).
  bool get showsCreditsUpFront => _form == DanceForm.ecd;

  /// Whether the editor shows a square's own fields (ADR-007 §8.1), up
  /// front: for a square dance only. Other forms do not show them, though
  /// the dance keeps them whatever its form.
  bool get showsSquareFieldsUpFront => _form == DanceForm.square;

  // ---- Multi-value draft lists ----
  final List<String> authorIds = [];

  /// Ordered ids of the people who interpreted the dance
  /// ([Dance.interpreterIds]), from the same people list as [authorIds].
  final List<String> interpreterIds = [];
  final List<String> tagIds = [];
  final Map<String, Tag> stagedTags = {};
  final List<String> tunes = [];
  final List<LinkDraft> links = [];

  /// Ordered per-dance source citations (mutable drafts; mirrors [links]).
  final List<SourceCitationDraft> sourceCitations = [];

  final Map<String, Object?> customValues = {};

  final List<FigureDraft> figureDrafts = [];

  /// Whether the dance this editor opened held a transcription that could not
  /// be decoded (#1347).
  bool _loadedUnreadableFigures = false;

  /// Whether the dance this editor opened held a tune list that could not be
  /// decoded (#1347).
  bool _loadedUnreadableTunes = false;

  /// Whether a save must leave the stored tune list untouched — true while the
  /// editor opened an undecodable one and the user has typed no tune of their
  /// own. Same reasoning as [_preserveStoredFigures], and keyed on the content
  /// rather than on any placeholder for the same reason.
  bool get _preserveStoredTunes => _loadedUnreadableTunes && tunes.isEmpty;

  /// Whether this editor opened a dance whose stored figures could not be
  /// decoded, for the notice the form shows above the figure list (#1347).
  bool get openedWithUnreadableFigures => _loadedUnreadableFigures;

  /// Whether this editor opened a dance whose stored tunes could not be
  /// decoded.
  bool get openedWithUnreadableTunes => _loadedUnreadableTunes;

  /// Whether a save must leave the stored transcription **untouched**.
  ///
  /// True exactly when the editor opened an undecodable transcription and the
  /// user has not authored figures of their own. In that state the figure list
  /// on screen is empty because nothing could be read, not because the dance
  /// has no figures — so writing it back would replace the user's stored
  /// transcription with nothing, on a save they made to change a title or a
  /// tag. Passing `figures: null` to `copyWith` carries the original
  /// [FigureSource] through whole instead.
  ///
  /// Once the user authors a figure they have written a transcription and
  /// replacing the old one is the correct, intended outcome.
  ///
  /// Keyed on [_figures], **not** on `figureDrafts`. Pressing "Add figure"
  /// appends a placeholder draft whose `toFigure()` still returns null, so
  /// `figureDrafts` becomes non-empty while nothing has been authored yet. A
  /// condition on the draft list therefore stopped preserving the stored bytes
  /// the instant the button was pressed, and a subsequent save of an unrelated
  /// field wrote an empty transcription over them — the exact loss this guard
  /// exists to prevent, defeated by a placeholder.
  bool get _preserveStoredFigures =>
      _loadedUnreadableFigures && _figures.isEmpty;

  /// The figures the draft builds: every row's, with each compound
  /// placeholder expanded (#709). Read by the warnings and by [buildDance], so
  /// no placeholder reaches stored dance data.
  ///
  /// Each use of one of the user's own figures (#1023) is re-rendered from
  /// the figure as it is now, so the dance stores its current wording as the
  /// line every build shows.
  List<Figure> get _figures => refreshUserFigureUses(
    [
      for (final draft in figureDrafts)
        ...draft.toFigures(
          resolveCompound: resolveCompound,
          canonicalizeNote: _canonicalizeNote,
        ),
    ],
    _userFigureCatalog,
    deleted: _deletedUserFigureIds,
  );

  /// The figures the draft would save now, compound placeholders expanded.
  List<Figure> get builtFigures => _figures;

  // ---- The user's own compound figures (#709) ----

  StreamSubscription<List<UserGlossaryEntry>>? _glossarySubscription;

  /// Every compound the user has that this build can expand, by entry id.
  Map<String, ({UserGlossaryEntry entry, CompoundDefinition definition})>
  _compounds = const {};

  /// The user's own figures (#1023), live: what a row's use renders from.
  UserFigureCatalog _userFigureCatalog = UserFigureCatalog.empty;

  /// The user's own figures a row can be turned into: those that decode and
  /// are for this dance's form (#1023, maintainer decision 8), by name.
  List<UserGlossaryEntry> get userFigureEntries => [
    for (final view in _userFigureCatalog.figures)
      if (view.definition?.form == _form.name) ?_userFigureEntries[view.id],
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  Map<String, UserGlossaryEntry> _userFigureEntries = const {};

  /// The user's figures deleted, as [refreshCompounds] last read: a use of
  /// one still in the draft is saved as plain text (#1023).
  Set<String> _deletedUserFigureIds = const {};

  /// The compounds a row can be turned into, by name: those for this dance's
  /// form (#1023, maintainer decision 8; a compound naming none is contra).
  /// Empty until [load].
  List<UserGlossaryEntry> get compoundEntries => [
    for (final c in _compounds.values)
      if (c.definition.form == _form.name) c.entry,
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  /// The compound [id] as it is now, or null when it is gone or no longer
  /// decodes. Whether Custom Figures is on is not consulted: a placeholder
  /// already in the draft still expands with it off (#709 decision 4).
  CompoundDefinition? resolveCompound(String id) => _compounds[id]?.definition;

  /// Re-reads the user's compounds, so a dance built next uses each one as it
  /// is in storage now rather than as the last watch event left it. The save
  /// awaits this before [buildDance].
  Future<void> refreshCompounds() async {
    final live = await _repos.userGlossary.listAll();
    final all = await _repos.userGlossary.listAll(includeDeleted: true);
    final liveIds = {for (final entry in live) entry.id};
    _deletedUserFigureIds = {
      for (final entry in all)
        if (entry.kind == UserGlossaryEntryKind.customFigure &&
            !liveIds.contains(entry.id))
          entry.id,
    };
    _setCompounds(live);
  }

  void _setCompounds(List<UserGlossaryEntry> entries) {
    _compounds = {
      for (final entry in entries)
        if (entry.kind == UserGlossaryEntryKind.compound)
          if (decodeCompoundDefinition(entry.payload, shippedTaxonomies.anyForm)
              case final definition?)
            entry.id: (entry: entry, definition: definition),
    };
    _userFigureCatalog = UserFigureCatalog.fromEntries(entries);
    _userFigureEntries = {
      for (final entry in entries)
        if (entry.kind == UserGlossaryEntryKind.customFigure) entry.id: entry,
    };
    _refreshPlaceholderBeats();
  }

  /// Brings each placeholder's beat count up to date with its expansion, for
  /// the phrase labels, the beat total and a fallback. A placeholder that
  /// cannot expand keeps its last count.
  void _refreshPlaceholderBeats() {
    for (final draft in figureDrafts) {
      final compound = draft.compound;
      if (compound == null) continue;
      compound.count(
        expandPlaceholder(compound, resolveCompound),
        shippedTaxonomies.anyForm,
      );
    }
  }

  /// Whether any row is a compound placeholder, so the save must re-read the
  /// user's compounds before building the dance.
  bool get hasCompoundPlaceholders =>
      figureDrafts.any((d) => d.isCompoundPlaceholder);

  /// Whether any row, or any side within one, uses one of the user's own
  /// figures (#1023), so the save must re-read them: one deleted since the
  /// editor last heard is then saved as plain text.
  bool get hasUserFigureUses => _anyUserFigureUse(figureDrafts);

  static bool _anyUserFigureUse(Iterable<FigureDraft> drafts) => drafts.any(
    (d) =>
        isUserFigureDraft(d) ||
        _anyUserFigureUse(d.containerChildren ?? const []),
  );

  void _watchCompounds() {
    _glossarySubscription = _repos.userGlossary.watchAll().listen(
      (entries) {
        if (_disposed) return;
        _setCompounds(entries);
        recomputeWarnings();
        _notify();
      },
      onError: (Object error, StackTrace stackTrace) => logCaughtError(
        error,
        stackTrace,
        source: 'dance_editor_controller.watch.compounds',
      ),
    );
  }

  PhraseStructure _phraseStructure = PhraseStructure.standard;
  PhraseStructure get phraseStructure => _phraseStructure;

  List<ValidationIssue> _warnings = const [];
  List<ValidationIssue> get warnings => _warnings;

  /// Existing custom-field definitions, needed to seed/capture custom values.
  List<CustomFieldDef> fieldDefs = const [];

  /// Whether a non-empty numeric custom field currently contains a value that
  /// cannot be persisted safely.
  bool get hasInvalidCustomFieldNumber => firstInvalidCustomFieldNumber != null;

  /// The first numeric custom field, in the form's order, whose text is not a
  /// number, so its error can name it (#3120, F15); null when there is none.
  CustomFieldDef? get firstInvalidCustomFieldNumber {
    for (final def in fieldDefs) {
      if (def.type != CustomFieldType.number) continue;
      final text = customTextControllers[def.id]?.text.trim() ?? '';
      if (text.isNotEmpty && parseFiniteNumber(text) == null) return def;
    }
    return null;
  }

  /// Whether a related-dance row has been filled in without a dance picked
  /// ([LinkDraft.unresolved]). Save stops on it rather than drop the row
  /// (#3120, F24). Asked of the drafts, not the form, because the row may be
  /// in a part of the form's lazy list that is not built.
  bool get hasUnresolvedRelatedDance => links.any((l) => l.unresolved);

  /// The dance being edited (null for a new dance); kept to preserve figures,
  /// createdAt, provenance, and schema version on save.
  Dance? _original;
  bool get isExistingDance => _original != null;

  /// The dance being edited, or `null` for a new dance. Exposed so the
  /// coordinator can read provenance (e.g. the title for a delete snackbar).
  Dance? get original => _original;

  // ---- Undo / redo ----
  final _undoStack = EditorUndoStack();

  /// `true` while we are restoring a snapshot via [applySnapshot] so that
  /// [pushUndoNow] does not push a spurious extra entry.
  bool _applyingSnapshot = false;

  bool get canUndo => _undoStack.canUndo;
  bool get canRedo => _undoStack.canRedo;

  // ---- Autosave timers ----
  Timer? _undoTimer;
  Timer? _autosaveTimer;

  /// Chains every [_saveDraft] write onto its predecessor so writes to
  /// [draftKey] never run concurrently. [clearDraft] awaits the tail before
  /// removing the draft; because each link only starts once the previous one
  /// has finished, awaiting the *latest* tail transitively waits for *every*
  /// write scheduled so far — not just the most recent one — so an in-flight
  /// autosave (however many are queued) can never complete *after* the
  /// removal and resurrect a just-cleared draft (issue #616).
  Future<void> _saveQueueTail = Future<void>.value();

  /// Bumped by every [clearDraft] call. A save started before the bump skips
  /// its write if it observes a newer generation, so a cleanup that races a
  /// save can never be undone by that save — without permanently disabling
  /// autosave for the rest of the session.
  int _draftGeneration = 0;

  bool _loaded = false;
  bool get loaded => _loaded;

  /// `true` once the user has made an unsaved edit. Drives the unsaved-changes
  /// guard (`PopScope`) so backing out of a dirty editor prompts before
  /// discarding. Reset on a successful save.
  bool _dirty = false;

  /// Whether leaving now would lose work: an unsaved edit, or text typed into a
  /// Move box that leaving the box would apply ([pendingMoveText]), which is in
  /// neither the figure drafts nor the autosave draft.
  bool get dirty => _dirty || pendingMoveText.hasPendingText;

  /// The figure list's way in from the Title field ([FigureEntryController]).
  final figureEntry = FigureEntryController();

  /// The figure list's Move boxes (AUTH-1), so a move name or shorthand typed
  /// into one and not yet applied, or anything typed in one that opened empty,
  /// counts as unsaved ([dirty]) and Save can apply it first.
  final pendingMoveText = PendingMoveTextController();

  /// The settings key this editor autosaves under: the dance's own, or for a
  /// new dance one made for this editor (AUTH-10), so two new dances never
  /// share a draft. Restoring another new dance's draft adopts its key.
  String get draftKey => _draftKey;
  String _draftKey;

  /// The draft keys of the editors open in this process, and of the drafts
  /// they are offering, so a new-dance editor never offers, or discards, a
  /// draft another editor is writing or may take up.
  static final Set<String> _openDraftKeys = {};

  /// A decoded draft snapshot waiting to be restored or discarded.
  /// Set by [load] when a draft exists; cleared by the restore flow.
  EditorSnapshot? _pendingDraft;
  EditorSnapshot? get pendingDraft => _pendingDraft;

  /// The key [pendingDraft] was read from, which [discardPendingDraft]
  /// removes and [applyRestoredDraft] adopts.
  String? _pendingDraftKey;

  /// Whether [pendingDraft] is the draft of a different new dance, left by an
  /// earlier editor, rather than of the dance this editor opened.
  bool get pendingDraftIsAnotherNewDance =>
      _pendingDraftKey != null && _pendingDraftKey != _draftKey;

  /// Whether the dance has been saved since [draft] was edited from it, so
  /// restoring the draft would replace those changes (AUTH-10). False when
  /// that cannot be told: a new dance, or a draft written before drafts
  /// recorded the version they were edited from.
  bool danceChangedSince(EditorSnapshot draft) {
    final base = draft.baseUpdatedAt;
    final current = _original?.updatedAt;
    return base != null && current != null && !base.isAtSameMomentAs(current);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Pushes the new active dialect into every lingo prose controller, and
  /// re-renders the figure notes and custom-figure text into it, so the text
  /// on screen, and what Save canonicalizes, stay in the dialect Save reads
  /// them in (AUTH-17). Undo entries record their own dialect and are
  /// converted when applied.
  void updateDialects(DialectsByForm dialects) {
    _dialects = dialects;
    _showInDialect(_targetDialect);
  }

  /// Fits the sequences in [drafts] to this dance's form. Only an English
  /// dance's or a square's sequence may state a span of its own, with steps
  /// that carry no timing ([formHasSequenceSpan]); in contra a sequence
  /// counts its steps, so a span is dropped and an untimed step takes its
  /// move's default count, as a step picked there would. Undo brings the
  /// span back.
  void _fitSequenceTimingToForm(List<FigureDraft> drafts) {
    if (formHasSequenceSpan(_form)) return;
    for (final draft in drafts) {
      final children = draft.containerChildren;
      if (children == null) continue;
      if (draft.isSequenceGroup) draft.setSequenceSpan(null);
      _fitSequenceTimingToForm(children);
    }
  }

  /// Named phrases are for English dances only (Hudson, 20 November 2026):
  /// in any other form the phrases keep their lengths and lose their names,
  /// so they are labeled A1 A2 B1 B2 again. Undo brings the names back.
  void _fitPhrasesToForm() {
    if (offersNamedPhrases) return;
    final structure = typedPhraseStructure;
    if (structure == null || !structure.isNamed) return;
    phraseController.text = structure.components
        .map((c) => '${c.phraseCount}*${c.bars}*${c.beatsPerBar}')
        .join(' + ');
  }

  /// Shows the dance in its form's dialect, after [_form] changed.
  void _followForm() => _showInDialect(_targetDialect);

  /// Author names by id, so the editor can tell when the dance's
  /// choreographer asked for larks and robins ([dialectForDance]). The screen
  /// keeps it current through [setAuthorNames].
  Map<String, String> _authorNames = const {};

  /// The dialect [form]'s dance titled [title] by the authors [authors] is
  /// shown in: the form's dialect, with lark and robin for the roles when
  /// the dance's choreographer asked for them ([dialectForDance]).
  Dialect _dialectFor(
    DanceForm form, {
    required String title,
    required Iterable<String> authors,
  }) => dialectForDance(
    _dialects.forForm(form),
    title: title,
    authorNames: [
      for (final id in authors)
        if (_authorNames[id] case final String name) name,
    ],
  );

  /// The dialect the dance's figure rows are shown in: [dialect], with each
  /// figure the dance borrows from another form named and worded by that
  /// form's active dialect (ADR-010 §4.7). Display only: what is typed, and
  /// the move box a row is edited in, are read and named with [dialect].
  ///
  /// The blend is computed once per [DialectsByForm] and form
  /// ([DialectsByForm.wordingFor] caches it), so a new set of dialects or a
  /// change of form recomputes it; [dialectForDance] returns its input
  /// unless the dance's choreographer asked for larks and robins.
  Dialect get wordingDialect => dialectForDance(
    _dialects.wordingFor(_form),
    title: titleController.text,
    authorNames: [
      for (final id in authorIds)
        if (_authorNames[id] case final String name) name,
    ],
  );

  /// The dialect the dance as now edited is shown in ([_dialectFor]).
  Dialect get _targetDialect =>
      _dialectFor(_form, title: titleController.text, authors: authorIds);

  /// Replaces the author names [_dialectFor] reads, and shows the dance in
  /// the dialect they call for ([refreshDialect]).
  void setAuthorNames(Map<String, String> names) {
    _authorNames = names;
    refreshDialect();
  }

  /// Shows the dance in the dialect its title and authors now call for: the
  /// form's own, or lark and robin when its choreographer asked for them
  /// ([dialectForDance]). Converts the figure drafts' role words, as a
  /// dialect change does, and notifies when the dialect changed.
  void refreshDialect() {
    final next = _targetDialect;
    if (next == _activeDialect) return;
    _showInDialect(next);
    _notify();
  }

  void _showInDialect(Dialect newDialect) {
    if (identical(newDialect, _activeDialect)) return;
    final previous = _activeDialect;
    _activeDialect = newDialect;
    for (final c in _proseLingoControllers) {
      c.updateDialect(newDialect);
    }
    if (_sameRoles(previous, newDialect) || figureDrafts.isEmpty) return;
    final current = [
      for (final d in figureDrafts) FigureDraftSnapshot.fromDraft(d),
    ];
    final converted = _convertDraftText(
      current,
      from: previous,
      to: newDialect,
    );
    // A row whose text is replaced loses its caret position, so leave the rows
    // alone when no text changes, as for a dance whose notes name no roles.
    if (_sameDraftText(current, converted)) return;
    figureDrafts
      ..clear()
      ..addAll(converted.map((d) => d.toDraft()));
    _notify();
  }

  static bool _sameDraftText(
    List<FigureDraftSnapshot> a,
    List<FigureDraftSnapshot> b,
  ) {
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x.note != y.note ||
          x.params['text'] != y.params['text'] ||
          x.params[forwardAndBackFormationTextParam] !=
              y.params[forwardAndBackFormationTextParam] ||
          x.params[containerTitleKey] != y.params[containerTitleKey]) {
        return false;
      }
      if (!_sameDraftText(
            x.meanwhileSides ?? const [],
            y.meanwhileSides ?? const [],
          ) ||
          !_sameDraftText(
            x.modifierFigures ?? const [],
            y.modifierFigures ?? const [],
          ) ||
          !_sameDraftText(
            x.sequenceFigures ?? const [],
            y.sequenceFigures ?? const [],
          )) {
        return false;
      }
    }
    return true;
  }

  // -------------------------------------------------------------------------
  // Hydration
  // -------------------------------------------------------------------------

  /// Loads the draft state: seeds from [dance] (or new-dance defaults), seeds
  /// custom-field controllers from [fieldDefs], recomputes warnings, detects a
  /// pending autosave draft, and pushes the initial undo entry. Throwing
  /// propagates to the caller, which surfaces the load error.
  Future<void> load({
    required Dance? dance,
    required List<CustomFieldDef> fieldDefs,
  }) async {
    this.fieldDefs = fieldDefs;
    _difficultyLevels = await _repos.difficultyLevels.listAll();
    // The dance still opens when the user's compounds cannot be read, with
    // none offered; a save re-reads them and reports a failure there.
    try {
      await refreshCompounds();
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_editor_controller.load.compounds',
      );
    }
    if (!_disposed) {
      _watchCompounds();
    }

    if (dance != null) {
      _original = dance;
      titleController.text = dance.title;
      hookController.text = dance.hook;
      notesController.text = dance.callingNotes;
      walkthroughController.text = dance.walkthrough;
      phraseController.text = dance.phraseStructure.raw;
      formationDetailController.text = dance.formation.detail ?? '';
      meterController.text = dance.meter;
      musicalKeyController.text = dance.musicalKey;
      alternateTitlesController.text = dance.alternateTitles.join('\n');
      barnesReferenceController.text = dance.barnesReference;
      tempoController.text = dance.tempo?.toString() ?? '';
      beatsPerBarController.text = dance.beatsPerBar?.toString() ?? '';
      repeatOrderTextController.text = dance.repeatOrderText;
      newPartnerTextController.text = dance.newPartnerText;
      _improper = dance.formation.improper;
      _form = dance.form;
      _statedBeatsPerBarSeen = _statedBeatsPerBarApplied;
      _countsLeftInBars = null;
      _stepBars = null;
      _followForm();
      _formationShape = dance.formation.shape;
      // Not fields the formation no longer agrees with, which an older build
      // left behind: they were being ignored, and an edit must not bring
      // back part of them.
      _formationFields = dance.formation.normalizedEcd().fieldsJson;
      finishingOrderController.text =
          EcdFormationFields.tryDecode(_formationFields)?.permutation ?? '';
      _progression = dance.progression;
      _status = dance.status;
      _level = null;
      for (final level in _difficultyLevels) {
        if (level.id == dance.difficultyLevelId) {
          _level = level;
          break;
        }
      }
      _mixedLevel = dance.mixedLevel;
      _mixer = dance.mixer;
      _squareKind = dance.squareKind;
      _repeatOrder = dance.repeatOrder;
      _newPartner = dance.newPartner;
      _singing = dance.singing;
      _freeForm = dance.freeForm;
      _rating = dance.rating;
      _composedOn = dance.composedOn;
      _revisedOn = dance.revisedOn;
      _interpretedOn = dance.interpretedOn;
      authorIds.addAll(dance.authorIds);
      interpreterIds.addAll(dance.interpreterIds);
      tagIds.addAll(dance.tagIds);
      switch (dance.tunesSource) {
        case DecodedTunes(:final tunes):
          this.tunes.addAll(tunes);
        // Nothing can be seeded from a list that could not be decoded.
        // Remembering it is what stops the save below writing the empty draft
        // list over the stored text — see [_preserveStoredTunes].
        case UnreadableTunes():
          _loadedUnreadableTunes = true;
      }
      for (final link in dance.links) {
        links.add(LinkDraft.fromLink(link));
      }
      for (final citation in dance.sourceCitations) {
        sourceCitations.add(SourceCitationDraft.fromCitation(citation));
      }
      for (final value in dance.customFields) {
        customValues[value.fieldId] = value.value;
      }
      switch (dance.figuresSource) {
        case DecodedFigures(:final figures):
          figureDrafts.addAll(figures.map(FigureDraft.fromFigure));
          _fitSequenceTimingToForm(figureDrafts);
        // Nothing can be seeded from a transcription that cannot be decoded.
        // Remembering it here is what stops the save below from writing the
        // empty draft list over the stored bytes — see [_preserveStoredFigures].
        case UnreadableFigures():
          _loadedUnreadableFigures = true;
      }
      _renderDraftTextRecursively(figureDrafts);
    } else {
      // New dance (ROADMAP DD.1): seed the initial metadata from the saved
      // dance-authoring defaults. Each read is independently guarded so a
      // settings failure falls back silently to today's hardcoded default
      // rather than failing the editor load.

      // Seed the title from the program-slot "create a dance from this" flow
      // (issue #881), if one was provided — a starting point the user reviews
      // and can edit, never a guaranteed final value. The draft-restore check
      // below offers a seeded dance no other new dance's draft (AUTH-10).
      final seedTitle = initialTitle;
      if (seedTitle != null && seedTitle.isNotEmpty) {
        titleController.text = seedTitle;
      }
      try {
        _form = resolveNewDanceForm(
          defaultFormStored: await _repos.settings.get(kDefaultDanceFormKey),
          lastUsedStored: await _repos.settings.get(kLastUsedDanceFormKey),
        );
      } catch (_) {
        // diagnostics: silent — DanceForm default read failed; falls back to hardcoded contra.
      }
      _followForm();
      try {
        _formationShape = formationShapeFromStored(
          await _repos.settings.get(kDefaultDanceFormationShapeKey),
        );
      } catch (_) {
        // diagnostics: silent — FormationShape default read failed; falls back to hardcoded dupleImproper.
      }
      // The default shape is chosen from contra's list, so a new dance of
      // another form whose list lacks it starts on that form's first shape
      // (duple minor for ECD) rather than one the form does not use.
      final formShapes = core.offeredFormationShapes(_form);
      if (!formShapes.contains(_formationShape)) {
        _formationShape = formShapes.first;
      }
      try {
        _progression = progressionFromStored(
          await _repos.settings.get(kDefaultDanceProgressionKey),
        );
      } catch (_) {
        // diagnostics: silent — Progression default read failed; falls back to hardcoded single.
      }
      try {
        final raw = dancePhraseStructureRawFromStored(
          await _repos.settings.get(kDefaultDancePhraseStructureKey),
        );
        // Empty ⇒ leave the historical standard 4×16 (blank controller).
        if (raw.isNotEmpty) phraseController.text = raw;
        // A default with named phrases names them in English dances only.
        _fitPhrasesToForm();
      } catch (_) {
        // diagnostics: silent — phrase structure default read failed; falls back to hardcoded standard.
      }
      // Seed the starting figures from the saved template (ROADMAP DD.2).
      // Unset ⇒ the default `stand_still × 8`; a read/decode failure also falls
      // back to that default rather than failing the editor load. This
      // runs BEFORE the draft-restore check + initial undo snapshot below, so
      // the first render shows the template, the initial undo entry captures
      // it, and a restored autosaved draft still overrides it.
      try {
        final template = danceFiguresTemplateFromStored(
          await _repos.settings.get(kDefaultDanceFiguresTemplateKey),
        );
        figureDrafts.addAll(template.map(FigureDraft.fromStartingFigure));
      } catch (_) {
        // diagnostics: silent — figures template read/decode failed; falls back to the default template, as with none saved.
        figureDrafts.addAll(
          defaultNewDanceFigureTemplate().map(FigureDraft.fromStartingFigure),
        );
      }
      _renderDraftTextRecursively(figureDrafts);
    }

    // Seed text controllers for custom text/number fields.
    for (final def in fieldDefs) {
      if (def.type == CustomFieldType.text ||
          def.type == CustomFieldType.number) {
        customTextControllers[def.id] = LingoTextEditingController(
          text: _customFieldText(customValues[def.id]),
          dialect: _activeDialect,
        );
      }
    }

    // A dance or a template can hold an unrecognized figure stored with no
    // count: give it the one its row shows before the total is worked out.
    _seedTextCounts();
    recomputeWarnings();

    // Check for an autosaved draft and stage it for a restore/discard prompt.
    // A new dance's own key is new, so what it can find is a draft another
    // new-dance editor left: offered as that dance, never as this one. A new
    // dance started from a program slot is a particular dance, and offers
    // none.
    final seeded = initialTitle?.isNotEmpty ?? false;
    final candidates = dance != null || danceId != null
        ? [draftKey]
        : seeded || _disposed
        ? const <String>[]
        : [
            for (final key in await _repos.settings.keysWithPrefix(
              kDanceEditorDraftKeyPrefix,
            ))
              if (isNewDanceEditorDraftKey(key) &&
                  !_openDraftKeys.contains(key))
                key,
          ];
    for (final key in candidates) {
      if (_disposed || !await _repos.settings.contains(key)) continue;
      final raw = await _repos.settings.get(key);
      EditorSnapshot? draftSnapshot;
      try {
        draftSnapshot = decodeDraft(raw, levels: _difficultyLevels);
      } catch (_) {
        // diagnostics: silent — corrupt/unrecognised draft version; discard rather than fail the editor load.
        await _repos.settings.remove(key, permanent: true);
      }
      // Another editor may have taken it up during the reads above.
      if (draftSnapshot == null || _disposed) continue;
      if (key != _draftKey && _openDraftKeys.contains(key)) continue;
      // Of several abandoned new dances, offer the most recent; the rest wait
      // for the next new dance. One with no save time is the oldest.
      final pendingSavedAt = _pendingDraft?.savedAt;
      final savedAt = draftSnapshot.savedAt;
      if (_pendingDraft == null ||
          (savedAt != null &&
              (pendingSavedAt == null || savedAt.isAfter(pendingSavedAt)))) {
        _releaseOfferedDraftKey();
        _pendingDraft = draftSnapshot;
        _pendingDraftKey = key;
        _openDraftKeys.add(key);
      }
    }

    // A dance opened English already counts its figures in its bars, so a
    // change to contra and back converts none (*agent's call*, ADR-010 §9
    // step 5: a figure picked while it was contra keeps its contra count).
    _countsInEnglishBars = _form == DanceForm.ecd;
    // Seed the initial undo entry so the user can always undo back to the
    // loaded (or restored-draft) state.
    final loaded = _snapshotForUndo();
    _undoStack.push(loaded);
    // The dance as stored (or a new dance, blank), which undo or redo can
    // return to without leaving anything unsaved (#3120, F31).
    _savedBaseline = encodeDraft(loaded);

    _loaded = true;
    _notify();
  }

  // -------------------------------------------------------------------------
  // Draft restore
  // -------------------------------------------------------------------------

  /// Gives back the key of another new dance's draft this editor offered and
  /// did not take up, so a later editor can offer it again.
  void _releaseOfferedDraftKey() {
    if (_pendingDraftKey case final key? when key != _draftKey) {
      _openDraftKeys.remove(key);
    }
  }

  /// Clears the pending draft marker (called once the restore prompt is shown).
  /// [discardPendingDraft] and [applyRestoredDraft] still act on the draft's
  /// key.
  void clearPendingDraft() {
    _pendingDraft = null;
  }

  /// [draft]'s authors, interpreters and tags as they stand now, for a draft
  /// restored in a later session: each id through the merge aliases to the
  /// person or tag it
  /// became, in the order one merge leaves a stored dance
  /// ([mergedReferenceOrder]), and those no longer live dropped; a tag staged
  /// in the draft stays. Several merges made at different times can come back
  /// in another order than the stored dance's, since `id_aliases` does not
  /// record when each happened. Between the session that saved
  /// the draft and this one, the Authors or Tags manager may have merged or
  /// deleted one, and saving the draft as written would credit a deleted row,
  /// which the dance then hides.
  /// [replaceAuthors] does this for a draft that is open during the merge.
  Future<EditorSnapshot> withLiveReferences(EditorSnapshot draft) async {
    Future<List<String>> live(
      List<String> ids,
      SyncRecordKind kind,
      Future<bool> Function(String id) isLive,
    ) async {
      final survivorOf = <String, String>{};
      for (final id in ids) {
        try {
          final current = await _repos.syncLocal.resolveAlias(
            kind: kind,
            recordId: id,
          );
          if (current != id) survivorOf[id] = current;
        } catch (error, stackTrace) {
          // A cyclic alias: keep the id as written, and let liveness decide.
          logCaughtError(
            error,
            stackTrace,
            source: 'dance_editor_controller.withLiveReferences',
          );
        }
      }
      final out = <String>[];
      for (final id in mergedReferenceOrder(ids, survivorOf)) {
        if (await isLive(id)) out.add(id);
      }
      return out;
    }

    Future<bool> personIsLive(String id) async =>
        await _repos.choreographers.getById(id) != null;
    final authors = await live(
      draft.authorIds,
      SyncRecordKind.choreographer,
      personIsLive,
    );
    // Interpreters come from the same people list, and a merge or delete
    // rewrites their credits as it does an author's.
    final interpreters = await live(
      draft.interpreterIds,
      SyncRecordKind.choreographer,
      personIsLive,
    );
    // A staged tag exists only in the draft until Save creates it.
    final staged = {for (final tag in draft.stagedTags) tag.id};
    final tags = await live(
      draft.tagIds,
      SyncRecordKind.tag,
      (id) async =>
          staged.contains(id) || await _repos.tags.getById(id) != null,
    );
    if (listEquals(authors, draft.authorIds) &&
        listEquals(interpreters, draft.interpreterIds) &&
        listEquals(tags, draft.tagIds)) {
      return draft;
    }
    return draft.copyWith(
      authorIds: authors,
      interpreterIds: interpreters,
      tagIds: tags,
    );
  }

  /// Applies a restored draft snapshot and resets the undo stack so the restored
  /// state IS the initial undo floor (the user cannot "undo the restore").
  ///
  /// Restoring another new dance's draft continues that dance: this editor
  /// autosaves under its key from now on, so the draft is replaced rather
  /// than left behind, and cleared when the dance is saved.
  void applyRestoredDraft(EditorSnapshot draft) {
    if (draft.unconfirmedRollAwayPaths.isNotEmpty) {
      throw StateError('Confirm ambiguous roll aways before restoring');
    }
    if (_pendingDraftKey case final key? when key != _draftKey) {
      _openDraftKeys.remove(_draftKey);
      _draftKey = key;
      _openDraftKeys.add(key);
    }
    _pendingDraftKey = null;
    _applyingSnapshot = true;
    try {
      applySnapshot(draft);
    } finally {
      _applyingSnapshot = false;
    }
    _keepPendingLine(draft.pendingFreeText);
    _undoStack.clear();
    _undoStack.push(_snapshotForUndo());
    // Restored content is unsaved work: guard the back gesture.
    _dirty = true;
    _notify();
  }

  /// Adds [line] at the end of the list as an unrecognized figure, as typed. A
  /// draft from an earlier version can hold one: a line typed into its "Type a
  /// figure" box and not yet added ([EditorSnapshot.pendingFreeText]). There is
  /// no such box now to put it back in, and leaving it out would lose it.
  void _keepPendingLine(String line) {
    final text = line.trim();
    if (text.isEmpty) return;
    figureDrafts.add(
      FigureDraft(
        move: customMove,
        params: {
          ...figureTaxonomy.effectiveParams(Figure(move: customMove)),
          'text': text,
        },
        // Not read, so marked as any line the app could not read (#398).
        customOrigin: CustomOrigin.importGap,
      ),
    );
    recomputeWarnings();
  }

  /// Discards a pending autosave draft from storage.
  Future<void> discardPendingDraft() async {
    final key = _pendingDraftKey ?? draftKey;
    await _repos.settings.remove(key, permanent: true);
    _releaseOfferedDraftKey();
    _pendingDraftKey = null;
  }

  // -------------------------------------------------------------------------
  // Warnings
  // -------------------------------------------------------------------------

  /// Recomputes the non-blocking phrase warnings from the current figures and
  /// phrase-structure text. Invalid phrase structure is surfaced by the field
  /// validator instead, so here it just leaves the last good warnings.
  ///
  /// Rows Save would leave out (AUTH-2) are read from the drafts, not the
  /// figures they build, which no longer hold them, and are listed whatever
  /// the phrase structure.
  ///
  /// Every warning numbers rows as the list shows them ("Figure 2 of 5"). A
  /// phrase warning counts built figures, which leave out those rows and
  /// expand a compound into several, so its position is mapped back to the
  /// row that built the figure.
  void recomputeWarnings() {
    // A free-form dance has no phrase warnings, whatever its hidden phrase
    // text holds: clear them first, so a text that no longer parses cannot
    // leave the last ones on screen.
    if (isFreeForm) _phraseWarnings = const [];
    try {
      _phraseStructure = PhraseStructure.parse(phraseController.text);
      final issues = <ValidationIssue>[];
      final figures = _figures;
      final sections = deriveSections(
        figures,
        _phraseStructure,
        issues: issues,
        checkPhraseFill: _form == DanceForm.square,
        freeForm: isFreeForm,
      );
      for (final (index, figure) in figures.indexed) {
        _flagSequenceSpans(
          figure,
          figures.stepNumber(index),
          sections[index].startBeat,
          issues,
        );
      }
      final rowOfFigure = [
        for (final (row, draft) in figureDrafts.where((d) => !d.isLine).indexed)
          for (final _ in draft.toFigures(resolveCompound: resolveCompound))
            row + 1,
      ];
      _phraseWarnings = [
        for (final issue in issues) _numberedByRow(issue, rowOfFigure),
      ];
    } on FormatException {
      // diagnostics: silent — invalid phrase structure is surfaced by the
      // field validator instead (see the method doc); here it just leaves the
      // last good phrase warnings rather than clearing them.
    }
    _warnings = [
      // Numbered as every other warning numbers a figure: without the
      // headings, comments and diagrams.
      for (final (index, draft) in figureDrafts.where((d) => !d.isLine).indexed)
        if (draft.isIncomplete)
          ValidationIssue(
            severity: ValidationSeverity.warning,
            code: incompleteFigureValidationCode,
            message:
                'figure ${index + 1} is incomplete and is not saved', // i18n-ignore: internal diagnostic, never shown
            data: {'position': index + 1},
          ),
      ..._phraseWarnings,
      ?_otherFormFiguresWarning(),
    ];
  }

  /// Adds a sequence's span issue ([sequenceSpanIssue]) for
  /// [figure], the dance's figure at [position] starting at [startBeat], and
  /// any sequence inside it.
  void _flagSequenceSpans(
    Figure figure,
    int position,
    int startBeat,
    List<ValidationIssue> issues,
  ) {
    if (sequenceSpanIssue(figure, _form) case final issue?) {
      issues.add(
        ValidationIssue(
          severity: issue.severity,
          code: issue.code,
          message: issue.message,
          // Where the sequence starts, so its counts read in the bars of the
          // phrase it falls in.
          data: {...issue.data, 'position': position, 'startBeat': startBeat},
        ),
      );
    }
    if (!figure.isContainer) return;
    final children = figure.subFigures;
    final starts = childStartBeats(figure, startBeat);
    for (var i = 0; i < children.length; i++) {
      _flagSequenceSpans(children[i], position, starts[i], issues);
    }
  }

  /// A warning when the dance holds figures of another form than its own
  /// that the dance cannot take on as borrowed figures (ADR-010 §4.5): they
  /// are kept and shown as they are, edited and checked with their own
  /// form's definition ([figureTaxonomy]).
  ///
  /// In a dance of every form, squares included since they joined borrowing
  /// (ADR-010 §9, "the flip"; an agent's call, recorded on #2903 comment
  /// 7691973473), it counts a figure the dance's own form has a counterpart
  /// for that no twin maps fully ([FigureCounterparts.isShadowed], case 3),
  /// but not a figure a twin maps fully ([FigureCounterparts.fullTwin], case
  /// 2), which saving the dance upgrades to the twin (§4.6), nor a borrowed
  /// figure with no counterpart, whose row carries its form's label instead
  /// ([FigureCounterparts.isLabelledBorrowing], case 4). A square call in a
  /// contra or English dance is no longer a case of its own (§4.5, case 1,
  /// retired), nor a square dance's other figures counted whatever they are.
  ///
  /// Null when every figure is the form's own (a form with no figures of its
  /// own uses contra's), or a custom or structural one, which every form
  /// shares, or a stand still in a square dance, or a labelled borrowing, or
  /// one a twin maps fully.
  ValidationIssue? _otherFormFiguresWarning() {
    final counts = <DanceForm, int>{};
    // The bar a save counts a borrowed figure's length in
    // (`danceBeatsPerBarForTwins`), so a figure the save keeps borrowed (a
    // length no twin can hold in this meter) is reported, as the save does.
    final perBar = danceBeatsPerBar(
      _form,
      _phraseStructure,
      meter: meterController.text.trim(),
      beatsPerBar: beatsPerBar,
    );
    // [sharesSpan]: a step of a sequence that states one span for its steps,
    // which a save leaves with no count when it states none.
    void visit(Figure figure, {bool sharesSpan = false}) {
      if (figure.isContainer) {
        final shares = figure.isSequence && formHasSequenceSpan(_form);
        for (final child in figure.subFigures) {
          visit(child, sharesSpan: shares);
        }
        return;
      }
      // A new meanwhile's sides, and any placeholder rows saved as starting
      // figures, are contra's stand still in every form, which a square takes
      // as its placeholder: [moveFitsForm] lets it be, so a new square dance
      // with them has no warning.
      final move = figure.move;
      if (moveFitsForm(move, _form)) return;
      // Case 4: borrowed, with no counterpart here; its row says so.
      if (shippedCounterparts.isLabelledBorrowing(move, _form)) return;
      // Case 2: a twin maps it fully, so saving the dance upgrades it to the
      // twin (ADR-010 §4.6); it is not reported as kept.
      if (shippedCounterparts.fullTwin(
            figure,
            _form,
            beatsPerBar: perBar,
            keepUnstatedCount: sharesSpan,
          ) !=
          null) {
        return;
      }
      final form = shippedTaxonomies.formOfMoveId(move);
      counts[form] = (counts[form] ?? 0) + 1;
    }

    _figures.forEach(visit);
    if (counts.isEmpty) return null;
    final (form, count) = counts.entries
        .map((e) => (e.key, e.value))
        .reduce((a, b) => b.$2 > a.$2 ? b : a);
    return ValidationIssue(
      severity: ValidationSeverity.warning,
      code: otherFormFiguresValidationCode,
      message:
          '$count figures are ${form.name} figures in a ${_form.name} dance', // i18n-ignore: internal diagnostic, never shown
      data: {'count': count, 'figureForm': form.name, 'danceForm': _form.name},
    );
  }

  /// The phrase warnings from the last phrase structure that parsed.
  List<ValidationIssue> _phraseWarnings = const [];

  /// [issue], with a built figure's 1-based `position` replaced by the row
  /// that built it, from [rowOfFigure]. An issue with no position is kept.
  static ValidationIssue _numberedByRow(
    ValidationIssue issue,
    List<int> rowOfFigure,
  ) {
    final position = issue.data['position'];
    if (position is! int || position < 1 || position > rowOfFigure.length) {
      return issue;
    }
    return ValidationIssue(
      severity: issue.severity,
      code: issue.code,
      message: issue.message,
      data: {...issue.data, 'position': rowOfFigure[position - 1]},
    );
  }

  // -------------------------------------------------------------------------
  // Snapshot capture / apply
  // -------------------------------------------------------------------------

  /// Captures an immutable snapshot of the current editor working state.
  EditorSnapshot captureSnapshot() => EditorSnapshot(
    title: titleController.text,
    hook: hookController.text,
    notes: notesController.text,
    walkthrough: walkthroughController.text,
    phrase: phraseController.text,
    formationDetail: formationDetailController.text,
    meter: meterController.text,
    musicalKey: musicalKeyController.text,
    alternateTitles: alternateTitlesController.text,
    barnesReference: barnesReferenceController.text,
    tempo: tempoController.text,
    beatsPerBar: beatsPerBarController.text,
    squareKind: _squareKind,
    repeatOrder: _repeatOrder,
    repeatOrderText: repeatOrderTextController.text,
    newPartner: _newPartner,
    newPartnerText: newPartnerTextController.text,
    singing: _singing,
    freeForm: _freeForm,
    form: _form,
    formationShape: _formationShape,
    formationFields: _formationFields,
    finishingOrder: finishingOrderController.text,
    improper: _improper,
    progression: _progression,
    status: _status,
    level: _level,
    mixedLevel: _mixedLevel,
    mixer: _mixer,
    rating: _rating,
    composedOn: _composedOn,
    revisedOn: _revisedOn,
    interpretedOn: _interpretedOn,
    authorIds: List.unmodifiable(authorIds),
    interpreterIds: List.unmodifiable(interpreterIds),
    tagIds: List.unmodifiable(tagIds),
    tunes: List.unmodifiable(tunes),
    links: List.unmodifiable(
      links.map(
        (l) => LinkSnapshot(
          id: l.id,
          kind: l.kind,
          url: l.urlController.text,
          label: l.labelController.text,
          targetDanceId: l.targetDanceId,
          transitive: l.transitive,
        ),
      ),
    ),
    sourceCitations: List.unmodifiable(
      sourceCitations.map((c) => c.toCitation()),
    ),
    stagedTags: List.unmodifiable(stagedTags.values),
    // Custom text/number fields are edited via customTextControllers and do
    // not keep customValues in sync — read from the controllers directly so
    // the snapshot captures whatever the user has typed.
    customValues: Map.unmodifiable({
      ...customValues, // boolean / choice values
      for (final def in fieldDefs)
        if ((def.type == CustomFieldType.text ||
                def.type == CustomFieldType.number) &&
            customTextControllers.containsKey(def.id))
          def.id: customTextControllers[def.id]!.text,
    }),
    figureDrafts: List.unmodifiable(
      figureDrafts.map(FigureDraftSnapshot.fromDraft),
    ),
    textDialect: _activeDialect,
    meterBeatsApplied: (beatsPerBar: _statedBeatsPerBarSeen),
  );

  /// Restores working state from [s], resyncing all text controllers.
  ///
  /// Must be called inside an [_applyingSnapshot] guard so [pushUndoNow]
  /// is suppressed during the apply.
  void applySnapshot(EditorSnapshot s) {
    if (s.unconfirmedRollAwayPaths.isNotEmpty) {
      throw StateError('Confirm ambiguous roll aways before applying');
    }
    // Whether these counts are already in English bars: an undo step's own
    // ([_snapshotForUndo]), else, for a restored draft, whether it is English.
    _countsInEnglishBars = _countsInEnglishBarsAt[s] ?? s.form == DanceForm.ecd;
    // The snapshot's dance may be of another form: show it in that form's
    // dialect. Its figure text is converted into that dialect below
    // ([_draftsInActiveDialect]), so the drafts on screen, about to be
    // replaced, are not converted first.
    final formDialect = _dialectFor(
      s.form,
      title: s.title,
      authors: s.authorIds,
    );
    if (formDialect != _activeDialect) {
      _activeDialect = formDialect;
      for (final c in _proseLingoControllers) {
        c.updateDialect(formDialect);
      }
    }
    // Resync text controllers (guarded: don't clobber identical text).
    if (titleController.text != s.title) titleController.text = s.title;
    if (hookController.text != s.hook) hookController.text = s.hook;
    if (notesController.text != s.notes) notesController.text = s.notes;
    if (walkthroughController.text != s.walkthrough) {
      walkthroughController.text = s.walkthrough;
    }
    if (phraseController.text != s.phrase) phraseController.text = s.phrase;
    if (formationDetailController.text != s.formationDetail) {
      formationDetailController.text = s.formationDetail;
    }
    if (meterController.text != s.meter) meterController.text = s.meter;
    if (musicalKeyController.text != s.musicalKey) {
      musicalKeyController.text = s.musicalKey;
    }
    if (alternateTitlesController.text != s.alternateTitles) {
      alternateTitlesController.text = s.alternateTitles;
    }
    if (barnesReferenceController.text != s.barnesReference) {
      barnesReferenceController.text = s.barnesReference;
    }
    if (tempoController.text != s.tempo) tempoController.text = s.tempo;
    if (finishingOrderController.text != s.finishingOrder) {
      finishingOrderController.text = s.finishingOrder;
    }
    if (beatsPerBarController.text != s.beatsPerBar) {
      beatsPerBarController.text = s.beatsPerBar;
    }
    if (repeatOrderTextController.text != s.repeatOrderText) {
      repeatOrderTextController.text = s.repeatOrderText;
    }
    if (newPartnerTextController.text != s.newPartnerText) {
      newPartnerTextController.text = s.newPartnerText;
    }

    // Enum fields.
    _form = s.form;
    // The beats the Meter last gave the phrases come back with the snapshot,
    // so an undo or a restored draft while the dance is another form does
    // not make choosing English again apply an unchanged Meter to phrases
    // set by hand (ADR-006 §9.2 point 8). A draft written before they
    // were recorded applies the Meter as for a dance just opened.
    _statedBeatsPerBarSeen = switch (s.meterBeatsApplied) {
      final known? => known.beatsPerBar,
      null => _statedBeatsPerBarApplied,
    };
    _countsLeftInBars = null;
    _stepBars = null;
    _formationShape = s.formationShape;
    _formationFields = s.formationFields;
    _shownSet = null;
    _improper = s.improper;
    _progression = s.progression;
    _status = s.status;
    _level = s.level;
    _mixedLevel = s.mixedLevel;
    _mixer = s.mixer;
    _squareKind = s.squareKind;
    _repeatOrder = s.repeatOrder;
    _newPartner = s.newPartner;
    _singing = s.singing;
    _freeForm = s.freeForm;
    _rating = s.rating;
    _composedOn = s.composedOn;
    _revisedOn = s.revisedOn;
    _interpretedOn = s.interpretedOn;

    // Multi-value lists.
    authorIds
      ..clear()
      ..addAll(s.authorIds);
    interpreterIds
      ..clear()
      ..addAll(s.interpreterIds);
    tagIds
      ..clear()
      ..addAll(s.tagIds);
    stagedTags
      ..clear()
      ..addEntries(s.stagedTags.map((tag) => MapEntry(tag.id, tag)));
    tunes
      ..clear()
      ..addAll(s.tunes);

    // URL-kind and relatedDance links: dispose old drafts, reconstruct from snapshot.
    for (final l in links) {
      l.dispose();
    }
    links
      ..clear()
      ..addAll(s.links.map(LinkDraft.fromSnapshot));

    // Source citations: dispose old drafts, reconstruct from the snapshot.
    for (final c in sourceCitations) {
      c.dispose();
    }
    sourceCitations
      ..clear()
      ..addAll(s.sourceCitations.map(SourceCitationDraft.fromCitation));

    // Custom values.
    customValues
      ..clear()
      ..addAll(s.customValues);

    // Resync custom text/number controllers.
    for (final def in fieldDefs) {
      if (def.type == CustomFieldType.text ||
          def.type == CustomFieldType.number) {
        final controller = customTextControllers[def.id];
        final newText = _customFieldText(customValues[def.id]);
        if (controller != null && controller.text != newText) {
          controller.text = newText;
        }
      }
    }

    // Figure drafts: recreate from snapshots so FigureDraft identities change
    // and the FigureListEditor rebuilds cleanly.
    figureDrafts
      ..clear()
      ..addAll(_draftsInActiveDialect(s));
    _fitSequenceTimingToForm(figureDrafts);
    // A restored or undone placeholder carries the count it had then; the
    // compound may have changed since (#709).
    _refreshPlaceholderBeats();
    // An older build could autosave a draft with an uncounted custom figure.
    _seedTextCounts();

    recomputeWarnings();
  }

  /// Gives every unrecognized figure with no count the one its row shows
  /// ([FigureDraft.seedTextCount]), for rows that did not come from
  /// [FigureDraft.fromFreeTextFigure].
  void _seedTextCounts() {
    for (final draft in figureDrafts) {
      draft.seedTextCount(figureTaxonomy);
    }
  }

  // -------------------------------------------------------------------------
  // Undo / redo
  // -------------------------------------------------------------------------

  /// Pushes the current editor state onto the undo stack immediately.
  /// No-op while [_applyingSnapshot] is true (prevents undo-of-undo loops)
  /// and before the initial load completes.
  void pushUndoNow() => _pushUndoStep(debounced: false);

  /// [captureSnapshot] for an undo step, with whether its counts are already
  /// in English bars ([_countsInEnglishBarsAt]).
  EditorSnapshot _snapshotForUndo() {
    final snapshot = captureSnapshot();
    _countsInEnglishBarsAt[snapshot] = _countsInEnglishBars;
    return snapshot;
  }

  /// [pushUndoNow], for an edit of its own ([debounced] false) or for typing
  /// that was waiting out the debounce ([debounced] true).
  void _pushUndoStep({required bool debounced}) {
    _undoTimer?.cancel();
    if (!_applyingSnapshot && _loaded) {
      _undoStack.push(_snapshotForUndo());
      _noteFigureBarsStep(debounced: debounced);
    }
  }

  /// Debounces undo pushes for rapid text-field edits (500 ms by default).
  void scheduleUndoPush() {
    if (_applyingSnapshot || !_loaded) return;
    _undoTimer?.cancel();
    _undoTimer = Timer(_debounce, () {
      if (!_disposed && !_applyingSnapshot && _loaded) {
        _undoStack.push(_snapshotForUndo());
        _noteFigureBarsStep(debounced: true);
        _notify(); // Refresh canUndo/canRedo button states.
      }
    });
    _staleFigureBarsChangeOnEdit();
  }

  /// Pushes a text edit still waiting out [scheduleUndoPush]'s debounce, so
  /// an undo or redo made within that window starts from what is on screen.
  /// Cancelling it instead would lose the typing and step back one entry too
  /// far.
  ///
  /// Text still in a Move box is settled first, as leaving the box would, so an
  /// undo takes back the line it enters and a redo can bring it back.
  void _flushPendingUndoPush() {
    pendingMoveText.settle();
    if (!(_undoTimer?.isActive ?? false)) return;
    _pushUndoStep(debounced: true);
    // The cancelled timer would have refreshed canUndo/canRedo, and a redo
    // this push empties returns before its own notify.
    _notify();
  }

  void undo() {
    _flushPendingUndoPush();
    if (!_undoStack.canUndo) return;
    _autosaveTimer?.cancel();
    _undoTimer?.cancel();
    _applyingSnapshot = true;
    try {
      applySnapshot(_undoStack.undo());
    } finally {
      _applyingSnapshot = false;
    }
    _notify();
    _afterHistoryStep();
  }

  void redo() {
    // A pending edit is newer than anything to redo; pushing it clears the
    // redo tail, so the redo does nothing rather than overwrite the typing.
    _flushPendingUndoPush();
    if (!_undoStack.canRedo) return;
    _autosaveTimer?.cancel();
    _undoTimer?.cancel();
    _applyingSnapshot = true;
    try {
      applySnapshot(_undoStack.redo());
    } finally {
      _applyingSnapshot = false;
    }
    _notify();
    _afterHistoryStep();
  }

  /// The draft encoding of the dance as last loaded or saved, which [undo]
  /// and [redo] compare with ([_afterHistoryStep]). Null until [load].
  String? _savedBaseline;

  /// After an undo or redo: back at the dance as stored, nothing is unsaved,
  /// so leaving does not ask to discard and the autosave draft goes (#3120,
  /// F31). Anywhere else, it is an edit like any other. Compared through the
  /// draft encoding, which holds everything a save would write, so any
  /// difference at all keeps the warning.
  void _afterHistoryStep() {
    final baseline = _savedBaseline;
    if (baseline == null || encodeDraft(captureSnapshot()) != baseline) {
      scheduleAutosave();
      return;
    }
    _autosaveTimer?.cancel();
    if (_dirty) {
      _dirty = false;
      _notify();
    }
    unawaited(_writeOrClearDraft());
  }

  /// Writes the autosave draft, or, when there is nothing unsaved, removes the
  /// one an earlier write left, so a later visit is not offered a draft that is
  /// only the stored dance.
  Future<void> _writeOrClearDraft() {
    if (_dirty) return _saveDraft();
    if (!_loaded || _disposed) return Future<void>.value();
    final generation = _draftGeneration;
    final key = draftKey;
    final future = _saveQueueTail.then((_) async {
      if (generation != _draftGeneration) return;
      // Something was edited while this waited its turn: leave the draft
      // for that edit's own write.
      if (_dirty) return;
      try {
        await _repos.settings.remove(key, permanent: true);
      } catch (error, stackTrace) {
        // diagnostics: logged, not shown — the draft left behind is the
        // stored dance, so nothing is lost by it.
        logCaughtErrorTypeOnly(
          error,
          stackTrace,
          source: 'dance_editor_controller._writeOrClearDraft',
        );
      }
    });
    _saveQueueTail = future;
    return future;
  }

  // -------------------------------------------------------------------------
  // Autosave
  // -------------------------------------------------------------------------

  /// Debounces autosave writes (500 ms by default, after the last change).
  void scheduleAutosave() {
    _markDirty();
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(_debounce, _saveDraft);
  }

  /// Writes the draft the autosave debounce is waiting to write, now, for the
  /// app being paused or hidden (PLAT-19). Unlike [prepareShutdownFlush] this
  /// is not final: later edits schedule autosave as usual. A no-op when no
  /// autosave is pending.
  Future<void> flushPendingAutosave() {
    final timer = _autosaveTimer;
    if (timer == null || !timer.isActive) return Future<void>.value();
    timer.cancel();
    return _writeOrClearDraft();
  }

  /// Cancels the pending debounce and queues one immutable final snapshot
  /// synchronously, before shutdown begins awaiting any editor operation.
  EditorDraftShutdownOperation prepareShutdownFlush() {
    _autosaveTimer?.cancel();
    if (!_loaded || _disposed || !_dirty) {
      return () async {};
    }
    final future = _saveDraft(
      preparedSnapshot: captureSnapshot(),
      surfaceErrors: true,
    );
    return () => future;
  }

  /// Flags the editor as having unsaved changes. Called from the shared
  /// [scheduleAutosave] chokepoint (every edit path runs through it) so the
  /// unsaved-changes guard stays in sync.
  void _markDirty() {
    if (!_dirty) {
      _dirty = true;
      _notify();
    }
  }

  final DraftSaveHealth _draftHealth = DraftSaveHealth();

  /// Whether the last autosave write failed, so the editor shows its
  /// "Draft not saved" marker.
  bool get draftSaveFailed => _draftHealth.failed;

  Future<void> _saveDraft({
    EditorSnapshot? preparedSnapshot,
    bool surfaceErrors = false,
  }) {
    if (!_loaded || _disposed) return Future<void>.value();
    final generation = _draftGeneration;
    final captured = preparedSnapshot ?? captureSnapshot();
    // Stamped with the dialect its text is in (AUTH-17), so a restore under
    // another converts it, and with the time and the dance version it was
    // edited from (AUTH-10).
    final snapshot = captured.copyWith(
      textDialect: captured.textDialect ?? _activeDialect,
      savedAt: DateTime.now().toUtc(),
      baseUpdatedAt: _original?.updatedAt,
    );
    final key = draftKey;
    // Chain onto the tail (rather than racing a fresh write) so overlapping
    // autosaves never write concurrently, and so the tail always reflects
    // every write scheduled so far.
    final future = _saveQueueTail.then(
      (_) =>
          _writeDraft(generation, key, snapshot, surfaceErrors: surfaceErrors),
    );
    _saveQueueTail = future;
    return future;
  }

  Future<void> _writeDraft(
    int generation,
    String key,
    EditorSnapshot snapshot, {
    required bool surfaceErrors,
  }) async {
    try {
      // A clearDraft() ran since this save was scheduled — it will (or did)
      // remove the draft itself, so skip the write rather than race it.
      if (generation != _draftGeneration) return;
      await _repos.settings.set(key, encodeDraft(snapshot));
      if (_draftHealth.recordSuccess() && !_disposed) _notify();
    } catch (error, stackTrace) {
      // Logged once per session and shown as a marker, never thrown: it must
      // not stall editing or permanently block later autosaves (FAIL-8).
      if (_draftHealth.claimFirstLog()) {
        logCaughtErrorTypeOnly(
          error,
          stackTrace,
          source: 'dance_editor_controller._writeDraft',
        );
      }
      final changed = _draftHealth.recordFailure();
      if (changed && !_disposed) _notify();
      if (surfaceErrors) Error.throwWithStackTrace(error, stackTrace);
    }
  }

  /// Cancels pending timers and removes the autosave draft from storage.
  ///
  /// Awaits every autosave write scheduled so far (via the chained
  /// [_saveQueueTail]) before removing, so none of them can complete *after*
  /// the removal and resurrect the draft (issue #616).
  Future<void> clearDraft() async {
    _autosaveTimer?.cancel();
    _undoTimer?.cancel();
    _draftGeneration++;
    await _saveQueueTail;
    await _repos.settings.remove(draftKey, permanent: true);
  }

  /// Marks the draft as saved (no unsaved changes) after a successful commit.
  void markSaved() {
    _dirty = false;
  }

  // -------------------------------------------------------------------------
  // Save assembly
  // -------------------------------------------------------------------------

  List<CustomFieldValue> collectCustomFields() {
    final values = <CustomFieldValue>[];
    for (final def in fieldDefs) {
      Object? value;
      switch (def.type) {
        case CustomFieldType.text:
          final text = customTextControllers[def.id]?.text.trim() ?? '';
          if (text.isNotEmpty) value = text;
        case CustomFieldType.number:
          final text = customTextControllers[def.id]?.text.trim() ?? '';
          if (text.isNotEmpty) value = parseFiniteNumber(text);
        case CustomFieldType.boolean:
          // Only persist when the field actually has a value — either loaded
          // from the dance or toggled by the user. Otherwise an untouched
          // switch would write a spurious `false` for every boolean def.
          if (customValues.containsKey(def.id)) {
            value = customValues[def.id] as bool?;
          }
        case CustomFieldType.choice:
          value = customValues[def.id] as String?;
      }
      if (value == null) continue;
      final field = CustomFieldValue(fieldId: def.id, value: value);
      if (field.matchesType(def)) values.add(field);
    }
    return values;
  }

  /// Assembles the [Dance] to persist from the current draft. For an existing
  /// dance this is `original.copyWith(...)`; for a new dance a fresh [Dance]
  /// with a generated id. Caller decides update-vs-create via [isExistingDance].
  Dance buildDance() => _buildDance(forCheck: false);

  /// The dance the choreography check (#1031) reads: what [buildDance] would
  /// save now, built even where Save would refuse. A title not typed yet
  /// stands in as a placeholder, which Rubric reads only to label its
  /// diagnostics, and a phrase structure that does not parse yet is replaced
  /// by the last one that did, as the warnings are. Null only when the
  /// draft cannot be built at all.
  Dance? danceToCheck() {
    try {
      return _buildDance(forCheck: true);
    } on ArgumentError {
      // diagnostics: silent — a value the form's own validators flag (such
      // as a rating out of range) and Save refuses; the editor then shows no
      // check rather than a result for a dance that cannot be stored.
      return null;
    } on FormatException {
      // diagnostics: silent — as above, for text that does not parse.
      return null;
    }
  }

  Dance _buildDance({required bool forCheck}) {
    final now = DateTime.now().toUtc();
    final typedTitle = titleController.text.trim();
    final title = forCheck && typedTitle.isEmpty
        ? 'Untitled' // i18n-ignore: never shown, Rubric's diagnostic label
        : typedTitle;
    var phraseStructure = _savedPhraseText;
    if (forCheck) {
      try {
        PhraseStructure.parse(phraseStructure);
      } on FormatException {
        // diagnostics: silent — the field's validator shows it; the check
        // reads the last structure that parsed, as the warnings do.
        phraseStructure = _phraseStructure.raw;
      }
    }
    final formation = _draftFormation;
    final meter = meterController.text.trim();
    final musicalKey = musicalKeyController.text.trim();
    final alternateTitles = normalizeAlternateTitles(
      alternateTitlesController.text.split('\n'),
    );
    final barnesReference = barnesReferenceController.text.trim();
    // Empty, or anything the validator would refuse, is "not stated": the
    // form refuses to save an out-of-range value, and [Dance] drops one for
    // a form without a tempo.
    final tempo = int.tryParse(tempoController.text.trim());
    // Likewise for the stated beats per bar.
    final beatsPerBar = _typedBeatsPerBar;
    final repeatOrderText = repeatOrderTextController.text.trim();
    final newPartnerText = newPartnerTextController.text.trim();
    final linkList = [for (final l in links) ?l.toLink()];
    final citationList = [for (final c in sourceCitations) c.toCitation()];
    final customFields = collectCustomFields();

    if (_original case final original?) {
      return original.copyWith(
        title: title,
        alternateTitles: alternateTitles,
        authorIds: List.of(authorIds),
        interpreterIds: List.of(interpreterIds),
        interpretedOn: _interpretedOn,
        clearInterpretedOn: _interpretedOn == null,
        meter: meter,
        musicalKey: musicalKey,
        barnesReference: barnesReference,
        tempo: tempo,
        clearTempo: tempo == null,
        beatsPerBar: beatsPerBar,
        clearBeatsPerBar: beatsPerBar == null,
        squareKind: _squareKind,
        repeatOrder: _repeatOrder,
        repeatOrderText: repeatOrderText,
        newPartner: _newPartner,
        newPartnerText: newPartnerText,
        singing: _singing,
        freeForm: _freeForm,
        // Null is "follow the kind" (setFreeForm), not "keep the stored one".
        clearFreeForm: _freeForm == null,
        form: _form,
        formation: formation,
        progression: _progression,
        phraseStructure: phraseStructure,
        hook: hookController.text.trim(),
        callingNotes: notesController.text.trim(),
        walkthrough: walkthroughController.text.trim(),
        status: _status,
        difficultyLevelId: _level?.id,
        clearDifficultyLevel: _level == null,
        mixedLevel: _mixedLevel,
        mixer: _mixer,
        rating: _rating,
        clearRating: _rating == null,
        composedOn: _composedOn,
        clearComposedOn: _composedOn == null,
        revisedOn: _revisedOn,
        clearRevisedOn: _revisedOn == null,
        tunes: _preserveStoredTunes ? null : List.of(tunes),
        customFields: customFields,
        tagIds: List.of(tagIds),
        links: linkList,
        sourceCitations: citationList,
        figures: _preserveStoredFigures ? null : _figures,
        updatedAt: now,
      );
    }
    return Dance(
      id: uuidV4(),
      title: title,
      alternateTitles: alternateTitles,
      authorIds: List.of(authorIds),
      interpreterIds: List.of(interpreterIds),
      interpretedOn: _interpretedOn,
      meter: meter,
      musicalKey: musicalKey,
      barnesReference: barnesReference,
      tempo: tempo,
      beatsPerBar: beatsPerBar,
      squareKind: _squareKind,
      repeatOrder: _repeatOrder,
      repeatOrderText: repeatOrderText,
      newPartner: _newPartner,
      newPartnerText: newPartnerText,
      singing: _singing,
      freeForm: _freeForm,
      form: _form,
      formation: formation,
      progression: _progression,
      phraseStructure: phraseStructure,
      hook: hookController.text.trim(),
      callingNotes: notesController.text.trim(),
      walkthrough: walkthroughController.text.trim(),
      status: _status,
      difficultyLevelId: _level?.id,
      mixedLevel: _mixedLevel,
      mixer: _mixer,
      rating: _rating,
      composedOn: _composedOn,
      revisedOn: _revisedOn,
      tunes: List.of(tunes),
      customFields: customFields,
      tagIds: List.of(tagIds),
      links: linkList,
      sourceCitations: citationList,
      figures: _figures,
      createdAt: now,
      updatedAt: now,
    );
  }

  // -------------------------------------------------------------------------
  // Draft mutations (each mirrors the original screen's edit chokepoints)
  // -------------------------------------------------------------------------

  void setForm(DanceForm value) {
    final from = _form;
    _fitFormationToForm(from: from, to: value);
    _form = value;
    _followForm();
    _fitSequenceTimingToForm(figureDrafts);
    _fitPhrasesToForm();
    // A Meter (or Counted in count) given while the dance was another form
    // counts its bars now, as if typed now: when it states other beats than
    // it did when the dance was last English (or the dance never was), the
    // phrases take them in this undo step. Away from English and back with
    // the same Meter changes nothing (ADR-006 §9.2 point 8). Unlike a Meter
    // typed in an English dance ([onMeterChanged]), it does not rescale the
    // figures' counts as bars to keep: the other form counted them in beats.
    // The first time this edit makes a contra dance English (not one opened
    // English, [_countsInEnglishBars]), the counts of
    // contra figures with an English twin are converted into its bars
    // instead ([_countTwinsInBars]); no later change of Type changes a count
    // ([_countsInEnglishBars]).
    if (from != value) {
      _countsLeftInBars = null;
      _stepBars = null;
    }
    if (from != value && offersNamedPhrases) {
      final perBar = statedBeatsPerBar;
      if (perBar != _statedBeatsPerBarSeen) {
        if (_structureForMeter(perBar) case final raw?) {
          phraseController.text = raw;
        }
      }
      _statedBeatsPerBarSeen = perBar;
    }
    if (from == DanceForm.contra &&
        value == DanceForm.ecd &&
        !_countsInEnglishBars) {
      _countTwinsInBars();
      _countsInEnglishBars = true;
    }
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// Whether the figures' counts are already in English bars: the dance was
  /// opened English (an agent's call, not the maintainer's, ADR-010 §9 step
  /// 5), or this edit has changed it from contra to English
  /// (whether or not any count needed converting). While it is, a change of
  /// Type from contra to English converts no count ([_countTwinsInBars]), so
  /// the counts are converted once. *The maintainer decided*
  /// (13 December 2026, #2903): "Convert once". Changing the dance back to
  /// contra leaves the counts as they are, and English again converts none.
  /// A change to English from a square converts nothing and leaves this as
  /// it is (*Agent's call*; the rejected alternative converted from a square
  /// too, beyond the decision's "contra to English").
  ///
  /// Transient: never persisted, and not in a snapshot. Each undo step keeps
  /// the value it was pushed with ([_countsInEnglishBarsAt]; a merge of
  /// people, [replaceAuthors], carries it to the step's copy), so undoing the
  /// change of Type that converted the counts arms the conversion again and a
  /// redo disarms it. A restored autosave draft, and a dance opened again,
  /// take it from their form: one left contra after its counts were
  /// converted converts them again on its next change to English
  /// (*Agent's call*; the rejected alternative kept the flag in the autosave
  /// draft, a change to a persisted format).
  bool _countsInEnglishBars = false;

  /// The [_countsInEnglishBars] each pushed undo step was taken with.
  final Expando<bool> _countsInEnglishBarsAt = Expando('countsInEnglishBars');

  /// Converts, on a change of Type from contra to English ([setForm]), the
  /// stated count of each contra figure with an English twin into the new
  /// dance's bars: its contra beats read in contra's bars of two
  /// ([contraCountInBars], the rule the twin upgrade reads an unstated count
  /// by), so a pass through picked while the dance was contra, 2 beats, is
  /// 3 beats in 3/4. *The maintainer decided* (13 December 2026, #2903):
  /// "a change of a dance's Type from contra to English converts the count
  /// of each contra figure that has an English twin into the new dance's
  /// bars", once in an edit ([_countsInEnglishBars]). Part of the change of
  /// Type's own undo step.
  ///
  /// The bar is the one a save counts by ([danceBeatsPerBar], as
  /// [_otherFormFiguresWarning] reads it), after the phrases took the
  /// Meter. Nothing changes where it is 2 beats, the bar contra counts in,
  /// or where the phrases differ in beats per bar and have no one bar.
  ///
  /// A figure is converted only when, with its new count, a twin maps it
  /// fully ([FigureCounterparts.fullTwin]), so that saving makes it the twin
  /// with that count. *Agent's call:* the rejected alternative converted
  /// every figure the twin table lists, which would also re-count a figure
  /// the save keeps borrowed (a roll away whose guiding dancer stays put, a
  /// count no English figure can hold), leaving a contra figure stating a
  /// count in English bars. A count that is no whole number of the new beats,
  /// or that its twin cannot hold, is left as it is. A use of one of the
  /// caller's own compound figures (#709) is skipped: its count is its
  /// expansion's.
  ///
  /// A converted count is marked as the caller's own
  /// ([FigureDraft.beatsTouched]), as the same count is once the dance is
  /// saved and opened again ([FigureDraft.fromFigure]), so a later change of
  /// one of the figure's params does not set it back to its contra usual
  /// count. *Agent's call:* the rejected alternative had the count follow a
  /// changed usual count in the dance's bars, which needs the row editor's
  /// param rules (`applyParamChange`) to know which counts are in English
  /// bars, beyond a change of Type.
  ///
  /// A sequence's steps are converted like any figure: a contra dance's
  /// sequence states no span of its own ([_fitSequenceTimingToForm]) and
  /// counts its steps, so its length follows them. A meanwhile's sides and a
  /// modifier's parts are converted too; a group whose count follows them
  /// ([FigureDraft.syncContainerBeats]) follows them again, and a count of
  /// the group's own, when any figure in it was converted, is converted the
  /// same way where the result is a whole count. *Agent's call:* the
  /// rejected alternative also converted a group count whose figures none
  /// was, which would leave the group disagreeing with them instead.
  void _countTwinsInBars() {
    final perBar = _englishBar();
    if (perBar == null || perBar == contraBeatsPerBar) return;
    void convert(FigureDraft draft, int counted) {
      draft.params['beats'] = counted;
      draft.beatsTouched = true;
    }

    // Whether any figure in [drafts] was converted.
    bool visit(List<FigureDraft> drafts, {required bool sharesSpan}) {
      var any = false;
      for (final draft in drafts) {
        final children = draft.containerChildren;
        if (children != null) {
          final inside = visit(
            children,
            sharesSpan: draft.isSequenceGroup && formHasSequenceSpan(_form),
          );
          any |= inside;
          if (draft.isSequenceGroup || !inside) continue;
          if (!draft.beatsTouched) {
            draft.syncContainerBeats();
          } else if (draft.params['beats'] case final int beats) {
            if (contraCountInBars(beats, perBar) case final counted?
                when counted != beats && _beatsSpec.validate(counted)) {
              convert(draft, counted);
            }
          }
          continue;
        }
        // A use of one of the caller's compound figures has no move or
        // count of its own (its count is its expansion's), so it is passed
        // over here.
        final move = draft.move;
        final beats = draft.params['beats'];
        if (move == null || beats is! int) continue;
        if (shippedTaxonomies.formOfMoveId(move) != DanceForm.contra) continue;
        final counted = contraCountInBars(beats, perBar);
        if (counted == null || counted == beats) continue;
        final figure = draft.toFigure();
        if (figure == null) continue;
        final converted = figure.copyWith(
          params: {...figure.params, 'beats': counted},
        );
        final twin = shippedCounterparts.fullTwin(
          converted,
          _form,
          beatsPerBar: perBar,
          keepUnstatedCount: sharesSpan,
        );
        if (twin == null) continue;
        convert(draft, counted);
        any = true;
      }
      return any;
    }

    visit(figureDrafts, sharesSpan: false);
  }

  /// The beats in a bar an English dance's figures are counted in, as a save
  /// counts them ([danceBeatsPerBar], as [_otherFormFiguresWarning] reads
  /// it), from its phrases, Meter and Counted in count as they now stand;
  /// null where the phrases differ in beats per bar or do not parse.
  int? _englishBar() {
    final structure = typedPhraseStructure;
    if (structure == null) return null;
    return danceBeatsPerBar(
      DanceForm.ecd,
      structure,
      meter: meterController.text.trim(),
      beatsPerBar: beatsPerBar,
    );
  }

  /// The bound of every figure's and group's count ([ParamKind.beats]), which
  /// a group's own count converted by [_countTwinsInBars] must stay within:
  /// a figure's is checked by its twin's validation.
  static const _beatsSpec = ParamSpec(ParamKind.beats, defaultValue: null);

  /// Fits the formation to a change of form.
  ///
  /// A saved dance ([danceId] is non-null) changed between contra and English
  /// keeps what its formation means ([core.ecdFormationFromContra], which
  /// the retired "Convert English dances" also applied; the maintainer,
  /// decision sheet question 17): contra's duple improper becomes a duple minor with **Starts
  /// improper** on and duple proper one with it off, a triplet or quadruplet
  /// a three- or four-couple longways set, and a Becket a longways set with
  /// "Becket" (or "Becket CCW") before its detail. English to contra maps
  /// the same shapes back ([_contraFormationFromEcd]). Any other shape is
  /// kept, as [core.ecdFormationFromContra] keeps it, even where the new form's
  /// list does not have it: the field then shows it beside that list
  /// ([offeredFormationShapes]). So an English dance still on a contra shape
  /// (converted or imported before ECD's shapes) keeps it when changed back
  /// to contra; changed to English again, a Becket among them becomes a
  /// longways "Becket" as above.
  ///
  /// A new dance, and any change to or from a square, starts the formation
  /// over when the new form does not offer its shape: the shape becomes that
  /// form's first ([core.offeredFormationShapes], duple minor for ECD, duple
  /// improper for contra and the square set for a square), so a new dance's
  /// default "Improper" does not become an improper duple minor. A shape the
  /// new form offers is kept: triple minor, Sicilian circle, longways and
  /// other are in both the contra and ECD lists, circle, square and other in
  /// both the ECD and square lists. Choosing the form the dance already has
  /// changes nothing. Where the shape is not mapped, [improper] is left as it is: a
  /// new dance starts proper, and an English dance changed to contra and back
  /// keeps its checkbox. Undo restores the old shape, detail and checkbox.
  void _fitFormationToForm({required DanceForm from, required DanceForm to}) {
    if (from == to) return;
    _shownSet = null;
    if (from == DanceForm.ecd && offersSetFields) {
      // The detail's Becket words can have changed the shape a set is stored
      // under ([_draftFormation]), and the mapping reads the shape.
      final set = _draftFormation;
      _formationShape = set.shape;
      _formationFields = set.fieldsJson;
    }
    _mapFormationToForm(from: from, to: to);
    if (to == DanceForm.ecd) {
      // What was said of the set comes back with its shape, or not at all.
      // Fields only a newer build can read are [_draftFormation]'s to check.
      final given = EcdFormationFields.tryDecode(_formationFields);
      final unreadable = given == null && _formationFields != null;
      if (!unreadable && given?.derivedShape != _formationShape) {
        _formationFields = null;
        finishingOrderController.text = '';
      }
    }
  }

  void _mapFormationToForm({required DanceForm from, required DanceForm to}) {
    if (danceId != null) {
      if (from == DanceForm.contra && to == DanceForm.ecd) {
        // The shape says proper or improper for a duple contra dance, so a
        // checkbox left from an earlier change does not override it.
        final saysImproper =
            _formationShape == FormationShape.dupleProper ||
            _formationShape == FormationShape.dupleImproper;
        _applyMappedFormation(
          core.ecdFormationFromContra(
            Formation(
              _formationShape,
              detail: _formationDetailOrNull,
              improper: !saysImproper && _improper,
            ),
          ),
        );
        return;
      }
      if (from == DanceForm.ecd && to == DanceForm.contra) {
        _applyMappedFormation(
          _contraFormationFromEcd(
            Formation(
              _formationShape,
              detail: _formationDetailOrNull,
              improper: _improper,
            ),
          ),
        );
        return;
      }
    }
    final offered = core.offeredFormationShapes(to);
    if (offered.contains(_formationShape)) return;
    _startSetOver(offered.first);
  }

  String? get _formationDetailOrNull {
    final detail = formationDetailController.text.trim();
    return detail.isEmpty ? null : detail;
  }

  /// Takes [mapped] as the draft's formation when its shape differs from the
  /// draft's; an unmapped shape keeps its detail as typed and its checkbox.
  void _applyMappedFormation(Formation mapped) {
    if (mapped.shape == _formationShape) return;
    _formationShape = mapped.shape;
    formationDetailController.text = mapped.detail ?? '';
    _improper = mapped.improper;
  }

  /// [formation], an English dance's, as the contra shape
  /// [core.ecdFormationFromContra] would turn back into it: a duple minor is
  /// duple improper or duple proper by its checkbox, a three- or four-couple
  /// longways set a triplet or quadruplet, and a longways set whose detail
  /// starts "Becket" or "Becket CCW" that Becket, without it. The checkbox
  /// is kept for a change back, except on a duple minor, whose contra shape
  /// holds it. Any other shape is returned as it is.
  static Formation _contraFormationFromEcd(Formation formation) {
    final shape = switch (formation.shape) {
      FormationShape.dupleMinor =>
        formation.improper
            ? FormationShape.dupleImproper
            : FormationShape.dupleProper,
      FormationShape.threeCoupleLongways => FormationShape.triplet,
      FormationShape.fourCoupleLongways => FormationShape.quadruplet,
      _ => null,
    };
    if (shape != null) {
      return Formation(
        shape,
        detail: formation.detail,
        improper:
            shape == FormationShape.triplet ||
                shape == FormationShape.quadruplet
            ? formation.improper
            : false,
      );
    }
    if (formation.shape == FormationShape.longways) {
      final detail = formation.detail ?? '';
      for (final (prefix, becket) in const [
        ('Becket CCW', FormationShape.becketCcw),
        ('Becket', FormationShape.becketCw),
      ]) {
        if (detail == prefix || detail.startsWith('$prefix; ')) {
          final rest = detail.substring(prefix.length);
          return Formation(
            becket,
            detail: rest.isEmpty ? null : rest.substring(2),
            improper: formation.improper,
          );
        }
      }
    }
    return formation;
  }

  void setImproper(bool value) {
    _improper = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void setInterpretedOn(PartialDate? value) {
    _interpretedOn = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// Starts the formation over from [value], a pick in the Formation field:
  /// what the panel said of the set before goes, and Undo brings it back.
  void setFormationShape(FormationShape value) {
    if (value == formationChoice) return;
    _startSetOver(value);
    _afterFormationChange();
  }

  /// Makes the draft's shape [shape], with nothing kept of the set there was:
  /// not its fields, its finishing order or its Becket, words included.
  void _startSetOver(FormationShape shape) {
    if (_form == DanceForm.ecd && setFields.becket != null) {
      formationDetailController.text =
          ecdDetailWithBecket(formationDetailController.text, null) ?? '';
    }
    _formationShape = shape;
    _formationFields = null;
    finishingOrderController.text = '';
  }

  /// Records [value], [setFields] with one of the panel's fields changed. The
  /// finishing order is the text field's own.
  void setSetFields(EcdFormationFields value) {
    final becketChanged = value.becket != setFields.becket;
    _formationFields = value.encode();
    _formationShape = value.derivedShape;
    _improper = value.improper;
    if (becketChanged) {
      // The words stay in the detail for a build without the fields
      // (ADR-009 §8.2).
      formationDetailController.text =
          ecdDetailWithBecket(formationDetailController.text, value.becket) ??
          '';
    }
    _afterFormationChange();
  }

  /// Sets how many the set holds. A set with no minor sets that becomes one
  /// for as many as will leaves them unstated: "none" there reads as a duple
  /// minor (ADR-009 D8), which the caller did not say.
  void setSetSize(EcdSetSize value) {
    final fields = setFields;
    setSetFields(
      fields.copyWith(
        setSize: value,
        minorSet:
            value == EcdSetSize.many && fields.minorSet == EcdMinorSet.none
            ? EcdMinorSet.unspecified
            : null,
      ),
    );
  }

  /// The formation detail changed. Its Becket words are the panel's Becket
  /// field too, so the form is rebuilt when they changed what the set is.
  void onFormationDetailEdited() {
    onTextEdited();
    _notifyOfSetChange();
  }

  void onFinishingOrderEdited() {
    onTextEdited();
    _notifyOfSetChange();
  }

  /// What the form last showed of the set, the Becket included: on a plain
  /// longways set only the detail says that. Null once anything else has
  /// changed the set, so the next edit to the detail is compared afresh.
  (Formation, EcdFormationFields)? _shownSet;

  void _notifyOfSetChange() {
    if (_form != DanceForm.ecd) return;
    final formation = _draftFormation;
    final shown = (formation.withoutDetail(), formation.fields);
    if (shown == _shownSet) return;
    _shownSet = shown;
    _notify();
  }

  void _afterFormationChange() {
    _shownSet = null;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void setProgression(Progression value) {
    _progression = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void setStatus(DanceStatus value) {
    _status = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void setLevel(DanceLevel? value) {
    _level = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void setMixedLevel(bool value) {
    _mixedLevel = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void setMixer(bool value) {
    _mixer = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void setSquareKind(SquareKind value) {
    _squareKind = value;
    // Patter is free form unless the caller said otherwise, so the kind can
    // turn the phrase checks on or off.
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void setRepeatOrder(SquareRepeatOrder value) {
    _repeatOrder = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void setNewPartner(SquareNewPartner value) {
    _newPartner = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void setSinging(bool value) {
    _singing = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// Turns free form on or off. A value the kind would give anyway (on for
  /// patter, off otherwise) is stored as following the kind, so only a
  /// choice that differs from it is kept, and a later change of kind carries
  /// the toggle with it.
  void setFreeForm(bool value) {
    _freeForm = value == (_squareKind == SquareKind.patter) ? null : value;
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void setRating(int? value) {
    _rating = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void setComposedOn(PartialDate? value) {
    _composedOn = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void setRevisedOn(PartialDate? value) {
    _revisedOn = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void addAuthor(String id) {
    authorIds.add(id);
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void removeAuthor(String id) {
    authorIds.remove(id);
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// Credits [to] wherever the draft, or any step of its undo history,
  /// credits one of [from]: the people a merge combined into [to], as authors
  /// or as interpreters. The order comes out as the merge leaves the stored
  /// dance (`rewriteLocalReferences`, one merged-away person at a time in id
  /// order): a list already crediting [to] keeps [to] where it is and drops
  /// the merged-away credit; otherwise the first merged-away credit takes
  /// [to]'s name in its position.
  ///
  /// Not an edit of the draft, so it pushes no undo step: the merge has its
  /// own Undo, and undoing the draft must not bring back a merged-away id.
  /// Returns what [restoreAuthors] needs to put it all back when that Undo
  /// runs.
  AuthorReplacement replaceAuthors(Set<String> from, String to) {
    final survivorOf = {
      for (final id in from)
        if (id != to) id: to,
    };
    List<String> replaced(List<String> ids) =>
        mergedReferenceOrder(ids, survivorOf);

    final history = Map<EditorSnapshot, EditorSnapshot>.identity();
    _undoStack.mapAll((snapshot) {
      final mapped = snapshot.copyWith(
        authorIds: replaced(snapshot.authorIds),
        interpreterIds: replaced(snapshot.interpreterIds),
      );
      history[mapped] = snapshot;
      // The copy is the same undo step: it keeps whether the step's counts
      // are in English bars.
      _countsInEnglishBarsAt[mapped] = _countsInEnglishBarsAt[snapshot];
      return mapped;
    });
    final replacement = AuthorReplacement._(
      (List.of(authorIds), replaced(authorIds)),
      (List.of(interpreterIds), replaced(interpreterIds)),
      history,
    );
    final changed =
        !listEquals(replacement._authors.$2, authorIds) ||
        !listEquals(replacement._interpreters.$2, interpreterIds);
    if (!changed) return replacement;
    authorIds
      ..clear()
      ..addAll(replacement._authors.$2);
    interpreterIds
      ..clear()
      ..addAll(replacement._interpreters.$2);
    // The merge rewrote the stored dance the same way, so this alone is no
    // unsaved edit. A draft already holding one is re-saved, so a restored
    // draft does not bring the merged-away id back.
    if (_dirty) scheduleAutosave();
    _notify();
    return replacement;
  }

  /// Undoes [replacement], for the Undo of the merge that made it: the
  /// draft's authors and interpreters each come back while they still read as
  /// the merge left them, and so does each undo step [replaceAuthors]
  /// rewrote. An edit made since is newer, and stays.
  void restoreAuthors(AuthorReplacement replacement) {
    _undoStack.mapAll((snapshot) {
      // The original is a step this stack held, so it still carries its
      // [_countsInEnglishBarsAt] value: every step is pushed by
      // [_snapshotForUndo].
      return replacement._history[snapshot] ?? snapshot;
    });
    bool restore(List<String> draft, (List<String>, List<String>) change) {
      final (before, after) = change;
      if (!listEquals(draft, after) || listEquals(draft, before)) return false;
      draft
        ..clear()
        ..addAll(before);
      return true;
    }

    final authorsBack = restore(authorIds, replacement._authors);
    final interpretersBack = restore(interpreterIds, replacement._interpreters);
    if (!authorsBack && !interpretersBack) return;
    if (_dirty) scheduleAutosave();
    _notify();
  }

  void addInterpreter(String id) {
    interpreterIds.add(id);
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void removeInterpreter(String id) {
    interpreterIds.remove(id);
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void addTag(String id) {
    tagIds.add(id);
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void stageTag(Tag tag) {
    stagedTags[tag.id] = tag;
  }

  void clearStagedTags() {
    stagedTags.clear();
  }

  void removeTag(String id) {
    tagIds.remove(id);
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// Adds the trimmed contents of [tuneController] as a tune, then clears it.
  /// No-op (no notification) when the field is blank or the tune is a dupe.
  void addTune() {
    final tune = tuneController.text.trim();
    if (tune.isEmpty || tunes.contains(tune)) return;
    tunes.add(tune);
    tuneController.clear();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void removeTune(String tune) {
    tunes.remove(tune);
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void addLink() {
    links.add(LinkDraft.empty());
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void addRelatedDance() {
    links.add(LinkDraft.relatedDance());
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void removeLink(LinkDraft draft) {
    links.remove(draft);
    draft.dispose();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// A link row's inline field (kind/url/label/target/note) changed.
  void onLinksChanged() {
    scheduleUndoPush();
    scheduleAutosave();
    _notify();
  }

  /// Attaches an existing [PublishedSource] as a new citation. Ignores a source
  /// already cited (dedup) so the same source can't be double-cited.
  void attachSource(String sourceId) {
    if (sourceCitations.any((c) => c.sourceId == sourceId)) return;
    sourceCitations.add(SourceCitationDraft.forSource(sourceId));
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void removeSourceCitation(SourceCitationDraft draft) {
    sourceCitations.remove(draft);
    draft.dispose();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// A citation's inline page/number field changed (no forced rebuild — the
  /// text fields manage their own display).
  void onSourceCitationsChanged() {
    scheduleUndoPush();
    scheduleAutosave();
  }

  void setCustomValue(String fieldId, Object? value) {
    customValues[fieldId] = value;
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// Adds a new option to a `choice` custom field's definition inline, from the
  /// dance editor, so the reusable adjective pick-list can be "built up over
  /// time" without a separate settings trip (issue #373).
  ///
  /// OWASP input discipline: [normalizeChoiceOption] trims and soft-clamps the
  /// raw value to [kMaxCustomFieldChoiceLength]; an empty result is rejected
  /// ([AddChoiceResult.empty]) and a case-sensitive duplicate of an existing
  /// option is rejected ([AddChoiceResult.duplicate]). On success the option is
  /// appended to the definition, **persisted** via
  /// [CustomFieldDefRepository.upsert] (so it round-trips through backup/export
  /// like any other option), the local [fieldDefs] entry is replaced, and the
  /// dance's value for the field is set to the new option. The selected value
  /// saves with the dance; the definition change is committed immediately.
  Future<AddChoiceResult> addChoiceOption(String fieldId, String raw) async {
    final index = fieldDefs.indexWhere((d) => d.id == fieldId);
    if (index < 0) return AddChoiceResult.notFound;
    final def = fieldDefs[index];
    if (def.type != CustomFieldType.choice) return AddChoiceResult.notFound;

    final outcome = await addChoiceOptionToDef(_repos, def, raw);
    final updated = outcome.def;
    if (updated == null) return outcome.result;
    if (_disposed) return AddChoiceResult.added;

    fieldDefs = [for (final d in fieldDefs) d.id == fieldId ? updated : d];
    customValues[fieldId] = outcome.option!;
    pushUndoNow();
    scheduleAutosave();
    _notify();
    return AddChoiceResult.added;
  }

  /// Appends a blank row, for a move or a whole line typed into its Move box.
  void addFigure() {
    figureDrafts.add(FigureDraft());
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// The first of the stand stills a new dance started with that still only
  /// holds a place ([FigureDraft.isOpenPlace]): where a figure added to the dance
  /// goes. Null when none is left, and it goes at the end.
  FigureDraft? get nextOpenPlace =>
      figureDrafts.where((draft) => draft.isOpenPlace).firstOrNull;

  /// The rows that come before one added now ([nextOpenPlace]).
  List<FigureDraft> get rowsBeforeAdded {
    final place = nextOpenPlace;
    return place == null
        ? [...figureDrafts]
        : figureDrafts.sublist(0, figureDrafts.indexOf(place));
  }

  /// Adds [rows], together and in order, where the first open place is
  /// ([nextOpenPlace]), or at the end when there is none. They use up as many of
  /// the open places, from the first, as their own beats fill; one they fill in
  /// part stays with the beats left over, so the dance's count holds until the
  /// places run out. [atLeastOne] uses up a whole place for a group that has no
  /// count yet.
  void _addRows(List<FigureDraft> rows, {bool atLeastOne = false}) {
    final places = [
      for (final draft in figureDrafts)
        if (draft.isOpenPlace) draft,
    ];
    final at = places.isEmpty
        ? figureDrafts.length
        : figureDrafts.indexOf(places.first);
    var beats = rows.fold(
      0,
      (sum, row) => sum + (row.uncounted || row.isLine ? 0 : row.beats),
    );
    if (atLeastOne && beats == 0 && places.isNotEmpty) {
      beats = places.first.beats;
    }
    final used = <FigureDraft>[];
    for (final place in places) {
      if (beats <= 0) break;
      used.add(place);
      beats -= place.beats;
    }
    final left = beats < 0 ? FigureDraft.openPlace(-beats) : null;
    // What is left of a place stays where the place was.
    if (left != null) figureDrafts[figureDrafts.indexOf(used.last)] = left;
    figureDrafts
      ..removeWhere(used.contains)
      ..insertAll(at, rows);
  }

  /// The list before and after **Add figures from text** last added to it, so
  /// [replaceAppendedDrafts] can add the text again as it now reads.
  ({List<FigureDraft> before, List<FigureDraft> after})? _lastAdded;

  void _addFromText(List<FigureDraft> rows) {
    final before = [...figureDrafts];
    _addRows(rows);
    _lastAdded = (before: before, after: [...figureDrafts]);
  }

  /// Inserts a meanwhile draft where an added figure goes ([_addRows]), seeding its sides from
  /// the current Defaults preference. A stored empty list deliberately becomes
  /// two blank editor sides; one configured side gets one blank companion so
  /// the draft remains editable without violating the core two-side invariant.
  Future<String?> addMeanwhile() async {
    if (_disposed) return null;
    Object? stored;
    try {
      stored = await _repos.settings.get(kDefaultMeanwhileSideFiguresKey);
    } catch (_) {
      // diagnostics: silent — insertion uses the safe side-default fallback
    }
    if (_disposed) return null;

    final configured = meanwhileSideFiguresFromStored(stored);
    final sides = [
      for (final figure in configured) FigureDraft.fromFigure(figure),
    ];
    if (sides.isEmpty) {
      sides.addAll([FigureDraft(), FigureDraft()]);
    } else if (sides.length == 1) {
      sides.add(FigureDraft());
    }
    final group = FigureDraft(meanwhileSides: sides);
    group.params['beats'] = 0;
    group.syncContainerBeats();
    _renderDraftTextRecursively([group]);
    _addRows([group], atLeastOne: true);
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
    return group.id;
  }

  /// Inserts a modifier draft, seeding its core/modifier children from the
  /// separate Defaults preference.
  Future<String?> addModifier() async {
    if (_disposed) return null;
    Object? stored;
    try {
      stored = await _repos.settings.get(kDefaultModifierFiguresKey);
      // diagnostics: silent — insertion uses the safe modifier-default fallback
    } catch (_) {}
    if (_disposed) return null;
    final configured = modifierFiguresFromStored(stored);
    final children = [
      for (final figure in configured) FigureDraft.fromFigure(figure),
    ];
    if (children.isEmpty) {
      children.addAll([FigureDraft(), FigureDraft()]);
    } else if (children.length == 1) {
      children.add(FigureDraft());
    }
    final group = FigureDraft(modifierFigures: children);
    group.params['beats'] = 0;
    group.syncContainerBeats();
    _renderDraftTextRecursively([group]);
    _addRows([group], atLeastOne: true);
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
    return group.id;
  }

  /// Inserts a sequence draft with two blank steps. Unlike a meanwhile or
  /// modifier, a sequence has no Defaults preference to seed it from.
  Future<String?> addSequence() async {
    if (_disposed) return null;
    final group = FigureDraft(sequenceFigures: [FigureDraft(), FigureDraft()]);
    _addRows([group], atLeastOne: true);
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
    return group.id;
  }

  /// Adds a blank heading, comment or diagram at the end of the list (ADR-014).
  /// It takes no time, so it changes no count or phrase.
  Future<String?> addLine(FigureLineKind kind) async {
    if (_disposed) return null;
    final line = FigureDraft.line(kind);
    figureDrafts.add(line);
    pushUndoNow();
    scheduleAutosave();
    _notify();
    return line.id;
  }

  /// Makes the free-text row [draft] a heading or a comment (ADR-014 §7), in
  /// one step Undo takes back.
  void makeLine(FigureDraft draft, FigureLineKind kind) {
    if (!figureDrafts.contains(draft) || !draft.isFreeTextStep) return;
    draft.makeLine(kind);
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// Leaves [rows] out of the dance's count, or counts them again ([uncounted]
  /// false), in one step Undo takes back (ADR-014 §5). Their phrase labels stay
  /// as they are: the ones the app works out follow, and one a row has of its
  /// own is kept.
  void setUncounted(Iterable<FigureDraft> rows, {required bool uncounted}) {
    final changed = [
      for (final row in rows)
        if (figureDrafts.contains(row) &&
            !row.isLine &&
            row.uncounted != uncounted)
          row,
    ];
    if (changed.isEmpty) return;
    for (final row in changed) {
      row.uncounted = uncounted;
    }
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// Replaces the row [draft], new or not, with the figure(s) parsed from a
  /// line typed into its Move box (#419, #1177), in its place. Each parsed
  /// [Figure] (a matched taxonomy figure or an unparsed
  /// [CustomOrigin.importGap] custom) is seeded into an editable [FigureDraft]
  /// via [FigureDraft.fromFreeTextFigure], which preserves its custom origin so
  /// parser-gap customs keep the #398 marker and stay reparse-eligible, and
  /// fills in the derived default beats (#1820), by the figure's home form's
  /// definition ([figureTaxonomy]) for a figure borrowed from another form
  /// (ADR-010 §4.4). A single line may yield more than one figure (a
  /// `;`-compound). They keep what [draft] had beside its move
  /// ([FigureDraft.carryLineExtras]), the first its id too. Returns the number
  /// of rows inserted; 0 (an empty list, or [draft] no longer in the list)
  /// changes nothing.
  int replaceWithFreeTextFigures(FigureDraft draft, List<Figure> figures) =>
      _replaceRows([
        (replaced: [draft], rows: draftsForFreeTextFigures(figures)),
      ]);

  /// [replaceWithFreeTextFigures] for the rows of [readings], each with the
  /// figures its line was read as, and has the new rows know that line
  /// ([FigureDraft.readFrom]). Rows with the same reading, which one line became,
  /// are replaced together, each where it is ([_putInPlace]). All of it is one edit,
  /// and one step to undo.
  int replaceWithReadings(Map<FigureDraft, LineReading> readings) {
    final replaced = <LineReading, List<FigureDraft>>{};
    for (final MapEntry(key: draft, value: reading) in readings.entries) {
      (replaced[reading] ??= []).add(draft);
    }
    return _replaceRows([
      for (final MapEntry(key: reading, value: drafts) in replaced.entries)
        (replaced: drafts, rows: _rowsFor(reading)),
    ]);
  }

  List<FigureDraft> _rowsFor(LineReading reading) {
    final rows = draftsForFreeTextFigures(
      reading.figures,
      taught: reading.taught,
      taughtSides: reading.taughtSides,
    );
    markRowsReadFrom(rows, reading);
    return rows;
  }

  /// Has [rows], one for each figure of [reading], know the line they were read
  /// from ([FigureDraft.readFrom]).
  void markRowsReadFrom(List<FigureDraft> rows, LineReading reading) {
    reading.asPlaced = [
      for (final (i, figure) in reading.figures.indexed)
        switch (rows[i].toFigure(canonicalizeNote: _canonicalizeNote)) {
          final placed? => placed,
          null => figure,
        },
    ];
    for (final row in rows) {
      row.markReadFrom(reading);
    }
  }

  /// Has the rows read from [reading] say why they are what they are, now that
  /// the rule they were read with is kept.
  void giveReason(LineReading reading) {
    reading.hasReason = true;
    _notify();
  }

  /// Puts new rows in the place of others, and returns how many; 0, changing
  /// nothing, when there are none for some, or one to replace is no longer in the
  /// list.
  int _replaceRows(
    List<({List<FigureDraft> replaced, List<FigureDraft> rows})> replacements,
  ) {
    if (replacements.isEmpty ||
        replacements.any(
          (each) =>
              each.rows.isEmpty || !each.replaced.every(figureDrafts.contains),
        )) {
      return 0;
    }
    for (final (:replaced, :rows) in replacements) {
      FigureDraft.carryLineExtras(replaced, rows);
      _putInPlace(replaced, rows);
    }
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
    return replacements.fold(0, (count, each) => count + each.rows.length);
  }

  /// Puts [rows] in the place of [replaced], which may have others between them.
  /// Each goes where the row was whose id it took over
  /// ([FigureDraft.carryLineExtras]), and one that took none after the row before
  /// it. If that isn't the order they are danced in, they fill the places in turn.
  void _putInPlace(List<FigureDraft> replaced, List<FigureDraft> rows) {
    final places = [
      for (final (i, draft) in figureDrafts.indexed)
        if (replaced.contains(draft)) i,
    ];
    final taken = [
      for (final row in rows)
        places.where((at) => figureDrafts[at].id == row.id).firstOrNull,
    ];
    final order = [...taken.nonNulls];
    final inOrder = listEquals(order, [...order]..sort());
    var last = taken.nonNulls.firstOrNull ?? places.first;
    final placed = <int, List<FigureDraft>>{};
    for (final (i, row) in rows.indexed) {
      last = inOrder
          ? taken[i] ?? last
          : places[i < places.length ? i : places.length - 1];
      (placed[last] ??= []).add(row);
    }
    final all = [
      for (final (i, draft) in figureDrafts.indexed)
        if (places.contains(i)) ...?placed[i] else draft,
    ];
    figureDrafts
      ..clear()
      ..addAll(all);
  }

  /// Puts the shorthand rows [drafts] at the end of the list, or in place of
  /// [replacing] (#1847) when that row is still in the list, keeping what it
  /// had beside its move ([FigureDraft.carryLineExtras]). Returns false, changing
  /// nothing, when [replacing] was given but is gone or [drafts] is empty.
  bool placeShorthandDrafts(
    List<FigureDraft> drafts, {
    FigureDraft? replacing,
  }) {
    if (drafts.isEmpty) return false;
    if (replacing == null) {
      figureDrafts.addAll(drafts);
    } else {
      final index = figureDrafts.indexOf(replacing);
      if (index == -1) return false;
      figureDrafts.replaceRange(index, index + 1, drafts);
      FigureDraft.carryLineExtras([replacing], drafts);
    }
    _draftsPlaced();
    return true;
  }

  void _draftsPlaced() {
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// Adds [drafts], already built (the **Add figures from text** sheet, #2326),
  /// in the open places of a new dance and then at the end ([_addRows]), as one
  /// undo step. Returns false, changing nothing, when [drafts] is empty.
  bool appendFigureDrafts(List<FigureDraft> drafts) {
    if (drafts.isEmpty) return false;
    _addFromText(drafts);
    _draftsPlaced();
    return true;
  }

  /// Puts [drafts] in the place of [rows], which [appendFigureDrafts] added for
  /// the same text, as one undo step. They use up the open places their own
  /// beats fill, which may not be those [rows] did. Returns false, changing nothing, when any
  /// of [rows] is no longer in the list or [drafts] is empty.
  bool replaceAppendedDrafts(List<FigureDraft> rows, List<FigureDraft> drafts) {
    if (_disposed ||
        rows.isEmpty ||
        drafts.isEmpty ||
        !rows.every(figureDrafts.contains)) {
      return false;
    }
    final added = _lastAdded;
    if (added != null &&
        listEquals(added.after, figureDrafts) &&
        rows.every((row) => !added.before.contains(row))) {
      figureDrafts
        ..clear()
        ..addAll(added.before);
      _addFromText(drafts);
    } else {
      final index = figureDrafts.indexOf(rows.first);
      figureDrafts
        ..removeWhere(rows.contains)
        ..insertAll(index, drafts);
    }
    _draftsPlaced();
    return true;
  }

  /// The rows for [figures] parsed from one `;` clause of a shorthand line
  /// (#1866), built as [replaceWithFreeTextFigures] builds them but not placed:
  /// the caller places them with the line's other clauses through
  /// [placeShorthandDrafts], all or none. A custom row, or a sequence's custom
  /// step, has its default count already ([FigureDraft.fromFreeTextFigure]), and
  /// the clauses and lines after it are read from where it ends.
  List<FigureDraft> draftsForFreeTextFigures(
    List<Figure> figures, {
    Set<int> taught = const {},
    Map<int, Set<int>> taughtSides = const {},
  }) {
    final drafts = [
      for (final (i, figure) in figures.indexed)
        FigureDraft.fromFreeTextFigure(
          figure,
          figureTaxonomy,
          moveParamDefaults: moveParamDefaults,
          isTaught: taught.contains(i),
          taughtSides: taughtSides[i] ?? const {},
          requireStatedParams: true,
        ),
    ];
    // A typed line is new entry, so its figures must state their required params
    // before the dance saves.
    markEnteredNew(drafts);
    _renderDraftTextRecursively(drafts);
    return drafts;
  }

  /// The figures that still leave a param unstated that they must state
  /// before saving ([unstatedParamsBlockingSave]: every required param for a
  /// figure entered in this edit, a `custom` forward and back formation's
  /// words for any figure), each with those params, in list order and groups'
  /// figures in theirs. The dance does not save while any remains (taxonomy
  /// v40, v41).
  List<({FigureDraft draft, List<String> params})>
  get figuresMissingRequiredParams {
    final found = <({FigureDraft draft, List<String> params})>[];
    void visit(Iterable<FigureDraft> drafts) {
      for (final draft in drafts) {
        final missing = unstatedParamsBlockingSave(draft, figureTaxonomy);
        if (missing.isNotEmpty) found.add((draft: draft, params: missing));
        visit(draft.meanwhileSides ?? const []);
        visit(draft.modifierFigures ?? const []);
        visit(draft.sequenceFigures ?? const []);
      }
    }

    visit(figureDrafts);
    return found;
  }

  /// Appends a row for the compound [shorthand] stands for, with its values
  /// (#709), when that compound can be expanded with them; otherwise inserts
  /// nothing and returns false, so the line is parsed as usual. With
  /// [replacing] (#1847, a line typed into that row's Move box) the row takes
  /// that row's place instead, and the old row is gone.
  bool insertCompoundShorthand(
    CompoundShorthand shorthand, {
    FigureDraft? replacing,
  }) {
    final draft = compoundShorthandDraft(shorthand);
    return draft != null && placeShorthandDrafts([draft], replacing: replacing);
  }

  /// The row [insertCompoundShorthand] inserts, or null when the compound
  /// cannot be expanded with the shorthand's values. Inserts nothing.
  FigureDraft? compoundShorthandDraft(CompoundShorthand shorthand) {
    final compound = CompoundPlaceholder(
      id: shorthand.compoundId,
      name:
          _compounds[shorthand.compoundId]?.entry.name ??
          shorthand.compoundName,
      args: {...shorthand.args},
    );
    final expanded = expandPlaceholder(compound, resolveCompound);
    if (expanded == null) return null;
    compound.count(expanded, shippedTaxonomies.anyForm);
    return FigureDraft(compound: compound);
  }

  /// Appends a use of the new figure [shorthand] stands for, with its values
  /// and beats (#1023), when that figure is here and renders with them;
  /// otherwise inserts nothing and returns false, so the line is parsed as
  /// usual. Like a compound shorthand, it is not held to the dance's form:
  /// typing the token is choosing the figure. With [replacing] (#1847) the row
  /// takes that row's place instead of being appended. A [beats] count typed
  /// with the token (`16 zm`, #1861) is the use's beats in place of the
  /// shorthand's own.
  bool insertUserFigureShorthand(
    UserFigureShorthand shorthand, {
    FigureDraft? replacing,
    int? beats,
  }) {
    final draft = userFigureShorthandDraft(shorthand, beats: beats);
    return draft != null && placeShorthandDrafts([draft], replacing: replacing);
  }

  /// The row [insertUserFigureShorthand] inserts, or null when the figure is
  /// gone or no longer renders with the shorthand's values. Inserts nothing.
  FigureDraft? userFigureShorthandDraft(
    UserFigureShorthand shorthand, {
    int? beats,
  }) {
    final entry = _userFigureEntries[shorthand.figureId];
    final definition = _userFigureCatalog[shorthand.figureId]?.definition;
    if (entry == null || definition == null) return null;
    final draft = FigureDraft();
    if (!selectUserFigure(draft, entry.id, [entry])) return null;
    draft.params
      ..clear()
      ..addAll(
        userFigureDraftParams(
          entry,
          definition,
          args: {...shorthand.args},
          beats: beats ?? shorthand.beats,
        ),
      );
    // Beats the shorthand or the line set count as chosen; without them the
    // row has the figure's default beats, as picking the figure gives it.
    draft.beatsTouched = (beats ?? shorthand.beats) != null;
    // Values the figure no longer accepts would show only the stored line.
    final renders =
        FigureRenderer(
          shippedTaxonomies.anyForm,
          userFigures: _userFigureCatalog,
        ).renderUserFigureCanonical(
          Figure(move: customMove, params: draft.params),
        ) !=
        null;
    return renders ? draft : null;
  }

  void deleteFigure(FigureDraft draft) {
    figureDrafts.remove(draft);
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void duplicateFigure(FigureDraft draft) {
    final index = figureDrafts.indexOf(draft);
    if (index != -1) {
      // Clone with a fresh id (stable-identity contract) but every other field
      // copied — including the assumed-subject provenance marker (#460) — via
      // the centralized [FigureDraft.clone], inserted right after the source.
      // But for its own phrase label: said again, one that names a phrase of the
      // tune would start that phrase over (ADR-014 §6).
      final clone = draft.clone()..phraseLabel = null;
      figureDrafts.insert(index + 1, clone);
      recomputeWarnings();
    }
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void reorderFigure(int oldIndex, int newIndex) {
    // onReorder uses pre-adjusted (onReorderItem) semantics — newIndex is the
    // final insertion position after removal.
    final draft = figureDrafts.removeAt(oldIndex);
    figureDrafts.insert(newIndex, draft);
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// Merges [draft] (a top-level figure row) with the row immediately after
  /// it into ONE new meanwhile group draft (#590/#593): both are demoted to
  /// concurrent sides, and the group's shared count follows them, the longer
  /// side's, until the user types one ([FigureDraft.syncContainerBeats]).
  /// Existing modifier or sequence groups may be nested as concurrent sides,
  /// but only when they contain no further container.
  void groupFigureWithNext(FigureDraft draft) =>
      _groupWithNext(draft, meanwhileMove);

  /// Groups a top-level figure with the following row as an ordered modifier
  /// container. Existing meanwhile or sequence groups may be nested as ordered
  /// children when they contain no further container.
  void groupFigureWithNextAsModifier(FigureDraft draft) =>
      _groupWithNext(draft, modifierMove);

  /// Groups a top-level figure with the following row as a sequence, when
  /// their counts together fit in the phrase the first starts in. Existing meanwhile or modifier
  /// groups may be nested as steps when they contain no further container.
  void groupFigureWithNextAsSequence(FigureDraft draft) =>
      _groupWithNext(draft, sequenceMove);

  void _groupWithNext(FigureDraft draft, String kind) {
    final index = figureDrafts.indexOf(draft);
    if (index == -1 || index >= figureDrafts.length - 1) return;
    final first = figureDrafts[index];
    final second = figureDrafts[index + 1];
    if (!FigureDraft.canGroup(
      kind,
      first,
      second,
      sequenceBeatLimit: sequenceBeatLimitAt(index),
    )) {
      return;
    }
    figureDrafts
      ..removeAt(index + 1)
      ..removeAt(index)
      ..insert(index, FigureDraft.group(kind, first, second));
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// The most beats a sequence at row [index] may hold: the phrase of this
  /// dance it starts in ([PhraseStructure.phraseBeatsAt]), counting the rows
  /// before it as Save does ([figureStartBeat]).
  int sequenceBeatLimitAt(int index) => figurePhraseStructure.phraseBeatsAt(
    figureStartBeat(
      figureDrafts.take(index),
      structure: figurePhraseStructure,
      replacing: figureDrafts[index],
    ),
  );

  /// The phrase text Save writes: the field as typed, unless the dance is
  /// free form, which hides the field and its checks (ADR-007 §8.1). Then a
  /// text that does not parse, or names its phrases where the form does not
  /// offer that, would block Save from a field the caller cannot see, so the
  /// last structure that parsed is kept instead, or the standard one.
  String get _savedPhraseText {
    final typed = phraseController.text.trim();
    if (!isFreeForm) return typed;
    try {
      final structure = PhraseStructure.parse(typed);
      if (!structure.isNamed || offersNamedPhrases) return typed;
    } on FormatException {
      // diagnostics: silent — the hidden field's text is replaced below, as
      // the doc says.
    }
    return _phraseStructure.isNamed && !offersNamedPhrases
        ? ''
        : _phraseStructure.raw;
  }

  /// The structure the figure list measures phrases against: the dance's own,
  /// or, for a free-form dance, one phrase that nothing runs past
  /// ([PhraseStructure.unphrased]).
  PhraseStructure get figurePhraseStructure =>
      isFreeForm ? PhraseStructure.unphrased : _phraseStructure;

  void convertContainerToMeanwhile(FigureDraft draft) =>
      _convertContainer(draft, meanwhileMove);

  void convertContainerToModifier(FigureDraft draft) =>
      _convertContainer(draft, modifierMove);

  void convertContainerToSequence(FigureDraft draft) =>
      _convertContainer(draft, sequenceMove);

  void _convertContainer(FigureDraft draft, String kind) {
    final index = figureDrafts.indexOf(draft);
    if (index == -1 ||
        !draft.canConvertContainerTo(
          kind,
          sequenceBeatLimit: sequenceBeatLimitAt(index),
        )) {
      return;
    }
    draft.convertContainerTo(kind);
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  void ungroupContainer(FigureDraft draft) {
    final index = figureDrafts.indexOf(draft);
    if (index == -1 || !draft.isContainerDraft) return;
    final children = List<FigureDraft>.of(
      draft.containerChildren ?? const <FigureDraft>[],
    );
    if (children.length < 2) return;
    // Where the group ended goes with the step that ends it (#2875).
    draft.moveDestinationOntoChild(children, figureTaxonomy);
    // A step that leaves a span takes its default count (ADR-006 §5.5).
    draft.timeUntimedSteps();
    draft.passMarksTo(children);
    figureDrafts
      ..removeAt(index)
      ..insertAll(index, children);
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// Collapses a meanwhile group down to a single plain figure (#590/#593):
  /// called when a group's side count drops to 1 (the last remove-side
  /// action). Replaces [groupDraft]'s slot in the top-level list with
  /// [remainingSide] directly — preserving that side's own identity/content
  /// rather than re-wrapping it — so the group simply disappears and an
  /// ordinary figure row takes its place. No-op if [groupDraft] isn't found.
  void collapseMeanwhileGroup(
    FigureDraft groupDraft,
    FigureDraft remainingSide,
  ) {
    final index = figureDrafts.indexOf(groupDraft);
    if (index == -1) return;
    // Where the group ended goes with the side left (#2875).
    groupDraft.moveDestinationOntoChild([remainingSide], figureTaxonomy);
    // A step that leaves a span takes its default count (ADR-006 §5.5).
    remainingSide.timeIfUntimed();
    groupDraft.passMarksTo([remainingSide]);
    figureDrafts[index] = remainingSide;
    recomputeWarnings();
    pushUndoNow();
    scheduleAutosave();
    _notify();
  }

  /// A figure row's inline field changed.
  void onFiguresChanged() {
    recomputeWarnings();
    _notify();
    scheduleUndoPush();
    scheduleAutosave();
  }

  /// Replaces the walkthrough text as a single undoable edit — used by
  /// "fill from snippets" (#411), which assembles the walkthrough from the
  /// dance's per-figure snippets. No-op when the text is unchanged.
  void setWalkthroughText(String text) {
    if (walkthroughController.text == text) return;
    walkthroughController.text = text;
    _notify();
    pushUndoNow();
    scheduleAutosave();
  }

  /// Whether the editor offers named phrases (A, B, C): English dances only
  /// (Hudson, 20 November 2026).
  bool get offersNamedPhrases => _form == DanceForm.ecd;

  /// The phrase structure as the field now reads, or null while it holds
  /// text that does not parse.
  PhraseStructure? get typedPhraseStructure {
    try {
      return PhraseStructure.parse(phraseController.text);
    } on FormatException {
      // diagnostics: silent — the field's own validator shows why.
      return null;
    }
  }

  /// The beats in a bar the dance states, or null when it states none: the
  /// Counted in field's ([beatsPerBarController], #2970) when it holds one in
  /// range, which outranks the Meter; else the Meter's. An English dance's
  /// bars are counted by it, and its phrases take it ([onMeterChanged]).
  int? get statedBeatsPerBar {
    if (_typedBeatsPerBar case final count?) return count;
    final perBar = ecdBeatsPerBar(meterController.text);
    return perBar.stated ? perBar.beatsPerBar : null;
  }

  /// The Counted in field's whole number from 1 to [ecdMaxBeatsPerBar], or
  /// null when it is empty or holds anything the validator would refuse.
  int? get _typedBeatsPerBar {
    final count = int.tryParse(beatsPerBarController.text.trim());
    return count != null && isDanceBeatsPerBarInRange(count) ? count : null;
  }

  /// The stated beats per bar the dance holds as edited ([Dance.beatsPerBar]),
  /// for the bar timing ([barTimingFor]): the Counted in field's, or null.
  int? get beatsPerBar => _typedBeatsPerBar;

  /// Sets the phrase structure text, as the phrase rows or the named phrases
  /// write it (`dance_editor_form.dart`). The rows write it for every dance
  /// that is not free form and whose phrases are not named, English dances
  /// included (#3138); the named phrases, offered on English dances only
  /// ([offersNamedPhrases]), write it once they are named, as Name the
  /// phrases does. A
  /// [typed] change (a bar count, or the meter) is debounced into one undo
  /// step with the typing around it; any other (a phrase added or removed,
  /// Once or Twice, Name the phrases) is its own undo step.
  ///
  /// Either way, in an English dance, an edit that changes how the figures
  /// are counted in bars keeps each figure's length in bars, or says it
  /// could not, as [onPhraseChanged] does; an untyped edit's own undo step
  /// holds the edit and the counts, so the notice's Undo takes back both.
  void setPhraseStructureText(String raw, {bool typed = true}) {
    if (phraseController.text == raw) return;
    phraseController.text = raw;
    if (typed) {
      onPhraseChanged();
      return;
    }
    final before = _phraseStructure;
    final stepBefore = _undoStack.current;
    recomputeWarnings();
    final change = _keepFigureBarsAcrossPhrases(before, stepBefore);
    // The step pushed now is this edit's own, so it holds the change.
    _figureBarsChangeOwnsPush = change != null;
    try {
      pushUndoNow();
    } finally {
      _figureBarsChangeOwnsPush = false;
    }
    _notify();
    scheduleAutosave();
  }

  /// Set while an untyped phrase edit that changed the figures' counts pushes
  /// its own undo step ([setPhraseStructureText]), so that step is recorded
  /// as the change's ([_noteFigureBarsStep]) rather than as an edit of
  /// another kind.
  bool _figureBarsChangeOwnsPush = false;

  /// The beats in a bar the dance stated ([statedBeatsPerBar]: its Counted in
  /// field, else its Meter) when they last counted the dance's bars (loaded,
  /// restored or edited while the dance was English), so that
  /// [onMeterChanged] and [setForm] can tell a Meter or count that now states
  /// other beats from one that only has more words in it. Null while a dance
  /// of another form has never been English here: its Meter has not counted
  /// its bars, so making it English applies it.
  int? _statedBeatsPerBarSeen;

  /// What [_statedBeatsPerBarSeen] starts as for the dance as loaded, or
  /// restored from a draft that does not record it
  /// ([EditorSnapshot.meterBeatsApplied]): the beats an English dance states
  /// ([statedBeatsPerBar]), else none.
  int? get _statedBeatsPerBarApplied =>
      offersNamedPhrases ? statedBeatsPerBar : null;

  /// The Meter field changed, or the Counted in field ([onBeatsPerBarChanged]).
  /// An English dance's phrases count their bars by the beats it states
  /// ([statedBeatsPerBar]: a stated count outranks the Meter, #2970;
  /// ADR-006 §5.5), so an edit after which it states other beats in a bar
  /// than it did sets them in each part of the phrase structure, keeping its
  /// phrases and bars ([_structureForMeter]).
  ///
  /// A Meter that states the same beats in a bar as before (a word added after
  /// "3/4"), or none or several meters ("3/4 and 6/8"), leaves the phrases as
  /// they are, as does any Meter edit while the Counted in field states a
  /// count (clearing that field gives the Meter back the bars), and any edit
  /// of either field when the parts differ in beats to the bar among
  /// themselves: a structure a caller set part by part (#2303) is never
  /// flattened, whatever the Meter or the count says, and typing the Meter a
  /// character at a time cannot reach it.
  ///
  /// The figures keep their length in bars (pre-release audit finding A2-02;
  /// the maintainer's choice): a Meter edit that changes the beats in the bar
  /// the figures are counted in ([danceBeatsPerBar]) gives every stored count
  /// the beats of the bars it showed, when each one can keep them exactly
  /// ([rescaleFigureBars]). The Meter, the phrases and the counts are one undo
  /// step, with the typing around them as before. The result says what
  /// happened to the counts, for the editor's notice ([figureBarsChange]), or
  /// is null when the bars stayed as long as they were or no figure has a
  /// count to change.
  FigureBarsChange? onMeterChanged() => _onStatedBeatsPerBarChanged();

  /// The Counted in field changed ([beatsPerBarController], #2970). Setting,
  /// changing or clearing the count re-counts the dance's bars as a Meter
  /// edit does ([onMeterChanged]): the phrases take the beats it now states,
  /// the figures keep their length in bars ([rescaleFigureBars]; pre-release
  /// audit finding A2-02), in the same undo step and with the same notice.
  FigureBarsChange? onBeatsPerBarChanged() => _onStatedBeatsPerBarChanged();

  /// What [onMeterChanged] and [onBeatsPerBarChanged] do.
  FigureBarsChange? _onStatedBeatsPerBarChanged() {
    // Another form's Meter counts no bars; [setForm] applies it if the dance
    // is made English. Its figures are counted in beats, so none is changed.
    if (!offersNamedPhrases) {
      onTextEdited();
      return null;
    }
    // How the figures were read before this edit: by the count or Meter as
    // they last counted the bars, else by the phrases.
    final before = _barsFor(_phraseStructure, _statedBeatsPerBarSeen);
    final perBar = statedBeatsPerBar;
    final changed = perBar != _statedBeatsPerBarSeen;
    _statedBeatsPerBarSeen = perBar;
    if (!changed) {
      onTextEdited();
      return null;
    }
    // The step this edit's undo step follows: the next one pushed holds the
    // Meter, the phrases and the counts.
    final stepBefore = _undoStack.current;
    if (_structureForMeter(perBar) case final raw?) {
      phraseController.text = raw;
    }
    // Reads the phrases again ([phraseStructure]).
    recomputeWarnings();
    final after = _barsFor(_phraseStructure, perBar);
    // A Meter the bars do not follow (phrases that differ in beats to the
    // bar, or the same beats in other words) leaves the counts alone.
    final change = before.timing == after.timing
        ? null
        : _keepFigureBars(before, after, stepBefore);
    _notify();
    scheduleUndoPush();
    scheduleAutosave();
    return change;
  }

  /// Keeps each figure's length in bars across an edit after which the
  /// figures are read by [after] where they were read by [before]
  /// ([rescaleFigureBars]), and records what that did for the notice
  /// ([figureBarsChange]): the change, or null when no count needed changing.
  /// [stepBefore] is the undo step the edit's own step follows.
  ///
  /// Callers call it only when the timings of [before] and [after] differ.
  ///
  /// Within one undo step still waiting out its debounce, each edit counts
  /// from where the step started ([_stepBars]): the counts go back to what
  /// they were then, and are moved again from those bars, so typing `12` in
  /// a phrase's beats to the bar is not two moves, through 1 and then to 12,
  /// but one. Counts an earlier step could not move keep the bars they were
  /// entered in while none of them has changed since ([_countsLeftInBars]).
  /// With no new change, a notice whose figures no longer read the way it
  /// says (a Meter typed back, say) goes stale. Callers read the phrases
  /// ([recomputeWarnings]) before, and notify after.
  FigureBarsChange? _keepFigureBars(
    _BarsReading before,
    _BarsReading after,
    EditorSnapshot? stepBefore,
  ) {
    final step = _stepBars;
    final left = _countsLeftInBars;
    _countsLeftInBars = null;
    final counts = figureCounts(figureDrafts);
    final _BarsReading from;
    final Map<FigureDraft, int> originals;
    if (step != null &&
        identical(step.stepBefore, stepBefore) &&
        (_undoTimer?.isActive ?? false) &&
        listEquals(step.counts, counts)) {
      from = step.bars;
      originals = step.originals;
      for (final MapEntry(key: draft, value: beats) in originals.entries) {
        draft.convertBeats(beats);
      }
    } else {
      from = left != null && listEquals(left.counts, counts)
          ? left.bars
          : before;
      originals = {};
    }
    final outcome = from.timing == after.timing
        ? FigureBarsRescale.unchanged
        : rescaleFigureBars(
            figureDrafts,
            from: from.timing,
            to: after.timing,
            fromPhrases: from.phrases,
            toPhrases: after.phrases,
            originals: originals,
          );
    FigureBarsChange? change;
    if (outcome != FigureBarsRescale.unchanged) {
      change = FigureBarsChange._(outcome, after.timing, stepBefore);
    }
    if (outcome == FigureBarsRescale.notExact) {
      _countsLeftInBars = (bars: from, counts: figureCounts(figureDrafts));
    }
    _stepBars = (
      stepBefore: stepBefore,
      bars: from,
      originals: originals,
      counts: figureCounts(figureDrafts),
    );
    if (originals.isNotEmpty) recomputeWarnings();
    if (change != null) {
      _figureBarsChange = change;
    } else if (_figureBarsChange case final shown?
        when after.timing != shown._timing) {
      // The figures no longer read in the bars the notice names: its
      // message is no longer true.
      shown._stale = true;
    }
    return change;
  }

  /// How an English dance set to [structure] and stating [stated] beats to the
  /// bar reads its figures' bars.
  static _BarsReading _barsFor(PhraseStructure structure, int? stated) =>
      (timing: _timingFor(structure, stated), phrases: structure);

  /// How an English dance set to [structure] counts its figures in bars when
  /// it states [stated] beats to the bar (or none; [statedBeatsPerBar]): the
  /// rule [barTimingFor] reads from the Counted in field and the Meter, by
  /// phrase where the phrases differ in beats to the bar. The phrases' names are left out: they count
  /// no bars, so renaming a phrase is not a change of timing, even where a
  /// phrase label had put a figure there by the old name.
  static BarTiming _timingFor(PhraseStructure structure, int? stated) {
    final perBar = danceBeatsPerBar(DanceForm.ecd, structure);
    return perBar == null
        ? BarTiming.byPhrase(_unnamed(structure))
        : BarTiming.fixed(stated ?? perBar);
  }

  /// [structure] with the same parts, phrases, bars and beats to the bar, and
  /// no names.
  static PhraseStructure _unnamed(PhraseStructure structure) {
    if (!structure.isNamed) return structure;
    return PhraseStructure.parse(
      structure.components
          .map((c) => '${c.phraseCount}*${c.bars}*${c.beatsPerBar}')
          .join(' + '),
    );
  }

  /// How the figures' counts were read when they were entered, and the
  /// counts ([figureCounts]), when an edit could not move them into its bars
  /// ([FigureBarsRescale.notExact]): the next such edit counts from those
  /// bars while the counts are as that edit left them, so a Meter typed back,
  /// or edited in place through meters they cannot follow, does not move
  /// them as if they had been entered in the bars they were left in. Null
  /// when the counts mean the bars they read in. Not in a snapshot: an undo,
  /// a redo, a restored draft or a change of form forgets it.
  ({_BarsReading bars, List<Object?> counts})? _countsLeftInBars;

  /// Where the undo step waiting out its debounce started, for the edits
  /// [_keepFigureBars] makes in it: the undo step before it, how the figures
  /// were read then, each count changed since with the value it had then,
  /// and the counts as the last of those edits left them ([figureCounts]).
  /// It applies only while that step is still waiting and no count has
  /// changed otherwise. Not in a snapshot: an undo, a redo, a restored draft
  /// or a change of form forgets it.
  ({
    EditorSnapshot? stepBefore,
    _BarsReading bars,
    Map<FigureDraft, int> originals,
    List<Object?> counts,
  })?
  _stepBars;

  /// What the latest edit that keeps the figures' bars did to their counts
  /// (a Meter edit, [onMeterChanged], or a phrase edit that changes how the
  /// figures are counted in bars, [onPhraseChanged] and
  /// [setPhraseStructureText]), for the notice the editor shows, or null when
  /// none has changed them.
  FigureBarsChange? get figureBarsChange => _figureBarsChange;
  FigureBarsChange? _figureBarsChange;

  /// Whether [change] is still the latest undo step, so that one [undo]
  /// takes back that edit and the typing debounced with it and nothing
  /// else: its step is still waiting out the debounce, or it is the newest
  /// step, and no other edit has been made since. An edit that makes a step
  /// of its own while the change's waits (choosing a form, adding a figure)
  /// takes its typing into that step, so the change can no longer be undone
  /// alone.
  bool canUndoFigureBarsChange(FigureBarsChange change) {
    if (_disposed || change._stale || !identical(change, _figureBarsChange)) {
      return false;
    }
    final pending = _undoTimer?.isActive ?? false;
    return switch (change._step) {
      null => pending && identical(_undoStack.current, change._stepBefore),
      final step => !pending && identical(_undoStack.current, step),
    };
  }

  /// Records which step holds the latest change, as one is pushed: the one
  /// its debounce, or an undo's flush of it, pushes, or the untyped phrase
  /// edit's own ([_figureBarsChangeOwnsPush]). Any other push while it waits
  /// takes it into an edit of another kind.
  void _noteFigureBarsStep({required bool debounced}) {
    final change = _figureBarsChange;
    if (change == null || change._step != null || change._stale) return;
    if (!identical(_undoStack.previous, change._stepBefore)) return;
    if (debounced || _figureBarsChangeOwnsPush) {
      change._step = _undoStack.current;
    } else {
      change._stale = true;
    }
  }

  /// An edit after the change's step has been pushed means the notice's Undo
  /// would take back that edit instead: says so at once, so the editor can
  /// put the notice away, rather than when the edit's own step is pushed.
  void _staleFigureBarsChangeOnEdit() {
    final change = _figureBarsChange;
    if (change == null || change._stale || change._step == null) return;
    if (canUndoFigureBarsChange(change)) return;
    change._stale = true;
    _notify();
  }

  /// Takes back [change] with the edit and typing of its undo step, as one
  /// [undo] does, while it is still the latest step ([canUndoFigureBarsChange]).
  /// Returns whether it did: once a later edit or an Undo has moved the
  /// history on, the notice's Undo must not take back that instead.
  bool undoFigureBarsChange(FigureBarsChange change) {
    if (!canUndoFigureBarsChange(change)) return false;
    undo();
    return true;
  }

  /// The phrase structure text an English dance takes from a Meter, or a
  /// Counted in field, stating [perBar] beats to the bar ([statedBeatsPerBar]:
  /// the count when there is one, #2970), or null when it keeps the one it
  /// has: the dance is not English, neither states one count, the structure
  /// does not parse, its parts differ in beats to the bar, or it already
  /// counts [perBar]. Named phrases keep their names; an unnamed structure becomes
  /// the one an import writes for that meter (the standard `4*8*2` is
  /// `4*8*3` in 3/2, and the standard again in 2/2), so its phrases stay a
  /// whole number of bars. Named phrases followed the Meter first (ADR-006
  /// §9.2 point 8); an unnamed structure follows it too since the
  /// pre-release audit (finding A2-01, an implementer's call: before, it
  /// kept two beats a bar under any Meter).
  String? _structureForMeter(int? perBar) {
    final structure = typedPhraseStructure;
    if (!offersNamedPhrases ||
        perBar == null ||
        structure == null ||
        structure.hasMixedMeter ||
        structure.components.first.beatsPerBar == perBar) {
      return null;
    }
    try {
      return _inBeatsPerBar(structure, perBar);
    } on FormatException {
      // diagnostics: silent — the bars in this meter are past the bounds;
      // the structure keeps its old beats and the meter its text.
      return null;
    }
  }

  /// [structure] with every part counting [perBar] beats to the bar, its
  /// phrases and bars kept, as it is stored: the standard structure as `''`.
  /// Throws [FormatException] when the result is past the bounds.
  static String _inBeatsPerBar(PhraseStructure structure, int perBar) {
    if (structure.namedPhrases case final phrases?) {
      return PhraseStructure.named([
        for (final p in phrases)
          NamedPhrase(
            name: p.name,
            plays: p.plays,
            bars: p.bars,
            beatsPerBar: perBar,
          ),
      ]).raw;
    }
    final unnamed = PhraseStructure.parse(
      structure.components
          .map((c) => '${c.phraseCount}*${c.bars}*$perBar')
          .join(' + '),
    );
    return unnamed == PhraseStructure.standard ? '' : unnamed.raw;
  }

  /// The phrase-structure field changed, or a phrase row as typed
  /// ([setPhraseStructureText]).
  ///
  /// In an English dance, any edit that changes how the figures are counted
  /// in bars keeps each figure's length in bars as a Meter edit does
  /// ([onMeterChanged]): rescaled when every count can keep it exactly,
  /// otherwise the notice, in one undo step (the maintainer's ruling,
  /// 2026-11-28, which extends the earlier one on a phrase's beats to the
  /// bar to every edit that changes bar timing). That is a named phrase's
  /// Beats per bar, or a
  /// structure typed with no Meter, such as `4*8*3`; and, where the phrases
  /// differ in beats to the bar, a phrase's Bars or plays, which move the
  /// bars later figures fall in. An edit that leaves the timing as it was
  /// changes no count.
  void onPhraseChanged() {
    final before = _phraseStructure;
    final stepBefore = _undoStack.current;
    recomputeWarnings();
    _keepFigureBarsAcrossPhrases(before, stepBefore);
    _notify();
    scheduleUndoPush();
    scheduleAutosave();
  }

  /// Keeps the figures' bars ([_keepFigureBars]) across a phrase edit from
  /// [before] to the phrases as they now read, when the dance is English and
  /// the edit changed how its figures are counted in bars ([_timingFor]).
  /// Callers read the phrases ([recomputeWarnings]) before. Returns the
  /// change, or null when no count changed.
  FigureBarsChange? _keepFigureBarsAcrossPhrases(
    PhraseStructure before,
    EditorSnapshot? stepBefore,
  ) {
    if (!offersNamedPhrases) return null;
    final stated = statedBeatsPerBar;
    final barsBefore = _barsFor(before, stated);
    final barsAfter = _barsFor(_phraseStructure, stated);
    if (barsBefore.timing == barsAfter.timing) return null;
    return _keepFigureBars(barsBefore, barsAfter, stepBefore);
  }

  /// A prose / custom text or number field changed (title, hook, notes,
  /// formation detail, tune, or a custom text/number field).
  void onTextEdited() {
    scheduleUndoPush();
    scheduleAutosave();
  }

  @override
  void dispose() {
    _disposed = true;
    _releaseOfferedDraftKey();
    _openDraftKeys.remove(_draftKey);
    unawaited(_glossarySubscription?.cancel());
    _undoTimer?.cancel();
    _autosaveTimer?.cancel();
    titleController.dispose();
    titleFocusNode.dispose();
    phraseFocusNode.dispose();
    hookController.dispose();
    notesController.dispose();
    walkthroughController.dispose();
    phraseController.dispose();
    formationDetailController.dispose();
    meterController.dispose();
    musicalKeyController.dispose();
    alternateTitlesController.dispose();
    barnesReferenceController.dispose();
    tempoController.dispose();
    finishingOrderController.dispose();
    beatsPerBarController.dispose();
    repeatOrderTextController.dispose();
    newPartnerTextController.dispose();
    tuneController.dispose();
    for (final c in customTextControllers.values) {
      c.dispose();
    }
    for (final l in links) {
      l.dispose();
    }
    for (final c in sourceCitations) {
      c.dispose();
    }
    pendingMoveText.dispose();
    super.dispose();
  }
}

/// What an English dance's Meter edit, or a phrase edit that changes how its
/// figures are counted in bars, did to its figures' counts
/// ([DanceEditorController.onMeterChanged],
/// [DanceEditorController.onPhraseChanged],
/// [DanceEditorController.setPhraseStructureText]), for the notice the editor
/// shows.
final class FigureBarsChange {
  FigureBarsChange._(this.outcome, this._timing, this._stepBefore);

  /// [FigureBarsRescale.rescaled]: every count keeps its length in bars;
  /// [FigureBarsRescale.notExact]: none was changed, so the figures now read
  /// in the new bars.
  final FigureBarsRescale outcome;

  /// How the figures are now counted in bars.
  final BarTiming _timing;

  /// The beats in a bar the figures are now counted in, or null where the
  /// phrases differ in beats to the bar and each bar is as long as its
  /// phrase's.
  int? get beatsPerBar => _timing.isFixed ? _timing.beatsPerBarAt(0) : null;

  /// The undo step before the one holding this edit.
  final EditorSnapshot? _stepBefore;

  /// The undo step holding this edit, once its debounce has pushed it.
  EditorSnapshot? _step;

  /// Whether a later edit, in this step or after it, means one undo no
  /// longer takes back this edit alone.
  bool _stale = false;
}

/// What [DanceEditorController.replaceAuthors] changed, for
/// [DanceEditorController.restoreAuthors]. Opaque.
final class AuthorReplacement {
  AuthorReplacement._(this._authors, this._interpreters, this._history);

  /// The draft's authors before and after the merge.
  final (List<String>, List<String>) _authors;

  /// The draft's interpreters before and after the merge.
  final (List<String>, List<String>) _interpreters;

  /// Each rewritten undo step, by identity, to the step it replaced.
  final Map<EditorSnapshot, EditorSnapshot> _history;
}

/// A custom text or number field's box text for its stored [value]: a whole
/// number reads "3", as the dance's own screens show it, not "3.0".
String _customFieldText(Object? value) => switch (value) {
  null => '',
  final num number => customNumberText(number),
  _ => value.toString(),
};

/// [ids] with each merged-away id in [survivorOf] replaced by its survivor, in
/// the order a merge leaves a stored dance's join rows
/// (`rewriteLocalReferences`, one merged-away id at a time in id order): a
/// list already holding the survivor keeps it where it is and drops the
/// merged-away id; otherwise the first merged-away id takes the survivor's
/// name in its position. Shared by an open editor's merge
/// ([DanceEditorController.replaceAuthors]) and a restored draft
/// ([DanceEditorController.withLiveReferences]), so the two cannot disagree.
List<String> mergedReferenceOrder(
  List<String> ids,
  Map<String, String> survivorOf,
) {
  final out = List<String>.of(ids);
  final losers = survivorOf.keys.toList()..sort();
  for (final loser in losers) {
    final survivor = survivorOf[loser]!;
    final at = out.indexOf(loser);
    if (at < 0) continue;
    if (out.contains(survivor)) {
      out.removeAt(at);
    } else {
      out[at] = survivor;
    }
    out.remove(loser);
  }
  return out;
}

/// How a dance's figures read in bars: by [timing], from their places in
/// [phrases], whose names say where a phrase label puts one.
typedef _BarsReading = ({BarTiming timing, PhraseStructure phrases});
