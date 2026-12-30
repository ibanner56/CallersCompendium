import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../editor/pending_move_text_controller.dart';
import '../search/facet_labels.dart' show danceFormLabel;
import 'responsive_autocomplete.dart';
import 'synced_text_limit.dart';

/// The kind of entry selected from a [MoveAutocomplete]: a taxonomy move or
/// alias, the structural modifier or sequence, or one of the user's own
/// figures, a
/// compound (#709) or a new figure (#1023), whose [MoveOption.id] is its
/// glossary entry id.
enum MoveOptionKind { move, modifier, sequence, compound, userFigure }

/// One selectable entry in a [MoveAutocomplete]: either a canonical move, an
/// alias, or an enabled structural option. [id] is what gets stored on the
/// figure/query (a move id, an alias id, or a structural move id), so aliases
/// keep their own identity (a "see saw" stays a see saw).
class MoveOption {
  const MoveOption({
    required this.id,
    required this.displayName,
    this.kind = MoveOptionKind.move,
    this.searchTerms = const [],
    this.borrowed = false,
  });

  final String id;
  final String displayName;
  final MoveOptionKind kind;

  /// One of the user's own figures, listed first and marked as theirs.
  bool get isUsers =>
      kind == MoveOptionKind.compound || kind == MoveOptionKind.userFigure;

  /// Other words that find one of the user's own figures: its keywords.
  final List<String> searchTerms;

  /// Whether this is another form's figure, offered for borrowing into a
  /// dance ([MoveAutocomplete.borrowingFor]): listed after every option of
  /// the dance's own, and labelled with its form.
  final bool borrowed;
}

/// Replaces each run of line breaks, with the spaces around it, by one space.
final TextInputFormatter _lineBreaksToSpaces = FilteringTextInputFormatter(
  RegExp(r'[ \t]*[\r\n]+[ \t]*'),
  allow: false,
  replacementString: ' ',
);

/// A keyboard-first type-ahead move picker over a [Taxonomy]'s moves (and,
/// optionally, aliases). Typing `sw` offers swing; selecting an option reports
/// it via [onSelected]. Factored out of the search query builder so the dance
/// editor and the "has figure" search row share one move picker
/// (`docs/design/ux.md` §3).
class MoveAutocomplete extends StatefulWidget {
  const MoveAutocomplete({
    super.key,
    required this.taxonomy,
    required this.initialText,
    required this.onSelected,
    this.dialect,
    this.fieldKey,
    this.onCleared,
    this.onCustomSubmitted,
    this.onCustomLeft,
    this.submitsAsText,
    this.readsAsLine,
    this.commitOnBlur = false,
    this.enterOnBlur = false,
    this.includeAliases = true,
    this.includeModifier = false,
    this.includeSequence = false,
    this.compoundOptions = const [],
    this.compoundMarkerLabel = 'custom',
    this.includeCustomMove = true,
    this.modifierOptionLabel = 'modifier',
    this.sequenceOptionLabel = 'sequence',
    this.hintText = 'e.g. swing',
    this.labelText = 'Move',
    this.semanticLabel,
    this.autofocus = false,
    this.borrowingFor,
    this.counterparts,
  });

  final Taxonomy taxonomy;

  /// The form of the dance a figure is picked for, when the picker offers
  /// other forms' figures for borrowing into it (ADR-010 §4.3); null (the
  /// default) offers only [taxonomy]'s, as search, the By phrase panel and
  /// the perform swap sheet do.
  ///
  /// For a form in [FigureCounterparts.borrowingForms], its lending forms'
  /// figures ([FigureCounterparts.lendingFormsOf]) that the dance's own form
  /// has no counterpart for ([FigureCounterparts.isShadowed]) follow every
  /// option of the dance's own, each labelled with its form: one whose name
  /// is exactly the text typed, or any that matches when nothing of the
  /// dance's own does, shipped or the user's own. They are grouped by
  /// lender, in [FigureCounterparts.lendingFormsOf]'s order, and a later
  /// lender's figure is not offered when an earlier lender's figure offered
  /// for the same text is its counterpart (both agent's calls, ADR-010 §9).
  /// Every form borrows as shipped ([shippedBorrowingForms]): a contra or
  /// English dance is offered square calls, after the other's figures, and
  /// a square dance contra's figures, then English ones (ADR-010 §9, "the
  /// flip").
  final DanceForm? borrowingFor;

  /// The counterparts borrowed figures are offered by ([borrowingFor]); the
  /// shipped ones ([shippedCounterparts]) when null. A test gives others to
  /// offer the figures of another set of borrowing forms.
  final FigureCounterparts? counterparts;

  /// Active dialect. When non-null (and non-canonical), option labels and the
  /// resting field text render via the dialect's move substitutions and typing
  /// matches those dialect terms too (e.g. a custom "buzz" for `swing` both
  /// displays and is searchable). Null falls back to canonical taxonomy names.
  final Dialect? dialect;

