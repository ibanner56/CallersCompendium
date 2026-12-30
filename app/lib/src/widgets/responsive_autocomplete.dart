import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_breakpoints.dart';
import '../theme/app_motion.dart';

import '../theme/app_spacing.dart';
import '../theme/app_theme_extension.dart';
import 'focus_ring_layer.dart' show FocusRingLayer;

/// Builds a single option row (e.g. a [ListTile]) for [option]. [onSelected]
/// is pre-bound to that option — the tile just calls it on tap — so callers
/// keep authoring the exact same row widget (icons, subtitles, "create new"
/// styling) they used inside a hand-rolled `Autocomplete.optionsViewBuilder`
/// `ListView`, just factored down to one item.
typedef AutocompleteOptionTileBuilder<T extends Object> =
    Widget Function(BuildContext context, T option, VoidCallback onSelected);

/// Same shape as [AutocompleteOptionsBuilder] but synchronous. Every current
/// call site filters an already-loaded in-memory list, so this widget doesn't
/// need (and doesn't implement) the async/race-handling machinery the
/// framework's `FutureOr`-returning variant implies — a sync function is
/// always assignable where the framework's is expected.
typedef PickerOptionsBuilder<T extends Object> =
    Iterable<T> Function(TextEditingValue textEditingValue);

/// Builds the autocomplete field for a specific layout role. [autofocus] is
/// true for the wide field or the compact sheet field when requested, and
/// false for the compact launcher so it cannot reopen the sheet on remount.
typedef ResponsiveAutocompleteFieldViewBuilder =
    Widget Function(
      BuildContext context,
      TextEditingController controller,
      FocusNode focusNode,
      VoidCallback onFieldSubmitted,
      bool autofocus,
    );

/// A drop-in replacement for [Autocomplete] that fixes issue #716: on a phone,
/// the software keyboard covers a field-anchored options overlay, and the
/// overlay dismisses if a drag starts outside it (because `Autocomplete` ties
/// the overlay to the field's focus). Net effect: picking an existing option
/// is harder than typing a fresh one, and a focused option can end up fully
/// hidden by the keyboard (WCAG 2.2 SC 2.4.11).
///
/// The fix is responsive, not a rewrite:
/// * **Wide/tall enough** (desktop/tablet): delegates straight to a real
///   [Autocomplete], unchanged — so its native keyboard/AT navigation and
///   focus handling keep working exactly as they do today.
/// * **Narrow or short** (phones, including landscape): the field becomes a
///   read-only "launcher" and options are presented in a keyboard-aware
///   [showModalBottomSheet] (a [DraggableScrollableSheet] padded for
///   `MediaQuery.viewInsets`, mirroring `perform_adjust_sheet.dart` /
///   `venue_editor_sheet.dart` / `custom_fields_screen.dart`). The sheet's own
///   list scrolls independently of any field focus, so a drag anywhere on the
///   sheet — not just inside a tiny fixed-height popover — scrolls it without
///   dismissing.
///
/// Both layouts share the same [optionsBuilder], [fieldViewBuilder], and
/// [optionTileBuilder], so option filtering, free-text/"create new" handling,
/// and every [ValueKey] a call site (or its widget tests) depends on are
/// identical between the two — only the *container* around the options and
/// the field's layout-specific autofocus differ.
class ResponsiveAutocomplete<T extends Object> extends StatefulWidget {
  const ResponsiveAutocomplete({
    super.key,
    required this.optionsBuilder,
    required this.displayStringForOption,
    required this.onSelected,
    required this.fieldViewBuilder,
    required this.optionTileBuilder,
    this.initialValue,
    this.textEditingController,
    this.focusNode,
    this.autofocus = false,
    this.sheetSemanticLabel,
    this.selectFirstOnSheetSubmit = false,
    this.onSheetDismissed,
    this.movedToOption,
    this.optionsKey,
    this.overlayConstraints = const BoxConstraints(
      maxHeight: 240,
      maxWidth: 320,
    ),
    this.compactWidthBreakpoint = AppBreakpoints.compact,
    this.compactHeightBreakpoint = AppBreakpoints.shortHeight,
  }) : assert(
         textEditingController == null || initialValue == null,
         'Provide either initialValue or textEditingController, not both '
         '(mirrors Autocomplete).',
       );

