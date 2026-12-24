import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../l10n/app_localizations.dart';
import '../../data/active_dialect_scope.dart';
import '../../data/dialect_library_scope.dart';
import '../../data/figure_summary.dart';
import '../../data/gerund_preview.dart';
import '../../data/repositories_scope.dart';
import '../../data/show_custom_figures_scope.dart';
import '../../data/show_glossary_scope.dart';
import '../../data/wording_issue_labels.dart';
import '../../data/shorthand_mappings_scope.dart';
import '../../editor/figure_draft.dart';
import '../../editor/pending_move_text_controller.dart';
import '../../search/facet_labels.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/touch_density.dart';
import '../../widgets/app_bar_text_action.dart';
import '../../widgets/app_dropdown_field.dart';
import '../../glossary/figure_titles.dart';
import '../../widgets/confirm_discard_changes.dart';
import '../../widgets/figure_list_editor.dart';
import '../../widgets/gerund_wording_field.dart';
import '../../widgets/synced_text_limit.dart';
import '../../widgets/user_figure_argument_editor.dart';
import '../../widgets/wording_condition_notes.dart';
import 'custom_figure_detail.dart' show compoundParamKindLabel;

final RegExp _lineBreaks = RegExp('\r\n|[\r\n\u2028\u2029]');

/// The parameter kinds a figure of your own or a combination may declare:
/// every kind a built-in figure's slot can have, except beats, which are the
/// parts' own (#709). [ParamKind.number] is `starburst.travel`'s (taxonomy
/// v39), so a combination offers it too.
const List<ParamKind> compoundParamKinds = [
  ParamKind.dancerSet,
  ParamKind.dancerPair,
  ParamKind.handedness,
  ParamKind.shoulder,
  ParamKind.spinDirection,
  ParamKind.direction,
  ParamKind.fraction,
  ParamKind.rotation,
  ParamKind.places,
  ParamKind.number,
  ParamKind.flag,
  ParamKind.choice,
  ParamKind.text,
];

/// Creates or edits one of the user's own glossary entries and saves it,
/// popping the saved entry (or null when left): a combination of built-in
/// figures (#709, a compound), a new figure with its own wording, or a term,
/// an entry with no figure (#1023). A new entry chooses which after its
/// parameters (the issue's own suggestion); an existing one keeps its kind,
/// since a figure's uses refer to it as a figure, except that a term can be
/// given a figure ([convertToFigure]).
///
/// A combination:
/// The figures are authored with the same [FigureListEditor] as a dance's,
/// limited to plain taxonomy figures: no custom figure, no meanwhile or
/// modifier. Each figure's slots can then be filled from a declared
/// parameter, or its opposite, where the kinds match and some value fits
/// every slot the parameter fills; any other choice is shown, disabled, with
/// the reason.
///
/// Text is stored canonically and shown here in the active dialect: the entry's
/// own fields with [canonicalizeGlossaryText], and a note on one of its parts
/// with [canonicalizeText], as a dance's figure notes are (see
/// `docs/design/dialect.md`, "User-glossary text").
class CompoundEditorScreen extends StatefulWidget {
  const CompoundEditorScreen({
    super.key,
    this.initial,
    this.termsOnly = false,
    this.figuresOnly = false,
    this.convertToFigure = false,
    this.copyOf,
    this.initialForm,
  }) : assert(
         initial == null || copyOf == null,
         'a copy is a new entry, not an edit',
       );

  /// The entry being edited, or null for a new one.
  final UserGlossaryEntry? initial;

  /// A new entry can only be a term: Custom Figures is off, and a term needs
  /// only the Glossary (#1023, maintainer decision 9).
  final bool termsOnly;

  /// A new entry cannot be a term: the screen is the Custom Figures one,
  /// which lists no terms and so could not show one saved here.
  final bool figuresOnly;

  /// Gives the term [initial] a figure: it is saved as a new figure under
  /// the same id and creation time, with its glossary fields as they are
  /// (#1023, maintainer decision 7). There is no way back: a figure's uses
  /// would be left referring to a term.
  final bool convertToFigure;

  /// A new figure to start from, its fields filled in as [copyOf]'s (#1023,
  /// maintainer decision 6: a shipped figure copied as one of the user's
  /// own, [userFigureSeedFromMove]). Saved as a new entry, under a new id,
  /// with its `copiedFrom`; [copyOf]'s own id and creation time are not used.
  final UserGlossaryEntry? copyOf;

  /// The dance form a new entry starts in: the one the Glossary was showing
  /// when the user added it, so it is listed where they added it. `null`
  /// starts in [defaultGlossaryEntryForm]. A stored entry or a copy keeps its
  /// own.
  final DanceForm? initialForm;

  @override
  State<CompoundEditorScreen> createState() => _CompoundEditorScreenState();
}

/// One declared parameter while it is edited. Bindings hold the row itself,
/// so renaming it renames every binding.
class _ParamRow {
  _ParamRow(String key, this.kind)
    : controller = TextEditingController(text: key);

  final TextEditingController controller;
  ParamKind kind;

  /// A new figure's: a choice's options, its default, and a flag's wording.
  final List<_ChoiceRow> choices = [];
  Object? defaultValue;
  final TextEditingController label = TextEditingController();

  /// Bumped when the default changes from outside its own field (a kind
  /// changed, a default cleared, its choice removed), so the field is rebuilt
  /// then, and only then: never while the user is choosing or typing in it.
  int defaultEpoch = 0;

  /// The name's field: a name it can't be saved with is said once the field
  /// is left, not while a valid name passes through one ("is" on the way to
  /// "isolated").
  final FocusNode nameFocus = FocusNode();

  String get key => controller.text.trim();

  void dispose() {
    controller.dispose();
    nameFocus.dispose();
    label.dispose();
    for (final choice in choices) {
      choice.controller.dispose();
    }
  }
}

/// One option of a new figure's choice parameter: its stable id, kept as its
/// label is edited, so the dances using it keep their choice.
class _ChoiceRow {
  _ChoiceRow(this.id, String label)
    : controller = TextEditingController(text: label);

  final String id;
  final TextEditingController controller;
}

/// A slot filled from [param], directly or through its opposite.
class _Binding {
  const _Binding(this.param, this.source);

  final _ParamRow param;
  final CompoundBindingSource source;

  @override
  bool operator ==(Object other) =>
      other is _Binding &&
      identical(other.param, param) &&
      other.source == source;

  @override
  int get hashCode => Object.hash(identityHashCode(param), source);
}

class _CompoundEditorScreenState extends State<CompoundEditorScreen> {
  final _name = TextEditingController();
  final _definition = TextEditingController();
  final _description = TextEditingController();
  final _keywords = TextEditingController();
  final _notes = TextEditingController();
  final List<_ParamRow> _params = [];
  final List<FigureDraft> _drafts = [];

  /// Each figure's bound slots, keyed by the draft itself so a reorder keeps
  /// them with their figure.
  final Map<FigureDraft, Map<String, _Binding>> _bindings = {};

  /// Which kind of entry this is; chosen for a new one, fixed for one stored
  /// (but see [CompoundEditorScreen.convertToFigure]).
  late UserGlossaryEntryKind _kind =
      widget.convertToFigure || widget.copyOf != null
      ? UserGlossaryEntryKind.customFigure
      : switch (widget.initial?.kind) {
          UserGlossaryEntryKind.customFigure =>
            UserGlossaryEntryKind.customFigure,
          UserGlossaryEntryKind.term => UserGlossaryEntryKind.term,
          null when widget.termsOnly => UserGlossaryEntryKind.term,
          _ => UserGlossaryEntryKind.compound,
        };

  /// The dance form the entry is offered in (#1023, maintainer decision 8).
  late String _form = widget.initialForm?.name ?? defaultGlossaryEntryForm;

  /// The figures this entry is built from and checked against: those of the
  /// form it is made for ([_form]), as a dance of that form offers them, or
  /// contra's for a form this build does not know.
  Taxonomy get _taxonomy => shippedTaxonomies.forForm(_danceForm);