  /// Text shown in the field (e.g. the current move's display name). Changes
  /// after mount update the field when it owns its controller.
  final String initialText;

  /// Called when the user picks a move/alias from the options.
  final ValueChanged<MoveOption> onSelected;

  /// Optional key stem for the inner [TextField] (`<fieldKey>-input`).
  final String? fieldKey;

  /// Called when the field is emptied (clears the current move).
  final VoidCallback? onCleared;

  /// Called when Enter takes the text as typed: it is a shorthand
  /// ([submitsAsText]) or a line ([readsAsLine]), or names no option. The hook
  /// the editor uses to read a line, or spin up a custom figure. Null disables
  /// custom entry.
  ///
  /// In the box of a figure (this, or [commitOnBlur]) Enter takes an option only
  /// when the text is one of its names, or the arrow keys chose it. Part of a
  /// name, its start included, is text like any other, so that text the app does
  /// not recognize is seen to be that rather than turned into a figure the caller
  /// did not type (ADR-015). In any other box, a picker's, which has nothing else
  /// to do with the text, Enter takes the first option.
  final ValueChanged<String>? onCustomSubmitted;

  /// Called in place of [onCustomSubmitted] when the box losing focus, not
  /// Enter, takes the text as typed ([commitOnBlur]). A box settled while it keeps
  /// focus (Save on a touch screen), and the phone's sheet closed without a
  /// choice, call [onCustomSubmitted]. Null calls that always.
  final ValueChanged<String>? onCustomLeft;

  /// Whether this text is one of the editor's shorthand tokens, which Enter
  /// sends to [onCustomSubmitted] before anything else, as the token's editor
  /// says it will. It is offered no options, unless the dance's own is named
  /// exactly by it, so that it can still be chosen. Null treats no text that way.
  final bool Function(String text)? submitsAsText;

  /// Whether all of this text reads as a line. Enter then sends it to
  /// [onCustomSubmitted] even when it is another name for one of the app's moves:
  /// `cast off` is one of cast's, and says more than it. Null reads no text.
  final bool Function(String text)? readsAsLine;

  /// Whether leaving the box settles what was typed in it without Enter
  /// (AUTH-1): text that [submitsAsText] takes goes to [onCustomLeft], an
  /// option named exactly by the text is chosen, and anything else is
  /// put back to [initialText], unless [enterOnBlur]. On a phone, closing the
  /// options sheet without choosing settles the sheet's text the same way.
  ///
  /// A [PendingMoveTextScope] above the box is told whether it holds text
  /// leaving would apply, and can settle it, so Save and Back do not depend on
  /// the tap moving focus. Off by default: a picker whose choice closes a
  /// dialog, or runs a search, must not act because focus moved.
  final bool commitOnBlur;

  /// Whether leaving the box does what Enter would with its text. For a box that
  /// opened empty, which has nothing to put back, so what was typed would be
  /// lost. Needs [commitOnBlur].
  final bool enterOnBlur;

  /// Whether to offer aliases. An alias listed as a move
  /// ([MoveAlias.listedAsMove]) is offered either way.
  final bool includeAliases;

  /// Whether to offer the structural `modifier` option alongside taxonomy
  /// moves. Callers that enable this must handle [MoveOptionKind.modifier] by
  /// creating a container draft rather than storing [modifierMove] as a
  /// leaf move.
  final bool includeModifier;

  /// Whether to offer the structural `sequence` option. As for
  /// [includeModifier], a caller that enables it must handle
  /// [MoveOptionKind.sequence] by creating a container draft.
  final bool includeSequence;

  /// The user's own figures to offer: combinations (#709), each a
  /// [MoveOptionKind.compound] option, and new figures (#1023), each a
  /// [MoveOptionKind.userFigure] option. Matching ones are listed before
  /// every move, within the same cap. Empty (the default) offers none.
  final List<MoveOption> compoundOptions;

  /// What marks one of [compoundOptions] as the user's own, in words.
  final String compoundMarkerLabel;

  /// Whether the taxonomy's own [customMove] is offered. An editor that
  /// cannot hold a custom figure turns it off, as it turns off
  /// [onCustomSubmitted].
  final bool includeCustomMove;

  /// Label shown for the optional structural modifier entry.
  final String modifierOptionLabel;

  /// Label shown for the optional structural sequence entry.
  final String sequenceOptionLabel;

  final String hintText;
  final String labelText;

  /// The field's accessible name, when it says more than [labelText] (which
  /// it should start with, so a spoken command naming the visible label
  /// still finds it). `null` reads [labelText].
  final String? semanticLabel;
  final bool autofocus;

  @override
  State<MoveAutocomplete> createState() => _MoveAutocompleteState();
}