  /// Width (logical pixels) below which the narrow/sheet layout is used,
  /// mirroring [AppBreakpoints.compact] (Material 3's compact
  /// window-size-class cutoff) so phones get the sheet and tablets/desktop
  /// keep the fast inline overlay.
  final double compactWidthBreakpoint;

  /// Height (logical pixels) below which the narrow/sheet layout is used even
  /// if [compactWidthBreakpoint] isn't tripped.
  ///
  /// A landscape phone is commonly *wider* than [compactWidthBreakpoint]
  /// (e.g. ~800dp) but only ~360-430dp *tall* — width alone would still route
  /// it to the inline overlay even though the on-screen keyboard occupies a
  /// large fraction of that short height, reproducing the exact occlusion
  /// this widget exists to fix. 480 sits comfortably above real
  /// landscape-phone heights and comfortably below small-tablet-landscape
  /// heights (iPad mini landscape is ~768dp), so tablets aren't
  /// misclassified as compact.
  final double compactHeightBreakpoint;

  /// Given the current field text, returns the matching options (already
  /// filtered/sorted/capped by the caller — this widget does no filtering of
  /// its own).
  final PickerOptionsBuilder<T> optionsBuilder;

  /// Same contract as Flutter's RawAutocomplete.displayStringForOption.
  final AutocompleteOptionToString<T> displayStringForOption;

  /// Called when the user picks an option, in either layout.
  final AutocompleteOnSelected<T> onSelected;

  /// Builds the interactive text field. Reused for the wide inline field, the
  /// compact launcher, and the real field inside the compact sheet, with an
  /// explicit autofocus value for each layout role. `onChanged`/`onSubmitted`
  /// free-text handling remains identical in all three.
  final ResponsiveAutocompleteFieldViewBuilder fieldViewBuilder;

  /// Builds one option row. Used both inside the wide overlay's `ListView`
  /// and the narrow sheet's `ListView.builder`.
  final AutocompleteOptionTileBuilder<T> optionTileBuilder;

  final TextEditingValue? initialValue;
  final TextEditingController? textEditingController;
  final FocusNode? focusNode;

  /// When true, grabs focus (wide) or opens the sheet (narrow) on the first
  /// frame after mount — mirrors `TextField.autofocus`, but on narrow layouts
  /// a read-only launcher field can't itself raise the keyboard, so autofocus
  /// there means "open the picker immediately" instead.
  final bool autofocus;

  /// Announced (as a semantics header) when the narrow-layout sheet opens,
  /// e.g. "Search moves". Ignored on the wide layout.
  final String? sheetSemanticLabel;

  /// Whether pressing Enter in the narrow layout's sheet picks its first option
  /// (as [onSelected] would on a tap) instead of only dismissing the sheet.
  ///
  /// The wide layout already behaves this way — Flutter's RawAutocomplete selects the
  /// highlighted option, which starts on the first, when the field is
  /// submitted — so this restores parity for a caller whose first row is the
  /// one Enter is meant to commit (the Tunes facet's typed-text row). It is
  /// off by default because turning it on changes what Enter does: every other
  /// call site keeps dismissing on submit in the sheet. With no options, or a
  /// blank query, Enter still just dismisses. Ignored on the wide layout.
  final bool selectFirstOnSheetSubmit;

  /// Called with the sheet field's text when the narrow layout's sheet closes
  /// without a choice and without Enter: dragged away, the barrier tapped, or
  /// Back. That text is otherwise dropped, as the field under the sheet keeps
  /// its own. Ignored on the wide layout, whose field keeps what was typed.
  final ValueChanged<String>? onSheetDismissed;

  /// Whether the arrow keys are on one of the wide layout's options, which is
  /// then marked, scrolled to and announced. Null, the default, marks none. In the
  /// narrow layout's sheet, whose options take focus, one that is not null has the
  /// down arrow move from the field to them.
  final ValueListenable<bool>? movedToOption;