  DanceForm get _danceForm => DanceForm.values.firstWhere(
    (f) => f.name == _form,
    orElse: () => DanceForm.contra,
  );

  /// How many of [figures] (sub-figures included) are of a form this entry's
  /// figures can't use, and the first such form; null when there are none.
  ({int count, DanceForm form})? _otherFormFigures(List<Figure> figures) {
    var count = 0;
    DanceForm? form;
    void walk(List<Figure> list) {
      for (final figure in list) {
        if (_taxonomy.resolve(figure.move) == null &&
            shippedTaxonomies.anyForm.resolve(figure.move) != null) {
          count++;
          form ??= shippedTaxonomies.formOfMoveId(figure.move);
        }
        walk(figure.subFigures);
      }
    }

    walk(figures);
    return form == null ? null : (count: count, form: form!);
  }

  /// Renders this entry's figures with [_taxonomy].
  FigureRenderer get _renderer => glossaryRenderer(_danceForm);

  /// The dialect every field is shown in: the one for the form the entry is
  /// made for (#2294). Read once from the scope and held, so what is typed is
  /// stored in the words it was typed in; a change of form shows each field
  /// again in the new form's dialect ([_formChanged]) and holds that.
  Dialect? _shownDialect;

  Dialect _dialect(BuildContext context) =>
      _shownDialect ??= ActiveDialectScope.of(context).forForm(_danceForm);

  /// The form changed to [form]: every field is shown again in the new
  /// form's dialect, from what it means in the old one, so no text typed in
  /// one dialect is stored as if it were typed in another.
  void _formChanged(String form) {
    final from = _dialect(context);
    // The wording is read while the form still is the one it was written
    // for: its conditions are checked against that form's groups of dancers.
    final storedWordings = [
      for (final input in [_template, _gerund])
        input.text.trim().isEmpty ? null : _wordingCheck(input, from).stored,
    ];
    _form = form;
    final to = ActiveDialectScope.of(context).forForm(_danceForm);
    if (from != to) _reshowFields(from, to, storedWordings);
    _shownDialect = to;
    _changed();
  }

  void _reshowFields(Dialect from, Dialect to, List<String?> storedWordings) {
    String entryText(String text) => text.isEmpty
        ? text
        : _renderer.renderFreeText(canonicalizeGlossaryText(text, from), to);
    String noteText(String text) => text.isEmpty
        ? text
        : _renderer.renderFreeText(canonicalizeText(text, from), to);
    _name.text = entryText(_name.text);
    _definition.text = entryText(_definition.text);
    _description.text = entryText(_description.text);
    _keywords.text = entryText(_keywords.text);
    _notes.text = entryText(_notes.text);
    for (final row in _params) {
      row.label.text = entryText(row.label.text);
      for (final choice in row.choices) {
        choice.controller.text = entryText(choice.controller.text);
      }
      final value = row.defaultValue;
      if (value is String && row.kind == ParamKind.text) {
        row.defaultValue = entryText(value);
        row.defaultEpoch++;
      }
    }
    void reshowNotes(List<FigureDraft> drafts) {
      for (final draft in drafts) {
        draft.note = noteText(draft.note);
        // A forward and back's `custom` words (#2808) are saved through the
        // same chokepoint as a note, so they are shown the same way.
        final words = draft.params[forwardAndBackFormationTextParam];
        if (words is String && words.isNotEmpty) {
          draft.params[forwardAndBackFormationTextParam] = noteText(words);
        }
        reshowNotes(draft.containerChildren ?? const []);
      }
    }

    reshowNotes(_drafts);
    final vocabulary = _templateVocabulary(to);
    // Each wording's literal words move too; its conditions and slots are kept.
    for (final (i, input) in [_template, _gerund].indexed) {
      final stored = storedWordings[i];
      final moved = stored == null
          ? null
          : mapUserFigureTemplateText(stored, entryText);
      input.text = moved == null
          ? entryText(input.text)
          : wordingForEditing(moved, vocabulary);
      input.shown = moved == null ? null : (stored: moved, shown: input.text);
      input.read = input.shown;
      input.words = _wordsOf(vocabulary);
    }
  }

  /// A new figure's wording template, shown in the active dialect, its
  /// wording for saying how another figure is danced (#2996), and its default
  /// beats.
  final _template = _WordingInput();
  final _gerund = _WordingInput();

  /// Whether the gerundive wording's field is open; it is stored only when
  /// something is typed there.
  bool _gerundOpen = false;
  final _beats = TextEditingController(text: '8');

  bool _dirty = false;