class _MoveAutocompleteState extends State<MoveAutocomplete> {
  static String _labelKey(String label) => label.trim().toLowerCase();

  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );
  late final FocusNode _focusNode = FocusNode(onKeyEvent: _onKey);

  /// Whether the arrow keys are on one of the options, which Enter then takes.
  /// A change of the text, closing the options and leaving the box take them off
  /// it.
  final ValueNotifier<bool> _movedToOption = ValueNotifier(false);

  /// The options while they show ([ResponsiveAutocomplete.optionsKey]).
  final _optionsKey = GlobalKey();
  late String _lastText = widget.initialText;

  /// The scope's controller this box attached to when it took focus, while
  /// [MoveAutocomplete.commitOnBlur] is on.
  PendingMoveTextController? _pending;

  /// The box's text, as [_labelKey], when it last showed what the row holds:
  /// [MoveAutocomplete.initialText], or what Enter or a choice just applied.
  /// Enter takes focus from the box before the row's new move reaches
  /// [MoveAutocomplete.initialText], and that blur must not apply it again.
  late String _settledKey = _labelKey(widget.initialText);

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
    _controller.addListener(_onTextChange);
  }

  @override
  void didUpdateWidget(MoveAutocomplete oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The row's move changed (chosen here, or by Undo, a restore or a
    // reorder): show it.
    if (oldWidget.initialText != widget.initialText) {
      _controller.value = TextEditingValue(text: widget.initialText);
      _settledKey = _labelKey(widget.initialText);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _controller.removeListener(_onTextChange);
    _pending?.detach(_settle);
    _controller.dispose();
    _focusNode.dispose();
    _movedToOption.dispose();
    super.dispose();
  }

  /// Follows the arrow keys among the options, and has Escape close the options
  /// before what is around the box hears it: a figure's editor closes with it.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final context = node.context;
    if (context == null) return KeyEventResult.ignored;
    if (event is! KeyUpEvent && event.logicalKey == LogicalKeyboardKey.escape) {
      // Held down, it closes the options and no more.
      if (event is KeyRepeatEvent) return KeyEventResult.handled;
      if (_optionsKey.currentContext == null) return KeyEventResult.ignored;
      _movedToOption.value = false;
      Actions.invoke(context, const DismissIntent());
      return KeyEventResult.handled;
    }
    const toFirst = AutocompleteFirstOptionIntent();
    final action = Actions.maybeFind<AutocompleteFirstOptionIntent>(context);
    // Whether there are options for the keys to go to.
    if (!(action?.isEnabled(toFirst) ?? false)) return KeyEventResult.ignored;
    bool isPressed(SingleActivator keys) =>
        keys.accepts(event, HardwareKeyboard.instance);
    // Flutter's own keys for the first and the last option.
    final isApple = switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => true,
      _ => false,
    };
    SingleActivator toEnd(LogicalKeyboardKey arrow) =>
        SingleActivator(arrow, control: !isApple, meta: isApple);
    if (isPressed(toEnd(LogicalKeyboardKey.arrowDown)) ||
        isPressed(toEnd(LogicalKeyboardKey.arrowUp))) {
      _movedToOption.value = true;
      return KeyEventResult.ignored;
    }
    if (!_movedToOption.value && _toOption.any(isPressed)) {
      // Flutter counts from the first option as if it were chosen already, and
      // would go to the second.
      _movedToOption.value = true;
      Actions.invoke(context, toFirst);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  static const _toOption = [
    SingleActivator(LogicalKeyboardKey.arrowDown),
    SingleActivator(LogicalKeyboardKey.arrowUp),
    SingleActivator(LogicalKeyboardKey.pageDown),
    SingleActivator(LogicalKeyboardKey.pageUp),
  ];

  void _onTextChange() {
    if (_controller.text != _lastText) {
      _lastText = _controller.text;
      _movedToOption.value = false;
    }
    _reportPendingText();
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus) _movedToOption.value = false;
    if (!widget.commitOnBlur) return;
    if (_focusNode.hasFocus) {
      _pending = PendingMoveTextScope.maybeOf(context)?..attach(_settle);
      _reportPendingText();
    } else if (!_appLostFocus) {
      // On a phone the field gives up focus when it opens the options sheet;
      // its text is still the row's then, so settling changes nothing.
      _settle();
    }
  }

  /// Whether the app itself is not the one being used, as when the caller
  /// switches to another window: on a computer Flutter takes focus from the box
  /// then, and gives it back with the window. That is not leaving the box, so
  /// what is half typed in it stays.
  static bool get _appLostFocus =>
      switch (WidgetsBinding.instance.lifecycleState) {
        null || AppLifecycleState.resumed => false,
        _ => true,
      };

  /// Settles the box as leaving it does. A box that has lost focus stops
  /// serving the scope; one the scope settled while it still has focus (Save
  /// on a touch screen, which can leave focus in the box) keeps serving it.
  void _settle() {
    if (!mounted) return;
    final text = _controller.text;
    final left = !_focusNode.hasFocus;
    if (!_isSettled(text) && !_apply(_blurAction(text), left: left)) {
      _putBack();
    }
    if (_focusNode.hasFocus) {
      _reportPendingText();
    } else {
      final pending = _pending;
      _pending = null;
      pending?.detach(_settle);
    }
  }

  /// Shows the row's own text.
  void _putBack() {
    // The box can keep focus (Save on a touch screen), so the caret goes
    // somewhere valid: the end, as after a choice.
    _controller.value = TextEditingValue(
      text: widget.initialText,
      selection: TextSelection.collapsed(offset: widget.initialText.length),
    );
    _settledKey = _labelKey(widget.initialText);
  }

  /// Settles text typed into the phone sheet and left without a choice: the
  /// field under the sheet still shows the row, so text that applies nothing
  /// is simply dropped.
  void _settleSheetText(String text) {
    if (mounted && !_isSettled(text)) _apply(_blurAction(text));
  }

  /// Whether [text] is what the row holds already, or blank: emptying the box
  /// has cleared the move ([MoveAutocomplete.onCleared]).
  bool _isSettled(String text) {
    final q = _labelKey(text);
    return q.isEmpty || q == _settledKey || q == _labelKey(widget.initialText);
  }

  void _select(MoveOption option) {
    _settledKey = _labelKey(option.displayName);
    widget.onSelected(option);
  }

  /// Selects [option] and shows its name in the box, as choosing it from the
  /// options does.
  void _choose(MoveOption option) {
    _controller.value = TextEditingValue(
      text: option.displayName,
      selection: TextSelection.collapsed(offset: option.displayName.length),
    );
    _select(option);
  }

  void _reportPendingText() {
    _pending?.updatePendingText(
      _focusNode.hasFocus &&
          !_isSettled(_controller.text) &&
          _blurAction(_controller.text) != null,
    );
  }

  /// What Enter makes of [text] in the box of a figure: the option it names, or
  /// [text] itself for [MoveAutocomplete.onCustomSubmitted], or null where that
  /// takes none. In this order: a shorthand; an option of the dance's own named
  /// exactly by it (`star` is star, and `hey` is the app's hey, not your "Hey with
  /// a twist"); another name for one of the user's figures; a line, when all of it
  /// reads; another form's figure named by it, or another name for a move; and
  /// else [text] as typed.
  Object? _entry(String text) {
    final q = _labelKey(text);
    final line = widget.onCustomSubmitted == null ? null : text.trim();
    final options = _matchingOptions(q);
    MoveOption? first(bool Function(MoveOption option) test) =>
        options.where(test).firstOrNull;
    bool isOtherName(MoveOption o) => _otherNamesOf(o).contains(q);
    return ((widget.submitsAsText?.call(q) ?? false) ? line : null) ??
        first((o) => !o.borrowed && _namesExactly(o, q)) ??
        first((o) => o.isUsers && isOtherName(o)) ??
        ((widget.readsAsLine?.call(text) ?? false) ? line : null) ??
        first((o) => _namesExactly(o, q)) ??
        first(isOtherName) ??
        line;
  }

  /// What leaving the box with [text] in it applies, or null when it puts the
  /// row's own text back (AUTH-1): in a box that enters its text
  /// ([MoveAutocomplete.enterOnBlur]), what Enter makes of it. Else, when [text]
  /// is a shorthand ([MoveAutocomplete.submitsAsText]), [text] itself; else the
  /// option it names exactly. Never a line or a custom figure.
  ///
  /// Another form's figure ([MoveOption.borrowed]) is taken only when
  /// nothing of the dance's own is offered: leaving "cross" in a contra dance,
  /// which offers contra's cross trails, puts the row's text back rather than
  /// borrowing English's cross. Nor does it beat a shorthand of the user's own.
  Object? _blurAction(String text) {
    if (widget.enterOnBlur) return _entry(text);
    final q = _labelKey(text);
    if (widget.onCustomSubmitted != null &&
        (widget.submitsAsText?.call(q) ?? false)) {
      return text.trim();
    }
    final options = _matchingOptions(q);
    for (final option in options) {
      if (!option.borrowed && _namesExactly(option, q)) return option;
    }
    if (options.any((o) => !o.borrowed)) return null;
    for (final option in options) {
      if (_namesExactly(option, q)) return option;
    }
    return null;
  }

  /// Applies [entry], an option to choose or a text to submit, and returns
  /// whether there was one.
  bool _apply(Object? entry, {bool left = false}) {
    switch (entry) {
      case final MoveOption option:
        _choose(option);
        return true;
      case final String line:
        _settledKey = _labelKey(line);
        if (!left) {
          widget.onCustomSubmitted?.call(line);
          return true;
        }
        (widget.onCustomLeft ?? widget.onCustomSubmitted)?.call(line);
        // The row can stay, holding the first of the figures the line became. The
        // box is told of its text only when that changed: a stand still's is
        // empty, as a new row's is.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_focusNode.hasFocus) _putBack();
        });
        return true;
    }
    return false;
  }

  /// The options offered for [query]: first the option named exactly by it
  /// (AUTH-8); else, when it is a shorthand ([MoveAutocomplete.submitsAsText]),
  /// none; else every option it finds, in their usual order.
  ///
  /// Another form's figure ([MoveOption.borrowed]) never moves ahead of the
  /// dance's own, even named exactly (ADR-010 §4.3): it moves to the front
  /// of the borrowed ones, and so is first only when nothing of the dance's
  /// own is offered. One named exactly is kept within the cap, and does not
  /// keep a shorthand from going to [MoveAutocomplete.onCustomSubmitted].
  ///
  /// Only the first borrowed option named exactly moves, so only it is kept
  /// within the cap; one named exactly after it stays in its lender's group
  /// and can fall past the cap *(agent's call)*. Two figures of different
  /// lenders named exactly by the same text are namesakes, and so
  /// counterparts, so the later lender's is already left out
  /// ([_borrowedOptions]) and never contends for the place. A borrowed
  /// figure that only a dialect's name for it matches is not named exactly
  /// (its label carries its form), and gives the place to one that is. The
  /// rejected alternative kept a place for every borrowed option named
  /// exactly, which changes nothing reachable today and needs a rule for
  /// how many places to give up.
  List<MoveOption> _optionsFor(String query) {
    final q = _labelKey(query);
    final options = _matchingOptions(q);
    var firstBorrowed = options.indexWhere((o) => o.borrowed);
    if (firstBorrowed == -1) firstBorrowed = options.length;
    final exact = options.indexWhere((o) => _namesExactly(o, q));
    // Only the dance's own option named exactly is offered beside a shorthand.
    if ((exact == -1 || options[exact].borrowed) &&
        (widget.submitsAsText?.call(q) ?? false)) {
      return const [];
    }
    if (exact > 0) {
      final front = exact < firstBorrowed ? 0 : firstBorrowed;
      options.insert(front, options.removeAt(exact));
    }
    if (exact >= firstBorrowed && firstBorrowed >= _maxOptions) {
      return [...options.take(_maxOptions - 1), options[firstBorrowed]];
    }
    return options.take(_maxOptions).toList();
  }

  static const _maxOptions = 8;

  /// Every option [query] finds, in the order they are offered.
  List<MoveOption> _matchingOptions(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final dialect = widget.dialect ?? Dialect.canonical;
    final renderer = FigureRenderer(widget.taxonomy);
    final ownFormNames = ownFormMoveNames(widget.taxonomy);
    // Match on canonical name, id, keywords, AND the dialect display term so a
    // user can type a custom substitution (e.g. "buzz" for swing).
    bool matches(
      String id,
      String displayName,
      String dialectName,
      List<String> keywords,
    ) {
      return displayName.toLowerCase().contains(q) ||
          dialectName.toLowerCase().contains(q) ||
          id.toLowerCase().contains(q) ||
          keywords.any((k) => k.toLowerCase().contains(q));
    }

    final options = <MoveOption>[
      for (final c in widget.compoundOptions)
        if (c.displayName.toLowerCase().contains(q) ||
            c.searchTerms.any((k) => k.toLowerCase().contains(q)))
          c,
      if (widget.includeModifier &&
          matches(
            modifierMove,
            widget.modifierOptionLabel,
            widget.modifierOptionLabel,
            const [],
          ))
        MoveOption(
          id: modifierMove,
          displayName: widget.modifierOptionLabel,
          kind: MoveOptionKind.modifier,
        ),
      if (widget.includeSequence &&
          matches(
            sequenceMove,
            widget.sequenceOptionLabel,
            widget.sequenceOptionLabel,
            const [],
          ))
        MoveOption(
          id: sequenceMove,
          displayName: widget.sequenceOptionLabel,
          kind: MoveOptionKind.sequence,
        ),
      for (final m in widget.taxonomy.moves.values)
        if ((widget.includeCustomMove || m.id != customMove) &&
            _offeredInForm(m.id) &&
            matches(
              m.id,
              m.displayName,
              renderer.displayMoveName(m.id, dialect),
              m.searchKeywords,
            ))
          MoveOption(
            id: m.id,
            displayName: _withOtherFormLabel(
              m.id,
              renderer.displayMoveName(m.id, dialect),
              ownFormNames,
            ),
          ),
      // An alias listed as a move (`long lines`, a move until taxonomy v39)
      // is offered wherever moves are, with them, aliases or not.
      if (!widget.includeAliases)
        for (final a in widget.taxonomy.aliases.values)
          if (a.listedAsMove &&
              _offeredInForm(a.id) &&
              matches(
                a.id,
                a.displayName,
                renderer.displayMoveName(a.id, dialect),
                a.searchKeywords,
              ))
            MoveOption(
              id: a.id,
              // Told apart from another form's alias of the same name, as
              // moves are: contra's and ECD's "hand cast".
              displayName: _withOtherFormLabel(
                a.id,
                renderer.displayMoveName(a.id, dialect),
                ownFormNames,
              ),
            ),
    ];
    if (widget.includeAliases) {
      // An alias whose label equals one already offered (the v34 "pull by"
      // aliases all read "pull by") is indistinguishable in the list, so it
      // only costs a slot and invites a coin-flip. Drop it; the move, or the
      // earlier alias, already covers that label. Moves are never dropped, so
      // a dialect that gives two moves one term cannot hide either of them.
      final labels = {
        for (final o in options)
          if (!o.isUsers) _labelKey(o.displayName),
      };
      for (final a in widget.taxonomy.aliases.values) {
        if (!_offeredInForm(a.id)) continue;
        final name = renderer.displayMoveName(a.id, dialect);
        final label = a.listedAsMove
            ? _withOtherFormLabel(a.id, name, ownFormNames)
            : name;
        if (matches(a.id, a.displayName, name, a.searchKeywords) &&
            labels.add(_labelKey(label))) {
          options.add(MoveOption(id: a.id, displayName: label));
        }
      }
    }
    if (_borrowedTaxonomy case final borrowed?) {
      options.addAll(
        _borrowedOptions(q, borrowed, dialect, matches, ownMatched: options),
      );
    }
    return options;
  }

  /// The taxonomy other forms' figures are offered from and named with
  /// ([FigureCounterparts.figureTaxonomy]), or null when the picker offers
  /// none ([MoveAutocomplete.borrowingFor]).
  Taxonomy? get _borrowedTaxonomy => switch (widget.borrowingFor) {
    final form? when _counterparts.borrowingForms.contains(form) =>
      _counterparts.figureTaxonomy(form),
    _ => null,
  };

  FigureCounterparts get _counterparts =>
      widget.counterparts ?? shippedCounterparts;

  /// Other forms' figures offered for [q] in a dance of
  /// [MoveAutocomplete.borrowingFor] (ADR-010 §4.3): of [_borrowableIds],
  /// each whose name is exactly [q], or, when none of [ownMatched] is a
  /// figure of the dance's own (shipped or the user's own; the structural
  /// options and the custom figure do not count), each [matches] finds.
  ///
  /// The options are grouped by lender, in
  /// [FigureCounterparts.lendingFormsOf]'s order ([_borrowableIds]), and a
  /// later lender's figure is left out when a figure found here of an
  /// earlier lender is its counterpart in that lender's figures
  /// ([FigureCounterparts.counterpartsOf]), so one figure is not offered
  /// twice under two forms' labels. Both are agent's calls, not the
  /// maintainer's: they are recorded with the maintainer's decisions in
  /// #2903 comment 7691973473, among the agent's own calls. Which figures
  /// a later one is judged against is the agent's call too: those found
  /// for [q], not every figure offered for any text, so a figure is left
  /// out only while its stand-in is on the list; the rejected alternative,
  /// against every figure offered, left a figure out though nothing typed
  /// showed its stand-in.
  List<MoveOption> _borrowedOptions(
    String q,
    Taxonomy borrowed,
    Dialect dialect,
    bool Function(String, String, String, List<String>) matches, {
    required List<MoveOption> ownMatched,
  }) {
    final nothingOwn = !ownMatched.any(
      (o) => o.isUsers || (o.kind == MoveOptionKind.move && o.id != customMove),
    );
    final renderer = FigureRenderer(borrowed);
    final found = <MoveOption>[];
    for (final id in _borrowableIds(_counterparts, widget.borrowingFor!)) {
      final definition = borrowed.moves[id];
      final alias = borrowed.aliases[id];
      final name = definition?.displayName ?? alias?.displayName;
      if (name == null) continue;
      final shown = renderer.displayMoveName(id, dialect);
      final named = _labelKey(name) == q || _labelKey(shown) == q;
      final keywords =
          definition?.searchKeywords ?? alias?.searchKeywords ?? const [];
      if (!named && !(nothingOwn && matches(id, name, shown, keywords))) {
        continue;
      }
      found.add(
        MoveOption(
          id: id,
          displayName: moveLabelWithForm(
            context,
            widget.taxonomy,
            id,
            shown,
            always: true,
          ),
          borrowed: true,
        ),
      );
    }
    final c = _counterparts;
    final lenders = c.lendingFormsOf(widget.borrowingFor!);
    // Each option found, by its lender's place in [lenders].
    final foundByLender = <DanceForm, Set<String>>{};
    for (final o in found) {
      (foundByLender[c.registry.formOfMoveId(o.id)] ??= {}).add(o.id);
    }
    bool standsIn(MoveOption o) {
      final home = c.registry.formOfMoveId(o.id);
      for (final earlier in lenders.takeWhile((l) => l != home)) {
        final offered = foundByLender[earlier];
        if (offered == null) continue;
        if (c.counterpartsOf(o.id, earlier).any(offered.contains)) return true;
      }
      return false;
    }

    return [
      for (final o in found)
        if (!standsIn(o)) o,
    ];
  }

  static final _borrowable = Expando<Map<DanceForm, List<String>>>(
    'borrowableIds',
  );

  /// The figures a dance of [danceForm] may be offered from other forms by
  /// [counterparts]: grouped by lender, in
  /// [FigureCounterparts.lendingFormsOf]'s order, and within a lender in its
  /// taxonomy's order (its moves, then its aliases listed as moves), each
  /// that the dance's own form has no counterpart for. Contra's stand still
  /// and the custom figure are never borrowed; a form not among
  /// [FigureCounterparts.borrowingForms] lends nothing (none, as shipped:
  /// every form borrows, ADR-010 §9). Worked out once
  /// per counterparts and form: their taxonomies do not change while the app
  /// runs.
  static List<String> _borrowableIds(
    FigureCounterparts counterparts,
    DanceForm danceForm,
  ) => (_borrowable[counterparts] ??= {}).putIfAbsent(danceForm, () {
    final taxonomy = counterparts.figureTaxonomy(danceForm);
    final registry = counterparts.registry;
    bool offered(String id, DanceForm lender) =>
        registry.formOfMoveId(id) == lender &&
        id != standStillMove &&
        id != customMove &&
        !counterparts.isShadowed(id, danceForm);

    return List.unmodifiable([
      for (final lender in counterparts.lendingFormsOf(danceForm)) ...[
        for (final m in taxonomy.moves.values)
          if (offered(m.id, lender)) m.id,
        for (final a in taxonomy.aliases.values)
          if (a.listedAsMove && offered(a.id, lender)) a.id,
      ],
    ]);
  });

  /// Whether the move or alias [id] is offered among [MoveAutocomplete.taxonomy]'s
  /// own options: in a taxonomy that lays a form's own figures over the
  /// base's (an ECD dance's), only that form's own (ADR-006 §12.2, S1).
  /// Another form's figures reach a dance only as borrowed options
  /// ([MoveAutocomplete.borrowingFor], ADR-010 §4.3), listed after these
  /// and labelled with their form; without it, a base move the dance already
  /// holds still shows, and saves, as it is, but is not offered for a new
  /// figure. The custom figure, a base move every form uses, is always
  /// offered where [MoveAutocomplete.includeCustomMove] asks for it.
  ///
  /// A taxonomy of the base form that lays every form together (search
  /// over all dances) offers everything: [_withOtherFormLabel] tells moves
  /// named alike apart.
  bool _offeredInForm(String id) =>
      widget.taxonomy.form == shippedTaxonomies.base.form ||
      id == customMove ||
      shippedTaxonomies.formOfMoveId(id) == widget.taxonomy.form;

  String _withOtherFormLabel(
    String id,
    String label,
    Set<String> ownFormNames,
  ) => moveLabelWithForm(
    context,
    widget.taxonomy,
    id,
    label,
    ownFormNames: ownFormNames,
  );

  static String? _nameIn(Taxonomy taxonomy, String id) =>
      taxonomy.moves[id]?.displayName ?? taxonomy.aliases[id]?.displayName;

  /// Whether [option] is named [q]: its label, or for a move or alias, its
  /// own name or its id with spaces. A borrowed option's label carries its
  /// form, so its own name is what names it.
  bool _namesExactly(MoveOption option, String q) {
    if (_labelKey(option.displayName) == q) return true;
    if (option.kind != MoveOptionKind.move) return false;
    final name = option.borrowed
        ? _nameIn(_borrowedTaxonomy!, option.id)
        : _nameIn(widget.taxonomy, option.id);
    return (name != null && _labelKey(name) == q) ||
        option.id.replaceAll('_', ' ') == q;
  }

  /// The other names [option] is found by, as [_labelKey] gives them.
  Iterable<String> _otherNamesOf(MoveOption option) {
    if (option.isUsers) return option.searchTerms.map(_labelKey);
    final taxonomy = option.borrowed ? _borrowedTaxonomy! : widget.taxonomy;
    final keywords =
        taxonomy.moves[option.id]?.searchKeywords ??
        taxonomy.aliases[option.id]?.searchKeywords;
    return (keywords ?? const <String>[]).map(_labelKey);
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveAutocomplete<MoveOption>(
      textEditingController: _controller,
      focusNode: _focusNode,
      displayStringForOption: (o) => o.displayName,
      // Reuses the field's own label as the sheet's a11y announcement (e.g.
      // "Move") — matches the field the user was just interacting with,
      // rather than introducing a separate string.
      sheetSemanticLabel: widget.semanticLabel ?? widget.labelText,
      autofocus: widget.autofocus,
      overlayConstraints: const BoxConstraints(maxHeight: 240, maxWidth: 280),
      optionsBuilder: (value) => _optionsFor(value.text),
      onSelected: _select,
      movedToOption: _movedToOption,
      optionsKey: _optionsKey,
      onSheetDismissed: widget.commitOnBlur ? _settleSheetText : null,
      optionTileBuilder: (context, option, onSelected) {
        final compound = option.isUsers;
        return ListTile(
          key: ValueKey(
            '${widget.fieldKey ?? 'move'}-option-'
            '${switch (option.kind) {
              MoveOptionKind.compound => 'compound:',
              MoveOptionKind.userFigure => 'userFigure:',
              _ => '',
            }}${option.id}',
          ),
          dense: true,
          title: Text(option.displayName),
          // Marked in words for assistive technology, not by the icon alone.
          trailing: compound
              ? Tooltip(
                  message: widget.compoundMarkerLabel,
                  // The icon's own label says it; read once.
                  excludeFromSemantics: true,
                  child: Icon(
                    Icons.person_outline,
                    size: 18,
                    semanticLabel: widget.compoundMarkerLabel,
                  ),
                )
              : null,
          onTap: onSelected,
        );
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmit, autofocus) {
        return TextField(
          key: widget.fieldKey == null
              ? null
              : ValueKey('${widget.fieldKey}-input'),
          controller: controller,
          // A box that takes a whole line is not a `maxLines: 1` field: Flutter
          // puts its single-line formatter ahead of ours, and that deletes a
          // pasted line break, gluing `swing⏎partner` into `swingpartner`
          // (#1824). With a text keyboard it still submits on the action key,
          // and [_lineBreaksToSpaces] keeps what is pasted one line. Two lines
          // at most: more do not fit above a phone's keyboard at large text.
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.done,
          minLines: 1,
          maxLines: widget.onCustomSubmitted == null ? 1 : 2,
          inputFormatters: [_lineBreaksToSpaces, ...kLongTextLimit],
          focusNode: focusNode,
          autofocus: autofocus,
          decoration: InputDecoration(
            labelText: widget.semanticLabel == null ? widget.labelText : null,
            label: widget.semanticLabel == null
                ? null
                : Text(widget.labelText, semanticsLabel: widget.semanticLabel),
            hintText: widget.hintText,
            isDense: true,
            border: const OutlineInputBorder(),
          ),
          onChanged: (text) {
            if (text.trim().isEmpty) widget.onCleared?.call();
          },
          onSubmitted: (text) {
            final inSheet = !identical(controller, _controller);
            if (!inSheet && _movedToOption.value) {
              // Flutter's own submit takes the option the arrow keys are on. It
              // is only for that: it would take one for any other text too.
              onSubmit();
              return;
            }
            final isPicker =
                widget.onCustomSubmitted == null && !widget.commitOnBlur;
            if (isPicker) {
              _apply(_optionsFor(text).firstOrNull);
            } else if (!_isSettled(text)) {
              _apply(_entry(text));
            }
            // The phone sheet's submit only closes the sheet.
            if (inSheet) onSubmit();
          },
        );
      },
    );
  }
}