  /// Given to the wide layout's options, so that its [GlobalKey.currentContext]
  /// is null while they do not show: Flutter tells nobody when it hides them.
  final GlobalKey? optionsKey;

  /// Size constraints for the wide layout's floating options popover. Ignored
  /// on the narrow layout (the sheet sizes itself via
  /// [DraggableScrollableSheet]).
  final BoxConstraints overlayConstraints;

  /// Whether a text field at [context] is the compact launcher of a
  /// [ResponsiveAutocomplete], which opens the picker sheet when it takes
  /// focus. Code that focuses a field for another reason, such as showing a
  /// validation message, leaves such a field unfocused so the sheet does not
  /// cover the message (#3120 F24).
  static bool opensSheetOnFocus(BuildContext context) {
    final state = context
        .findAncestorStateOfType<_ResponsiveAutocompleteState<Object>>();
    return state != null && state._isCompact(state.context);
  }

  @override
  State<ResponsiveAutocomplete<T>> createState() =>
      _ResponsiveAutocompleteState<T>();
}

class _ResponsiveAutocompleteState<T extends Object>
    extends State<ResponsiveAutocomplete<T>> {
  TextEditingController? _ownedController;
  FocusNode? _ownedFocusNode;
  bool _didScheduleAutofocus = false;
  bool _sheetOpen = false;
  // Popping the sheet can restore focus to whatever previously held it (the
  // launcher field) *if* the sheet was opened via a genuine focus gain
  // (Tab/AT traversal) *and* closed by dismissal rather than a selection —
  // which would otherwise immediately re-trigger [_handleFocusChange] and
  // reopen the sheet. Set right before the sheet closes, but only for that
  // dismissal case (see `_openSheet`'s `openedViaFocus` / `picked`), so a
  // later, unrelated, genuine Tab/AT focus gain is never wrongly swallowed
  // by a stale flag left over from a tap-driven open (which never focuses
  // the launcher at all) or from a *selection's* own deliberate refocus
  // (issue #894 — a caller that clears the field and calls
  // `FocusNode.requestFocus()` after a pick would otherwise have that very
  // request swallowed by the guard it just armed against itself). The flag also expires on the
  // next frame (see `_openSheet`) rather than staying armed indefinitely:
  // in the current layout the launcher is unmounted while the sheet is
  // open, so the boomerang this guards against never actually arrives to
  // consume it, and an unbounded flag would instead swallow a later,
  // unrelated Tab/AT arrival.
  bool _ignoreNextFocusGain = false;

  TextEditingController get _controller {
    if (widget.textEditingController != null) {
      return widget.textEditingController!;
    }
    return _ownedController ??= TextEditingController.fromValue(
      widget.initialValue ?? const TextEditingValue(),
    );
  }

  FocusNode get _focusNode {
    if (widget.focusNode != null) return widget.focusNode!;
    return _ownedFocusNode ??= FocusNode();
  }

  bool _isCompact(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width < widget.compactWidthBreakpoint ||
        size.height < widget.compactHeightBreakpoint;
  }

  @override
  void initState() {
    super.initState();
    // A single listener (not a second Focus widget — the launcher TextField
    // built by fieldViewBuilder already owns this node) so that focus
    // arriving via Tab/AT traversal (not just a tap) opens the sheet too.
    // Guarded to the compact layout so normal wide-layout typing focus never
    // triggers it.
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant ResponsiveAutocomplete<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.textEditingController == null &&
        oldWidget.initialValue != widget.initialValue) {
      _controller.value = widget.initialValue ?? const TextEditingValue();
    }
  }

  void _handleFocusChange() {
    if (!mounted || !_focusNode.hasFocus) return;
    if (_ignoreNextFocusGain) {
      _ignoreNextFocusGain = false;
      return;
    }
    if (_isCompact(context)) _openSheet();
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _ownedController?.dispose();
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  void _scheduleAutofocusIfNeeded(bool compact) {
    if (!widget.autofocus || _didScheduleAutofocus) return;
    _didScheduleAutofocus = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (compact) {
        _openSheet();
      } else if (!_focusNode.hasFocus) {
        _focusNode.requestFocus();
      }
    });
  }

  Future<void> _openSheet() async {
    if (_sheetOpen) return;
    // Only a focus-driven open (Tab/AT traversal reaching the launcher's
    // FocusNode) can trigger the post-close focus-restoration "boomerang" —
    // a tap-driven open never focuses the launcher at all (AbsorbPointer
    // blocks the tap from reaching the field), so nothing focus-related
    // happens when that route pops. Recording this now (rather than
    // unconditionally arming the ignore-guard on close) avoids leaving a
    // stale `_ignoreNextFocusGain = true` around to wrongly swallow a
    // completely unrelated, later, genuine Tab/AT focus arrival. Whether
    // this open was a boomerang candidate at all is also gated below on
    // `picked == null` — a selection's close is followed by the caller's
    // *own* deliberate refocus, not a restoration, and arming here would
    // swallow that instead (issue #894).
    final openedViaFocus = _focusNode.hasFocus;
    // Rebuilds the launcher out of the tree (see `build`'s narrow branch) so
    // the sheet's own field — built from the same [fieldViewBuilder] and
    // therefore carrying the same call-site [ValueKey] — is never mounted
    // simultaneously with it.
    setState(() => _sheetOpen = true);
    final l10n = widget.sheetSemanticLabel;
    var sheetText = _controller.text;
    var submitted = false;
    final picked = await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.6,
            minChildSize: 0.3,
            maxChildSize: 0.9,
            builder: (sheetContext, scrollController) {
              return _AutocompleteSheetContent<T>(
                initialText: _controller.text,
                sourceController: _controller,
                autofocus: widget.autofocus,
                optionsBuilder: widget.optionsBuilder,
                fieldViewBuilder: widget.fieldViewBuilder,
                optionTileBuilder: widget.optionTileBuilder,
                scrollController: scrollController,
                semanticLabel: l10n,
                selectFirstOnSubmit: widget.selectFirstOnSheetSubmit,
                arrowsReachOptions: widget.movedToOption != null,
                onTextChanged: (text) => sheetText = text,
                onSubmitted: () => submitted = true,
              );
            },
          ),
        );
      },
      sheetAnimationStyle: AppMotion.styleFor(context),
    );
    if (!mounted) return;
    setState(() => _sheetOpen = false);
    // A boomerang can only follow a DISMISSAL: a selection-driven close is
    // followed by the caller's own deliberate `requestFocus()` (a
    // clear-and-refocus-to-add-another after a pick), and arming
    // here on every focus-driven open — regardless of how it closed — would
    // swallow that request instead (issue #894, reported as the picker
    // closing after every second tag/author addition). The flag also
    // expires on the very next frame: in the current layout the launcher is
    // unmounted while the sheet is open (see `build`'s narrow branch), so
    // the boomerang this guards against never actually arrives to consume
    // it here, and an unbounded flag would instead swallow a later,
    // unrelated Tab/AT focus arrival (its own, separate defect — a
    // keyboard/AT user who opens the picker by traversal and then dismisses
    // it without picking would otherwise have to tab past the launcher
    // twice to reopen it).
    if (openedViaFocus && picked == null) {
      _ignoreNextFocusGain = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _ignoreNextFocusGain = false;
      });
    }
    if (picked != null) {
      // Mirrors RawAutocomplete's own `_select`: write the picked option's
      // display string back into the field's controller (collapsed
      // selection at the end) before notifying the caller, so the launcher
      // shows the pick immediately instead of the stale pre-pick text.
      final selectionString = widget.displayStringForOption(picked);
      _controller.value = TextEditingValue(
        text: selectionString,
        selection: TextSelection.collapsed(offset: selectionString.length),
      );
      widget.onSelected(picked);
    } else if (!submitted) {
      widget.onSheetDismissed?.call(sheetText);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = _isCompact(context);
    _scheduleAutofocusIfNeeded(compact);
    if (!compact) {
      return Autocomplete<T>(
        // `initialValue` is ignored (and asserted against) once a
        // `textEditingController` is passed, and `_controller`/`_focusNode`
        // below are now *always* passed non-null (see comment on
        // `focusNode`) — so `initialValue` is never actually used here.
        // `_controller` already seeds the owned controller from
        // `widget.initialValue` when there's no external controller, so no
        // initial text is lost.
        initialValue: null,
        textEditingController: _controller,
        // Always the resolved node/controller (never the raw, possibly-null
        // `widget.focusNode`/`widget.textEditingController`):
        // `Autocomplete`/RawAutocomplete asserts
        // `(focusNode == null) == (textEditingController == null)` and,
        // when both are null, mints its own internal `FocusNode` — a second,
        // orphaned node distinct from the `_focusNode` this state calls
        // `.requestFocus()` on in `_scheduleAutofocusIfNeeded`, which
        // silently broke `autofocus` for every call site that doesn't pass
        // an external `focusNode` (e.g. `MoveAutocomplete`). Resolving both
        // together keeps that assertion satisfied and keeps the "same node
        // everywhere" invariant `_scheduleAutofocusIfNeeded` relies on.
        focusNode: _focusNode,
        displayStringForOption: widget.displayStringForOption,
        optionsBuilder: widget.optionsBuilder,
        onSelected: widget.onSelected,
        fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) =>
            widget.fieldViewBuilder(
              context,
              controller,
              focusNode,
              onFieldSubmitted,
              widget.autofocus,
            ),
        optionsViewBuilder: (context, onSelected, options) {
          return Align(
            alignment: AlignmentDirectional.topStart,
            child: Material(
              key: widget.optionsKey,
              elevation: 4,
              // On the menu tier and shaped like the app's popup menus, so
              // High contrast outlines the option list as it does every other
              // menu.
              color: Theme.of(context).colorScheme.surfaceContainer,
              shape: Theme.of(context).popupMenuTheme.shape,
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: widget.overlayConstraints,
                // Scrolling the suggestions must not take focus from the
                // field: losing focus closes the options. The app-wide
                // drag-to-dismiss default would do exactly that on touch,
                // twice over: in this list, and in any scroll view around the
                // field, which hears this list's scroll notifications though
                // it is drawn in the overlay. The list opts out of the
                // default, and its notifications go no further than here.
                child: NotificationListener<ScrollNotification>(
                  onNotification: (_) => true,
                  child: switch (widget.movedToOption) {
                    null => ListView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.manual,
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      children: [
                        for (final option in options)
                          widget.optionTileBuilder(
                            context,
                            option,
                            () => onSelected(option),
                          ),
                      ],
                    ),
                    // Not a [ListView], which builds only what is near the part
                    // shown: the keys can go straight to an option it has not
                    // built, which could not mark itself or scroll into view.
                    final movedToOption => SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.manual,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (index, option) in options.indexed)
                            _KeyboardOption(
                              index: index,
                              movedToOption: movedToOption,
                              label: widget.displayStringForOption(option),
                              child: widget.optionTileBuilder(
                                context,
                                option,
                                () => onSelected(option),
                              ),
                            ),
                        ],
                      ),
                    ),
                  },
                ),
              ),
            ),
          );
        },
      );
    }

    // Narrow layout: a read-only "launcher" field that opens the keyboard-safe
    // sheet on tap. Focus arriving via Tab/AT traversal (not just a tap) is
    // handled by the `_focusNode` listener registered in [initState] — NOT a
    // second `Focus` widget here, since the field built by [fieldViewBuilder]
    // already attaches `_focusNode` to its own internal `Focus`, and a
    // `FocusNode` can only be attached to one `Focus` widget at a time.
    // `AbsorbPointer` keeps the field itself from ever taking the tap (and
    // therefore never raising the keyboard); the `GestureDetector` above it
    // handles the tap instead.
    //
    // While the sheet is open, the launcher is collapsed rather than kept
    // mounted: the sheet's own field is built from this same
    // [fieldViewBuilder] and therefore carries the same call-site [ValueKey]
    // (e.g. `move-input`) — mounting both at once would put two widgets with
    // an identical key in the tree, breaking key-based finders in tests (and
    // in spirit, the "one keyed field" contract every call site relies on).
    // The launcher is fully hidden behind the modal barrier regardless, so
    // collapsing it has no visible effect for the user.
    return Semantics(
      button: true,
      // A label, not a hint: with an empty field nothing else supplies a
      // name, and Flutter's labeled-tap-target guideline fails a button that
      // has only a hint.
      label: widget.sheetSemanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _openSheet,
        child: _sheetOpen
            ? const SizedBox.shrink()
            : AbsorbPointer(
                child: widget.fieldViewBuilder(
                  context,
                  _controller,
                  _focusNode,
                  () {},
                  false,
                ),
              ),
      ),
    );
  }
}