  /// Lets Save settle a Move box still being typed in, as leaving it would.
  final _pendingMoveText = PendingMoveTextController();
  bool _saving = false;
  bool _showRequired = false;
  List<String> _errors = const [];
  bool _seeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    final initial = widget.initial ?? widget.copyOf;
    if (initial == null) return;
    // The form comes first, so every field is shown through its renderer.
    _form = glossaryEntryForm(initial.payload);
    final dialect = _dialect(context);
    String shown(String text) => _renderer.renderFreeText(text, dialect);
    _name.text = shown(initial.name);
    _definition.text = shown(initial.definition);
    _description.text = shown(initial.description);
    _keywords.text = [for (final k in initial.keywords) shown(k)].join(', ');
    _notes.text = initial.notes == null ? '' : shown(initial.notes!);
    // A term has no figure to load, nor does one being given its first.
    if (initial.kind == UserGlossaryEntryKind.term) return;
    if (_kind == UserGlossaryEntryKind.customFigure) {
      _seedFigure(initial.payload, shown, dialect);
    } else {
      _seedDefinition(initial.payload, shown);
    }
  }

  /// Loads a stored new figure leniently, as [_seedDefinition] does a
  /// compound, so a broken one can be repaired. Its words are shown in the
  /// active dialect through [shown]; the template's slots are kept as
  /// written.
  void _seedFigure(
    Object? payload,
    String Function(String) shown,
    Dialect dialect,
  ) {
    if (payload is! Map) return;
    if (payload['template'] case final String template) {
      _template.text = mapUserFigureTemplateText(template, shown);
    }
    if (payload['gerundTemplate'] case final String gerund
        when gerund.trim().isNotEmpty) {
      _gerund.text = mapUserFigureTemplateText(gerund, shown);
      _gerundOpen = true;
    }
    if (payload['defaultBeats'] case final int beats) _beats.text = '$beats';
    final seen = <String>{};
    for (final raw
        in payload['params'] is List
            ? payload['params'] as List
            : const <Object?>[]) {
      if (raw case {'key': final String key, 'kind': final String kindName}) {
        final kind = compoundParamKinds
            .where((k) => k.name == kindName)
            .firstOrNull;
        if (kind == null || !seen.add(key)) continue;
        final row = _ParamRow(key, kind);
        if (raw['choices'] case final List<Object?> choices) {
          for (final choice in choices) {
            if (choice case {
              'id': final String id,
              'label': final String label,
            }) {
              row.choices.add(_ChoiceRow(id, shown(label)));
            }
          }
        }
        final defaultValue = raw['default'];
        row.defaultValue = defaultValue is String && kind == ParamKind.text
            ? shown(defaultValue)
            : defaultValue;
        if (raw['label'] case final String label) row.label.text = shown(label);
        _params.add(row);
      }
    }
    // Conditions are shown in words once the parameters are known.
    final vocabulary = _templateVocabulary(dialect);
    for (final input in [_template, _gerund]) {
      final stored = input.text;
      input.text = wordingForEditing(stored, vocabulary);
      input.shown = (stored: stored, shown: input.text);
      input.read = input.shown;
      input.words = _wordsOf(vocabulary);
    }
  }

  /// What the wording's conditions may test, from the parameters as now
  /// edited, with their values' words in [dialect].
  ///
  /// With [except], the rows at those indexes are left out: what the help
  /// under the wording offers, which never suggests a name the figure can't
  /// be saved with.
  WordingVocabulary _templateVocabulary(
    Dialect dialect, {
    Set<int> except = const {},
  }) {
    String stored(String text) => canonicalizeGlossaryText(text, dialect);
    return _renderer.userFigureWordingVocabulary(
      UserFigureDefinition(
        // The groups a condition may test are the form's own (#2294).
        form: _form,
        template: '{$userFigureMoveSlot}',
        defaultBeats: 0,
        params: [
          for (final (i, p) in _params.indexed)
            if (!except.contains(i)) _figureParam(p, stored),
        ],
      ),
      dialect,
    );
  }

  /// The wording typed in [input], read against the parameters as now edited:
  /// its stored form, or why it can't be saved. One still as loaded is its
  /// stored form ([_WordingInput.shown]).
  WordingCheck _wordingCheck(_WordingInput input, Dialect dialect) {
    final text = input.text.replaceAll(_lineBreaks, ' ').trim();
    final vocabulary = _templateVocabulary(dialect);
    final shown = input.shown;
    final nodes = shown == null ? null : parseStoredWording(shown.stored);
    // Kept while its conditions still fit the parameters; once one tests a
    // parameter since removed, it is read again, to say which.
    if (shown != null &&
        shown.shown.trim() == text &&
        nodes != null &&
        wordingConditionsFit(nodes, vocabulary.subjects)) {
      return WordingCheck(shown.stored.trim(), const []);
    }
    return checkWording(text, vocabulary);
  }

  /// Loads a stored definition leniently, so a broken one can be repaired:
  /// every parameter, figure and binding that still reads is kept, and the
  /// rest is left for the user to put back.
  ///
  /// A figure's note is stored canonical, as a dance's are, and is shown in
  /// the active dialect through [shown].
  void _seedDefinition(Object? payload, String Function(String) shown) {
    if (payload is! Map) return;
    final byKey = <String, _ParamRow>{};
    for (final raw
        in payload['params'] is List
            ? payload['params'] as List
            : const <Object?>[]) {
      if (raw case {'key': final String key, 'kind': final String kindName}) {
        final kind = compoundParamKinds
            .where((k) => k.name == kindName)
            .firstOrNull;
        if (kind == null || byKey.containsKey(key)) continue;
        final row = _ParamRow(key, kind);
        byKey[key] = row;
        _params.add(row);
      }
    }
    final draftsByIndex = <int, FigureDraft>{};
    final rawFigures = payload['figures'] is List
        ? payload['figures'] as List
        : const <Object?>[];
    for (var i = 0; i < rawFigures.length; i++) {
      final raw = rawFigures[i];
      if (raw is! Map) continue;
      try {
        final figure = _taxonomy.normalizeFigureV35(
          figureFromJson(raw.cast<String, Object?>()),
        );
        if (figure.move == customMove || isContainerMove(figure.move)) {
          continue;
        }
        final draft = FigureDraft.fromFigure(figure);
        draft.note = shown(draft.note);
        final words = draft.params[forwardAndBackFormationTextParam];
        if (words is String && words.isNotEmpty) {
          draft.params[forwardAndBackFormationTextParam] = shown(words);
        }
        draftsByIndex[i] = draft;
        _drafts.add(draft);
      } on Object {
        // diagnostics: silent — a figure that no longer reads is left out; the
        // entry stays broken, and is shown as needing repair, until the user
        // saves a repaired one.
        continue;
      }
    }
    for (final raw
        in payload['bindings'] is List
            ? payload['bindings'] as List
            : const <Object?>[]) {
      if (raw case {
        'figure': final int index,
        'slot': final String slot,
        'param': final String key,
        'source': final String sourceName,
      }) {
        final draft = draftsByIndex[index];
        final param = byKey[key];
        final source = CompoundBindingSource.values
            .where((s) => s.name == sourceName)
            .firstOrNull;
        if (draft == null || param == null || source == null) continue;
        (_bindings[draft] ??= {})[slot] = _Binding(param, source);
      }
    }
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _definition,
      _description,
      _keywords,
      _notes,
      _template.controller,
      _gerund.controller,
      _beats,
    ]) {
      c.dispose();
    }
    _pendingMoveText.dispose();
    for (final p in _params) {
      p.dispose();
    }
    super.dispose();
  }

  /// Anything but the wording edited: a parameter or a choice may have been
  /// renamed, so the wording, while as last read, is shown again in the new
  /// words from what it means ([_WordingInput.read]).
  void _changed() {
    _reshowWording(_template);
    _reshowWording(_gerund);
    _edited();
  }

  void _edited() => setState(() {
    _dirty = true;
    _errors = const [];
  });

  /// The wording in [input] edited: what it now reads as is remembered, so a
  /// later rename shows it again keeping that meaning. It isn't rewritten while
  /// being typed.
  void _wordingEdited(_WordingInput input) {
    final dialect = _dialect(context);
    final stored = _wordingCheck(input, dialect).stored;
    if (stored != null) {
      input.read = (stored: stored, shown: input.text);
      input.words = _wordsOf(_templateVocabulary(dialect));
    }
    _edited();
  }

  static String _wordsOf(WordingVocabulary vocabulary) => [
    for (final name in vocabulary.names)
      '${name.name}:${[for (final v in name.values) '${v.value}=${v.word}'].join(',')}',
  ].join(';');

  void _reshowWording(_WordingInput input) {
    final read = input.read;
    if (read == null || read.shown != input.text) return;
    final nodes = parseStoredWording(read.stored);
    if (nodes == null || !wordingHasConditions(nodes)) return;
    final dialect = _dialect(context);
    final vocabulary = _templateVocabulary(dialect);
    final words = _wordsOf(vocabulary);
    if (words == input.words) return;
    input.words = words;
    // A condition testing what was just removed keeps its words, which the
    // check then reports.
    if (!wordingConditionsFit(nodes, vocabulary.subjects)) return;
    final shown = wordingForEditing(read.stored, vocabulary);
    if (shown == input.text) return;
    if (input.shown?.shown == input.text) {
      input.shown = (stored: input.shown!.stored, shown: shown);
    }
    input.read = (stored: read.stored, shown: shown);
    input.text = shown;
  }

  // ---------------------------------------------------------------- model --

  /// The slots of [draft]'s move a parameter may fill, in the move's order:
  /// every slot but beats, none an alias pins without an inverse pair, and
  /// no mirror center on a figure that is not mirrored.
  List<MapEntry<String, ParamSpec>> _slotsOf(FigureDraft draft) {
    final move = draft.move;
    if (move == null || draft.isContainerDraft || move == customMove) {
      return const [];
    }
    final def = _taxonomy.resolve(move);
    if (def == null) return const [];
    final alias = _taxonomy.aliases[move];
    return [
      for (final slot in def.params.entries)
        if (slot.key != 'beats' &&
            !(alias != null &&
                alias.inversePairId == null &&
                alias.pinnedParams.containsKey(slot.key)) &&
            // A mirror figure's center (taxonomy v41, #2829) is a slot only
            // while the figure is mirrored, as in the figure editor.
            !hidesMirrorCenter(def.id, slot.key, draft.params) &&
            // Whom a hall walk faces (v41, #2911) only beside a face ender.
            !hidesHallFaceWhom(slot.key, draft.params))
          slot,
    ];
  }

  /// The definition as it stands, with [override] in place of the binding of
  /// [draft]'s [slot] when given (null [override] unbinds it).
  ///
  /// [canonicalizeNote] stores each figure's note as a dance's figure notes
  /// are stored, which the save passes, since an expansion copies the note
  /// into a dance.
  CompoundDefinition _definitionNow({
    FigureDraft? draft,
    String? slot,
    _Binding? override,
    String Function(String)? canonicalizeNote,
  }) {
    final figures = <Figure>[];
    final indexOf = <FigureDraft, int>{};
    for (final d in _drafts) {
      final figure = canonicalizeNote == null
          ? d.toFigure()
          : d.toFigure(canonicalizeNote: canonicalizeNote);
      if (figure == null) continue;
      indexOf[d] = figures.length;
      figures.add(figure);
    }
    final bindings = <CompoundSlotBinding>[];
    for (final MapEntry(key: d, value: slots) in _bindings.entries) {
      final index = indexOf[d];
      if (index == null) continue;
      final valid = {for (final s in _slotsOf(d)) s.key};
      final effective = {...slots};
      if (identical(d, draft) && slot != null) {
        if (override == null) {
          effective.remove(slot);
        } else {
          effective[slot] = override;
        }
      }
      for (final MapEntry(key: slotKey, value: binding) in effective.entries) {
        if (!valid.contains(slotKey) || !_params.contains(binding.param)) {
          continue;
        }
        bindings.add(
          CompoundSlotBinding(
            figureIndex: index,
            slotKey: slotKey,
            paramKey: binding.param.key,
            source: binding.source,
          ),
        );
      }
    }
    if (draft != null && slot != null && override != null) {
      final index = indexOf[draft];
      final present = bindings.any(
        (b) => b.figureIndex == index && b.slotKey == slot,
      );
      if (index != null && !present) {
        bindings.add(
          CompoundSlotBinding(
            figureIndex: index,
            slotKey: slot,
            paramKey: override.param.key,
            source: override.source,
          ),
        );
      }
    }
    return CompoundDefinition(
      params: [
        for (final p in _params) CompoundParam(key: p.key, kind: p.kind),
      ],
      figures: figures,
      bindings: bindings,
      form: _form,
      extra: compoundPayloadExtra(widget.initial?.payload),
    );
  }

  /// The new figure as it stands, its words passed through [store] (the save
  /// canonicalizes them; the preview passes the same). With [dialect], its
  /// wording is stored as [_wordingCheck] reads it there, conditions by
  /// meaning; one that can't be read is kept as typed, which the save
  /// refuses with [_wordingCheck]'s reason.
  UserFigureDefinition _figureNow(
    String Function(String) store, {
    Dialect? dialect,
  }) {
    final source = widget.initial ?? widget.copyOf;
    final initialPayload = source?.payload;
    // A term given a figure keeps the keys it stored that a figure does not
    // define itself (userFigurePayloadExtra); it adopts no copiedFrom, since
    // a term names no built-in figure.
    final copiedFrom =
        initialPayload is Map &&
            source?.kind == UserGlossaryEntryKind.customFigure
        ? initialPayload['copiedFrom']
        : null;
    return UserFigureDefinition(
      form: _form,
      // One line: a break reads as a space, not as nothing.
      template: mapUserFigureTemplateText(
        (dialect == null ? null : _wordingCheck(_template, dialect).stored) ??
            _template.text.replaceAll(_lineBreaks, ' ').trim(),
        store,
      ),
      gerundTemplate: _gerund.text.trim().isEmpty
          ? null
          : mapUserFigureTemplateText(
              (dialect == null
                      ? null
                      : _wordingCheck(_gerund, dialect).stored) ??
                  _gerund.text.replaceAll(_lineBreaks, ' ').trim(),
              store,
            ),
      defaultBeats: int.tryParse(_beats.text.trim()) ?? -1,
      params: [for (final p in _params) _figureParam(p, store)],
      copiedFrom: copiedFrom is String ? copiedFrom : null,
      extra: userFigurePayloadExtra(initialPayload),
    );
  }

  /// Whether the row [index], [row], says its name can't be saved, one of
  /// [bad] ([_badFigureParams]): said before Save, so a name the wording
  /// can't use ("center hand") isn't first met as a slot that fails, but
  /// only once its field is left, so a valid name typed through an invalid
  /// one ("is" on the way to "isolated") doesn't flash it, or once Save has
  /// refused it, which doesn't take the focus from the field. An empty one is
  /// said on Save, in its list.
  bool _badNameShown(_ParamRow row, int index, Set<int> bad) =>
      row.key.isNotEmpty &&
      bad.contains(index) &&
      (!row.nameFocus.hasFocus || _errors.isNotEmpty);

  /// The rows of a new figure's parameters whose names it can't be saved
  /// with ([UserFigureIssueCodes.badParamKey]), by index: badly shaped (a
  /// space, as in "center hand"), reserved, or taken.
  Set<int> _badFigureParams() => {
    for (final issue in validateUserFigure(_figureNow((text) => text)))
      if (issue.code == UserFigureIssueCodes.badParamKey)
        if (issue.data['index'] case final int index) index,
  };

  UserFigureParam _figureParam(_ParamRow row, String Function(String) store) {
    final choices = row.kind == ParamKind.choice
        ? [
            for (final c in row.choices)
              UserFigureChoice(
                id: c.id,
                label: store(c.controller.text.trim()),
              ),
          ]
        : const <UserFigureChoice>[];
    final label = row.label.text.trim();
    var defaultValue = row.defaultValue;
    if (defaultValue is String && row.kind == ParamKind.text) {
      defaultValue = defaultValue.trim().isEmpty
          ? null
          : store(defaultValue.trim());
    }
    final withoutDefault = UserFigureParam(
      key: row.key,
      kind: row.kind,
      choices: choices,
      label: row.kind == ParamKind.flag && label.isNotEmpty
          ? store(label)
          : null,
    );
    // A default the parameter's kind, choices or form's dancer groups no
    // longer take is dropped, not saved broken: a kind or form changed after
    // the default was chosen.
    if (defaultValue == null ||
        !withoutDefault.specIn(_form).validate(defaultValue)) {
      return withoutDefault;
    }
    return UserFigureParam(
      key: withoutDefault.key,
      kind: withoutDefault.kind,
      choices: withoutDefault.choices,
      defaultValue: defaultValue,
      label: withoutDefault.label,
    );
  }

  /// How the new figure reads with its defaults, alone and as it says how
  /// another figure is danced (#2996), or null while it can't be rendered.
  ({String line, String gerundLine})? _preview(Dialect dialect) {
    String stored(String text) => canonicalizeGlossaryText(text, dialect);
    if (_wordingCheck(_template, dialect).hasErrors) return null;
    final figure = _figureNow(stored, dialect: dialect);
    if (validateUserFigure(
      figure,
    ).any((i) => i.severity == ValidationSeverity.error)) {
      return null;
    }
    const previewId = 'preview';
    final catalog = UserFigureCatalog.fromEntries([
      UserGlossaryEntry(
        id: previewId,
        kindName: UserGlossaryEntryKind.customFigure.name,
        name: stored(_name.text.trim()),
        definition: '',
        description: '',
        payload: {
          ...figure.toJson(),
          // One that can't be read shows the app's reading.
          if (_gerund.text.trim().isEmpty ||
              _wordingCheck(_gerund, dialect).hasErrors)
            'gerundTemplate': null,
        },
        createdAt: DateTime.utc(2000),
      ),
    ]);
    final renderer = FigureRenderer(_taxonomy, userFigures: catalog);
    final use = userFigureUseFigure(
      id: previewId,
      args: {
        for (final p in figure.params)
          if (p.defaultValue != null) p.key: p.defaultValue,
      },
      text: '',
    );
    if (renderer.renderUserFigureCanonical(use) == null) return null;
    return (
      line: renderer.render(use, dialect),
      gerundLine: gerundPreview(renderer, use, dialect),
    );
  }

  /// Why [candidate] cannot fill [draft]'s [slot], or null when it can.
  String? _unavailableReason(
    AppLocalizations l10n,
    FigureDraft draft,
    String slot,
    ParamSpec spec,
    _Binding candidate,
  ) {
    final param = candidate.param;
    if (param.key.isEmpty) return l10n.compoundBindingNoName;
    if (param.kind != spec.kind) {
      return l10n.compoundBindingWrongKind(
        compoundParamKindLabel(l10n, param.kind),
        compoundParamKindLabel(l10n, spec.kind),
      );
    }
    if (candidate.source == CompoundBindingSource.opposite &&
        ParamOpposites.coverage(param.kind) == OppositeCoverage.none) {
      return l10n.compoundBindingNoOpposite;
    }
    final allowed = allowedValues(
      _definitionNow(draft: draft, slot: slot, override: candidate),
      param.key,
      _taxonomy,
    );
    if (allowed != null && allowed.isEmpty) {
      return l10n.compoundBindingNoSharedValues;
    }
    return null;
  }

  // ---------------------------------------------------------------- save --

  Future<void> _save() async {
    // Claimed before the first await, so a second tap cannot pass the checks
    // while the first is still running and save a second entry.
    if (_saving) return;
    // Tapping Save does not always take focus from a Move box (AUTH-1), so
    // text typed there and not yet applied is settled first.
    _pendingMoveText.settle();
    setState(() => _saving = true);
    var saved = false;
    try {
      saved = await _trySave();
    } finally {
      if (!saved && mounted) setState(() => _saving = false);
    }
  }

  /// Validates, asks about unused parameters, and stores the entry; true once
  /// it is stored and the editor closed.
  Future<bool> _trySave() async {
    final l10n = AppLocalizations.of(context);
    final dialect = _dialect(context);
    final repos = RepositoriesScope.of(context);
    final navigator = Navigator.of(context);

    final errors = <String>[];
    final name = _name.text.trim();
    final requiredMissing = name.isEmpty || _definition.text.trim().isEmpty;
    if (requiredMissing) errors.add(l10n.compoundEditorRequired);

    final keys = [for (final p in _params) p.key];
    if (_kind == UserGlossaryEntryKind.compound &&
        (keys.any((k) => k.isEmpty) || keys.toSet().length != keys.length)) {
      errors.add(l10n.compoundEditorParamNames);
    }

    if (name.isNotEmpty) {
      // Compared as stored, canonical: two names typed differently can store
      // alike ("Larks swing", "Gents swing" under Larks/Robins), and the
      // Glossary flags a duplicate by its stored name.
      final others = (await repos.userGlossary.listAll())
          .where((e) => e.id != widget.initial?.id)
          .toList();
      if (!mounted) return false;
      Set<GlossaryNameSource> collisionsWith(
        Iterable<UserGlossaryEntry> entries,
      ) => glossaryNameCollisions(
        canonicalizeGlossaryText(name, dialect),
        taxonomy: _taxonomy,
        dialects: [
          dialect,
          ...?DialectLibraryScope.maybeOf(context)?.allCustomDialects,
        ],
        shorthandTokens: ShorthandMappingsScope.tokensOf(context),
        userEntryNames: entries.map((e) => e.name),
        // A dialect's own name for this figure is not a clash with it.
        exceptUserFigureId: widget.initial?.id,
      );
      if (collisionsWith(others).isNotEmpty) {
        // A term is listed only while the Glossary is shown, and a figure
        // while Custom Figures is on, so a clash with one that is hidden says
        // where it is.
        final glossaryShown = ShowGlossaryScope.of(context);
        final figuresShown = customFiguresShown(context);
        bool isShown(UserGlossaryEntry e) =>
            e.kind == UserGlossaryEntryKind.term ? glossaryShown : figuresShown;
        errors.add(
          collisionsWith(others.where(isShown)).isNotEmpty
              ? l10n.compoundEditorNameTaken(name)
              : others.any(
                  (e) =>
                      !isShown(e) &&
                      e.kind == UserGlossaryEntryKind.term &&
                      collisionsWith([e]).isNotEmpty,
                )
              ? l10n.compoundEditorNameTakenHiddenTerm(name)
              : l10n.compoundEditorNameTakenHidden(name),
        );
      }
    }

    final Map<String, Object?> payload;
    final List<String> unused;
    if (_kind == UserGlossaryEntryKind.term) {
      payload = glossaryTermPayload(_form, previous: widget.initial?.payload);
      unused = const [];
    } else if (_kind == UserGlossaryEntryKind.customFigure) {
      final templateError = _wordingCheck(_template, dialect).error;
      if (templateError != null) {
        errors.add(wordingIssueMessage(l10n, templateError));
      }
      final figure = _figureNow(
        (text) => canonicalizeGlossaryText(text, dialect),
        dialect: dialect,
      );
      // Checked here, not by [validateUserFigure]: a stored figure stays
      // readable whatever its gerundive wording holds.
      if (_gerund.text.trim().isNotEmpty) {
        final gerundError = _wordingCheck(_gerund, dialect).error;
        // Its stored words can be longer than those typed, and a stored
        // wording over the limit would be cut.
        final tooLong =
            (figure.gerundTemplate?.length ?? 0) > kMaxMoveWordingLength;
        final message = gerundError != null
            ? wordingIssueMessage(l10n, gerundError)
            : tooLong
            ? l10n.compoundEditorTooLong
            : _unknownGerundSlots(l10n, figure.slots);
        if (message != null) {
          errors.add('${l10n.gerundWordingLabel}: $message');
        }
      }
      final issues = validateUserFigure(figure);
      for (final issue in issues) {
        if (issue.severity != ValidationSeverity.error) continue;
        // The wording's own reason is reported above.
        if (templateError != null &&
            (issue.code == UserFigureIssueCodes.badTemplate ||
                issue.code == UserFigureIssueCodes.badCondition ||
                issue.code == UserFigureIssueCodes.unknownSlot)) {
          continue;
        }
        final message = switch (issue.code) {
          UserFigureIssueCodes.badTemplate ||
          UserFigureIssueCodes.badCondition => l10n.userFigureEditorBadWording,
          UserFigureIssueCodes.unknownSlot => l10n.userFigureEditorUnknownSlot(
            '{${issue.data['slot']}}',
          ),
          UserFigureIssueCodes.badParamKey ||
          UserFigureIssueCodes.badParamKind => l10n.userFigureEditorParamNames,
          UserFigureIssueCodes.badChoices => l10n.userFigureEditorBadChoices(
            '${issue.data['param']}',
          ),
          UserFigureIssueCodes.badBeats => l10n.userFigureEditorBadBeats,
          UserFigureIssueCodes.tooLarge => l10n.compoundEditorTooLarge,
          UserFigureIssueCodes.tooLong => l10n.compoundEditorTooLong,
          // A label over its bound; an empty one is not saved at all.
          _ => l10n.compoundEditorTooLong,
        };
        if (!errors.contains(message)) errors.add(message);
      }
      unused = [
        for (final issue in issues)
          if (issue.code == UserFigureIssueCodes.unusedParam)
            '${issue.data['param']}',
      ];
      payload = figure.toJson();
    } else {
      final definition = _definitionNow(
        canonicalizeNote: (note) => canonicalizeText(note.trim(), dialect),
      );
      final issues = validateCompound(definition, _taxonomy);
      // Figures of another form, left by a change of the form dropdown, are
      // named as such rather than as merely invalid.
      final otherForm = _otherFormFigures(definition.figures);
      if (otherForm != null) {
        errors.add(
          l10n.compoundEditorOtherFormFigures(
            otherForm.count,
            danceFormLabel(l10n, otherForm.form),
            danceFormLabel(l10n, _danceForm),
          ),
        );
      }
      for (final issue in issues) {
        if (issue.severity != ValidationSeverity.error) continue;
        final message = switch (issue.code) {
          CompoundIssueCodes.empty => l10n.compoundEditorNoFigures,
          CompoundIssueCodes.badParamKey => null, // reported above
          CompoundIssueCodes.emptyDomain => l10n.compoundEditorEmptyDomain(
            '${issue.data['param']}',
          ),
          CompoundIssueCodes.tooLarge => l10n.compoundEditorTooLarge,
          // A binding that a later edit (a figure's move, a parameter's kind)
          // made unusable; the dropdown shows it disabled, with why.
          CompoundIssueCodes.typeMismatch ||
          CompoundIssueCodes.noOpposite ||
          CompoundIssueCodes.danglingBinding ||
          CompoundIssueCodes.doubleBinding ||
          CompoundIssueCodes.beatsBinding ||
          CompoundIssueCodes.pinnedSlot => l10n.compoundEditorBindingInvalid,
          _ when otherForm != null => null, // reported above
          _ => l10n.compoundEditorInvalidFigures,
        };
        if (message != null && !errors.contains(message)) errors.add(message);
      }

      unused = [
        for (final issue in issues)
          if (issue.code == CompoundIssueCodes.unusedParam)
            '${issue.data['param']}',
      ];
      payload = definition.toJson();
    }

    if (errors.isNotEmpty) {
      setState(() {
        _errors = errors;
        _showRequired = requiredMissing;
      });
      return false;
    }

    if (unused.isNotEmpty) {
      final saveAnyway = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.compoundEditorUnusedTitle),
          content: Text(
            _kind == UserGlossaryEntryKind.customFigure
                ? l10n.userFigureEditorUnusedBody(unused.join(', '))
                : l10n.compoundEditorUnusedBody(unused.join(', ')),
          ),
          actions: [
            TextButton(
              key: const ValueKey('compound-unused-back'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.compoundEditorUnusedBack),
            ),
            FilledButton(
              key: const ValueKey('compound-unused-save'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.compoundEditorUnusedSave),
            ),
          ],
        ),
        animationStyle: AppMotion.styleFor(context),
      );
      if (saveAnyway != true || !mounted) return false;
    }

    String stored(String text) =>
        canonicalizeGlossaryText(text.trim(), dialect);
    final notes = _notes.text.trim();
    final entry = UserGlossaryEntry(
      id: widget.initial?.id ?? uuidV4(),
      kindName: _kind.name,
      name: stored(name),
      definition: stored(_definition.text),
      description: stored(_description.text),
      keywords: [
        for (final k in _keywords.text.split(','))
          if (k.trim().isNotEmpty) stored(k),
      ],
      notes: notes.isEmpty ? null : stored(notes),
      payload: payload,
      createdAt: widget.initial?.createdAt ?? DateTime.now().toUtc(),
    );
    try {
      await repos.userGlossary.upsert(entry);
    } on UserGlossaryEntryInvalid catch (e) {
      // diagnostics: silent — shown inline; a field over its bound is the
      // user's to shorten, and a full Glossary is theirs to make room in.
      if (mounted) {
        setState(
          () => _errors = [
            e.isOverBudget
                ? l10n.glossaryOverBudget
                : l10n.compoundEditorTooLong,
          ],
        );
      }
      return false;
    }
    _dirty = false;
    navigator.pop(entry);
    return true;
  }

  Future<bool> _confirmDiscard() async {
    final l10n = AppLocalizations.of(context);
    final choice = await confirmDiscardChanges(
      context,
      title: l10n.danceEditorDiscardChangesTitle,
      message: l10n.compoundEditorDiscardBody,
      keepEditingLabel: l10n.commonCancel,
      discardLabel: l10n.danceEditorDiscard,
      discardKey: const ValueKey('compound-discard'),
    );
    return choice == DiscardChangesChoice.discard;
  }

  // ---------------------------------------------------------------- build --

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final dialect = _dialect(context);
    final badFigureParams = _kind == UserGlossaryEntryKind.customFigure
        ? _badFigureParams()
        : const <int>{};

    Widget heading(String title, String help) => Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(help, style: theme.textTheme.bodySmall),
        ],
      ),
    );

    Widget field(
      String key,
      TextEditingController controller,
      String label, {
      String? helper,
      bool required = false,
      int maxLength = maxUserGlossaryTextLength,
      int? maxLines = 1,
    }) => Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      child: TextField(
        key: ValueKey(key),
        controller: controller,
        maxLength: maxLength,
        minLines: 1,
        maxLines: maxLines,
        onChanged: (_) => _changed(),
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          errorText: required && _showRequired && controller.text.trim().isEmpty
              ? l10n.compoundEditorFieldRequired
              : null,
          border: const OutlineInputBorder(),
        ),
      ),
    );

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (!await _confirmDiscard()) return;
        if (!context.mounted) return;
        _dirty = false;
        Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.convertToFigure
                ? l10n.glossaryTermMakeFigureTitle
                : widget.initial == null
                ? (_kind == UserGlossaryEntryKind.term
                      ? l10n.glossaryTermTitleNew
                      : l10n.compoundEditorTitleNew)
                : l10n.compoundEditorTitleEdit,
          ),
          actions: [
            // An icon when "Save" doesn't fit, as at a large text size on a
            // phone, so the toolbar never overflows.
            AppBarTextAction(
              key: const ValueKey('compound-editor-save'),
              label: l10n.commonSave,
              icon: Icons.check,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
        body: ListView(
          key: const ValueKey('compound-editor'),
          children: [
            // Always a child, so the reasons coming and going never shift
            // the list's children after it: a shift rebuilds the field being
            // typed in and its focus falls to another field, which then takes
            // what is typed next.
            if (_errors.isEmpty)
              const SizedBox.shrink()
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  0,
                ),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    key: const ValueKey('compound-editor-errors'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final e in _errors)
                        Text(
                          e,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                    ],
                  ),
                ),
              ),
            field(
              'compound-name',
              _name,
              l10n.compoundEditorName,
              required: true,
              maxLength: maxUserGlossaryNameLength,
            ),
            field(
              'compound-definition',
              _definition,
              l10n.compoundEditorDefinition,
              helper: l10n.compoundEditorDefinitionHelper,
              required: true,
              maxLines: 3,
            ),
            field(
              'compound-description',
              _description,
              l10n.compoundEditorDescription,
              maxLines: 8,
            ),
            field(
              'compound-keywords',
              _keywords,
              l10n.compoundEditorKeywords,
              helper: l10n.compoundEditorKeywordsHelper,
              maxLength: maxUserGlossaryNameLength * 4,
            ),
            field(
              'compound-notes',
              _notes,
              l10n.compoundEditorNotes,
              helper: l10n.compoundEditorOptional,
              maxLines: 6,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                0,
              ),
              child: AppDropdownField<String>(
                key: const ValueKey('glossary-entry-form'),
                value: _form,
                decoration: InputDecoration(
                  labelText: l10n.glossaryEntryFormLabel,
                  helperText: l10n.glossaryEntryFormHelper,
                  border: const OutlineInputBorder(),
                ),
                entries: [
                  for (final form in DanceForm.values)
                    AppDropdownEntry(
                      value: form.name,
                      label: danceFormLabel(l10n, form),
                    ),
                  // A form a later build added is kept, as written.
                  if (!DanceForm.values.any((f) => f.name == _form))
                    AppDropdownEntry(value: _form, label: _form),
                ],
                onChanged: _formChanged,
              ),
            ),
            if (_kind != UserGlossaryEntryKind.term) ...[
              heading(l10n.compoundEditorParams, l10n.compoundEditorParamsHelp),
              for (final (i, row) in _params.indexed) ...[
                Padding(
                  key: ValueKey('compound-param-$i'),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.xs,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 3,
                            child: Focus(
                              // Leaving the field shows what is wrong with it.
                              canRequestFocus: false,
                              skipTraversal: true,
                              onFocusChange: (_) => setState(() {}),
                              // A screen reader hears why with the field,
                              // as it would the field's own error line.
                              child: Semantics(
                                hint: _badNameShown(row, i, badFigureParams)
                                    ? l10n.userFigureEditorParamNames
                                    : null,
                                child: TextField(
                                  key: ValueKey('compound-param-$i-name'),
                                  controller: row.controller,
                                  maxLength:
                                      _kind ==
                                          UserGlossaryEntryKind.customFigure
                                      ? maxUserFigureParamKeyLength
                                      : maxCompoundParamKeyLength,
                                  focusNode: row.nameFocus,
                                  onChanged: (_) => _changed(),
                                  decoration: InputDecoration(
                                    labelText: l10n.compoundEditorParamName,
                                    // Marked here; why is said below the
                                    // row, where it has the width
                                    // ([_badNameShown]).
                                    error:
                                        _badNameShown(row, i, badFigureParams)
                                        ? const SizedBox.shrink()
                                        : null,
                                    border: const OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            flex: 2,
                            child: AppDropdownField<ParamKind>(
                              key: ValueKey('compound-param-$i-kind'),
                              value: row.kind,
                              decoration: InputDecoration(
                                labelText: l10n.compoundEditorParamKind,
                                border: const OutlineInputBorder(),
                                isDense: denseControls(context),
                              ),
                              entries: [
                                for (final kind in compoundParamKinds)
                                  AppDropdownEntry(
                                    value: kind,
                                    label: compoundParamKindLabel(l10n, kind),
                                  ),
                              ],
                              onChanged: (kind) {
                                if (kind != row.kind) {
                                  // A default of the old kind means nothing
                                  // in the new one, and could even pass for
                                  // one of it (a choice id as text).
                                  row.defaultValue = null;
                                  row.defaultEpoch++;
                                }
                                row.kind = kind;
                                _changed();
                              },
                            ),
                          ),
                          IconButton(
                            key: ValueKey('compound-param-$i-remove'),
                            tooltip: l10n.compoundEditorRemoveParam,
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () {
                              _params.removeAt(i);
                              for (final slots in _bindings.values) {
                                slots.removeWhere(
                                  (_, b) => identical(b.param, row),
                                );
                              }
                              // Disposed after the frame that stops
                              // building it.
                              WidgetsBinding.instance.addPostFrameCallback(
                                (_) => row.dispose(),
                              );
                              _changed();
                            },
                          ),
                        ],
                      ),
                      // Under the row, inside it so the list's children never
                      // shift as it comes and goes, and at the row's width:
                      // the whole rule, which a field's own error line would
                      // cut short on a phone.
                      if (_badNameShown(row, i, badFigureParams))
                        Padding(
                          key: ValueKey('compound-param-$i-name-error'),
                          padding: const EdgeInsetsDirectional.only(
                            top: AppSpacing.xxs,
                            end: AppSpacing.sm,
                          ),
                          // Not a live region: the field's hint says it, and
                          // Save's list announces it, not once per row.
                          child: Text(
                            l10n.userFigureEditorParamNames,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_kind == UserGlossaryEntryKind.customFigure)
                  _figureParamExtras(context, l10n, dialect, i, row),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: const ValueKey('compound-add-param'),
                    icon: const Icon(Icons.add),
                    label: Text(l10n.compoundEditorAddParam),
                    onPressed:
                        _params.length >=
                            (_kind == UserGlossaryEntryKind.customFigure
                                ? maxUserFigureParams
                                : maxCompoundParams)
                        ? null
                        : () {
                            _params.add(_ParamRow('', ParamKind.dancerSet));
                            _changed();
                          },
                  ),
                ),
              ),
            ],
            if (widget.initial == null &&
                widget.copyOf == null &&
                !widget.termsOnly) ...[
              heading(
                l10n.glossaryEntryKindHeading,
                widget.figuresOnly
                    ? l10n.glossaryEntryKindHelpFiguresOnly
                    : l10n.glossaryEntryKindHelp,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: SegmentedButton<UserGlossaryEntryKind>(
                  key: const ValueKey('glossary-entry-kind'),
                  segments: [
                    ButtonSegment(
                      value: UserGlossaryEntryKind.compound,
                      label: Text(l10n.glossaryEntryKindCombination),
                    ),
                    ButtonSegment(
                      value: UserGlossaryEntryKind.customFigure,
                      label: Text(l10n.glossaryEntryKindNewFigure),
                    ),
                    if (!widget.figuresOnly)
                      ButtonSegment(
                        value: UserGlossaryEntryKind.term,
                        label: Text(l10n.glossaryEntryKindTerm),
                      ),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (kinds) {
                    _kind = kinds.single;
                    _changed();
                  },
                ),
              ),
            ],
            if (_kind == UserGlossaryEntryKind.customFigure)
              ..._wordingSection(
                context,
                l10n,
                dialect,
                heading,
                badFigureParams,
              )
            else if (_kind == UserGlossaryEntryKind.compound) ...[
              heading(
                l10n.compoundEditorFigures,
                l10n.compoundEditorFiguresHelp,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: FigureListEditor(
                  drafts: _drafts,
                  pendingMoveTextController: _pendingMoveText,
                  taxonomy: _taxonomy,
                  phraseStructure: PhraseStructure.standard,
                  dialect: dialect,
                  onChanged: _changed,
                  onAdd: () {
                    if (_drafts.length >= maxCompoundFigures) return;
                    _drafts.add(FigureDraft());
                    _changed();
                  },
                  onDelete: (draft) {
                    _drafts.remove(draft);
                    _bindings.remove(draft);
                    _changed();
                  },
                  onReorder: (oldIndex, newIndex) {
                    final draft = _drafts.removeAt(oldIndex);
                    _drafts.insert(newIndex, draft);
                    _changed();
                  },
                  showPhraseStructure: false,
                  allowDuplicating: false,
                  allowModifierSelection: false,
                  allowNestedContainerSelection: false,
                  allowCustom: false,
                ),
              ),
              if (_params.isNotEmpty) ...[
                heading(
                  l10n.compoundEditorBindings,
                  l10n.compoundEditorBindingsHelp,
                ),
                for (final (i, draft) in _drafts.indexed)
                  if (_slotsOf(draft).isNotEmpty)
                    _bindingCard(context, l10n, dialect, i, draft),
              ],
            ],
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  /// A new figure's parameter beyond its name and kind: a choice's options, a
  /// flag's wording, and its default.
  Widget _figureParamExtras(
    BuildContext context,
    AppLocalizations l10n,
    Dialect dialect,
    int index,
    _ParamRow row,
  ) {
    String stored(String text) => canonicalizeGlossaryText(text, dialect);
    final param = _figureParam(row, stored);
    return Padding(
      key: ValueKey('user-figure-param-$index-extras'),
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xl,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (row.kind == ParamKind.choice) ...[
            for (final (c, choice) in row.choices.indexed)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: ValueKey('user-figure-param-$index-choice-$c'),
                        controller: choice.controller,
                        maxLength: maxUserFigureLabelLength,
                        onChanged: (_) => _changed(),
                        decoration: InputDecoration(
                          labelText: l10n.userFigureEditorChoiceLabel(c + 1),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    IconButton(
                      key: ValueKey(
                        'user-figure-param-$index-choice-$c-remove',
                      ),
                      tooltip: l10n.userFigureEditorRemoveChoice,
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () {
                        row.choices.removeAt(c);
                        if (row.defaultValue == choice.id) {
                          row.defaultValue = null;
                          row.defaultEpoch++;
                        }
                        WidgetsBinding.instance.addPostFrameCallback(
                          (_) => choice.controller.dispose(),
                        );
                        _changed();
                      },
                    ),
                  ],
                ),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: ValueKey('user-figure-param-$index-add-choice'),
                icon: const Icon(Icons.add),
                label: Text(l10n.userFigureEditorAddChoice),
                onPressed: row.choices.length >= maxUserFigureChoices
                    ? null
                    : () {
                        row.choices.add(
                          _ChoiceRow(
                            newUserFigureChoiceId({
                              for (final c in row.choices) c.id,
                            }),
                            '',
                          ),
                        );
                        _changed();
                      },
              ),
            ),
          ],
          if (row.kind == ParamKind.flag)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: TextField(
                key: ValueKey('user-figure-param-$index-label'),
                controller: row.label,
                maxLength: maxUserFigureLabelLength,
                onChanged: (_) => _changed(),
                decoration: InputDecoration(
                  labelText: l10n.userFigureEditorFlagLabel,
                  helperText: l10n.userFigureEditorFlagLabelHelper,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
          if (row.key.isNotEmpty &&
              (row.kind != ParamKind.choice || row.choices.isNotEmpty))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Row(
                children: [
                  Expanded(
                    child: UserFigureArgumentEditor(
                      key: ValueKey(
                        'user-figure-param-$index-default-${row.defaultEpoch}',
                      ),
                      keyPrefix: 'user-figure-param-$index-default',
                      param: param,
                      form: _form,
                      value: row.defaultValue,
                      dialect: dialect,
                      label: l10n.userFigureEditorDefault,
                      allowNone: true,
                      onChanged: (value) {
                        row.defaultValue = value;
                        _changed();
                      },
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// What to say when the gerundive wording uses a slot not among [slots], or
  /// null.
  String? _unknownGerundSlots(AppLocalizations l10n, Set<String> slots) {
    final unknown = userFigureTemplateSlots(
      _gerund.text,
    ).difference(slots).toList()..sort();
    return unknown.isEmpty
        ? null
        : l10n.userFigureEditorUnknownSlot(
            [for (final slot in unknown) '{$slot}'].join(', '),
          );
  }

  /// A new figure's wording, default beats and how it reads.
  List<Widget> _wordingSection(
    BuildContext context,
    AppLocalizations l10n,
    Dialect dialect,
    Widget Function(String title, String help) heading,
    Set<int> bad,
  ) {
    // A name the figure can't be saved with ([bad]) is not offered; what is
    // wrong with it is said under its row ([_badNameShown]).
    final figure = _figureNow((text) => text);
    final slots = UserFigureDefinition(
      form: _form,
      template: figure.template,
      defaultBeats: figure.defaultBeats,
      params: [
        for (final (i, p) in figure.params.indexed)
          if (!bad.contains(i)) p,
      ],
    ).slots;
    final preview = _preview(dialect);
    final theme = Theme.of(context);
    final vocabulary = _templateVocabulary(dialect, except: bad);
    final check = _wordingCheck(_template, dialect);
    return [
      heading(
        l10n.userFigureEditorWording,
        l10n.userFigureEditorWordingHelp('{who}'),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          0,
        ),
        child: TextField(
          key: const ValueKey('user-figure-wording'),
          controller: _template.controller,
          inputFormatters: [
            FilteringTextInputFormatter.deny(
              _lineBreaks,
              replacementString: ' ',
            ),
            ...kLongTextLimit,
          ],
          minLines: 1,
          maxLines: 3,
          onChanged: (_) => _wordingEdited(_template),
          decoration: InputDecoration(
            labelText: l10n.userFigureEditorWording,
            helperText: l10n.userFigureEditorWordingSlots(
              [for (final slot in slots) '{$slot}'].join(', '),
            ),
            helperMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
          0,
        ),
        child: WordingConditionNotes(
          vocabulary: vocabulary,
          check: check,
          errorKey: const ValueKey('user-figure-wording-error'),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          0,
        ),
        child: TextField(
          key: const ValueKey('user-figure-default-beats'),
          controller: _beats,
          keyboardType: TextInputType.number,
          onChanged: (_) => _changed(),
          decoration: InputDecoration(
            labelText: l10n.userFigureEditorDefaultBeats,
            helperText: l10n.userFigureEditorDefaultBeatsHelper,
            border: const OutlineInputBorder(),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          0,
        ),
        child: Text(
          preview == null
              ? l10n.userFigureEditorPreviewUnavailable
              : l10n.userFigureEditorPreview(preview.line),
          key: const ValueKey('user-figure-preview'),
          style: theme.textTheme.bodyMedium,
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.gerundWordingHelp, style: theme.textTheme.bodySmall),
            GerundWordingField(
              id: 'figure',
              line: preview?.gerundLine,
              controller: _gerundOpen ? _gerund.controller : null,
              vocabulary: vocabulary,
              check: _wordingCheck(_gerund, dialect),
              unknownSlots: _unknownGerundSlots(l10n, slots),
              onOpen: () => setState(() => _gerundOpen = true),
              onChanged: () => _wordingEdited(_gerund),
              onRemove: () {
                final hadText = _gerund.text.trim().isNotEmpty;
                setState(() {
                  _gerund.clear();
                  _gerundOpen = false;
                });
                if (hadText) _edited();
              },
            ),
          ],
        ),
      ),
    ];
  }

  Widget _bindingCard(
    BuildContext context,
    AppLocalizations l10n,
    Dialect dialect,
    int index,
    FigureDraft draft,
  ) {
    final figure = draft.toFigure();
    final slots = _slotsOf(draft);
    final bound = _bindings[draft] ?? const <String, _Binding>{};
    // As the figure's line reads it, a param it leaves out included, but for
    // the slots each use fills in: those are open until it does.
    final labelParams = figure == null
        ? null
        : (_taxonomy.effectiveParams(figure)
            ..removeWhere((slot, _) => bound[slot] != null));
    return Card(
      key: ValueKey('compound-bindings-$index'),
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.compoundEditorFigureN(
                index + 1,
                figure == null
                    ? ''
                    : renderFigureSummary(context, _renderer, figure, dialect),
              ),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            for (final MapEntry(key: slot, value: spec) in slots)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: _SlotLabel(
                  label: figureParamKeyLabel(
                    l10n,
                    slot,
                    moveId: draft.move,
                    params: labelParams,
                    dialect: dialect,
                  ),
                  builder: (inField, label) => AppDropdownField<_Binding?>(
                    key: ValueKey('compound-binding-$index-$slot'),
                    value: bound[slot],
                    // Two entries for each of the compound's own parameters: a
                    // list that grows with them.
                    filterable: true,
                    semanticLabel: inField ? null : label,
                    decoration: InputDecoration(
                      labelText: inField ? label : null,
                      border: const OutlineInputBorder(),
                      isDense: denseControls(context),
                    ),
                    entries: [
                      AppDropdownEntry<_Binding?>(
                        value: null,
                        label: l10n.compoundBindingFixed,
                      ),
                      // Every choice is listed, the unavailable ones disabled
                      // with their reason, so a binding made unavailable by a
                      // later edit is still shown as what it is.
                      for (final param in _params)
                        for (final source in CompoundBindingSource.values)
                          _bindingItem(
                            l10n,
                            draft,
                            slot,
                            spec,
                            _Binding(param, source),
                          ),
                    ],
                    onChanged: (binding) {
                      final slotsOfDraft = _bindings[draft] ??= {};
                      if (binding == null) {
                        slotsOfDraft.remove(slot);
                      } else {
                        slotsOfDraft[slot] = binding;
                      }
                      _changed();
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  AppDropdownEntry<_Binding?> _bindingItem(
    AppLocalizations l10n,
    FigureDraft draft,
    String slot,
    ParamSpec spec,
    _Binding candidate,
  ) {
    final label = candidate.source == CompoundBindingSource.declared
        ? candidate.param.key
        : l10n.compoundBindingOpposite(candidate.param.key);
    final reason = _unavailableReason(l10n, draft, slot, spec, candidate);
    return AppDropdownEntry<_Binding?>(
      value: candidate,
      enabled: reason == null,
      label: reason == null
          ? label
          : l10n.compoundBindingUnavailable(label, reason),
    );
  }
}

/// The label of a slot's field: on the field's outline, or above the field and
/// wrapped where it is too long for the outline, which holds one line and cuts
/// off the rest (large text on a phone).
///
/// [builder] puts the label on the field when `inField` is true, and otherwise
/// gives it to the field as its [AppDropdownField.semanticLabel]: the text
/// above is left out of what a screen reader reads, so it is read once.
class _SlotLabel extends StatelessWidget {
  const _SlotLabel({required this.label, required this.builder});

  final String label;
  final Widget Function(bool inField, String label) builder;

  /// What the field keeps for its padding and gaps beside the label, at the
  /// most a text field uses.
  static const double _fieldInsets = 40;

  @override
  Widget build(BuildContext context) {
    // A label on the outline is drawn at three quarters of the field's text.
    final fieldStyle = Theme.of(context).textTheme.bodyLarge!;
    final style = fieldStyle.copyWith(fontSize: fieldStyle.fontSize! * 0.75);
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: label, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final inField = painter.width <= constraints.maxWidth - _fieldInsets;
        painter.dispose();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!inField)
              ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                  child: Text(label, style: style),
                ),
              ),
            // Keyed, so an open field keeps its state when the label moves.
            KeyedSubtree(
              key: const ValueKey('field'),
              child: builder(inField, label),
            ),
          ],
        );
      },
    );
  }
}

/// A wording template being edited, shown in the active dialect.
class _WordingInput {
  final controller = TextEditingController();

  String get text => controller.text;
  set text(String value) => controller.text = value;

  /// The wording as loaded, its words in the dialect and its conditions as
  /// stored, with the text shown for it: left as shown, it is kept as stored
  /// and not read again, so a wording saved before conditions whose brackets
  /// start with "if" still saves.
  ({String stored, String shown})? shown;

  /// The wording as last read, its words in the dialect and its conditions as
  /// stored, with the text it was read from.
  ({String stored, String shown})? read;

  /// The words it was last read or shown in: what names it may test and each
  /// value's words. Only a change to them shows it again.
  String? words;

  void clear() {
    controller.clear();
    shown = read = null;
    words = null;
  }
}
