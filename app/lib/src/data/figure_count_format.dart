import 'package:compendium_core/compendium_core.dart' show DanceForm;
import 'package:flutter/widgets.dart';

import 'persisted_preference.dart';

/// Settings keys for how a figure's count is written beside it, one per dance
/// form (#2231). Each stores a [FigureCountFormat.wireName]; unset, or a token
/// the form does not offer, means the form's default ([figureCountFormatDefault]).
const String kFigureCountFormatContraKey = 'figure_count_format_contra';
const String kFigureCountFormatSquareKey = 'figure_count_format_square';
const String kFigureCountFormatEcdKey = 'figure_count_format_ecd';

/// The settings key for [form]'s figure count format.
String figureCountFormatKey(DanceForm form) => switch (form) {
  DanceForm.contra => kFigureCountFormatContraKey,
  DanceForm.square => kFigureCountFormatSquareKey,
  DanceForm.ecd => kFigureCountFormatEcdKey,
};

/// How a figure's count is written in its row: dance detail, the editor's
/// summary rows and Perform (#2231, after #2784). Only the visible label
/// changes. The screen-reader label keeps the count in words, and exports,
/// hints and errors keep it as they were, since a bare `(8)` or `5–8` cannot
/// stand in for "8 beats" there.
enum FigureCountFormat {
  /// "8 beats".
  beats('beats'),

  /// "8".
  number('number'),

  /// "(8)".
  parenthesized('parenthesized'),

  /// "4 bars": an English dance's count in its bars (ADR-006 §5.5), in beats
  /// where the count is not a whole number of half bars.
  bars('bars'),

  /// "5–8": the bars an English dance's figure spans within its phrase, or,
  /// where that cannot be stated exactly, its count as [bars] gives it (in
  /// bars, else in beats).
  barRange('bar_range');

  const FigureCountFormat(this.wireName);

  /// The value stored under the form's key.
  final String wireName;
}

/// The formats [form] offers, the default first: contra and square dances are
/// counted in beats, an English dance in bars (ADR-006 §5.5).
List<FigureCountFormat> figureCountFormatsFor(DanceForm form) => switch (form) {
  DanceForm.contra => const [
    FigureCountFormat.beats,
    FigureCountFormat.number,
    FigureCountFormat.parenthesized,
  ],
  // Default "(8)", the count style of a square's calls (ADR-007 Q10);
  // maintainer, #2231.
  DanceForm.square => const [
    FigureCountFormat.parenthesized,
    FigureCountFormat.beats,
    FigureCountFormat.number,
  ],
  DanceForm.ecd => const [
    FigureCountFormat.bars,
    FigureCountFormat.beats,
    FigureCountFormat.barRange,
  ],
};

/// [form]'s format when none is chosen: "8 beats" for contra and "4 bars" for
/// an English dance, as before #2231, and "(8)" for a square.
FigureCountFormat figureCountFormatDefault(DanceForm form) =>
    figureCountFormatsFor(form).first;

/// The format stored for [form], or its default for anything else: unset, not
/// a string, or a token [form] does not offer. Stored values are untrusted.
FigureCountFormat figureCountFormatFromStored(DanceForm form, Object? stored) {
  for (final format in figureCountFormatsFor(form)) {
    if (format.wireName == stored) return format;
  }
  return figureCountFormatDefault(form);
}

/// A persisted [FigureCountFormat] for [form].
PreferenceNotifier<FigureCountFormat> figureCountFormatNotifier(
  DanceForm form,
) => PreferenceNotifier<FigureCountFormat>(
  key: figureCountFormatKey(form),
  defaultValue: figureCountFormatDefault(form),
  decode: (stored) => figureCountFormatFromStored(form, stored),
  encode: (format) => format.wireName,
);

/// The live figure count format of each dance form, for the rows below it.
/// Descendants that call [of] rebuild when any of them changes.
class FigureCountFormatScope extends StatefulWidget {
  const FigureCountFormatScope({
    super.key,
    required this.contra,
    required this.square,
    required this.ecd,
    required this.child,
  });

  final ValueNotifier<FigureCountFormat> contra;
  final ValueNotifier<FigureCountFormat> square;
  final ValueNotifier<FigureCountFormat> ecd;
  final Widget child;

  /// [form]'s format, or its default where no scope is above [context] (tests
  /// that do not wire it get the product default).
  static FigureCountFormat of(BuildContext context, DanceForm form) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_FigureCountFormatInherited>();
    return scope?.state.notifierFor(form).value ??
        figureCountFormatDefault(form);
  }

  /// [form]'s notifier, to change the format. Registers no dependency.
  static ValueNotifier<FigureCountFormat> notifierOf(
    BuildContext context,
    DanceForm form,
  ) {
    final scope = context
        .getInheritedWidgetOfExactType<_FigureCountFormatInherited>();
    if (scope == null) {
      throw FlutterError(
        'FigureCountFormatScope.notifierOf() called with a context that has '
        'no FigureCountFormatScope ancestor.',
      );
    }
    return scope.state.notifierFor(form);
  }

  @override
  State<FigureCountFormatScope> createState() => _FigureCountFormatScopeState();
}

class _FigureCountFormatScopeState extends State<FigureCountFormatScope> {
  late Listenable _merged = _merge();

  Listenable _merge() =>
      Listenable.merge([widget.contra, widget.square, widget.ecd]);

  ValueNotifier<FigureCountFormat> notifierFor(DanceForm form) =>
      switch (form) {
        DanceForm.contra => widget.contra,
        DanceForm.square => widget.square,
        DanceForm.ecd => widget.ecd,
      };

  @override
  void didUpdateWidget(FigureCountFormatScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contra != widget.contra ||
        oldWidget.square != widget.square ||
        oldWidget.ecd != widget.ecd) {
      _merged = _merge();
    }
  }

  @override
  Widget build(BuildContext context) => _FigureCountFormatInherited(
    notifier: _merged,
    state: this,
    child: widget.child,
  );
}

class _FigureCountFormatInherited extends InheritedNotifier<Listenable> {
  const _FigureCountFormatInherited({
    required super.notifier,
    required this.state,
    required super.child,
  });

  final _FigureCountFormatScopeState state;
}