class _AutocompleteSheetContent<T extends Object> extends StatefulWidget {
  const _AutocompleteSheetContent({
    required this.initialText,
    required this.sourceController,
    required this.autofocus,
    required this.optionsBuilder,
    required this.fieldViewBuilder,
    required this.optionTileBuilder,
    required this.scrollController,
    required this.selectFirstOnSubmit,
    required this.arrowsReachOptions,
    required this.onTextChanged,
    required this.onSubmitted,
    this.semanticLabel,
  });

  final String initialText;
  final TextEditingController sourceController;
  final bool autofocus;
  final PickerOptionsBuilder<T> optionsBuilder;
  final ResponsiveAutocompleteFieldViewBuilder fieldViewBuilder;
  final AutocompleteOptionTileBuilder<T> optionTileBuilder;
  final ScrollController scrollController;
  final bool selectFirstOnSubmit;
  final bool arrowsReachOptions;

  /// Told the sheet field's text whenever it changes.
  final ValueChanged<String> onTextChanged;

  /// Told when Enter closes the sheet, before it closes.
  final VoidCallback onSubmitted;
  final String? semanticLabel;

  @override
  State<_AutocompleteSheetContent<T>> createState() =>
      _AutocompleteSheetContentState<T>();
}

class _AutocompleteSheetContentState<T extends Object>
    extends State<_AutocompleteSheetContent<T>> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );
  late final FocusNode _focusNode = FocusNode();
  bool _syncScheduled = false;
  late Iterable<T> _options = widget.optionsBuilder(
    TextEditingValue(text: widget.initialText),
  );

  @override
  void initState() {
    super.initState();
    widget.sourceController.addListener(_syncSourceValue);
    // Sheets open already focused so typing can start immediately — matches
    // the keyboard-up state the user was just in before opening the sheet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    widget.sourceController.removeListener(_syncSourceValue);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// Moves from the field to the first option, from which the arrow keys go on by
  /// themselves.
  KeyEventResult _onFieldKey(FocusNode node, KeyEvent event) {
    const down = SingleActivator(LogicalKeyboardKey.arrowDown);
    if (!widget.arrowsReachOptions ||
        _options.isEmpty ||
        !down.accepts(event, HardwareKeyboard.instance)) {
      return KeyEventResult.ignored;
    }
    _focusNode.nextFocus();
    return KeyEventResult.handled;
  }

  void _recompute() {
    widget.onTextChanged(_controller.text);
    setState(() {
      _options = widget.optionsBuilder(
        TextEditingValue(text: _controller.text),
      );
    });
  }

  void _syncSourceValue() {
    if (!mounted || _controller.value.text == widget.sourceController.text) {
      return;
    }
    if (_syncScheduled) {
      return;
    }
    _syncScheduled = true;
    // The source can change while the sheet route is being rebuilt. Defer both
    // the controller update and options refresh until that build is complete.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (mounted && _controller.text != widget.sourceController.text) {
        _controller.value = widget.sourceController.value;
        _recompute();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final options = _options.toList();
    final content = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: _onFieldKey,
            child: _SheetField(
              controller: _controller,
              focusNode: _focusNode,
              autofocus: widget.autofocus,
              fieldViewBuilder: widget.fieldViewBuilder,
              onChanged: _recompute,
              onSubmit: () {
                widget.onSubmitted();
                if (widget.selectFirstOnSubmit && options.isNotEmpty) {
                  Navigator.of(context).pop(options.first);
                } else {
                  Navigator.of(context).maybePop();
                }
              },
            ),
          ),
        ),
        Expanded(
          child: options.isEmpty
              ? const SizedBox.shrink()
              : ListView.builder(
                  controller: widget.scrollController,
                  itemCount: options.length,
                  itemBuilder: (context, index) {
                    final option = options[index];
                    return widget.optionTileBuilder(
                      context,
                      option,
                      () => Navigator.of(context).pop(option),
                    );
                  },
                ),
        ),
      ],
    );
    // A container-level label (rather than a zero-size header node) so
    // screen readers announce the picker's purpose (e.g. "Related dance")
    // as soon as the sheet opens, regardless of geometry.
    return widget.semanticLabel == null
        ? content
        : Semantics(
            container: true,
            label: widget.semanticLabel,
            child: content,
          );
  }
}