/// The names of [taxonomy]'s own form's moves, and of its aliases listed as
/// moves, when it lays that form over another (an ECD dance's taxonomy is
/// ECD's over contra's) or every form together (search over all dances,
/// whose own form is contra's).
Set<String> ownFormMoveNames(Taxonomy taxonomy) => {
  for (final m in taxonomy.moves.values)
    if (shippedTaxonomies.formOfMoveId(m.id) == taxonomy.form) m.displayName,
  for (final a in taxonomy.aliases.values)
    if (a.listedAsMove && shippedTaxonomies.formOfMoveId(a.id) == taxonomy.form)
      a.displayName,
};

/// [label], the label of move or listed alias [id] in [taxonomy], followed
/// by its form's name when it is another form's, named like one of
/// [taxonomy]'s own: "circle" and "circle · English (ECD)" in a search over
/// every dance. Used by the suggestions and by whatever shows a chosen move
/// again (a "Has figure" row, a By phrase chip), so the two read alike.
/// [ownFormNames] is [ownFormMoveNames] of [taxonomy], passed when a caller
/// labels many moves at once.
///
/// With [always], any move of another form than [taxonomy]'s is labelled,
/// named like one of its own or not: the move picker's figures borrowed from
/// another form ("siding · English (ECD)" in a contra dance, ADR-010 §4.3).
String moveLabelWithForm(
  BuildContext context,
  Taxonomy taxonomy,
  String id,
  String label, {
  Set<String>? ownFormNames,
  bool always = false,
}) {
  final form = shippedTaxonomies.formOfMoveId(id);
  if (form == taxonomy.form) return label;
  if (always) {
    return '$label · ${danceFormLabel(AppLocalizations.of(context), form)}';
  }
  final name =
      taxonomy.moves[id]?.displayName ?? taxonomy.aliases[id]?.displayName;
  if (name == null ||
      !(ownFormNames ?? ownFormMoveNames(taxonomy)).contains(name)) {
    return label;
  }
  return '$label · ${danceFormLabel(AppLocalizations.of(context), form)}';
}