/// An option of the wide layout, marked while the arrow keys are on it
/// ([ResponsiveAutocomplete.movedToOption]). Focus stays in the field, so the
/// [FocusRingLayer] draws no ring round the option, and a screen reader says
/// nothing of it: this does both.
class _KeyboardOption extends StatefulWidget {
  const _KeyboardOption({
    required this.index,
    required this.movedToOption,
    required this.label,
    required this.child,
  });

  final int index;
  final ValueListenable<bool> movedToOption;
  final String label;
  final Widget child;

  @override
  State<_KeyboardOption> createState() => _KeyboardOptionState();
}

class _KeyboardOptionState extends State<_KeyboardOption> {
  bool _isOn = false;

  @override
  void initState() {
    super.initState();
    widget.movedToOption.addListener(_update);
  }

  @override
  void didUpdateWidget(_KeyboardOption oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.movedToOption != widget.movedToOption) {
      oldWidget.movedToOption.removeListener(_update);
      widget.movedToOption.addListener(_update);
    }
  }

  @override
  void dispose() {
    widget.movedToOption.removeListener(_update);
    super.dispose();
  }

  void _update() => setState(() {});

  void _reached() {
    if (!mounted) return;
    // Only the list of options: [Scrollable.ensureVisible] would scroll the page
    // around the field too.
    Scrollable.of(
      context,
    ).position.ensureVisible(context.findRenderObject()!, alignment: 0.5);
    SemanticsService.sendAnnouncement(
      View.of(context),
      widget.label,
      Directionality.of(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wasOn = _isOn;
    _isOn =
        widget.movedToOption.value &&
        AutocompleteHighlightedOption.of(context) == widget.index;
    if (_isOn && !wasOn) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reached());
    }
    final ext = AppThemeExtension.of(context);
    return Ink(
      color: _isOn ? Theme.of(context).focusColor : null,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: _isOn
              ? Border.all(color: ext.focusRing, width: ext.focusRingWidth)
              : null,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Wraps the caller's [AutocompleteFieldViewBuilder] so we can observe text
/// changes (to re-run [PickerOptionsBuilder]) without altering the
/// field widget the builder returns.
class _SheetField extends StatefulWidget {
  const _SheetField({
    required this.controller,
    required this.focusNode,
    required this.autofocus,
    required this.fieldViewBuilder,
    required this.onChanged,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool autofocus;
  final ResponsiveAutocompleteFieldViewBuilder fieldViewBuilder;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;

  @override
  State<_SheetField> createState() => _SheetFieldState();
}

class _SheetFieldState extends State<_SheetField> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(widget.onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(widget.onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.fieldViewBuilder(
      context,
      widget.controller,
      widget.focusNode,
      widget.onSubmit,
      widget.autofocus,
    );
  }
}
